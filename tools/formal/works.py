"""A functional model of the content index, retained records and outcomes of StreamBase."""

from typing import NamedTuple

import z3

from .proof import MAX, uint


class Works(NamedTuple):
    minted: z3.ArithRef
    content: z3.ArrayRef
    latest: z3.ArrayRef
    owner: z3.ArrayRef
    outcome: z3.ArrayRef

    def valid(self, i):
        issued = z3.And(1 <= i, i <= self.minted)
        live = self.owner[i] != 0
        return z3.And(
            uint(self.minted),
            (self.content[i] != 0) == issued,
            z3.Implies(live, z3.And(issued, self.latest[self.content[i]] == i)),
            z3.Implies(self.outcome[i] != 0, live),
        )


def prove_works(prove, trees):
    # An arbitrary observer i can alias the subject k or any other ID. No
    # restriction on the number of IDs, addresses or repeated content hashes.
    i, k, n, h, recipient, result = z3.Ints("i k n hash recipient result")
    integer = z3.IntSort()
    empty = z3.K(integer, 0)
    initial = Works(z3.IntVal(0), empty, empty, empty, empty)
    prove("empty collection", [uint(i)], initial.valid(i))
    state = Works(n, *(z3.Array(name, integer, integer)
                       for name in ("content", "latest", "owner", "outcome")))
    step = [uint(i), state.valid(i)]
    other = [uint(k), state.valid(k)]
    prove("unique live content", step + other + [state.owner[i] != 0, state.owner[k] != 0,
                                                 state.content[i] == state.content[k]], i == k)

    def preserves(after):
        return z3.And(
            after.valid(i),
            z3.Implies(state.content[i] != 0, after.content[i] == state.content[i]),
            z3.Implies(state.outcome[i] != 0, after.outcome[i] == state.outcome[i]),
        )

    new = n + 1
    minted = state._replace(minted=new, content=z3.Store(state.content, new, h),
                            latest=z3.Store(state.latest, h, new),
                            owner=z3.Store(state.owner, new, recipient))
    mint = step + [n < MAX, state.valid(new), recipient != 0, h != 0]
    prove("first mint", mint + [state.latest[h] == 0], preserves(minted))
    prove("reuse after burn", mint + [state.latest[h] > 0, state.owner[state.latest[h]] == 0],
          preserves(minted))
    live = step + other + [state.owner[k] != 0]
    open_sale = live + [state.outcome[k] == 0]
    prove("burn retains the record", open_sale,
          preserves(state._replace(owner=z3.Store(state.owner, k, 0))))
    moved = state._replace(owner=z3.Store(state.owner, k, recipient))
    prove("transfer keeps the index", live + [recipient != 0], preserves(moved))
    prove("record one outcome", open_sale + [z3.Or(result == 1, result == 2)],
          preserves(state._replace(outcome=z3.Store(state.outcome, k, result))))
    prove("rescue records an outcome and transfers", open_sale + [recipient != 0],
          preserves(moved._replace(outcome=z3.Store(state.outcome, k, 3))))
