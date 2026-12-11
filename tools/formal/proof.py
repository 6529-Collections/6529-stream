"""Check both sides of each proof obligation, with no assumptions shared between calls."""

import z3

WORD = 1 << 256
MAX = WORD - 1
D = 100_000
LIMIT = 64


def uint(x, bits=256):
    return z3.And(0 <= x, x < 1 << bits)


def check(conditions, expected, label):
    solver = z3.Solver()
    solver.set(timeout=15_000)
    solver.add(*conditions)
    status = solver.check()
    if status != expected:
        detail = solver.reason_unknown() if status == z3.unknown else str(status)
        raise ValueError(f"{label} expected {expected}, got {detail}")
    return solver.to_smt2()


class Proofs:
    def __init__(self):
        self.passed = []
        self.queries = {}

    def prove(self, name, premises, goal):
        if not name or name in self.passed:
            raise ValueError(f"Missing or duplicate proof name {name!r}")
        if not z3.is_bool(goal) or not all(map(z3.is_bool, premises)):
            raise TypeError(f"{name} requires symbolic Boolean expressions")
        index = len(self.passed) + 1
        self.queries[f"{index:02}-premises-sat.smt2"] = check(premises, z3.sat, f"{name} premises")
        self.queries[f"{index:02}-negation-unsat.smt2"] = check(
            [*premises, z3.Not(goal)], z3.unsat, f"{name} negation"
        )
        self.passed.append(name)
