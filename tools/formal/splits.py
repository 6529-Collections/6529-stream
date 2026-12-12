"""Translate the return expression in Splits.entitlement and prove the sum by induction."""

import z3

from .proof import D, LIMIT, MAX, uint
from .source import SPLITS, declarations


def translate(tree, x, s):
    function, = declarations(tree, "entitlement")
    divisor, = declarations(tree, "DENOMINATOR")
    limit, = declarations(tree, "MAX_PAYEES")
    args = function["parameters"]["parameters"]
    returns, = function["returnParameters"]["parameters"]
    if (function["modifiers"] or function["stateMutability"] != "pure"
            or [a["typeDescriptions"]["typeString"] for a in args] != ["uint256", "uint32"]
            or returns["typeDescriptions"]["typeString"] != "uint256"):
        raise ValueError("Unexpected entitlement signature")
    for node, value in [(divisor, D), (limit, LIMIT)]:
        if not node["constant"] or int(node["value"]["value"]) != value:
            raise ValueError(f"Check {node['name']} against the specification")
    bindings = {args[0]["id"]: x, args[1]["id"]: s, divisor["id"]: z3.IntVal(D)}
    bounds = []

    def term(node):
        kind = node["nodeType"]
        if kind == "Identifier":
            return bindings[node["referencedDeclaration"]]
        if kind == "TupleExpression" and not node["isInlineArray"]:
            child, = node["components"]
            return term(child)
        if (kind != "BinaryOperation" or node["typeDescriptions"]["typeString"] != "uint256"
                or "function" in node):
            raise ValueError("Unsupported Solidity expression")
        a, b = term(node["leftExpression"]), term(node["rightExpression"])
        op = node["operator"]
        if op == "+":
            result = a + b
        elif op == "*":
            result = a * b
        elif op in ("/", "%") and b.eq(z3.IntVal(D)):
            result = a / b if op == "/" else a % b
        else:
            raise ValueError("Unsupported operator or divisor")
        bounds.append(uint(result))
        return result

    statement, = function["body"]["statements"]
    if statement["nodeType"] != "Return":
        raise ValueError("Expected one return")
    return term(statement["expression"]), bounds


def floor_at(x, s, p):
    remainder = x * s - D * p
    return z3.And(0 <= remainder, remainder < D)


def prefix(x, n, shares, paid):
    remainder = x * shares - D * paid
    return z3.And(0 <= paid, 0 <= remainder, remainder <= n * (D - 1))


def prove_splits(prove, trees):
    x, y, s, p, q, n, shares, paid = z3.Ints("x y s p q n shares paid")
    domain = [uint(x), s >= 0, s <= D]
    result, bounds = translate(trees[SPLITS], x, s)
    prove("exact floor", domain, floor_at(x, s, result))
    prove("all intermediate values fit", domain + [floor_at(x, s, result)],
          z3.And(*bounds, uint(result), result <= x))
    prove("monotone in receipts",
          domain + [x <= y, y <= MAX, floor_at(x, s, p), floor_at(y, s, q)], p <= q)
    prove("empty prefix", [uint(x)], prefix(x, 0, 0, 0))
    prove("append one payee",
          domain + [0 <= n, n < LIMIT, 0 <= shares, shares + s <= D, s > 0,
                    prefix(x, n, shares, paid), 0 <= p, floor_at(x, s, p)],
          prefix(x, n + 1, shares + s, paid + p))
    prove("funded entitlements and dust",
          [uint(x), 1 <= n, n <= LIMIT, prefix(x, n, D, paid)],
          z3.And(paid <= x, x - paid < n))
