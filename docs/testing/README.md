# Testing

The 6529 Stream test suite has 16 layers, from unit tests to a deployment read back from
Sepolia. Start with `forge build`, then `forge test --no-match-test "^invariant"`. That command
runs every unit, fuzz, integration, replay and example test and names each one that fails. On
28 November 2026, on commit `c6d49658`, it ran 3,403 tests in 289 suites and skipped 9 more
([validation record](validation-2026-11-28-freeze-candidate.md)).

The contracts are not audited, and the suite does not replace an audit
([What is not tested](#what-is-not-tested)). To find the tests for a contract, use
[the test map](../../test/README.md).

## Run it

```bash
forge build
forge test --no-match-test "^invariant"               # unit, fuzz, integration, replay, examples
forge test --match-test "^invariant"                  # the invariant campaigns, 256 x 128
python tools/check_snapshots.py                       # ABI and storage layout, after forge build
python tools/check_rules.py --uncovered               # every rule names a test, or is listed as uncovered
python tools/check_schema_hashes.py                   # a schema hash stated right after its schema link is keccak256 of the $id
python tools/make_vectors.py --check                  # real-data vectors and event topics
```

The nightly workflow runs deeper campaigns under the `deep` profile: 10,000 runs of each fuzz
test, and 2,000 runs of 256 calls for each invariant.

```bash
FOUNDRY_PROFILE=deep forge test --no-match-test "^invariant" --no-match-path "test/fork/*"
FOUNDRY_PROFILE=deep forge test --match-test "^invariant"
```

`test/Integrators.t.sol` imports the integrator examples (`examples/`) and the keeper's anvil
fixture, so `forge test` compiles both and runs the examples. The test that writes the
keeper's fixture skips unless `KEEPER_FIXTURE_DIR` is set. `forge test --match-path
"examples/*"` runs the examples alone. Three more commands run what `forge test` does not:

| What | Command |
| --- | --- |
| The local walkthrough: deploy on anvil, accept, read back, one full sale, one Independent Stream work, one module swap | `bash script/local/walkthrough.sh` ([script/local](../../script/local/README.md)) |
| The reference keeper, with its tests against a local anvil node | `KEEPER_E2E_REQUIRE=1 python -m unittest keeper.test_keeper` ([keeper](../../keeper/README.md)) |
| The tool self-tests | Install the [proof tools](formal.md#run-the-proofs) and run `forge build`, then `python -m unittest discover -s tools -p "test_*.py"` |

## Layers

| Layer | Files | What it checks | Run it |
| --- | --- | --- | --- |
| Unit | `test/<module>/*.t.sol` | Every function's happy path, every revert by its exact error and arguments, events and access control | `forge test --match-path "test/<module>/*"` |
| Property fuzz | `testFuzz_*` beside the unit tests | The same properties over random inputs, 256 runs (10,000 under `deep`) | `forge test --match-test testFuzz` |
| Stateful invariants | `*Invariant*.t.sol`, `*.invariant.t.sol`, `test/*/invariant/` | The INV rows of [Invariants](../audit/invariants.md) over random call sequences, 256 runs of 128 calls, `fail_on_revert` | `forge test --match-test "^invariant"` |
| Hostile modules | `test/core/*Hostile*.t.sol` | A module that lies, reverts, burns all its gas or re-enters moves no token, changes no fact and moves no balance | `forge test --match-contract Hostile` |
| Deploy | [`test/deploy/`](../../test/deploy) | `script/DeployCore.sol`: predicted addresses, genesis modules and minters, the four settings at their launch values, the whole stack installed and read back | `forge test --match-path "test/deploy/*"` |
| Integration | [`test/integration/`](../../test/integration/README.md) | The whole stack deployed by `script/DeployCore.sol` with the committed genesis | `forge test --match-path "test/integration/*"` |
| Symbolic | [`test/symbolic/`](../../test/symbolic) | Halmos proofs (`check_*`) of the pure libraries and of state rules of the permanent contracts | [Symbolic proofs](#symbolic-proofs-halmos) |
| Arithmetic and induction | [`tools/formal/`](../../tools/formal) | Full-width split and royalty arithmetic, credit windows and models of the token and payment rules | [Z3 and cvc5 proofs](formal.md) |
| Second fuzzer | [`test/medusa/`](../../test/medusa), `medusa.json` | Cheatcode-free harnesses with their own model of the rules | [Second fuzzer](#second-fuzzer-medusa) |
| Log replay | [`test/replay/`](../../test/replay) | `Stream6529`, `StreamDirectory6529`, `StreamEditions6529`, `StreamWorkFacts6529`, `SplitLedger`, `RevenueEscrow`, `ContentStore`, `StatementLog` and an Independent Stream pair, each rebuilt from its logs alone | `forge test --match-path "test/replay/*"` |
| Fork | [`test/fork/`](../../test/fork/README.md) | The stack against Safe wallets, the 6529 delegation contract and the VRF coordinator on a fork, with an RPC URL | [fork tests](../../test/fork/README.md) |
| ABI and storage snapshots | [`test/snapshots/`](../../test/snapshots), [`tools/check_snapshots.py`](../../tools/check_snapshots.py) | Every `src/` contract's ABI and storage layout against the committed snapshot | `python tools/check_snapshots.py` |
| Rule traceability | [`tools/check_rules.py`](../../tools/check_rules.py), [`tools/rules-uncovered.txt`](../../tools/rules-uncovered.txt) | Every spec rule names a test that exists or is listed in `tools/rules-uncovered.txt`. Every invariant with a table row names a test function. An invariant stated with no row fails unless the list has it as uncovered | `python tools/check_rules.py --uncovered` |
| Coverage | `forge coverage`, [`tools/check_coverage.py`](../../tools/check_coverage.py) | What no test reaches, against a floor per contract | [Coverage](#coverage) |
| Mutation | [`tools/mutation.py`](../../tools/mutation.py) | Which changes to the code no test notices, against a floor per file | [Mutation testing](#mutation-testing) |
| Live | [`script/VerifyCore.s.sol`](../../script/VerifyCore.s.sol), [`deployments/11155111/`](../../deployments/11155111) | A deployment read back from the chain | the [runbook](../../script/README.md#4-after-the-broadcast) |

The tests follow four conventions:

- They assert with forge-std.
- They call `vm.expectRevert` with the exact selector and arguments.
- Mocks are in [`test/mocks/<module>/`](../../test/mocks), one behavior per name, with the
  adversarial ones beside them.
- They read the four settings from the contracts and never assume the launch values.

## What CI runs

Four workflows in [`.github/workflows/`](../../.github/workflows) run the suite. A fifth,
`writing.yml`, checks the prose of a pull request and runs no test.

| Workflow | When | What |
| --- | --- | --- |
| CI (`ci.yml`) | every pull request and push to `main`, on demand | Format, build, the checks against the build, the tests in seven parallel parts, the local walkthrough, Slither, Z3, cvc5 and the documentation checks |
| Test strength (`strength.yml`) | every push to `main`, daily, on demand | Coverage against the floors; one Halmos job per symbolic test contract |
| Nightly (`nightly.yml`) | daily, on demand | The `deep` profile's invariant campaigns and fuzz tests, the Medusa harnesses for 30 minutes each, and the fork tests |
| Mutation (`mutation.yml`) | weekly, on demand, and on a push to `main` that changes the workflow or `tools/mutation.py` | Every shard of `tools/mutation.py`, compared with the floors |

In `ci.yml`, the checks against the build cover the docs facts, the snapshots, the exported
ABIs, the vectors, the budgets, the genesis configuration and NatSpec. One of the
documentation checks is `tools/check_invariant_shards.py`, which fails unless exactly
one test part selects each invariant test. Another is `tools/check_schema_hashes.py`, run with
no arguments. It fails unless every schema hash that a page under `docs/` or the root README
states right after a link to a schema file is the keccak-256 of that schema's `$id`. It reads
only that form: the link, a colon, then a code span holding `0x` and 64 hex digits. A hash written
any other way, or away from its link, is not checked. It does not read `docs/adr/`.

Branch protection requires two checks of `ci.yml`: `Contracts` and `Static analysis`.
`Contracts` is green only when every other job of the workflow is: the documentation checks,
the build and its checks, every test part, the walkthrough and static analysis.

The test strength, nightly and mutation workflows run on `main` only, so no pull request shows
a failed run. When a run fails, the workflow's last job opens an issue titled
`<workflow name> workflow failed on main` with a link to the run, or comments on that issue
while it is open. Close the issue once the cause is fixed.

## ABI and storage snapshots

```bash
forge build
python tools/check_snapshots.py            # compare
python tools/check_snapshots.py --update   # rewrite test/snapshots/ after an intended change
```

[`test/snapshots/`](../../test/snapshots) holds every `src/` contract's ABI (selectors, event
topics, errors) and storage layout. A difference fails CI, so a change to an interface or to a
contract's storage layout shows in the pull request's diff.

## Second fuzzer (Medusa)

```bash
FOUNDRY_OUT=out-medusa FOUNDRY_CACHE_PATH=cache-medusa medusa fuzz --config medusa.json \
  --compilation-target test/medusa/LedgerMedusa.sol --target-contracts LedgerMedusa --timeout 600
forge test --match-path "test/medusa/*"                     # the Forge runners and self-tests
```

The harnesses share no code with any `*Handler.sol`. They use no forge-std and no cheatcodes,
every action goes through an actor contract, and no action reverts. Each harness predicts every
call's outcome (`property_ModelPredictsEveryOutcome`). There are four harnesses: the two in
the table, and `LogMedusa` and `WorkFactsMedusa` in [`test/medusa/`](../../test/medusa).

| Harness | Real contracts | Properties |
| --- | --- | --- |
| `LedgerMedusa` | `SplitLedger`, its wallets, `RevenueEscrow`, `GovernedVault` | `property_WalletsConserveValue`, `property_ReleasedWithinEntitlement`, `property_NoUnauthorizedRelease`, `property_NetworkShareIsPaidOrDue`, `property_EscrowIsSolvent`, `property_DustIsBounded` |
| `StreamCoreMedusa` | `Stream6529` | `property_SupplyIsMintedMinusBurned`, `property_OneLiveTokenPerContent`, `property_OutcomesAndOwnersMatchTheModel`, `property_FactsNeverChange`, `property_LockedRateHolds` |

## Symbolic proofs (Halmos)

```bash
python -m pip install --require-hashes --only-binary=:all: --no-deps -r requirements-tools.lock
FOUNDRY_PROFILE=symbolic halmos
```

[`halmos.toml`](../../halmos.toml) holds the options, and the `symbolic` profile compiles only
`test/symbolic` into `out-symbolic/`. The solver is the pinned `yices-smt2` from the lock. Each
`*SymbolicTest` contract states the bounds of its proofs in its NatSpec: a proof covers every
input up to those bounds and nothing beyond. The test strength workflow runs one job per
contract.

Some proofs use `vm.assume` to restrict inputs to a stated domain. For example,
[`CreditSymbolicTest`](../../test/symbolic/CreditSymbolic.t.sol) starts with an ordered credit
that fits one word. The [credit proofs](formal.md) check that the writes in the credit model
preserve those conditions. `check_RoyaltyInfoFromStorage` takes one
256-bit division as given, because the solver needs about 90 seconds of its 120-second limit
for it ([the royalty proof](validation-2026-11-23.md#the-royalty-proof)).
`test_DividesBackToTheRate_EveryRate` checks that division for each of the 100,001 rates.

### Proofs from any storage and any one call

Two contracts do not build a state with calls. They let the storage of a permanent token hold
any values and then make any one call:
[`StreamAnyCallSymbolicTest`](../../test/symbolic/StreamAnyCallSymbolic.t.sol) for the ERC-721
and [`EditionsAnyCallSymbolicTest`](../../test/symbolic/EditionsAnyCallSymbolic.t.sol) for the
ERC-1155. The call is any state-changing function with any arguments, from any caller but the
zero address, at any time, with any answer from the access manager. Each proof states a rule
about the storage after that call. For example, a recorded outcome never changes, and a token
in its first sale moves only for its holder or by a rescue.

Such a proof covers states no sequence of calls reaches, so it says more than the rule needs.
It does not cover two calls in a row: it shows that no single call breaks the rule. The NatSpec
of each contract lists what stays fixed, such as the access manager and the module addresses
the constructor set.

A proof that passes on correct code shows little unless it also fails on wrong code.
[`tools/planted_faults.py`](../../tools/planted_faults.py) plants one fault at a time in
`StreamBase`, `EditionsBase` or `Modules`, runs the one proof that states the broken rule, and
restores the file. It reports `CAUGHT` when the proof fails, and exits with an error otherwise.
Its 22 faults cover every any-call proof.

Halmos counts a path on which the proof function itself reverts as no failure. So a proof
compares before it subtracts: a checked subtraction that underflowed after the call would
hide the fault it was written to find. The fault `burn-counts-down` is there for that case.

```bash
python tools/planted_faults.py token      # in a scratch checkout: it edits src/
python tools/planted_faults.py editions
```

Run it after a change to those proofs or to the two base contracts. It is not part of CI.

## Coverage

```bash
FOUNDRY_PROFILE=lite forge coverage --report lcov --report summary --allow-failure
python tools/check_coverage.py --uncovered
```

Coverage instruments unoptimized code, so it runs under the `lite` profile: the same sources
and compiler, with fewer fuzz and invariant runs. The tests that hold a gas ceiling, a memory
budget or a contract size fail on unoptimized code, so `--allow-failure` keeps the run going.

[`tools/coverage-floors.json`](../../tools/coverage-floors.json) holds a line floor and a branch
floor per `src/` contract. A contract below either floor fails, and a file with no entry must
meet the default floor. After you add tests, `python tools/check_coverage.py --write-floors`
rewrites the floors from the run. Give the reason in the pull request when you lower a floor.

## Mutation testing

```bash
python tools/mutation.py list                       # the shards
python tools/mutation.py run libraries-AgedCredits  # in a scratch checkout: it edits src/
python tools/mutation.py report mutation --markdown mutation/report.md
```

`slither-mutate` generates the mutants. It is pinned with Slither in
[`requirements-tools.lock`](../../requirements-tools.lock). `tools/mutation.py` runs it and
adds four things:

- It moves every integer-literal constant one up and one down, because slither-mutate never
  changes a `constant`.
- It plans one shard per `src/` file and splits the files whose shard does not finish in a
  CI job.
- It runs slither-mutate once for every contract a file declares, so a base contract beside
  the concrete one is mutated too. slither-mutate alone mutates only the contract named like
  its file.
- It compares each file's score with its floor in
  [`tools/mutation-floors.json`](../../tools/mutation-floors.json).

The tool splits a large file's mutants into groups by the kind of change. The statements group
holds the revert mutants, which revert a function body, and the comment mutants, which comment
out a statement. A group too slow for one job runs in parts, and each of its mutants runs in
exactly one part. The tool cuts the statements group by source line. slither-mutate makes no
comment mutant on a line whose revert mutant survived, so both mutants of a line run in the
same part.

A run of slither-mutate that stops before it has mutated its target fails its shard. A mutant
whose tests run past the time limit counts as killed, and the report lists those kills
separately.

[Mutation scores](mutation-scores.md) has each file's latest measured score, the commit it was
measured on and the triaged survivors. Those measurements date from 23 to 28 November 2026.
[mutation-baseline.md](mutation-baseline.md) keeps the figures measured on the contracts
before the plain permanent core of [ADR 0010](../adr/0010-plain-permanent-core.md).

`tools/gen_mutation_scores.py` generates the tables of the scores page and the floors file
from [`tools/mutation-scores.json`](../../tools/mutation-scores.json). That file holds each
file's counts, its triaged survivors and the tests added for them.

```bash
python tools/mutation.py report mutation --json mutation/report.json   # after a campaign
python tools/gen_mutation_scores.py --merge mutation/report.json --commit <sha> --write-floors
python tools/gen_mutation_scores.py --check                            # what CI runs
```

`--merge` takes a file's new counts, keeps its earlier floor as "was" and drops its earlier
survivor rows, which describe mutants of older code. You then triage the new survivors in the
data file and run the generator again.

## Validation records

A validation record holds one pass of the layers over one commit, with the counts and what
was not run. Two of the three records also name a second commit, on which a failed row ran
again:

- [28 November 2026, the freeze candidate](validation-2026-11-28-freeze-candidate.md), commit
  `c6d49658`; the fork row on `801917fc`.
- [28 November 2026](validation-2026-11-28.md), commit `355a7a71`; the deep fuzz row on
  `5da3ec36`.
- [23 November 2026](validation-2026-11-23.md), commit `961bc956`.

## What is not tested

- No auditor has reviewed the contracts ([SECURITY.md](../../SECURITY.md)).
- Some invariants that campaigns checked on the contracts before the plain permanent core
  ([ADR 0010](../adr/0010-plain-permanent-core.md)) have no stateful campaign on the current
  ones. [Invariants: Gaps](../audit/invariants.md#gaps) lists them. Unit, fuzz and
  integration tests cover those rules.
- Every file with mutants has a measured mutation floor, but only the survivors of the
  permanent contracts and of the modules that hold money or authorize mints are all triaged
  ([Mutation scores](mutation-scores.md#not-triaged)).
- Halmos covers the inputs and call sequences stated in each proof. [Z3 and cvc5](formal.md) check
  the split formula across payees and release order in an accounting model. Whether every
  contract call implements that model remains open. Neither suite proves ECDSA or ERC-1271.
- The Medusa harnesses replace the AccessManager with a stub authority that has no role
  matrix and no delays, and they stand in for the modules.
- Logs do not carry balances or chunk bytes, by design. The accounts module and the delivery
  module are not replayed.
- [`tools/rules-uncovered.txt`](../../tools/rules-uncovered.txt) lists the rules that name no
  test: 30 declaration rules, which are conventions kept off-chain, and 55 rules that were
  removed. `python tools/check_rules.py --uncovered` prints the counts.
- The current contracts run on Sepolia only, in the seven deployments r6 to r12
  ([records](../../deployments/11155111/README.md)). Each deployment's flows page ends with
  what it did not run. There is no mainnet deployment.
