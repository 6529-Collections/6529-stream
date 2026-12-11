# Tests

The tests are organized like `src/`: one directory per module, one suite per contract, and inside
a suite one section per function. A test's name says what it checks, so a suite reads as a
description of the contract. The commands that run each layer, and the coverage and mutation
floors, are in [Testing](../docs/testing/README.md).

## Finding the tests

- For a contract, look in its module's directory, `test/<module>/`, for the suite named
  after it. [Contracts and their suites](#contracts-and-their-suites) lists them. A large
  contract has its main suite and a few suites for one area each (disputes, payments, gas,
  hostile callers, the deployed stack).
- For a function, filter by its name. The filter finds every test named for the function, in
  every suite and on the deployed stack. It does not find a scenario test, whose name is a
  sentence ([Tests](#tests)):

  ```bash
  forge test --match-test "test_Settle_"            # every settle test
  grep -rn "function test_acceptPackage_" test/     # every acceptPackage test, with its file
  ```

- For a review finding: a regression test carries the finding's ID in a NatSpec line,
  `/// Regression: <ID> (<where the ID is defined>)`. A finding of the October 2026 internal
  review names that review's report, `docs/security/internal-review-2026-10.md`, a file this
  repository does not hold. A finding raised in a pull request's review names the pull request.

  ```bash
  grep -rn "Regression: CONTENT-5" test/            # every test for CONTENT-5
  ```

- For a rule of the specification: every rule row in [`docs/spec/`](../docs/spec/README.md)
  (`AUC-3`, `WS-17`, ...) cites the tests that pin it. `tools/check_rules.py` fails when a rule
  cites no test that exists, unless `tools/rules-uncovered.txt` lists the rule. It also fails
  when an invariant in [`docs/audit/invariants.md`](../docs/audit/invariants.md) does not name
  its function, or is stated in a list with no table row and is not listed as uncovered.
- For a flow across contracts: [`test/integration/`](integration/README.md) lists the flows
  on the deployed stack, with the delegation contract and the VRF coordinator mocked.
  [`test/fork/`](fork/README.md) runs flows against those two contracts and Safe wallets on a
  fork.

### Contracts and their suites

| `src/` | Tests |
| --- | --- |
| `core/` (`Stream6529`, `StreamEditions6529`, `StreamDirectory6529`, `StreamWorkFacts6529`, `Modules`) | [`core/`](core/): `Stream6529`, `StreamSettings`, `StreamHostile`, `StreamEditions6529`, `EditionsHostile`, `EditionsInvariant` with `EditionsHandler`, `StreamDirectory6529`, `Modules`, `StreamWorkFacts6529`, `WorkFactsPorted`, `WorkFactsRules`, `WorkFactsInvariant`, `CoreSeam`, `CoreTokenFixes`, `WorkFactsFixes`, `CoreLimits`. The proofs are `symbolic/StreamCoreSymbolic`, `EditionsCoreSymbolic`, `WorkFactsSymbolic` and `ModulesSymbolic`. The harnesses are `medusa/StreamCoreMedusa` and `WorkFactsMedusa`. The replays are `replay/LogReplayStream`, `LogReplayEditions` and `LogReplayWorkFacts` |
| `records/WorkRules.sol`, `stream/WorkDelivery.sol`, `stream/SpdxId.sol` | [`records/`](records/): `WorkRules`, `WorkRulesPorted`, `WorkRulesHostile`, `WorkRulesRules`, `WorkRulesLimits`, `WorkRulesMetadata` (ERC-4906 on every visible change); [`stream/`](stream/): `WorkDelivery`, `WorkDeliveryPorted`, `WorkDeliveryRules`, `PreferredLocation`, `SpdxId`; on the deployed stack `integration/WorkRecordsStackPorted`, `RecordLifecycle`, `SyncOnChainResumePorted` |
| `terms/StreamTerms.sol` | [`terms/`](terms/): `StreamTerms`, `StreamTermsFixes`, `StreamTermsRules`; on the deployed stack `integration/LoweredShareRoyalties` |
| `sales/EnglishAuction.sol`, `SaleStarter.sol` | [`sales/auction/`](sales/auction/): `EnglishAuction`, `EnglishAuctionCredits`, `EnglishAuctionDisputes`, `EnglishAuctionIndependent`, `EnglishAuctionIndependentFixes`, `EnglishAuctionHostile`, `EnglishAuctionPorted`, `EnglishAuctionEndToEnd`, `EnglishAuctionRules`, `EnglishAuctionDisputeRules`, `EnglishAuctionLimits`, and [`invariant/`](sales/auction/invariant/) (`AuctionInvariant`, `AuctionCompletionInvariant`); [`sales/PauseWindow.t.sol`](sales/PauseWindow.t.sol) |
| `sales/UniformEditionAuction.sol`, `UniformEditionAuctionLens.sol`, `independent/IndependentEditionAuction*.sol` | [`sales/edition/`](sales/edition/): `UniformEditionAuction`, `UniformEditionAuctionLens`, `UniformEditionAuctionSettlement`, `UniformEditionAuctionWindow`, `UniformEditionAuctionAbandon`, `UniformEditionAuctionRestart`, `UniformEditionAuctionAdopt`, `UniformEditionAuctionHoldings`, `UniformEditionAuctionHostile`, `UniformEditionAuctionVectors`, `UniformEditionAuctionGasRule`, `UniformEditionAuctionLimits`, `UniformEditionAuctionPorted`, `SweepSkipRegression`, `EditionAuctionFixes`, `IndependentEditionAuction`, `IndependentEditionAuctionFixes` |
| `sales/UniformClearing.sol`, `interfaces/types/StepLadder.sol` | [`sales/uniform/`](sales/uniform/): `UniformClearing`, `UniformClearingGas`, `UniformClearingLimits`; [`interfaces/StepLadder.t.sol`](interfaces/StepLadder.t.sol), [`interfaces/StepLadderLimits.t.sol`](interfaces/StepLadderLimits.t.sol); the proofs in `symbolic/UniformClearingSymbolic` |
| `curation/PackageRegistry.sol`, `Eip712CurationVerifier.sol` | [`curation/`](curation/): `PackageRegistry`, `PackageRegistryFixes`, `PackageRegistryGas`, `PackageRegistryLimits`, `PackageRegistryInvariant`, `Eip712CurationVerifier`, `CurationSignerInvariant`, `ConsolidatedAccounts`; `symbolic/CurationEpochSymbolic` |
| `identity/Accounts.sol`, `ConsolidationAdapter.sol` | [`identity/`](identity/): `Accounts`, `AccountsFreeze`, `FreezeAndContest`, `AccountsResolvers`, `AccountsWiring`, `AccountsGasRule`, `AccountsPayoutCheck`, `AccountsSuccessorModule`, `AccountsLimits`, `Accounts.invariant`, `SignatureAgility`, `ConsolidationAdapter`; on the deployed stack `integration/IdentityRecovery`, `AccountsSuccessor`, `ReplacementCheck`, `RecipientValidationPorted`; against the real delegation contract in `fork/` |
| `records/StatementLog.sol` | [`records/`](records/): `StatementLog`, `StatementLogPolicy`, `StatementLogGolden`, `StatementLogOwnerRead`, `StatementLogCoreStream`, `StatementLogGasRule`, `StatementLogLimits`, `StatementLog.invariant`; `symbolic/StatementLogSymbolic`, `medusa/LogMedusa`, `replay/LogReplayStatements` |
| `content/ContentStore.sol`, `DependencyRegistry.sol`, `Base64Validator.sol` | [`content/`](content/): `ContentStore`, `ContentStoreAttestComplete`, `ContentStoreCompletenessGas`, `ContentStorePermanence`, `ContentStoreLimits`, `ContentStoreInvariant`, `Base64Attest`, `DependencyRegistry`; `symbolic/Base64ValidatorSymbolic`, `replay/LogReplayContent` |
| `content/Renderer.sol`, `JsonScan.sol`, `DataUri.sol`, `HtmlScript.sol` | [`content/renderer/`](content/renderer/): `Renderer`, `RendererCore`, `RendererRecords`, `RendererMedia`, `RendererHostile`, `RendererGas`, `RendererLimits`, `RendererOracles`, `JsonScan`, `TextHelpers`; `symbolic/TextSymbolic`; the budget on the deployed stack in `integration/TokenUriBudget` |
| `economics/*` | [`economics/`](economics/): one suite per contract (`AssetAllowlist`, `EconomicsResolver`, `ClaimRouter`, `GovernedVault*`, `RevenueEscrow*`, `RevenuePayment`, `SplitFactory`, `SplitVault`, `SplitWallet`, `SplitMath`), `HostileTokens`, `LedgerEdgeCases`, `NetworkShare`, `GasCap`, `EconomicsLimits`, `SplitLedgerStress`, `SplitLedgerUnclaimedPeriod`, `SplitLedgerMarkLayout`, `SplitsLowerBoundDifferential`, `SplitVaultDifferential` (`SplitVault`'s 66 bytes against `SplitVaultReference`), and [`invariant/`](economics/invariant/). Also `symbolic/LedgerSymbolic`, `EscrowSymbolic`, `SplitsSymbolic`, `medusa/LedgerMedusa` and `replay/LogReplayLedger` |
| `independent/*` | [`independent/`](independent/): `IndependentStream6529`, `IndependentStreamEditions6529`, `IndependentStreamDeployer`, `IndependentHostile`, `IndependentFlow`, `IndependentStreamRegistryGovernance`, `IndependentStreamRegistryListing`, `IndependentStreamRegistryPolicy`, `IndependentStreamRegistryFixes`, `IndependentStreamRegistryRules`, `IndependentStreamRegistryTemplateEvents`, `IndependentStreamLimits`, and [`invariant/`](independent/invariant/); `symbolic/IndependentSymbolic`, `replay/LogReplayIndependent`; on the deployed stack `integration/IndependentPair`, `IndependentEditionSale` |
| `entropy/VrfEntropyModule.sol` | [`entropy/`](entropy/): `VrfEntropyModule`, `VrfEntropyManaged`, `VrfEntropyIndependent` (the paid draw of an Independent Stream contract), `VrfEntropyGovernance`, `VrfEntropySetters`, `VrfEntropyLimits`, `VrfEntropyFuzz`, `VrfEntropyInvariant`; on the deployed stack `integration/VrfWork` |
| `governance/*` | [`governance/`](governance/): `NetworkAndBrake`, `GovernanceInvariant`, `GovernanceConfigurator`, `GovernanceLimits`, `Roles`, `BoundedParameter`, `CoreNetwork`, `CoreRoleMap`, `RoleMapComplete`, `GenesisConfig*`, `GenesisWiring*` |
| `libraries/*` | [`libraries/`](libraries/): one suite per library, and `SignatureVerifierLimits`; the proofs in `symbolic/` |
| `interfaces/*` | [`interfaces/`](interfaces/): pinned interface IDs, typehashes, `StreamHashing` |
| `script/` | [`deploy/`](deploy/): `DeployCore`, `DeployCoreSafety`, `DeployGuardsSafe` |
| `script/sepolia/` | [`sepolia/`](sepolia/): `SepoliaOpenGate` |

Five of these suite names do not say what the suite covers:

- `CoreSeam` tests the calls between the tokens and their modules. `CoreTokenFixes` and
  `WorkFactsFixes` hold the regression tests of review fixes.
- `DeployCore` tests the deploy library and reads the whole stack back.
- `DeployCoreSafety` tests the one-call factory, the runtime-code comparison, the genesis
  hashes and the manager's role logs.
- `DeployGuardsSafe` tests that the network wallet's own code is a Safe 1.3.0 or 1.4.1 proxy.
- `SepoliaOpenGate` tests the test-only gate of `script/sepolia/`: the curated path for any
  wallet that holds its two roles, and what the gate cannot be used for.

## The tree

| Directory | Contents | Layers |
| --- | --- | --- |
| `content/`, `core/`, `curation/`, `economics/`, `entropy/`, `independent/`, `governance/`, `identity/`, `interfaces/`, `libraries/`, `records/`, `stream/`, `terms/` | The suites of one `src/` module each, with the module's base or fixture (`*Base.sol`, `*Fixture.sol`) and its invariant handlers (`*Handler.sol`) | unit, fuzz, invariant, gas |
| `sales/` | The two sale adapters: `auction/` for the English auction and `edition/` for the edition auction; `uniform/` for the clearing library; at the top, `PauseWindow` | unit, fuzz, invariant, gas, integration |
| `*/invariant/` | Larger stateful campaigns, each test contract with its handler | invariant |
| `integration/` | The deployed stack, which the deploy library builds with the committed genesis ([its README](integration/README.md)); the gas report and its harness; `invariant/` runs campaigns on the same stack | integration, gas, invariant |
| `deploy/` | The deploy library, the deploy and Verify scripts, genesis | integration |
| `sepolia/` | The Sepolia test tooling's one contract, `SepoliaOpenGate`, on the deployed stack | integration |
| `fork/` | The stack against the 6529 delegation contract, the Chainlink VRF coordinator and Safe v1.4.1 wallets (`Safe*`) on a fork; skipped without an RPC URL ([its README](fork/README.md)) | fork |
| `symbolic/` | Halmos proofs (`check_*`), compiled only under the `symbolic` profile: the pure libraries, and the permanent contracts' state rules (`LedgerSymbolic`, `EscrowSymbolic`, `StatementLogSymbolic`, `StreamCoreSymbolic`, `EditionsCoreSymbolic`, `WorkFactsSymbolic`, `ModulesSymbolic`, `IndependentSymbolic`, with stand-ins named `Sym*`) | symbolic |
| `medusa/` | Cheatcode-free harnesses with their own model of the rules (`LedgerMedusa`, `StreamCoreMedusa`, `LogMedusa`, `WorkFactsMedusa`, on `MedusaBase`), run by Medusa (`medusa.json`) and by a Forge runner each (`*Medusa.t.sol`); `MedusaClock` is the Forge runner's clock | second fuzzer |
| `replay/` | Reference indexers that rebuild each permanent contract from its logs alone (`*Indexer.sol`), the replay suites (`LogReplay*.t.sol`) and the real-data vectors (`RealVectors.t.sol`) | replay, real data |
| `helpers/` | Shared fixtures, reference implementations and measuring tools ([Helpers](#helpers)) | support |
| `mocks/` | Stand-ins and adversaries, by module ([Mocks](#mocks)) | support |
| `fixtures/` | Byte-exact data: the CC0 legal code, Permit2's mainnet runtime code, the oracle vectors from `tools/content/oracles.py`, and in `real/` the 6529 Network Museum record and the event topics the replay suites read (`tools/make_vectors.py`) | support |
| `snapshots/` | Generated JSON: `abi/<Contract>.json` (every function, event and error with its selector or topic) for every `src/` contract and library, and `storage/<Contract>.json` (every state variable and stored struct member) for every contract; rewritten only by `python tools/check_snapshots.py --update` | interface |

A file may hold more than one test contract when tests of one subject need different fixtures.

### Helpers

- `GovernanceFixture` is the shared governance fixture.
- `HandlerReach` drives a handler's self-test: it compares each action's state diff with its
  expectation.
- `TextOracles`, `ReferenceUtf8` and `ReferenceJsonEscape` are reference implementations for
  the text libraries. The two `Reference` libraries are copied verbatim from pull request #744
  of the earlier 6529Stream repository, the code the v1 text libraries port.
- `UniformClearingReference` is the edition auction's brute-force clearing and first-in,
  first-out fill. It has its own test.
- `StateGrowth` meters state growth. It has its own test.
- `GasRule` is the gas-rule stress harness: a `Burner` that makes a dependency cost a multiple
  of a base, and `GasRuleAssertions`.
- `SignatureReverts` builds revert data, and `ContentAddresses` builds locators.
- `IEnglishAuctionFull` gathers everything the deployed English auction answers into one type.

## Naming

### Files

`<Contract>.t.sol` is a contract's main suite and `<Contract><Area>.t.sol` one area
of it (`EnglishAuctionDisputes`, `EnglishAuctionHostile`, `RendererRecords`). A `*Limits`
suite holds the tests at a contract's numeric limits. Suites on the
deployed stack are named for the behavior they pin (`RescuedSale`, `PauseWindow`). Invariant
suites are `*Invariant.t.sol` or `*.invariant.t.sol`, beside their `*Handler.sol`. Gas suites
are `*Gas.t.sol`, `*GasRule.t.sol`, `GasCap.t.sol` and `GasReport.t.sol`.
`GasReportGates.t.sol` tests the gas report's own checks.

### Tests

| Kind | Name | Example |
| --- | --- | --- |
| Unit | `test_<Function>_<Behavior>` | `test_Settle_UnsoldStreamWorkGoesToTheMuseum` |
| Fuzz | `testFuzz_<Function>_<Property>` | `testFuzz_Bid_IncrementRule` |
| Invariant | `invariant_<Property>` | `invariant_WalletConservesValue` |
| Symbolic | `check_<property>`, in `test/symbolic` | `check_spdxId_matchesTheRuleUpToFourBytes` |
| Gas | `test_Gas_*`, `test_GasRule_*`, `test_Budget_*` | `test_Gas_Table` |
| Scenario | a sentence, in `integration/`, `governance/` and `deploy/` | `test_EachClassRunsAtItsDelayAndNotBefore` |
| Open finding | `test_Finding_*`, passing while the finding stands ([integration README](integration/README.md#open-findings)) | no test has this name today |

The function part matches the contract's function as the suite writes it. Most suites
capitalize it (`test_Settle_`, `test_Bid_`), and the curation suites keep its case
(`test_acceptPackage_`, `test_isApproved_`). Some suites name an area instead of one function
(`test_Relay_`, `test_HostileToken_`). A name never carries a review ID. The ID goes on the
NatSpec line above it:

```solidity
/// Regression: LIFECYCLE-4 (docs/security/internal-review-2026-10.md)
function test_DisputeOutcome_SubjectRules() public {
```

A finding raised in a pull request's review names that review instead, for example
`/// Regression: E6 in the review of #20`.

## Mocks

A mock lives in `test/mocks/<module>/`, under the module of the tests that use it. A mock that
several modules share lives under the module of the contract it stands in for. Each contract
name means one behavior: when two consumers need different stand-ins for the same contract, the
name says whose view it is (`CurationArtistRegistryMock`).

| Directory | Contents |
| --- | --- |
| [`mocks/core/`](mocks/core/) | `CoreFixture.sol` (the tokens with their modules), `CoreMocks.sol` and `StreamCoreMocks.sol`: stand-ins for the modules, minters and gates the tokens call |
| [`mocks/sales/`](mocks/sales/) | `SaleMocks.sol`: mint targets, escrow, allowlist and economics stand-ins shared by the sale suites; `EnglishAuctionRulesMocks.sol`: a mint policy with settable terms and a token that reports the auction's receiver answer |
| [`mocks/economics/`](mocks/economics/) | `MockERC20` and the hostile tokens (fee on transfer, rebasing, no return, blocklists), wallets and payees |
| [`mocks/content/`](mocks/content/) | What the renderer reads, and hostile stores and chunk sources |
| [`mocks/editions/`](mocks/editions/) | Stand-ins the mutation tests of the editions code use |
| [`mocks/identity/`](mocks/identity/) | The delegation contract's faithful reduction, the accounts module's dependencies, and `PredecessorMock`, which stands where a replaced accounts module stands and can be made to stop answering |
| [`mocks/curation/`](mocks/curation/), [`mocks/entropy/`](mocks/entropy/), [`mocks/records/`](mocks/records/), [`mocks/governance/`](mocks/governance/) | Each module's dependencies and adversaries |
| [`mocks/terms/`](mocks/terms/) | `RevertingGate`, an Independent Stream module whose every call reverts |
| [`mocks/libraries/`](mocks/libraries/) | Adversarial call targets (return bombs, gas burners, ERC-1271 wallets) for the bounded-call and signature libraries and their callers |

## What a test's name and place decide

- The `Tests` job of [`ci.yml`](../.github/workflows/ci.yml) splits `forge test` into
  seven parts by test name and contract name:

  1. `--no-match-test ^invariant`: every test whose name does not start with `invariant`.
  2. The invariants of `EconomicsInvariant*` contracts named `invariant_Dust*`,
     `invariant_Escrow*`, `invariant_Intermediaries*`, `invariant_Marks*` or
     `invariant_Observed*`.
  3. The invariants of the same contracts named `invariant_Recipients*`, `invariant_Released*`
     or `invariant_Wallet*`.
  4. The invariants of contracts whose names start with `StreamCoreInvariant`,
     `IndependentStreamInvariant`, `GovernedVaultInvariant` or `CurationSignerInvariant`.
  5. The invariants of contracts whose names start with `Auction` or `EditionAuction`.
  6. The invariants of contracts whose names start with `StreamLifecycleInvariant` or
     `StreamStatesInvariant`.
  7. Every other invariant, the Medusa harnesses' Forge runners among them.

  Name a new invariant `invariant_*`, or it runs with the unit tests. An invariant in an
  `EconomicsInvariant*` contract needs one of the eight prefixes of parts 2 and 3, or no part
  selects it. `tools/check_invariant_shards.py` fails in CI when two parts select an invariant
  or none does.
- [`tools/mutation.py`](../tools/mutation.py), the mutation tool, first runs a mutant of
  `src/<module>/` against `test/<module>/`, then runs every survivor against the whole suite.
  A governance mutant also runs against `deploy/` in the first pass. A mutant of a library or
  an interface runs against `libraries/`, `interfaces/` and `helpers/`. A test placed in its
  module's directory kills mutants in the first, faster pass.
- Coverage counts every test, wherever it lives.
