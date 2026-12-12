# integration

The integration suites run flows across the whole stack, deployed as the deploy script deploys
it. No contract of the system is mocked. Two external contracts are:

- the 6529 delegation contract, replaced by the identity suites' reduction of it;
- the Chainlink VRF v2.5 coordinator, replaced by the entropy suites' mock.

The [fork suites](../fork/README.md) run against those two contracts themselves.

```bash
forge test --match-path "test/integration/*"
forge test --match-test test_Gas_Table -vv   # prints the gas table
```

## Deployment

[`CoreIntegrationBase.sol`](CoreIntegrationBase.sol) deploys the system with the deploy library,
[`script/DeployCore.sol`](../../script/DeployCore.sol), the code the deploy script broadcasts.
It runs four steps:

1. `DeployCore.deploy` creates every contract.
2. The base installs the genesis configuration,
   [`config/genesis.core.example.json`](../../config/genesis.core.example.json), with its role
   map and wiring.
3. The network accepts.
4. `VerifyCore` reads everything back.

The base replaces the JSON's placeholder holders with the tests' actors, so the curation
signers are keys the tests hold.

[`IntegrationBase.sol`](IntegrationBase.sol) adds the actors and package building. It signs
EIP-712 digests read from the contracts and builds sorted-pair Merkle trees over
`StreamHashing.leaf`. It also drives sales and governed actions: a role with no delay acts
directly, and any other role is scheduled, waited out and executed.
[`IndependentIntegrationBase.sol`](IndependentIntegrationBase.sol) adds a listed Independent
Stream pair, and [`GasBase.sol`](GasBase.sol) measures the gas of a whole transaction.

## Flows

