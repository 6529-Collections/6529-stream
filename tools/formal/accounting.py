"""Induction over successful accounting steps. Failed calls preserve the pre-state."""

import operator

import z3

from .proof import D, LIMIT, MAX, uint
from .source import EDITIONS, declarations
from .splits import floor_at


def refused(tree, name, bindings):
    """Translate the supply guard after the minter guard in mint or seal."""
    function, = declarations(tree, name)
    guard = function["body"]["statements"][2]
    body = guard["trueBody"]
    if body["nodeType"] == "Block":
        body, = body["statements"]
    if body["nodeType"] != "RevertStatement" or guard.get("falseBody"):
        raise ValueError(f"Expected a revert in {name}")

    def expr(node):
        kind = node["nodeType"]
        if kind == "Identifier":
            return bindings[node["name"]]
        if kind == "MemberAccess" and node["expression"]["name"] == "e":
            return bindings[node["memberName"]]
        if kind != "BinaryOperation":
            raise ValueError(f"Unsupported {name} guard expression")
        op = {"||": z3.Or, "<": operator.lt, ">": operator.gt, "-": operator.sub}
        return op[node["operator"]](expr(node["leftExpression"]), expr(node["rightExpression"]))

    return expr(guard["condition"])


def prove_editions(prove, trees):
    # Follow any holder. The other balance is the sum over all other accounts.
    cap, minted, held, rest, gone, amount = z3.Ints("cap minted held rest gone amount")
    sealed = z3.Bool("sealed")
    top = (1 << 40) - 1

    def valid(limit, count, own, others, burned):
        return z3.And(uint(limit, 40), 0 <= count, count <= limit,
                      own >= 0, others >= 0, burned >= 0, own + others + burned == count)

    prove("creation", [uint(cap, 40)], valid(z3.If(cap == 0, top, cap), 0, 0, 0, 0))
    step = [valid(cap, minted, held, rest, gone), uint(amount)]
    args = dict(maxSupply=cap, minted=minted, amount=amount, supply=amount, supplySealed=sealed)
    fits = z3.Not(refused(trees[EDITIONS], "mint", args))
    seals = z3.Not(refused(trees[EDITIONS], "seal", args))
    prove("mint guard and narrowing cast", step,
          z3.And(uint(cap - minted, 40), fits == (minted + amount <= cap),
                 z3.Implies(fits, uint(amount, 40))))
    prove("seal guard", step + [uint(amount, 40)],
          seals == z3.And(z3.Not(sealed), minted <= amount, amount <= cap))
    prove("successful seal preserves the count", step + [uint(amount, 40), seals],
          z3.And(valid(amount, minted, held, rest, gone), amount <= cap, z3.Not(sealed)))
    # Choosing the affected holder as the distinguished account suffices for
    # the sum. A transfer to self and a rebind leave every counter unchanged.
    prove("mint preserves balances", step + [fits],
          valid(cap, minted + amount, held + amount, rest, gone))
    prove("transfer preserves supply", step + [amount <= held],
          valid(cap, minted, held - amount, rest + amount, gone))
    prove("burn preserves supply and mint count", step + [amount <= held],
          valid(cap, minted, held - amount, rest, gone + amount))


def prove_ledger(prove, trees):
    # Fix one wallet and asset. Choose any payee at each step. Rest is the sum
    # of the other releases and room is the sum of the other entitlements.
    receipts, balance, total, paid, rest = z3.Ints("receipts balance total paid rest")
    quota, room, n, amount, request = z3.Ints("quota room n amount request")

    def funded(r, q, others):
        return z3.And(uint(r), q >= 0, others >= 0, q + others <= r, r - q - others < n)

    def valid(r, b, t, p, other, q, others):
        return z3.And(uint(b), uint(t), b + t == r, p + other == t,
                      0 <= p, p <= q, 0 <= other, other <= others)

    # The split proof supplies funded for each snapshot. Monotonicity also
    # holds for a sum of unchanged shares by induction on the other payees.
    before, after, old, new, already = z3.Ints("before after old new already")
    # Sum both the payee bounds and the monotonicity inequalities. The empty
    # sum is zero for all three. Appending a payee preserves their ordering.
    prove("sum release and entitlement bounds",
          [0 <= rest, rest <= before, before <= after,
           0 <= already, already <= old, old <= new],
          z3.And(rest + already <= before + old, before + old <= after + new))
    count = [1 <= n, n <= LIMIT]
    prove("empty wallet", count + [funded(0, quota, room)],
          valid(0, 0, 0, 0, 0, quota, room))
    step = count + [funded(receipts, quota, room),
                    valid(receipts, balance, total, paid, rest, quota, room)]
    next_quota, next_room = z3.Ints("nextQuota nextRoom")
    prove("receive", step + [amount > 0, funded(receipts + amount, next_quota, next_room),
                             quota <= next_quota, room <= next_room],
          valid(receipts + amount, balance + amount, total, paid, rest, next_quota, next_room))

    due = quota - paid
    other_due = room - rest
    prove("all outstanding claims fit together", step,
          z3.And(uint(due), uint(other_due), due + other_due <= balance,
                 balance - due - other_due < n))
    chosen = z3.If(request == MAX, due, request)
    for label, payment, guards in [
        ("requested release", chosen, [uint(request), chosen > 0, chosen <= due]),
        ("network release", due, [due > 0]),
    ]:
        prove(label, step + guards,
              z3.And(valid(receipts, balance - payment, total + payment,
                           paid + payment, rest, quota, room),
                     paid + payment <= quota, payment <= balance))
    # Compare two histories with the same receipts and share. Only the final
    # catch-up is required. A zero due needs no call.
    share, q1, q2, p1, p2 = z3.Ints("share q1 q2 paid1 paid2")
    prove("order independence at catch-up",
          [uint(receipts), 0 < share, share <= D, floor_at(receipts, share, q1),
           floor_at(receipts, share, q2), 0 <= p1, p1 <= q1, 0 <= p2, p2 <= q2],
          p1 + (q1 - p1) == p2 + (q2 - p2))


def prove_escrow(prove, trees):
    # One asset, two distinct wallets and the sum over the rest. A credit
    # here is the sum of its three parts, proved separately in the window model.
    a, b, rest, balance, owed, excess, amount = z3.Ints("a b rest balance owed excess amount")

    def valid(x, y, z, held, debt, stray):
        return z3.And(uint(held), uint(debt), x >= 0, y >= 0, z >= 0, stray >= 0,
                      debt == x + y + z, held == debt + stray)

    prove("empty escrow", [balance == 0], valid(0, 0, 0, balance, 0, 0))
    step = [valid(a, b, rest, balance, owed, excess)]
    incoming = step + [amount > 0, balance + amount <= MAX]
    prove("deposit", incoming,
          valid(a + amount, b, rest, balance + amount, owed + amount, excess))
    prove("direct receipt", incoming,
          valid(a, b, rest, balance + amount, owed, excess + amount))
    prove("flush", step + [a > 0], valid(0, b, rest, balance - a, owed - a, excess))
    prove("recovery", step + [a > 0], valid(0, b + a, rest, balance, owed, excess))
    prove("expiry", step + [0 < amount, amount <= a],
          valid(a - amount, b + amount, rest, balance, owed, excess))
    swept = balance - owed
    prove("sweep only the excess", step + [balance > owed],
          z3.And(swept == excess, valid(a, b, rest, balance - swept, owed, 0)))
