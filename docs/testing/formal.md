# Arithmetic and state proofs

A split wallet can receive up to `2^256 − 1` units over its lifetime in the accounting
model. Multiplying that number by a share can take more than 256 bits. The split proof
checks that the expression in [Splits.sol](../../src/economics/Splits.sol) computes the
right floor and that each intermediate value fits. The token royalty proof covers the same
range of prices through a model of the two-word calculation in OpenZeppelin.

## Run the proofs

Use Python 3.12 and the [Linux tool lock](../../requirements-tools.lock). On other platforms
install the [top-level pins](../../requirements-tools.in) with
`python -m pip install -r requirements-tools.in` instead of the Linux install command.
Run from the repository root with both submodules present. `forge build` installs the
configured compiler. The proof runner asks it for fresh typed syntax trees.

```bash
forge build
python -m pip install --require-hashes --only-binary=:all: --no-deps -r requirements-tools.lock
python -m unittest tools.formal.test_formal
python -m tools.formal
```

For a record of the run, give the queries a new directory.

```bash
python -m tools.formal --report formal.json --queries formal-queries
z3 formal-queries/splits/01-premises-sat.smt2
z3 formal-queries/splits/01-negation-unsat.smt2
```

Z3 checks each query, then cvc5 checks the exported SMT-LIB text. Both must answer
`sat` for the premises. At least one input satisfies the assumptions. Both must answer
`unsat` for the negation under those premises. No such input violates the claim. They
share one translation of the property, so agreement cannot catch a mistake in the model.

A timeout, an unknown answer, a disagreement, an unexpected count or a changed source
file fails the run. Each solver gets 15 seconds per query. The
[CI workflow](../../.github/workflows/ci.yml) runs the checks in Static
analysis and saves the report and queries as `formal-proofs` for 30 days.

`formal.json` lists the claims that passed, in query order within each group. Under `rules`,
look up any [specification rule](../spec/README.md) or [invariant](../audit/invariants.md).
`groups` names related results. Read the scope of each group to see which part of the rule
it covers. `halmos_declared` lists checks cited in the row or linked in the
[runner](../../tools/formal/__main__.py). See [Test strength](README.md#symbolic-proofs-halmos)
for the separate Halmos runs. An empty list means the index has no link. `model_sources`
lists the digest of each recorded source file and the files each model depends on.

## What follows from the source

The translator accepts a small set of operations. An unknown expression stops it.
The proofs use mathematical integers for unsigned values and check the relevant widths.

- [Splits](../../tools/formal/splits.py) reads the return expression of `entitlement`.
  For a receipt total `x`, share `s` and result `p` it proves
  `0 ≤ x × s − 100000 × p < 100000` and monotonicity in `x`. Summing the remainders by
  induction over a list of 1 to 64 positive shares totaling 100,000 gives at most
  `count − 1` units of dust at any receipt total (PROP-ECO-1 and PROP-ECO-2).
- [Editions](../../tools/formal/accounting.py) reads the supply guards in `mint` and
  `seal`, after the minter checks. It proves when an amount fits and when the seal can
  succeed. A model tracks a holder, everyone else and burned copies. Their sum remains
  the mint count, including after a burn (ED-6, ED-8, INV-CORE-8 and INV-CORE-10).
- [Credit windows](../../tools/formal/windows.py) reads the branches and assignments
  after `_rolled` loads a credit. The last deposit in each group determines the amount due
  at the current period. A stored aged amount stays aged. The model checks the time order
  and balance bounds from an empty credit through additions, expiry and deletion. Write
  times are nondecreasing and fit 48 bits. The period can change on each step, including
  to zero. The two-period bound compares deadlines using one positive period (ECO-45).

## What follows from models

For each induction, the initial state satisfies the invariant. Each listed transition
preserves it from an arbitrary state satisfying it. The result applies to any finite
sequence of those transitions. Reverted calls leave the state unchanged.

- [Works](../../tools/formal/works.py) follows an arbitrary token ID across mint, transfer,
  burn, sale recording and rescue. It checks contiguous IDs, one live token per content
  hash and final outcomes (AUC-5, INV-CORE-1 and INV-CORE-2). It assumes the owner changes
  of a successful ERC-721 operation. The model omits permissions, serials and balances.
- [Royalties](../../tools/formal/royalties.py) models `mul512` and `mulDiv` for rates
  from 0 to 100,000. It checks reconstruction of the high word, the division guard,
  subtraction with borrow, the bitwise merge and the inverse of the odd factor modulo
  `2^256`. The result is the amount in AUC-7. The proof assumes the stored rate is valid
  and says nothing about the receiver or gas.
- [Split ledger](../../tools/formal/accounting.py) fixes a wallet, an asset and a canonical
  list. It uses the split bounds and monotonicity above. Pick any payee and sum the others.
  Receipts, full or partial releases and a separate network release preserve the accounting
  identities. For the same final receipts, a payee that catches up gets the same total
  in every order (ECO-13, ECO-14 and PROP-ECO-3). This assumes cumulative receipts fit
  256 bits. Calling and accepting a release remain outside the proof.
- [Escrow](../../tools/formal/accounting.py) sums two distinct wallets and all others.
  Deposits, direct receipts, flushes, recoveries, expiries and sweeps preserve the sum of
  credits and the backing of the debt. Only the excess can be swept (ECO-27 and ECO-40).

Both payment models assume exact balance changes, one address per asset and no rebases.
They omit external code, callbacks, signatures and authorization. Whether every contract
call implements a modeled step remains open. The [Halmos checks](../../test/symbolic) run
compiled contracts on the paths and fixtures stated in each test. In particular,
[CreditSymbolicTest](../../test/symbolic/CreditSymbolic.t.sol) starts from an arbitrary
ordered credit and checks a deposit or expiry with no other debt.

## When a source file changes

A model covers only the steps it lists. A new function that writes the same state would
leave every proof passing. The runner therefore records a SHA-256 digest of each file
where an edit can change a modeled step or add one. It stops when a digest differs from
the one in [sources.json](../../tools/formal/sources.json).

[Source selection](../../tools/formal/source.py) names the files each model was compared
with. The compiler supplies the rest. It adds each file under `src` with a contract that
inherits from one declared in those files, and then every file these import at any depth.
A digest covers the whole file, so a comment edit also stops the run. So does a file that
enters or leaves the list.

The error names each changed file and the models that depend on it. Compare the change
with those models and their assumptions. Update the proof, tests and scope as needed.
Then record the digests of the checkout. The runner writes `sources.json` itself.

```bash
python -m tools.formal --record-sources
```

Matching digests show that no listed file has changed since that review. They cannot
establish that a model matches the code. They do not cover the compiler version or the
settings in `foundry.toml`.