| File | Flow |
| --- | --- |
| [`CuratedSale.t.sol`](CuratedSale.t.sol) | A curated sale: the package, attestation, registration, acceptance and move signature, then `start` and `startWithBid`, bids and the soft close, `settle`, and releases from the split vaults |
| [`Museum.t.sol`](Museum.t.sol) | A work with no bid goes to the museum; a governed change of the museum; rescue |
| [`Dispute.t.sol`](Dispute.t.sol), [`DisputeCancelOutcome.t.sol`](DisputeCancelOutcome.t.sol) | Pause, the dispute statement the renderer shows, cancel and the content release; which recorded outcome a cancel accepts |
| [`VrfWork.t.sol`](VrfWork.t.sol) | `requestSeed`, the mock fulfillment, the start, and the seed in the metadata |
| [`Releases.t.sol`](Releases.t.sol), [`Credits.t.sol`](Credits.t.sol), [`EscrowRecovery.t.sol`](EscrowRecovery.t.sol), [`LoweredShareRoyalties.t.sol`](LoweredShareRoyalties.t.sol) | Money: releases, credits that age under a changing unclaimed period, escrow recovery, a lowered network share |
| [`RecordLifecycle.t.sol`](RecordLifecycle.t.sol), [`ContentToTokenURI.t.sol`](ContentToTokenURI.t.sol), [`WorkRecordsStackPorted.t.sol`](WorkRecordsStackPorted.t.sol), [`SyncOnChainResumePorted.t.sol`](SyncOnChainResumePorted.t.sol) | A work's record from open to finalized, and content from upload to `tokenURI` |
| [`IdentityRecovery.t.sol`](IdentityRecovery.t.sol) | Consolidated wallets, an account's own change, a network replacement, a freeze and a contest |
| [`AccountsSuccessor.t.sol`](AccountsSuccessor.t.sol) | The accounts module replaced by a second `Accounts` that names the genesis module ([Replaced modules](#replaced-modules)) |
| [`MintPolicySuccessor.t.sol`](MintPolicySuccessor.t.sol) | The mint policy replaced by a second `PackageRegistry` that names the first ([Replaced modules](#replaced-modules)) |
| [`SuccessorStartGas.t.sol`](SuccessorStartGas.t.sol) | A steady-state start, one per test, under the first modules, under a second accounts module before and after `copyAccounts`, and under a second mint policy |
| [`ReplacementCheck.t.sol`](ReplacementCheck.t.sol) | [`script/CheckReplacement.sol`](../../script/CheckReplacement.sol), the check run before a replacement is announced ([Replaced modules](#replaced-modules)) |
| [`PieceLifecycle.t.sol`](PieceLifecycle.t.sol), [`EditionAuction.t.sol`](EditionAuction.t.sol), [`EditionAuctionDifferential.t.sol`](EditionAuctionDifferential.t.sol), [`MasterEditionPorted.t.sol`](MasterEditionPorted.t.sol) | A 1/1 and its edition auction: close, clearing, claims, refunds, adopt and rebind; differential fuzzing against [`UniformClearingReference`](../helpers/UniformClearingReference.sol) |
| [`RescuedSale.t.sol`](RescuedSale.t.sol) | A sale whose work the network rescued closes with refunds, and an edition sale that followed the 1/1 is void |
| [`BurnedMasterEditions.t.sol`](BurnedMasterEditions.t.sol) | Edition copies keep their metadata after their master is burned |
| [`IndependentPair.t.sol`](IndependentPair.t.sol), [`IndependentEditionSale.t.sol`](IndependentEditionSale.t.sol), [`IndependentEditionRestart.t.sol`](IndependentEditionRestart.t.sol) | An Independent Stream artist's pair and its edition sale ([Independent Stream sales](#independent-stream-sales)) |
| [`IndependentOnePair.t.sol`](IndependentOnePair.t.sol) | The edition auction opens a sale only for the editions contract the master's own entry names |
| [`ModuleLifecycle.t.sol`](ModuleLifecycle.t.sol), [`ModuleSwap.t.sol`](ModuleSwap.t.sol) | Announcing, activating, canceling and removing modules and minters; every module replaced, with tokens, facts and owed money unchanged |
| [`NetworkHandover.t.sol`](NetworkHandover.t.sol) | What a network handover moves and what it leaves, rule `GV-4` ([Network handover](#network-handover)) |
| [`GenesisPorted.t.sol`](GenesisPorted.t.sol), [`StreamCorePolicyPorted.t.sol`](StreamCorePolicyPorted.t.sol), [`StreamDependenciesPorted.t.sol`](StreamDependenciesPorted.t.sol), [`StreamSalePorted.t.sol`](StreamSalePorted.t.sol), [`RecipientValidationPorted.t.sol`](RecipientValidationPorted.t.sol), [`CurationSignerPorted.t.sol`](CurationSignerPorted.t.sol), [`HelpersPorted.t.sol`](HelpersPorted.t.sol) | Behaviors carried over from the suites of the earlier contracts, on the current stack |
| [`GasReport.t.sol`](GasReport.t.sol), [`GasReportGates.t.sol`](GasReportGates.t.sol), [`IndependentRestartGas.t.sol`](IndependentRestartGas.t.sol), [`GasHarness.t.sol`](GasHarness.t.sol), [`RoyaltyInfoGas.t.sol`](RoyaltyInfoGas.t.sol), [`TokenUriBudget.t.sol`](TokenUriBudget.t.sol) | The gas table (Prague gas, exact new slots and accounts per row), its checks at their limits, its harness checked against a cold transaction, `royaltyInfo` under a caller's gas limit, and `tokenURI` inside 8M gas at every cap |

### Replaced modules

`AccountsSuccessor` replaces the accounts module with a second `Accounts` that names the
genesis module:

- A moved account keeps its ID, payout address, wallets, freeze and money.
- The address its ID was made from has no power and cannot register again.
- The first change in the new module copies the account.
- A third module serves both modules before it.

`MintPolicySuccessor` replaces the mint policy with a second `PackageRegistry` that names the
first:

- Roots that were revoked, revoked in advance or signed by a killed signer stay refused, for
  an edition sale too.
- A root never revoked registers again.
- A new verifier with no predecessor takes no old attestation.

`ReplacementCheck` passes for a module that names the one it replaces. It fails for a module
that starts empty, lets a former root act, reads another directory, names another module as
replaced, or has a restricted function nobody mapped. On a deployment with the entropy module,
it fails for a mint policy that names no entropy module, or one that asks another package
registry. It passes for a policy with an entropy module deployed for it, and a `VRF` work
starts under that pair. The coordinator is a mock.

### Independent Stream sales

`IndependentPair` runs an Independent Stream artist's pair on the deployed stack.
`IndependentEditionSale` runs the pair's edition sale from the open to the claims, with the
90/10 split released and every wei accounted. `IndependentEditionRestart` settles a 1/1 unsold
and offers it again: its edition sale keeps its close, settles and pays.

### Network handover

The network roles move at `acceptNetwork`. Three things last until the new network revokes or
replaces them: an operational role the former network holds, the keys it granted, and the
brake. The manager's logs name every holder.

## Invariant suites

The stateful suites in [`invariant/`](invariant/) run on the same real stack:
`StreamLifecycleInvariant` (handler `StreamLifecycleHandler`, with `StreamLifecycleHostile`),
`StreamStatesInvariant` and `EditionAuctionInvariant` (handler `EditionAuctionHandler`). The
campaigns run with `fail_on_revert`, so a revert fails the campaign. Each handler action is
therefore bounded and written never to revert. An action predicts its outcome from the rules
and records any disagreement. The invariant function
asserts there is none, then checks the state. Each suite has a self-test that replays
sequences from fixed seeds. It asserts that every action ran, and that the paths the
invariants are about ran too.

```bash
forge test --match-path "test/integration/invariant/*"            # CI: 256 runs x depth 128
FOUNDRY_PROFILE=deep forge test --match-test "invariant_"         # nightly
```

## Open findings

While a finding is open, its check runs through `_expectFailure` of `IntegrationBase`. The
test passes while the finding stands. Once the finding is resolved the test fails with a
message that starts "finding fixed", and you make the check a regular test. No integration
suite calls it today.
