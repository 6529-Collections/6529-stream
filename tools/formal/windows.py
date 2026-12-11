"""Symbolically execute the two branches in RevenueEscrow._rolled on a credit in memory."""

import operator

import z3

from .proof import MAX, uint
from .source import ESCROW, declarations

FIELDS = ("aged", "maturing", "recent", "maturingLastAt", "openedAt", "lastAt")
WIDTH = dict(zip(FIELDS, (256, 256, 256, 48, 48, 48)))
OPS = {"&&": z3.And, "!=": operator.ne, ">=": operator.ge, "+": operator.add}


def roll(tree, credit, time, period):
    function, = declarations(tree, "_rolled")
    load, *steps = function["body"]["statements"]
    if load["expression"]["leftHandSide"]["name"] != "c":
        raise ValueError("Expected to start from the stored credit")
    c = credit.copy()
    checks = []

    def field(node):
        if node["nodeType"] != "MemberAccess" or node["expression"]["name"] != "c":
            raise ValueError("Expected a credit field")
        return node["memberName"]

    def expression(node):
        kind = node["nodeType"]
        if kind == "MemberAccess":
            return c[field(node)]
        if kind == "Identifier":
            return {"time": time, "period": period}[node["name"]]
        if kind == "Literal" and node["value"] == "0":
            return z3.IntVal(0)
        if kind != "BinaryOperation":
            raise ValueError(f"Unsupported credit expression {kind}")
        op = node["operator"]
        result = OPS[op](expression(node["leftExpression"]), expression(node["rightExpression"]))
        if op == "+":
            if node["typeDescriptions"]["typeString"] != "uint256":
                raise ValueError("Expected uint256 deadline arithmetic")
            # Check even on the short-circuited path.
            checks.append(uint(result))
        return result

    def execute(statements, path):
        for stmt in statements:
            if stmt["nodeType"] == "IfStatement" and not stmt.get("falseBody"):
                condition = expression(stmt["condition"])
                execute(stmt["trueBody"]["statements"], z3.And(path, condition))
            elif stmt["nodeType"] == "ExpressionStatement":
                assignment = stmt["expression"]
                key = field(assignment["leftHandSide"])
                rhs = expression(assignment["rightHandSide"])
                if assignment["operator"] == "+=":
                    rhs = c[key] + rhs
                elif assignment["operator"] != "=":
                    raise ValueError("Unsupported credit assignment")
                checks.append(z3.Implies(path, uint(rhs, WIDTH[key])))
                c[key] = z3.If(path, rhs, c[key])
            else:
                raise ValueError("Unsupported statement in _rolled")

    execute(steps, z3.BoolVal(True))
    return c, checks


def total(c):
    return c["aged"] + c["maturing"] + c["recent"]


def valid(c, now):
    return z3.And(*(uint(c[k], WIDTH[k]) for k in FIELDS), uint(total(c)),
                  c["maturingLastAt"] <= c["lastAt"], c["openedAt"] <= c["lastAt"],
                  c["lastAt"] <= now,
                  z3.Implies(c["recent"] > 0, c["maturingLastAt"] <= c["openedAt"]))


def prove_windows(prove, trees):
    now, period, amount, future = z3.Ints("now period amount future")
    c = {key: z3.Int(key) for key in FIELDS}
    empty = {key: z3.IntVal(0) for key in FIELDS}
    clock = [uint(now, 48), uint(period, 48)]
    prove("new or deleted credit", clock, valid(empty, now))
    step = clock + [valid(c, now)]
    prove("clock advances", step + [now <= future, uint(future, 48)], valid(c, future))
    out, checks = roll(trees[ESCROW], c, now, period)
    prove("all deadline and credit operations fit", step, z3.And(*checks))
    prove("roll keeps credit and time order", step,
          z3.And(valid(out, now), total(out) == total(c)))
    # Independent oracle expressed in elapsed time. The last deposit in each
    # group decides its age even if the period changed since the last write.
    due = (c["aged"]
           + z3.If(now - c["maturingLastAt"] >= period, c["maturing"], 0)
           + z3.If(now - c["lastAt"] >= period, c["recent"], 0))
    prove("exact aged amount", step, out["aged"] == due)
    remaining = dict(out, aged=z3.IntVal(0))
    prove("expiry leaves the unaged balance", step + [out["aged"] > 0],
          z3.And(valid(remaining, now), total(remaining) == total(c) - due))
    again, _ = roll(trees[ESCROW], remaining, now, period)
    prove("same instant cannot age a second amount", step, again["aged"] == 0)
    # _add runs the same roll before opening or extending a window.
    added = dict(out, recent=out["recent"] + amount, lastAt=now,
                 openedAt=z3.If(out["recent"] == 0, now, out["openedAt"]))
    incoming = step + [amount > 0, total(c) + amount <= MAX]
    prove("add preserves credit and ordering", incoming,
          z3.And(valid(added, now), total(added) == total(c) + amount, added["aged"] == due))
    prove("deadline for an open window at a positive period", incoming + [period > 0],
          z3.And(added["lastAt"] + period < added["openedAt"] + 2 * period,
                 added["lastAt"] + period >= c["lastAt"] + period))
    immediate, _ = roll(trees[ESCROW], added, now, z3.IntVal(0))
    prove("zero period ages all credit immediately", incoming, immediate["aged"] == total(added))
