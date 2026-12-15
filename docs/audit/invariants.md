# Invariants

Stateful Foundry campaigns, assertions inside their handlers, and fuzz, unit and replay tests
check 6529 Stream's invariants.

> The contracts have not been audited ([project status](../../README.md#status)).

Some invariants have no stateful campaign on `Stream6529` and `StreamEditions6529`. Unit, fuzz
or replay tests check them on scripted scenarios, and the Tests cell of each such row says so.
A bounded campaign checks INV-AUC-7 and INV-AUC-13 on modeled sales, and its notes say what
it leaves out ([English auction](#english-auction)).

## The permanent core

Each core campaign runs 256 times at depth 128 with `fail_on_revert` set.

The Stream campaign
([`StreamCoreInvariant.t.sol`](../../test/core/invariant/StreamCoreInvariant.t.sol), handler
[`StreamCoreHandler`](../../test/core/invariant/StreamCoreHandler.sol)) runs the real
`Stream6529` with three stand-in minters and a TERMS stand-in, over six content hashes and three
collectors. The handler keeps a model of what each call must do. It makes a call the model
allows directly, so a refusal fails the campaign. It makes a call the model refuses as a
low-level call, and records a violation if the call succeeds.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-CORE-1 | At most one live token per content hash. | `invariant_OneLiveTokenPerContent` | mint, burn, transfer |
| INV-CORE-2 | A token's outcome leaves `NONE` once and never changes after. | `invariant_OutcomeIsRecordedOnce` | record an outcome, burn, rescue |
| INV-CORE-3 | Token IDs run from 1 to `totalMinted` with no gap, and none exists past it. `totalSupply == totalMinted - totalBurned`. Every live token's owner matches the model, and balances add up to `totalSupply`. | `invariant_IdsAndSupply`, `invariant_OwnersMatchTheModel` | mint, burn, transfer |
| INV-CORE-4 | No call by a module or minter moves a token it does not hold, and a sold token is never burned. No call the model refuses succeeds. | `invariant_OwnersMatchTheModel`, `invariant_SoldTokensStayLive`, `invariant_NoRefusedCallSucceeded` | every action |
| INV-CORE-5 | `itemHash`, `artistId`, `collectionId`, `serial`, `kind`, `seedPolicy` and `seed` never change after mint. | `invariant_FactsNeverChange` | every action |
| INV-CORE-6 | A locked royalty rate never changes. | `invariant_LockedRateNeverChanges` | set royalty, lock |

The same invariants run on an Independent Stream 1/1 token
([`IndependentStreamInvariant.t.sol`](../../test/independent/invariant/IndependentStreamInvariant.t.sol),
handler [`IndependentStreamHandler`](../../test/independent/invariant/IndependentStreamHandler.sol)).
An Independent Stream gate that the handler controls admits the token's sale contracts. In the
handler's `gateLies` action the gate reports a collector as a sale contract that was removed
long ago. The campaign adds one check, `invariant_HasMintedMatchesTheModel`.
`test_HandlerReachesEveryState` is the [non-vacuity test](#campaign-settings) of both
campaigns, in `StreamCoreInvariantTest` and in `IndependentStreamInvariantTest`.

The Editions campaign ([`EditionsInvariant.t.sol`](../../test/core/EditionsInvariant.t.sol),
handler [`EditionsHandler`](../../test/core/EditionsHandler.sol)) runs the real
`StreamEditions6529` and `Stream6529`.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-CORE-8 | `minted <= maxSupply` always; a sealed `maxSupply` never changes. | `invariant_MintedNeverPassesTheMaximum`, `invariant_ASealedMaximumNeverChanges` | create, mint, seal |
| INV-CORE-9 | `minter` changes only by `rebind`, only while the maximum is unsealed, only to an active minter, and once the `rebindDelay` in force has passed since the minter's removal. | `invariant_TheMinterChangesOnlyByItsRules` | rebind, remove minter, warp |
| INV-CORE-10 | The sum of balances plus burned copies equals `minted`. | `invariant_BalancesPlusBurnedEqualMinted` | mint, burn, transfer |
| INV-CORE-17 | An edition's royalty rate is locked only by `lockRoyaltyRate`. A locked rate never changes and is never unlocked. | `invariant_ALockedRoyaltyRateNeverChanges` | set royalty, lock royalty rate |

The WorkFacts campaign ([`WorkFactsInvariant.t.sol`](../../test/core/WorkFactsInvariant.t.sol))
runs the real `StreamWorkFacts6529` with the records fixture. Its handler, `WorkFactsHandler`,
is installed as a hostile RECORDS module, and `setUp` opens the works.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-CORE-11 | Media never change after open. `recordFileId` never changes after `finalized`. `finalized`, `licenseLocked`, `repinLocked` and `onChainComplete` never go back to false. A CC0 work stays CC0. `renderer` changes only by finalize or `repin`, never past the lock. | `invariant_TheFactsHold` | set record, set license, finalize, repin, lock, mark on-chain complete, swap renderer |

No stateful campaign checks the whole of INV-CORE-7, INV-CORE-14, INV-CORE-15, INV-CORE-16
or INV-CORE-18.
Replay, fuzz and unit tests and Halmos proofs check them. Each runs the scenarios it scripts,
where a campaign runs random call sequences. The Halmos proofs (`check_*`) run in the
test-strength workflow on each push to `main` and daily. No pull-request check runs them
([testing guide](../testing/README.md#symbolic-proofs-halmos)).

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-CORE-7 | The state of each replayed contract is rebuilt exactly from its logs alone. | replay: `test_Stream_EveryEventReplaysToTheSameState`, `test_Directory_EveryEventReplaysToTheSameState`, `test_Editions_EveryEventReplaysToTheSameState`, `test_WorkFacts_EveryEventReplaysToTheSameState`, `test_SplitLedger_EveryEventReplaysToTheSameState`, `test_RevenueEscrow_EveryEventReplaysToTheSameState`, `test_ContentStore_EveryEventReplaysToTheSameState`, `test_StatementLog_EveryEventReplaysToTheSameState`, `test_Independent_EveryEventReplaysToTheSameState` |
| INV-CORE-14 | Only the network changes `moduleDelay`, `rescueDelay`, `rebindDelay` and `unclaimedPeriod`, and each change emits old and new values. An action is refused before the period in force. Zero is allowed, except by INV-CORE-18. An announced minter or module keeps its time. | fuzz and unit: `testFuzz_ModuleDelay_OnlyTheNetworkEventCarriesOldAndNew`, `testFuzz_ModuleDelay_APendingModuleKeepsItsTime`, `testFuzz_ProposeModule_RefusedBeforeThePeriod`, `testFuzz_AddMinter_RefusedBeforeThePeriodInForce`, `test_ModuleDelay_ZeroInstallsAtOnce`, `testFuzz_SetRescueDelay_OnlyTheNetworkEventCarriesOldAndNew`, `testFuzz_Rescue_PeriodInForceAndCaller`, `test_SetRescueDelay_ZeroAllowsARescueAtTheRemoval`, `test_RebindDelay_FourteenDaysAtLaunchOnlyTheNetworkSetsItZeroAllowed`, `testFuzz_Rebind_RefusedBeforeThePeriodInForce`, `test_Rebind_ZeroPeriodAllowsItAtTheRemoval`, `testFuzz_SetUnclaimedPeriod_OnlyTheNetworkEventCarriesOldAndNew`, `test_SetUnclaimedPeriod_AtOnceDownToTheMinimum`; Halmos proofs: `check_module_activeOnlyAfterTheDelayAtProposal`, `check_minter_activeOnlyAfterTheDelayWhenAdded` |
| INV-CORE-15 | Expiry or forfeit never takes money that has waited less than the unclaimed period in force. It never takes money that arrived after a mark or after a credit aged. | fuzz and unit: `testFuzz_AForfeitWaitsForThePeriodInForce`, `testFuzz_AChangeAppliesToARunningMark`, `testFuzz_ACreditWaitsForThePeriodInForce`, `testFuzz_AChangeAppliesToACreditAlreadyWaiting`, `testFuzz_ExpiryGuaranteesUnderAnyInterleaving`, `testFuzz_NeverTakesMoneyYoungerThanThePeriod`, `testFuzz_ThePeriodInForceIsReadWhenExpiryIsAttempted`, `test_ExpireCredit_OnlyMoneyThatHasItselfWaitedExpires`, `testFuzz_ExpireCredit_RefusedBeforeThePeriodInForce` |
| INV-CORE-16 | A hostile contract in a module position moves no token a collector holds and changes none of its facts, its outcome or its locked rate. The collector can still transfer it. A hostile renderer changes `tokenURI` only. | unit: `test_Hostile_AsActiveMinter`, `test_Hostile_AsPendingMinter`, `test_Hostile_AsRemovedMinter`, `test_Hostile_AsTerms`, `test_Hostile_AsRenderer`, `test_Hostile_AsRecords`, `test_Hostile_EverywhereAtOnce`, `test_Hostile_ARecordsModuleCannotBreakAnyGuarantee`, `test_HostileAccounts_TouchesNoToken`, `test_LyingGate_MintsJunkButReachesNoHeldToken`, `test_RevertingGate_StopsMintingOnly`, `test_GasBurningGate_RevertsTheMintAndNothingElse` |
| INV-CORE-18 | `unclaimedPeriod` is never under 30 days. `setUnclaimedPeriod` refuses a shorter period, whoever calls. | fuzz and unit: `testFuzz_SetUnclaimedPeriod_RefusesAPeriodBelowTheMinimum`, `test_SetUnclaimedPeriod_ZeroIsRefused`, `test_AtTheShortestPeriodAMarkWaitsThirtyDays`, `test_AtTheShortestPeriodACreditWaitsThirtyDays`; Medusa: `property_EscrowIsSolvent` |

- INV-CORE-7: the replay tests in [`test/replay/`](../../test/replay) run scripted scenarios on
  the deployed stack. They replay `Stream6529`, `StreamDirectory6529`, `StreamEditions6529`,
  `StreamWorkFacts6529`, `SplitLedger`, `RevenueEscrow`, `ContentStore`, `StatementLog` and an
  Independent Stream pair with the Independent Stream module. Logs carry no balances and no
  chunk bytes, so the replay rebuilds neither. The accounts module and the delivery contract
  are not replayed.
- INV-CORE-14: campaigns check the waits while the settings change (INV-CORE-9, INV-LIF-6,
  INV-LIF-9, INV-LIF-14, INV-LIF-15, INV-AUC-14). The tests of who changes a setting and of the
  events are in [`StreamSettings.t.sol`](../../test/core/StreamSettings.t.sol) for
  `moduleDelay`, `Stream.t.sol` for `rescueDelay`, `Editions.t.sol` for `rebindDelay` and
  `Directory.t.sol` for `unclaimedPeriod`.
- INV-CORE-15: the rule holds in the ledger, the escrow and both auctions. The two auctions
  apply it through one library, `AgedCredits`. The ledger and the escrow each have their own
  code for it. Campaigns check it in the English auction (INV-AUC-14, INV-LIF-9) and for the
  ledger's marks (INV-ECO-14), whose handler also predicts every escrow expiry. Credit expiry
  in the edition auction has unit and fuzz tests only.
- INV-CORE-16: the positions are minter (active, pending and removed), TERMS, RENDERER,
  RECORDS, the accounts module and the Independent Stream gate. The hostile renderer lies,
  reverts or burns all its gas. The tests also show what a position can still do, which is
  what [the seam](../glossary.md#seam) gives it. A hostile
  TERMS module sets the royalty receiver and locks the rate. An active hostile minter mints
  new tokens into its own custody. A hostile RENDERER module decides the `tokenURI` of a work
  that is not finalized. A lying Independent Stream gate lets a contract of its choice mint
  new tokens. On an Independent Stream token, a lying accounts module reaches the functions
  the token gives its artist. The directory forwards the payout address a lying accounts
  module answers (`test_PayoutAddress_ALyingModuleIsForwarded`).
- INV-CORE-16, re-entry: in the tests named here the party that re-enters is a receiver
  contract (`test_Hostile_ReceiverReentersOnDelivery`,
  `test_ReenteringReceiver_CannotBurnOrRecord`). None of them re-enters from a module
  position.
- INV-CORE-16, campaigns: campaigns check part of it. The WorkFacts campaign runs a hostile
  RECORDS module (INV-CORE-11). The Independent Stream campaign runs a gate that lies. In both
  Stream campaigns each of the three stand-in minters tries to burn, re-record and move a
  token a collector or the museum holds, and the TERMS stand-in tries to move it (INV-CORE-4).
  In [the lifecycle campaign](#the-deployed-stack) the hostile party is a bidder and
  recipient, so that campaign adds nothing here.

## The deployed stack

Two campaigns run 6529 Stream on the whole stack as `script/DeployCore.sol` deploys it with the
committed genesis ([`test/integration/invariant/`](../../test/integration/README.md#invariant-suites)).
A third runs [the edition auction on the whole stack](#the-edition-auction-on-the-whole-stack).
Where a handler action predicts its outcome from the rules, it records any disagreement, and
the invariant function reports it.

The lifecycle campaign
([`StreamLifecycleInvariant.t.sol`](../../test/integration/invariant/StreamLifecycleInvariant.t.sol),
handler [`StreamLifecycleHandler`](../../test/integration/invariant/StreamLifecycleHandler.sol))
runs 6529 Stream, the package registry, `StreamWorkFacts6529` with `WorkRules`, the delivery
contract, the English auction and the accounts module, none of them mocked. Its actors include three artists with six
works each, a collaborator credited on some works, three bidders, and a contract that reverts,
burns its gas or re-enters when it is paid or handed a work.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-LIF-1 | Every live token has one owner, a known holder, and is in the auction's custody exactly while its sale is unsettled or its delivery pending; a burned token has no owner and its sale is cancelled. | `invariant_streamLifecycle` | `start`, `settle`, `resolveDispute`, `transfer`, `claimDelivery` |
| INV-LIF-2 | Token IDs are assigned once, in order, one per item; supply is minted minus burned. | `invariant_streamLifecycle` | `start`, `resolveDispute` |
| INV-LIF-3 | The facts fixed at mint never change, and the outcome is `NONE` until the sale records it, then `SOLD` or `UNSOLD` for good. | `invariant_streamLifecycle` | every action |
| INV-LIF-4 | A content hash is held by at most one live work; a burned work holds it until it is released; a released item is barred, and only the release's beneficiary mints the content again. | `invariant_streamLifecycle` | `start`, `resolveDispute`, `releaseContent` |
| INV-LIF-5 | A record's media never change. Its record file is the opened one or the artist's last `setRecord`, fixed at finalize. A finalized work keeps its pinned renderer and code hash. A CC0 work stays CC0 with the pinned text. | `invariant_streamLifecycle`; handler check: `addLocator` | `openRecord`, `setRecord`, `finalize`, `relicense`, `addLocator` |
| INV-LIF-6 | The RENDERER module is the last one activated; a pending module keeps the time it was given whatever the module delay becomes; a finalized work is drawn by its pinned renderer, an unfinalized one by the module. | `invariant_streamLifecycle` | `swapRenderer`, `finalize` |
| INV-LIF-7 | An account has no active authority exactly while it is frozen or being replaced, and nothing its keys try as the artist goes through. | `invariant_streamLifecycle`; handler check: `restrainedAct` | `stageRecovery`, `endRecovery`, `freezeAccount`, `restrainedAct` |
| INV-LIF-8 | The auction's ETH balance is what was paid in less what was paid out, and equals the live high bids plus the credits. | `invariant_streamLifecycle` | `start`, `bid`, `hostileBid`, `settle`, `claimCredit`, `hostileClaim`, `expireCredit` |
| INV-LIF-9 | A credit is everything credited and not claimed or expired. It expires one unclaimed period, as the period stands, after its money started to wait. An expiry sends exactly that money to the network's fee recipient. | `invariant_streamLifecycle`; handler check: `expireCredit` | `expireCredit`, `setUnclaimedPeriod`, `claimCredit` |
| INV-LIF-10 | A work settled without a bid is held by the museum, whatever its artist's standing, and the museum holds nothing else. | `invariant_streamLifecycle` | `settle` |

INV-LIF-5 also checks that locators only append: the invariant function compares each work's
stored locators with the ones the handler added. The `addLocator` action predicts three
rules: each side's quota of 8 locators per file before finalize, the quota of 16 for both sides
together after it, and the refusal of a URI with a path. It records a locator added against a
rule, and a valid one refused. INV-LIF-9 also checks that an expiry never sends money younger than the period.
`StreamLifecycleInvariantTest.test_EveryActionRuns` is the non-vacuity test.

The states campaign
([`StreamStatesInvariant.t.sol`](../../test/integration/invariant/StreamStatesInvariant.t.sol))
is its own handler. It mints works through the English auction and through a second minter the
network adds, removes both minters and adds them again, changes the module and rescue delays,
and reports, burns, transfers and rescues works. One function checks all five invariants.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-LIF-11 | A work's state changes only in these ways. Never minted goes to in sale. In sale goes to out of custody, cancelled, sold, unsold or rescued. Out of custody goes back to in sale. The rest are final. | `invariant_streamStatesFollowTheTables` | every action |
| INV-LIF-12 | A recorded outcome never changes. | `invariant_streamStatesFollowTheTables` | every action |
| INV-LIF-13 | A minter's state changes only in these ways. Never added goes to pending or active. Pending goes to active or removed. Active goes to removed. Removed goes to pending or active. A change that would change nothing is refused. | `invariant_streamStatesFollowTheTables` | `toggleAdmission`, `unchangedAdmission`, `warp` |
| INV-LIF-14 | An added minter is active from the time it was given when added, whatever the module delay becomes. | `invariant_streamStatesFollowTheTables` | `toggleAdmission`, `setDelay`, `warp` |
| INV-LIF-15 | A report, burn or rescue goes through exactly when the rules allow it. | `invariant_streamStatesFollowTheTables` | `settle`, `burn`, `rescue`, `setDelay` |

Under INV-LIF-15, a minter, active or removed, that holds a token with no outcome reports once
or burns. The network rescues only a token a removed minter holds unsold, once the rescue
delay, as it stands, has passed since the removal.
`StreamStatesInvariantTest.test_EveryTransitionIsReached` is the non-vacuity test.

## Campaign settings

Every campaign except the four Forge runners of
[the Medusa harnesses](#the-second-fuzzers-harnesses-under-forge) runs with
`[profile.default.invariant]` in [`foundry.toml`](../../foundry.toml): `runs = 256`,
`depth = 128` calls per run, `fail_on_revert = true`, `show_metrics = true`. The nightly `deep`
profile runs them 2,000 times at depth 256. The four Medusa runners run 64 times at depth 64,
and 256 times at depth 128 under `deep`. No other `/// forge-config:` comment changes an
invariant campaign's runs or depth.

Three campaigns, whose checks read many contracts, check their invariant after every fourth
call (`check_interval = 4`) and after the last call of each run. In the `deep` profile they
check it after every call. They are the content store, the Stream lifecycle and the edition
auction. Each of their actions still checks its own effects.

Fuzz tests run 256 times (`[profile.default.fuzz] runs`), and 10,000 times under `deep`. Two
`/// forge-config:` comments under `test/` set fuzz runs.
`testFuzz_Clear_MatchesTheBruteForceOverUnits` runs 10,000 times in the default profile too.
The comment on `testFuzz_Settlement_EqualsTheLibraryClearing` repeats the `deep` count of
10,000.

- Every contract that moves money gets stateful invariants of at least 256 runs of depth 128.
  [AGENTS.md](../../AGENTS.md) and the scope decision,
  [ADR 0001](../adr/0001-v1-scope.md#intended-behavior), set that rule.
- With `fail_on_revert`, every handler action succeeds or is skipped. The handler asserts an
  expected revert itself (`try`/`catch` or `vm.expectRevert`), so a wrong prediction fails the
  campaign.
- A campaign row is a stateful invariant: an `invariant_*` function, checked after every call
  of every run unless the campaign sets `check_interval`. A row checked another way says so in
  its Test cell. A **handler check** is a check inside a handler action. A failed check either
  reverts the action, which fails the campaign through `fail_on_revert`, or is recorded, and
  the invariant function then fails the campaign. An **after-campaign** check is an
  `afterInvariant` hook, checked at the end of every run.
- A non-vacuity test is a handler self-test: it fails unless the handler's actions reach the
  states and refusals the invariants are about. The test files of the Editions, WorkFacts and
  English auction campaigns hold no such test. The scripted test beside the English auction's
  completion campaign runs five of that campaign's ten actions.
- Every row's Test cell must name a function that exists under `test/`.
  [`tools/check_rules.py`](../../tools/check_rules.py) checks that in CI. A list item that
  begins with an invariant's ID states that invariant. The checker fails on one stated with no
  table row, unless [`tools/rules-uncovered.txt`](../../tools/rules-uncovered.txt) lists it as
  uncovered.
- `forge test --match-contract Invariant` runs the campaigns. The nightly job runs them under
  the `deep` profile with `FOUNDRY_PROFILE=deep forge test --match-test "^invariant"`
  ([testing guide](../testing/README.md)).

| Non-vacuity test | Campaigns |
| --- | --- |
| `test_HandlerReachesEveryPath` | economics |
| `test_HandlerReachesEveryState` | Stream, Independent Stream |
| `test_EveryTransitionIsReached` | states |
| `test_EveryActionRuns` | lifecycle, edition auction, content store |
| `test_HandlerPathsReachState` | governed vault, curation signer, curation, identity, statement, entropy, governance |

`test_HandlerPathsReachState` is built on
[`HandlerReach`](../../test/helpers/HandlerReach.sol). That helper calls every targeted handler
action many times, with arguments of mixed widths, and reads each call's state diff. The test
names the results each action must reach, from four: the call changed a contract under test, a
contract under test refused it, it moved the clock, or it reached a contract under test and
returned. The helper fails unless every action reached each of its named results at least
once. The test then checks every invariant on the state those calls left.

## Work records modules

The lifecycle campaign runs the RECORDS module `WorkRules`, the mint policy and the delivery
contract on the deployed stack (INV-LIF-4 to INV-LIF-6). No stateful campaign checks an
invariant in this group as stated, except INV-STR-16. Unit, fuzz and integration tests and
Halmos proofs check the others on scripted scenarios. Each table names them, with the campaign
rows that check part of a statement. The list under a table says what no test checks.

### Work powers

The unit and fuzz tests are in `test/records/WorkRules*.t.sol`.

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-STR-12 | A work's renounced mask only gains bits. It reads the rate lock in the token and the license and pin locks in `StreamWorkFacts6529`. A renunciation sets the lock of each power it names. | unit: `test_Renounce_TheRoyaltyAndLicensePowersNeedTheNetwork`, `test_Renounce_TheRepinPowerByTheArtistsSignatureAloneAfterFinalize`, `test_Renounce_OnlyBitsAlreadyRenouncedIsANoOp`, `test_Renounce_SurvivesEveryReplacementOfTheModule`; campaign rows INV-CORE-6 and INV-CORE-11, for the three locks |
| INV-STR-13 | Every call of a renounced power's function reverts, a call that would change nothing included. An allowed rate change or relicense applies the value it names. | unit: `test_Renounce_EveryCallOfARenouncedPowerRevertsANoOpIncluded`, `test_SetRoyaltyRate_WithEveryConsentUpOrDown`, `test_Relicense_WithEveryConsentAndTheNetwork` |
| INV-STR-14 | A work's royalty rate stays at most 100,000 and never moves once its royalty power is renounced. | fuzz and unit: `testFuzz_SetRoyaltyRate_AnyRateUpToTheCeiling`, `test_Renounce_TheEditionFollowsTheMastersLockedRate`; Halmos proof: `check_royalty_rateRules`; campaign row INV-CORE-6, for the locked rate |

- INV-STR-12: every test that reads the mask reads it after one renunciation, which names one
  power, two or all three. None reads it after two renunciations of the same work, so no test
  compares the mask with the OR of several calls.
- INV-STR-13: the tests run the allowed calls as examples. They keep no model of which calls
  must succeed.

### The mint policy

No stateful campaign runs a mint policy that answers arbitrarily. The campaigns of INV-STR-16
run the real package registry as the policy.

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-STR-15 | Whatever the mint policy answers, no existing token's `workOf` changes, and a work on sale stays in the custody of the sale contract that minted it ([AUC-38](../spec/stream-and-auctions.md#rules-and-invariants)). | unit: `test_MintPolicy_DecidesNewMintsOnlyAndIsNeverCalledForAnExistingToken`; integration: `test_ModuleSwap_TheMintPolicyComesOnlyFromTheNewRegistry` |
| INV-STR-16 | No content hash has two live tokens ([AUC-44](../spec/stream-and-auctions.md#rules-and-invariants)). A content hash mints again only after its token is burned and the network releases the content, then only by the artist the release names, and never as the barred item. | campaign rows INV-CORE-1, INV-LIF-4, INV-CUR-3 and INV-CUR-4; unit: `test_Mint_OnlyAMinterAndOneLiveTokenPerContent`, `test_releasedContent_mintsOnlyForTheBeneficiary`, `test_releasedContent_neverByTheBarredItem`, `test_release_isUsedUpByTheNextMint` |

- INV-STR-15: the unit test tries two policies against two existing tokens. One answers with
  the content of an existing token and with new content. The other fails every call.
- INV-STR-16: the registry's content record (`consumedItemOf`) names the item of the last
  token minted with each content hash, and reads zero from that content's release until the
  next mint. INV-CUR-4 checks the record against the campaign's model.

### What each event fixes in a work

Three kinds of event fix parts of a work: on-chain completeness, finalization and each lock.
[Works and storage](../spec/works-and-storage.md#facts-what-never-changes) states the rules. No
one event fixes all of a work, so neither row says that a work's facts or its `tokenURI` stop
changing as a whole.

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-STR-17 | After finalize the pinned renderer draws the work, whatever RENDERER module the token then has. Only `repin` changes the pinned renderer, and nothing does after the pin lock. `tokenURI` reverts while that renderer's code differs from the pinned hash. | integration: `test_Record_PinnedRendererRepinBeforeLockThenFixed`; unit: `test_Repin_OnlyAfterFinalizeAndNeverOnceLocked`, `test_Uri_AndTokenURIRevertWhenThePinnedRendererCodeChanged`; campaign rows INV-CORE-11 and INV-LIF-6, for `rendererOf` |
| INV-STR-18 | Each fact is fixed by its own event: the media at open, the descriptive record at finalize, and the license, the pinned renderer and the royalty rate each at its lock. `onChainComplete`, `finalized` and each lock never clear. | unit: `test_SetRecord_UntilFinalizeThenNever`, `test_SetLicense_NeverOnceLocked`, `test_Repin_OnlyAfterFinalizeAndNeverOnceLocked`, `test_Lock_IsOneWayAndReportsBothLocks`, `test_MarkOnChainComplete_OnlyWhenEveryFileIsStored`; Halmos proofs: `check_media_fixedAfterOpen`, `check_record_fixedAfterFinalize`, `check_locks_oneWay`; campaign rows INV-CORE-6, INV-CORE-11 and INV-LIF-5 |

What each event fixes, and what it leaves open:

- On-chain completeness. Anyone marks a work on-chain complete once the content store reports
  every media file complete, and the flag never clears. The stored bytes never change
  (INV-CNT-1 to INV-CNT-4). The mark fixes nothing else: the record, the license, the pinned
  renderer and the rate change as they did before it.
- Finalization. It fixes the descriptive record, and it pins the token's RENDERER module with
  its code hash. A finalized work can still be relicensed until its license lock
  (`test_Record_AFinalizedWorkNeedsAnOnChainLicenseText`). It can still be repinned until its
  pin lock, and its rate can still change until its rate lock. [Roles](roles.md) names the
  role and the delay of each of those calls.
- Each lock. The license lock fixes the license ID and text. The pin lock fixes the pinned
  renderer, and only a finalized work takes it. The rate lock fixes the royalty rate. A CC0
  license is never left, locked or not (`check_cc0_neverLeft`).
- No event fixes the store a media file names (`WorkRules.setFileStore`). A wallet of the lead
  artist's account or the storage operator sets it on any open record.
  `test_Refresh_EveryVisibleChangeEmitsThroughTheToken` sets it on a finalized, on-chain
  complete work. No event fixes the royalty receiver, which the TERMS module sets.
- The `tokenURI` of a finalized, on-chain complete work can still change. A relicense changes
  its license fields and a repin changes its renderer, each until its lock. A dispute outcome
  statement adds an attribute (`test_Dispute_ShownWhenTheLogHasAnOutcome`). A base64
  attestation in the content store lets the renderer inline a file stored as base64 text
  (`test_Content_AttestCompleteMarkOnChainAttestBase64ThenInline`). For a file the renderer
  does not inline, the URL is the delivery contract's preferred locator, which a new locator,
  a preference or a dead mark changes (`test_Content_LocatorModeThroughWorkDelivery`).

No test checks these:

- No campaign compares `tokenURI` output. `test_Record_PinnedRendererRepinBeforeLockThenFixed`
  compares it across one swap of the RENDERER module.
- No test compares `tokenURI` before and after a relicense.
- No Forge campaign checks that a locked license other than CC0 stays as it was locked.
  `check_locks_oneWay` proves it for one call, and the unit tests show that a relicense of a
  locked license reverts.
- No test changes the royalty rate of a finalized work.
- No stateful campaign replaces a delivery contract or a store.

### Delivery contracts

INV-LIF-5 checks that locators only append, within the quotas, on one delivery contract. No
stateful campaign marks a locator dead, reads the preferred locator or installs a successor.
Every test of these rows runs one `WorkDelivery`. None runs the rules on a second delivery
contract that `setDelivery` installed.

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-WD-1 | A file's locators are those appended, in order, at most 16. Before finalize the artist and the platform each add at most 8. After it only the platform adds. A dead locator's URI stays taken ([WS-19, WS-20](../spec/works-and-storage.md#rules-and-invariants)). | unit: `test_AddLocator_TheArtistBeforeFinalizeThePlatformAlways`, `test_AddLocator_SeparateQuotasThenThePlatformTakesTheRestAfterFinalize`, `test_AddLocator_ThePlatformHasHalfBeforeFinalizeAndTheRestAfter`, `test_MarkLocatorDead_AllDeadServesTheOnChainCopyAndTheUriStaysTaken`; campaign row INV-LIF-5 |
| INV-WD-2 | A file's preferred locator resolves in the order of [WS-21](../spec/works-and-storage.md#rules-and-invariants): the file's preferred index, the collection's preferred kind, the token's preferred kind, the first live locator, the on-chain copy of an on-chain complete work. Dead locators are never served. | fuzz: `testFuzz_PreferredLocator_MatchesTheModel`; unit: `test_PreferredLocator_TheMostSpecificLiveChoiceWins`, `test_PreferredLocator_OnChainOnlyOnceRecordedComplete`, `test_PreferredLocator_TheImplicitOnChainCopyNeverAsksTheStore` |
| INV-WD-3 | `WorkRules.delivery()` names the delivery contract. `setDelivery` replaces it, and refuses a stale compare-and-set value and a caller without its role. A hostile delivery contract changes no fact, and the renderer treats a badly formed answer as no locator. | unit: `test_SetDelivery_TheNetworkSwapsToASuccessorThatNamesThisModule`, `test_SetDelivery_AHostileDeliveryChangesNoFact`, `test_HostileDeliveryAgainstAFinalizedWork`, `test_Delivery_EveryBadAnswerIsNoLocator` |
| INV-WD-4 | The delivery contract refuses a work with no open record, a file outside the work's media, a stranger, the artist after finalize, a duplicate or malformed URI, a full quota, a dead or missing index and an unknown collection. | unit: `test_AddLocator_Refusals`, `test_AddLocator_RefusesNearMisses`, `test_AddLocator_BothQuotasShareOneDuplicateSet`, `test_Setters_TheStorageOperatorOnlyAndTheyRefresh`, `test_SetFilePreference_RefusesEveryIndexPastTheList`; integration: `test_Locator_ArtistCannotAddAfterFinalize` |

- INV-WD-1: after finalize the platform can fill a file up to 16 locators, the slots the
  artist left included.
- INV-WD-1: as first written, it also said that the counts, the artist mask and the dead mask
  agree with the locators appended and marked, and that a dead mark never clears. No test
  reads the masks against a model. `WorkDelivery` has no function that clears a dead mark.
- INV-WD-2 follows [WS-21 and WS-22](../spec/works-and-storage.md#rules-and-invariants).
  When no locator and no on-chain copy can be served, the file has no preferred locator.
- INV-WD-3 follows [WS-39 and WS-40](../spec/works-and-storage.md#rules-and-invariants).
- INV-WD-3: as first written, it also said that a delivery contract names no predecessor and
  that `preferredLocator` is a view of `WorkDelivery` itself. Both describe the shape of the
  code, and no test checks them. `test_HostileDeliveryAgainstAFinalizedWork` in
  `RendererCore.t.sol` checks that a finalized work still renders, without the locator, when
  its delivery contract lies or reverts.
- INV-WD-4: the refusal for an unopened record is `RecordNotOpen`, and the refusal for a file
  outside the work's media is `FileNotInWork`.

## The governed vault

[`GovernedVaultInvariant.t.sol`](../../test/economics/GovernedVaultInvariant.t.sol), with
handler `GovernedVaultHandler` in the same file, runs the real network fee vault. The vault is a
`GovernedVault`, the `SplitLedger`'s network and a fixed 25% payee of a royalty wallet. It
receives ETH, a plain ERC-20, a no-return token, a blocklist token, a fee-on-transfer token,
ERC-721 works and ERC-1155 copies. Its destinations include a contract that refuses ETH when
closed and `ReenteringDestination`. Whenever the vault pays `ReenteringDestination` ETH, it
tries to make itself the destination and to pull the rest of the vault's ETH.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-ECO-15 | The vault holds what reached it less what it forwarded. Every work and copy is with the vault or the destination it was forwarded to ([ECO-41](../spec/economics-and-payouts.md#rules-and-invariants)). | `invariant_HoldingsLeaveOnlyToTheDestination` | `fund`, `forward`, `mintWork`, `forwardWork`, `mintCopies`, `forwardCopies`, `pushShare`, `releaseToDestination` |
| INV-ECO-16 | The destination is the one the network last set with the current revision, never zero or the vault. The revision counts the changes. Stale and future revisions, a stranger, and the re-entering destination never change it (ECO-41). | `invariant_DestinationIsCompareAndSetByTheNetwork` | `setDestination`, `forward` |
| INV-ECO-17 | Every forward and destination change has the predicted outcome, with exactly the predicted amount. | `invariant_EveryCallHadThePredictedOutcome` | `fund`, `forward`, `forwardWork`, `forwardCopies`, `setDestination`, `releaseToDestination` |

INV-ECO-15 also checks that every account that could receive anything holds exactly what it
received while it was the destination, through `forward` or `releaseToDestination`. The refused
cases of INV-ECO-17 are nothing to forward, more than held, a destination that refuses ETH, a
blocked party, a token that delivers less than sent, a destination that cannot hold works, a
stale revision and a stranger.

## Curation signers

[`CurationSignerInvariant.t.sol`](../../test/curation/CurationSignerInvariant.t.sol), with
handler `CurationSignerHandler` in the same file, runs the real `PackageRegistry`,
`Eip712CurationVerifier` and `StreamAccessManager` with three signer keys and 24 roots. The
campaign runs the real manager for its grant counter, because a revoke and re-grant in one
block must not revive an epoch.
Signers sign at their current epoch, also while disabled or without the role. Anyone submits
approvals, some of them tampered. The network disables, re-enables, swaps keys, kills approvals
and revokes roots, and a stranger tries the network's actions.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-CUR-7 | A root registers only from an approval made at the signer's current epoch while the signer is active. Each epoch value is new at every disable, enable, revocation and grant. | `invariant_RegistrationsFollowTheSignersEpoch` | `sign`, `register`, `disable`, `enable`, `swap` |
| INV-CUR-8 | The registry's view of every root is the model's: unregistered, live with its signer, or revoked (a killed signer's root reads as revoked from the kill on). | `invariant_RootsMatchTheModel` | `register`, `kill`, `revokeRoot` |
| INV-CUR-9 | The verifier's view of each signer (disabled, active, epoch) is the model's. | `invariant_SignersMatchTheModel` | `disable`, `enable`, `swap` |

INV-CUR-7 also checks that no approval ever registers if it was signed before a disable, a
revocation or a swap, or while the signer was disabled or without the role.

## Curation

[`PackageRegistryInvariant.t.sol`](../../test/curation/PackageRegistryInvariant.t.sol), with
handler `CurationHandler` in the same file, runs the real `PackageRegistry` as the mint policy
of a real `Stream6529`, with the real `Eip712CurationVerifier` checking package approvals. The artist registry is the
mock `CurationArtistRegistryMock`. There are twenty items by three artists: items 0 to 9 form
package A, 6 to 15 package B, and 16 to 19 belong to no package. Items `i` and `i + 8` share a
content hash, and a third root C starts unregistered. The handler keeps an exact model
of the registry and has nine actions: `consume` (a mint through Stream, or a direct call to the
policy by a caller that is not a minter), `burn`, `release`, `revokeMove`, `rotate`,
`revokePackage`, `registerLate`, `acceptLate` and `rebind`.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-CUR-1 | No call the model forbids succeeds. | `invariant_noUnexpectedSuccess` | all but `rotate` |
| INV-CUR-2 | Every call the model allows succeeds, so the model is exact. | `invariant_noUnexpectedFailure` | all but `rotate` and `rebind` |
| INV-CUR-3 | Each item mints at most once, an item in no package never, and `isBarred` matches the model. | `invariant_itemConsumedAtMostOnce` | `consume`, `release` |
| INV-CUR-4 | Per content hash, Stream's `tokenOfContent` and the registry's `consumedItemOf` and `releasedTo` equal the model's. | `invariant_contentRecordsMatch` | `consume`, `release` |
| INV-CUR-6 | Every artist's 31 move-nonce flags and every root's status equal the model. | `invariant_noncesAndStatuses` | `consume`, `revokeMove`, `revokePackage`, `registerLate` |

The model forbids a call with a revoked or unregistered root, a foreign or wrong proof, a stale
key, a spent or revoked move nonce, or an expired move. It also forbids a mint of content that
is live, or burned and not released, a mint of a barred item, a mint of released content by an
artist the release does not name, a call by an address that is not a minter or not the network,
and a second binding. INV-CUR-1 checks that none of these succeeds. No invariant of its own
checks that a root registers only once. INV-CUR-1 and INV-CUR-6 cover it: a registration of a
registered or revoked root must fail, and every root's status must equal the model's.

## Economics

[`EconomicsInvariant.t.sol`](../../test/economics/invariant/EconomicsInvariant.t.sol), with
handler [`EconomicsHandler`](../../test/economics/invariant/EconomicsHandler.sol), runs the real
`SplitLedger` and its 66-byte `SplitVault` wallets, `RevenueEscrow`, `ClaimRouter`,
OpenZeppelin `AccessManager`, and `RevenuePayment` in a `PaymentHarness`. The artist resolver
is the mock `MockArtistResolver`. There are five payee sets, each at two salts so that a
replacement wallet exists, and the ledger also verifies signed releases. The assets are ETH, a
USDC-style blocklist token, a fee-on-transfer token, a rebasing token and a token whose
`transfer` returns nothing. The last is used in wallets only, never in payments, deposits or
flushes. The handler predicts
outcomes from its own ghost state, never from `releasable`, and measures releases by balance
deltas.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-ECO-1 | Per wallet and asset, payee releases sum to `totalReleased`, and (except for the rebasing token) `totalReleased` plus the balance equals everything received. | `invariant_WalletConservesValue` | `release`, `releaseTo`, `releaseSigned`, `claimBatch`, `forfeit`, `pay`, `receiveDirect`, `flush` |
| INV-ECO-2 | Each payee's `released` equals what its recipients measurably received. It is at most `floor(receipts × share / 100,000)`, with receipts as the wallet's last release saw them: the wallet's recorded mark for an ERC-20, the model's for ETH. | `invariant_ReleasedWithinEntitlement` | release actions |
| INV-ECO-3 | Per asset, total released across wallets equals what recipients measurably received. Except for the rebasing token, the actors and the network vault together hold exactly that, once the vault's receipts from payments and flushes are subtracted. | `invariant_RecipientsReceivedEverythingReleased` | release actions |
| INV-ECO-4 | Recorded ERC-20 receipts equal the model's high-water mark (never decreasing and, except for the rebasing token, never above live receipts); ETH records no mark, and live ETH receipts never fall below the model's. | `invariant_ObservedNeverDecreases` | `rebaseTo`, `toggleFee`, release actions |
| INV-ECO-5 | Unreleasable dust per wallet and asset (every asset except the rebasing token) is at most the payee count minus one. | `invariant_DustIsBounded` | all |
| INV-ECO-6 | For ETH, the blocklist token and the fee-on-transfer token, every escrow credit equals the model, credits sum to `totalOwed`, and the escrow's balance is at least `totalOwed`. | `invariant_EscrowIsSolventAndMatchesTheModel` | `pay`, `deposit`, `flush`, `recover`, `consentToggle`, `expire` |
| INV-ECO-7 | The claim router holds none of the five assets. The payer holds no ETH, none of the blocklist token or the fee-on-transfer token, and no allowance of either to the escrow. | `invariant_IntermediariesHoldNothing` | `claimBatch`, `pay` |
| INV-ECO-8 | Every release, signed release, deposit, flush and recovery reverts with exactly the predicted error data or succeeds; a release or flush then returns the predicted amount. A batch item returns its predicted amount, and a payment takes its predicted route. | handler check: `release`, `releaseTo`, `releaseSigned`, `claimBatch`, `pay`, `deposit`, `flush`, `recover` | all |
| INV-ECO-9 | A replayed signed release fails with `NotPayoutAddress` once the artist's payout changed. Otherwise it fails with `SignatureExpired` after its deadline, and with `NonceAlreadyUsed` at or before it. | handler check: `replaySigned` | `releaseSigned`, `revokeNonce`, `setArtistPayout`, `warp` |
| INV-ECO-10 | Governed recovery moves a split wallet's credit only to its equivalent replacement (same payees, another salt). It moves another account's credit only to the replacement that account consented to, consuming the consent. It moves the network's own credits without consent. | handler check: `recover`, `consentToggle` | `recover`, `consentToggle` |
| INV-ECO-11 | A claim batch pays each item its predicted amount, and the recipients' balances rise by exactly the batch total. | handler check: `claimBatch` | `claimBatch` |
| INV-ECO-12 | Per wallet and asset (except for the rebasing token), what was released plus what is still releasable is at most what the wallet received, and falls short of it by at most the payee count minus one. | `invariant_ReleasedPlusReleasableMatchesReceived` | release actions, `forfeit`, `pay`, `receiveDirect`, `flush` |
| INV-ECO-13 | For ETH, the blocklist token and the fee-on-transfer token, the escrow's excess over `totalOwed` is exactly what reached it without a deposit and has not been swept. `sweepExcess` moves exactly that excess and never reduces a credit's backing ([ECO-40](../spec/economics-and-payouts.md#rules-and-invariants)). | `invariant_EscrowExcessIsExactlyTheUnowed`; handler check: `sweep` | `pay`, `deposit`, `flush`, `recover`, `strayToken`, `forceETH`, `sweep` |
| INV-ECO-14 | A running mark never exceeds what the payee was entitled to when marked. A forfeit pays the network at most the marked level less what the payee released, and only 180 days after the mark. | `invariant_MarksWithinEntitlement`; handler check: `mark`, `forfeit` | `mark`, `forfeit`, `warp`, release actions |

INV-ECO-13 does not cover two-address and rebasing tokens, which
[LIM-ECO-8](known-limitations.md#economics-and-payouts) describes.

The handler's `release`, `releaseTo`, `releaseSigned` and `forfeit` checks cover every release
the campaign makes from a wallet that names the network fee vault. Such a release pays the
vault its due share, leaves the share due when the token refuses the transfer to the vault, or
reverts whole on any other failure. `claimBatch` uses only wallets that do not name the
network, so no batch claim exercises this payment.

The handler's `expire` check covers escrow credits. `expire` moves to the network the part
of a credit whose window has matured, in which every unit is at least 180 days old, and leaves
the rest. The escrow refuses it for the network's own credit, with nothing owed, and while no
window has matured. `invariant_EscrowIsSolventAndMatchesTheModel` also checks
that the amount that can expire matches the model, includes no unit younger than 180 days and
includes every unit 360 days old. The 180 days are the handler's unclaimed period
(`UNCLAIMED`).

## English auction

[`AuctionInvariant.t.sol`](../../test/sales/auction/invariant/AuctionInvariant.t.sol), with
handler `AuctionHandler` in the same file, runs the real `EnglishAuction` on the real
`Stream6529` and `StreamDirectory6529` (`AuctionFixture`), with the real split ledger, escrow,
asset allowlist and economics resolver. The mint policy, the Independent Stream module, the
Independent Stream token and the statement log are mocks. The handler starts 6529 Stream and
Independent Stream sales with and without a bid. It bids, moves the clock, calls `settle` and
`settleOrRefund`, restarts, claims, expires credits, pauses for a dispute, withdraws, cancels and
changes the unclaimed period. It keeps a model of every credit's money with the time each part
arrived.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-AUC-1 | The auction's ETH balance equals the standing bids of its sales that are neither settled nor cancelled, plus the credits of the handler's three accounts. | `invariant_BalanceIsStandingBidsPlusCredits` | all |
| INV-AUC-14 | `expireCredit` never sends the network money that has waited less than the unclaimed period in force when the expiry is attempted, whatever credits arrived meanwhile. The handler sets the period anywhere from 0 to 200 days. | `invariant_NeverTakesMoneyYoungerThanThePeriod` | `expire`, `setPeriod`, `bid`, `cancel`, `withdraw`, `warp` |

A second campaign,
[`AuctionCompletionInvariant.t.sol`](../../test/sales/auction/invariant/AuctionCompletionInvariant.t.sol),
with handler `AuctionCompletionHandler` in the same file, runs five sales to their end on the
same fixture: two 6529 Stream works and three Independent Stream works, with three bidders.
Its `setUp` makes the token refuse one settlement, checks that `settleOrRefund` credits the
bid back in full, and restarts that sale. Every run therefore holds a refusal and a restart.
The handler moves the clock, bids, claims, settles, refuses, restarts, pauses, withdraws,
resumes and cancels.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-AUC-7 | Once a token that blocked settlement stops blocking it, every sale ends settled or cancelled. The auction is left with no funds, and with no token except the unsold Independent Stream works. | after-campaign: `AuctionCompletionInvariantTest.afterInvariant` | all |
| INV-AUC-13 | When the token's `ownerOf` for a sale's work is one of the bidding accounts, that sale is SETTLED and the owner is its winning bidder. | `invariant_OwnersAndWinners` | all |

The completion campaign is bounded. It checks the two rows on the sales it models and on
nothing wider:

- INV-AUC-7: the token blocks settlement in one way. The Independent Stream module's stand-in
  denies that the auction was the token's minter, and the token then refuses to record the
  sale. No other refusal and no hostile token runs. At the end of each run the hook lets the
  token cooperate again, resumes paused sales, moves the clock to each end, settles, and
  claims every credit. It then requires every sale to be SETTLED or CANCELLED with no
  delivery pending. The auction must hold no ETH, no 6529 Stream work, and only the unsold
  Independent Stream works.
- INV-AUC-13: bidders bid for themselves, receive their own purchases and accept ETH. No bid
  names another recipient, and no delivery stays pending. No work is transferred after its
  delivery, and no token reaches the auction or a bidder outside a sale. The rule does not
  cover a work the winner had delivered to another address, through a bid's recipient or
  `claimDelivery`. After every call the test reads `ownerOf` for all five works. A work that
  a bidder owns must belong to a SETTLED sale whose bidder and bid are the tracked winner and
  price, and its token must record SOLD. That bidder therefore paid, and INV-AUC-11 covers
  the network's fee on that sale. The test also checks that each bidder's balance, credit,
  standing bids and winning bids add up to what the bidder started with. It reads nothing of
  what the seller and the fee recipient received. For 6529 Stream sales on the deployed
  stack, INV-LIF-1 checks that a work leaves the auction's custody only when its sale is
  settled.

No stateful campaign checks INV-AUC-2 to INV-AUC-6 or INV-AUC-8 to INV-AUC-12 as stated. Unit,
fuzz and integration tests in `test/sales/auction/` and `test/integration/` check those ten on
scripted sales, and the table names those tests.

On [the deployed stack](#the-deployed-stack), the lifecycle and states campaigns check the
custody and single outcome of a 6529 Stream sale (INV-LIF-1, INV-LIF-3, INV-LIF-11 and
INV-LIF-12). They check that the museum holds exactly the works settled without a bid
(INV-LIF-10). The lifecycle campaign's handler checks that a second dispute pause is refused.
No campaign checks the money's path to the seller and the network, the minimum bid, or an
Independent Stream sale on a hostile token.

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-AUC-2 | A bid's money is held by the auction, claimed as a credit, or paid at settlement to the seller and the network's fee recipient. A payee that refuses its payment is credited in the escrow. | unit: `test_Settle_SoldPaysTheSellerAndTheNetworkAndDelivers`, `test_Settle_ASellerThatRefusesIsPaidThroughTheEscrow`, `test_HostileFeeRecipient_IsPaidThroughTheEscrow`, `test_Dispute_BalanceCoversBidsAndCreditsAndCustodyIsExactAtEveryStep`; campaign rows INV-AUC-1 and INV-LIF-8, for the money the auction holds |
| INV-AUC-3 | A sale has at most one outcome. `cancel` burns the token, and a rescued sale closes CANCELLED. Each credits the bid back. A sold work is delivered or stays pending. An unsold Independent Stream work stays in custody. | unit: `test_Cancel_BurnsAndCreditsAfterARecordedOutcome`, `test_Settle_ARescuedWorkClosesWithRefunds`, `test_Settle_ARescuedWorkSentBackClosesWithRefunds`, `test_Settle_ARecipientThatRefusesLeavesAPendingDelivery`, `test_Independent_AnUnsoldWorkStaysInCustodyWithNoOutcome`; campaign rows INV-LIF-1, INV-LIF-3, INV-LIF-11 and INV-LIF-12, for 6529 Stream sales |
| INV-AUC-4 | A sale keeps its token and token ID, and a live sale names its high bid's recipient. With no bidder, `minimumBid` is `max(openingBid, 1)`, also after a withdrawal. With a bidder, it is the bid plus `max(ceil(bid × increment share / 100,000), increment floor)`. | unit and fuzz: `test_Start_MintsIntoCustodyAndOpensTheSale`, `test_StartWithBid_ForARecipient`, `test_Bid_ARebidForOneselfClearsTheRecipient`, `test_Bid_FirstBidReachesTheOpeningBidReadWhenBidding`, `test_Bid_ZeroIsNeverABid`, `test_WithdrawBid_OnlyTheHighBidderWhilePaused`, `test_WithdrawBid_LeavesNoReserveForTheResumedSale`, `testFuzz_Bid_IncrementRule` |
| INV-AUC-5 | A sale keeps the fee share written at its start or, for a work offered again, at its latest `restart`. The opening bid, increment share, increment floor and anti-snipe window are read when a bid is placed ([AUC-15](../spec/stream-and-auctions.md#rules-and-invariants)). | unit and fuzz: `test_Settle_ARunningSaleSettlesAfterTheShareIsLoweredToZero`, `test_Independent_TheFeeShareIsTheModulesKeptFromTheStart`, `testFuzz_Settle_TheNetworkReceivesExactlyTheShareStoredInTheSale`, `test_Restart_TakesTheLoweredShare`, `test_Bid_ARunningSaleFollowsTheSettingsInForceWhenTheBidIsPlaced`, `test_Bid_FirstBidReachesTheOpeningBidReadWhenBidding` |
| INV-AUC-6 | In a scripted run that settles or cancels every sale and claims every credit, the auction is left with no ETH and no work, and what was paid in equals what the bidders and payees then hold. | unit: `test_Dispute_BalanceCoversBidsAndCreditsAndCustodyIsExactAtEveryStep`; integration: `test_IndependentEditionSale_BidsClearCopiesAreClaimedAndEveryWeiIsAccounted` |
| INV-AUC-8 | A bid in the last anti-snipe window moves the end to `now` plus the window then in force. A sale takes one dispute pause. A withdrawal leaves it paused, and `resume` succeeds at any moment of the live pause. | unit: `test_Bid_InTheLastWindowExtendsTheEnd`, `test_Bid_ARunningSaleFollowsTheSettingsInForceWhenTheBidIsPlaced`, `test_Pause_OncePerSale`, `test_WithdrawBid_OnlyTheHighBidderWhilePaused`, `test_Resume_LandsInTheFirstAndTheLastSecondOfTheLivePause` |
| INV-AUC-9 | An unended sale refuses `settle`. Settlement after the end delivers a sold work or leaves its delivery pending, and sends an unbid 6529 Stream work to the museum. | unit: `test_Settle_RefusedBeforeTheEndAndOnce`, `test_Settle_SoldPaysTheSellerAndTheNetworkAndDelivers`, `test_Settle_ARecipientThatRefusesLeavesAPendingDelivery`, `test_Settle_UnsoldStreamWorkGoesToTheMuseum`; campaign row INV-LIF-10, for the museum |
| INV-AUC-10 | A hostile token cannot overwrite a sale by repeating a token ID, and cannot change a 6529 Stream sale. Its mint cannot re-enter the auction, which still holds the standing bid afterwards. | unit: `test_HostileToken_AMintThatLandsElsewhereIsRefused`, `test_HostileToken_ARepeatedIdCannotOverwriteASale`, `test_HostileToken_CannotReenterFromItsMint`, `test_HostileToken_CannotTouchAStreamSale` |
| INV-AUC-11 | On a sold sale the network receives the price less the seller's part, `floor(price × (100,000 − fee share) / 100,000)`. The fee goes to the recipient current at settlement. A sale that does not sell pays the network nothing. | fuzz and unit: `testFuzz_Settle_TheSellersPartRoundsDown`, `testFuzz_Settle_TheNetworkReceivesExactlyTheShareStoredInTheSale`, `test_Settle_TheFeeGoesToTheRecipientNamedAtSettlement`, `test_Settle_TheNetworkReceivesNothingWhenTheSaleDoesNotSell`, `test_Independent_TheFeeShareIsTheModulesKeptFromTheStart`, `test_Restart_TakesTheLoweredShare` |
| INV-AUC-12 | Once an Independent Stream sale's end and the refusal delay have passed, `settleOrRefund` closes it. It settles when the token cooperates, and credits the bid back when the token refuses. It refuses a 6529 Stream sale. | unit: `test_SettleOrRefund_OnlyIndependentAndOnlyAfterTheDelay`, `test_SettleOrRefund_SettlesWhenTheTokenCooperates`, `test_SettleOrRefund_ClosesWithARefundWhenTheTokenRefuses`, `test_SettleOrRefund_OpensAtTheEndPlusTheCompiledRefusalDelay`; integration: `test_CuratedSale_AStreamSaleCannotBeRefused` |

What the tests of these rows do not check:

- INV-AUC-3: when a rescued sale closes and its work is in the auction's custody again, the
  work goes to the museum (`test_Settle_ARescuedWorkSentBackClosesWithRefunds`). An unsold
  Independent Stream work waits in custody for `restart`. The completion campaign checks the
  custody of its three Independent Stream works after every call. At the end of each run it
  checks that the unsold ones record no outcome. Its limits are listed above.
- INV-AUC-4: the tests assert a sale's token and token ID at its start. None asserts them
  again after a withdrawal.
- INV-AUC-5: as first written, it also said that a sale keeps the seller written at its start
  whatever governance changed. The tests read the seller at the start and after a `restart`.
  None changes the seller the policy names while a sale runs.
- INV-AUC-6: as first written, it ran over every sale of a campaign, Independent Stream sales
  included. The completion campaign ends each run by settling every sale and claiming every
  credit, Independent Stream sales included (INV-AUC-7). It checks the auction's balance and
  custody and each bidder's balance. It reads nothing of what the seller and the fee
  recipient received. The unit test runs two 6529 Stream sales whose seller and fee recipient
  are plain addresses. The integration test runs one
  Independent Stream pair's 1/1 and edition sales on the deployed stack. It follows the
  proceeds through the seller's split vault and the fee vault to the artist, the collaborator
  and the network's destination.
- INV-AUC-8: a second pause of a sale reverts with `PauseExhausted`. No scripted test checks
  that `restart` clears a used dispute pause for the work's next sale. The completion
  campaign pauses such a sale again only when a run reaches that sequence.
- INV-AUC-10: as first written, it stated the balance identity of INV-AUC-1 for sales on
  hostile tokens. One unit test reads the balance, after a hostile token's mint tried to
  re-enter. The Independent Stream token of both campaigns is a stand-in. It cooperates,
  except that the completion campaign makes it refuse to record a sale.
- INV-AUC-11: the fee share is the one the sale stored (INV-AUC-5). The sales that do not
  sell in the tests are one with no bid, one whose token contract was delisted while it ran
  and one whose work the network rescued. No test reads the fee recipient's balance after
  `settleOrRefund` closes a sale as refused. The unit test of that close checks that the whole
  bid is credited back.
- INV-AUC-12: as first written, `settleOrRefund` closes a sale whatever its token does. The
  tests script two token behaviors: it cooperates, or it refuses to record the sale. After a
  refusal the work stays in the auction's custody. Only `settle` closes a 6529 Stream sale.
  As first written, it also said that every sale still open can then be closed. The completion
  campaign closes every open sale at the end of each run, once its token cooperates again
  (INV-AUC-7).

## Edition sales

The edition auction runs on mocks in the unit suites. Its campaign runs on the deployed stack.

## The edition auction on the whole stack

[`EditionAuctionInvariant.t.sol`](../../test/integration/invariant/EditionAuctionInvariant.t.sol),
with handler
[`EditionAuctionHandler`](../../test/integration/invariant/EditionAuctionHandler.sol), runs the
stack `script/DeployCore.sol` deploys with the committed genesis. No contract of the protocol in
it is a mock. The one outside contract it reads, the 6529 delegation contract, is a mock. The
fixture also creates a mock VRF coordinator, which this campaign's deployment does not use.
It includes `StreamEditions6529`, the uniform-price edition auction and its lens. Each edition
auction runs beside its master's 1/1 in the English auction. One artist has six masters with creator caps of none,
none, 4, none, 6 and 2. The other actors are five edition bidders, two 1/1 collectors, a pauser, two
keepers, a settler that submits bad orders and a settler whose first call on a wide book only
scans. The network also rescues the work of a 1/1 that
is not settled. The handler's setup sets the token's module delay and rescue delay to zero
(`setModuleDelay`, `setRescueDelay`), so one handler call removes the English auction as a
minter, rescues the work and adds the auction again. The campaign compares clearing with the
per-unit brute-force reference
[`UniformClearingReference`](../../test/helpers/UniformClearingReference.sol). `invariant_editionAuction` asserts the state after every fourth call (`check_interval = 4`) and
after the last call of each run. In the `deep` profile it asserts the state after every call. A
handler check in the table is an action's prediction of its own outcome. The action records any
disagreement in `violations`, and `invariant_editionAuction` reverts on the first one recorded,
which fails the campaign.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-EA-1 | No unsold or extra copies: the copies an edition has minted equal the units its claimed bids won, never exceed the clearing count `k`, and equal `k` once every bid is claimed. | `invariant_editionAuction` | `open`, `settle`, `claim` |
| INV-EA-2 | ETH conservation: the edition auction's balance is what bidders paid in minus refunds, revenue and credits paid out. It equals what it owes: every unclaimed bid's escrow, less its won units at the clearing price once settled, plus the credits. | `invariant_editionAuction` | all |
| INV-EA-3 | Clearing optimality and the breadth rule: before settlement the live count, price and best revenue equal the per-unit reference's. At settlement the stored count and price equal it, and revenue is within the margin of the best. | `invariant_editionAuction`; handler check: `settle` | `bid`, `raise`, `settle` |
| INV-EA-4 | The cap: the count never exceeds a nonzero creator cap. | `invariant_editionAuction`; handler check: `settle` | `bid`, `fifoHole`, `settle` |
| INV-EA-5 | FIFO at the cut step: every claim mints exactly the reference's fill. Units at the cut step are filled in arrival order, so a bid there can win fewer units than it bid, and `bidOutcome` agrees with the claim. | handler check: `claim`, `settle`; `invariant_editionAuction` | `fifoHole`, `raise`, `settle`, `claim` |
| INV-EA-6 | The view equals settlement: the last live `clearing` before settling is the stored result, and the stored result does not change afterwards. | handler check: `settle`; `invariant_editionAuction` | `settle` |
| INV-EA-7 | The clocks: `endTimes` reads the 1/1's end live, `closeAt` is that end plus 15 minutes, and `endTime = max(closeAt, softEnd)` is at least `closeAt` and at most the backstop. | `invariant_editionAuction` | `bid`, `raise`, `bidOneOfOne`, `disputePause`, `warp` |
| INV-EA-8 | No settlement before the end or before the 1/1 settles. The edition auction of a cancelled 1/1 refuses a bid once it reads the cancellation, and settles VOID. | handler check: `settle`, `abandon` | `settle`, `abandon`, `resolveDispute` |
| INV-EA-9 | A void sale refunds every bid in full, mints nothing and seals its edition at zero. | `invariant_editionAuction`; handler check: `claim` | `resolveDispute`, `settle`, `abandon`, `claim` |
| INV-EA-10 | Firm bids and single claims: the auction refuses a withdrawal at any time, including during a 1/1 dispute pause. It also refuses a stranger's raise, a payment one wei off, a late or second open and a second claim. | handler check: `withdraw`, `raise`, `bid`, `open`, `claim` | as named |
| INV-EA-11 | Beside the 1/1: a 1/1 bid in its anti-snipe window extends the 1/1 and never moves the edition end earlier. An unbid 1/1 settles to the museum. | handler check: `bidOneOfOne`, `settleOneOfOne` | as named |
| INV-EA-12 | Per-settler sweeps and completability: a settler's call moves only its own progress (`sweepOf`), and after any bad order a keeper settling from its own address completes settlement. | handler check: `settle` | `fifoHole`, `raise`, `settle` |
| INV-EA-13 | No claim while SETTLING: while a sale's scan or sweep is unfinished, its bidder's claim and a pushed claim both revert with `InvalidAuctionState`. | handler check: `settle` | `wideBook`, `settle` |
| INV-EA-14 | A rescued master: the network rescues the work of a 1/1 that is not settled, and the 1/1 sale keeps its state. Settling that sale closes it CANCELLED, and its edition sale settles VOID with every bid refunded ([EA-22](../spec/editions-and-sales.md#rules-and-invariants)). | handler check: `rescueOneOfOne`, `settleOneOfOne`, `settle`; `invariant_editionAuction` | `rescueOneOfOne`, `settleOneOfOne`, `settle`, `claim` |

Seven invariants have further checks.

- INV-EA-1: the units every bid wins sum to `k`. The clearing seals the edition at `k`, a void
  sale seals it at zero, and until then the edition holds the creator's cap.
- INV-EA-5: `settlementOrder` equals the departure order the handler sorts, and the sweep
  completes.
- INV-EA-7: `softEnd` equals the soft end the handler expects. A bid or raise in the soft
  window sets it, and none does while the 1/1 is paused. Bidding is open before the end and at
  any time while the 1/1 is paused, and never once the 1/1 is cancelled.
- INV-EA-8: `abandon` succeeds from 21 days after `closeAt`, for an edition sale that paid
  nothing and whose 1/1 was cancelled. Every other `abandon` call is refused.
  [LIM-EA-16](known-limitations.md#the-edition-auction) covers a bid placed before the auction
  reads the cancellation.
- INV-EA-12: an order that skips a departure is accepted but never finishes its sender's sweep,
  and a reordered one reverts with `InvalidSettlementOrder`. After the keeper completes
  settlement, a later call by another settler returns true.
- INV-EA-13: a book wider than one call's scan (24 words of eight steps) is scanned over two
  calls, and the sale is SETTLING in between. The first call stores scan progress and no
  result, and does not seal the edition.
- INV-EA-14: the rescue goes to a holding address, to the English auction itself, or to a holding
  address that sends the work straight back. When the 1/1 sale closes CANCELLED, the standing
  bid is credited once, and the work is with the rescue's recipient or, if found in custody,
  in the museum ([AUC-36, AUC-56](../spec/stream-and-auctions.md#rules-and-invariants)).

`EditionAuctionInvariantTest.test_EveryActionRuns` is the handler's self-test, the
[non-vacuity test](#campaign-settings). It replays 128 sequences of 128 calls from fixed seeds,
asserts the invariants along the way, and fails unless each of 43 named paths is reached. It
replays every action but `abandon`, which only the campaign runs.

Three cases are outside the campaign and have unit and integration tests only. They are an
edition sale whose 1/1 is offered again ([EA-17](../spec/editions-and-sales.md#rules-and-invariants)), `abandon` for a 1/1 that gives no usable
answer, and the expiry of an unclaimed credit.

## Identity and recovery

[`Accounts.invariant.t.sol`](../../test/identity/Accounts.invariant.t.sol), with handler
`AccountsHandler` in the same file, runs the real `Accounts` and `ConsolidationAdapter` with the
identity fixture's mocks. The handler makes and revokes consolidations between its keys,
freezes and unfreezes the account, moves time, and moves the root to another of the account's
wallets, signed by a wallet of the account. The invariant test probes `requireSigned` with the
handler's keys and with an outsider's key.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-ID-1 | `requireSigned` passes exactly for the account's wallets (the root, or a wallet in a live two-way consolidation with the root), never for an outsider and never while the account is frozen ([ID-2, ID-3](../spec/identity-and-recovery.md#rules-and-invariants)). | `invariant_RequireSignedPassesExactlyForTheAccountsWallets` | `consolidate`, `revoke`, `freeze`, `unfreeze`, `warp`, `moveRoot` |
| INV-ID-14 | A module that replaces another, and has not recorded the account, answers for it as the replaced module does ([ID-42](../spec/identity-and-recovery.md#rules-and-invariants)). | `invariant_ASuccessorAnswersAsTheModuleItReplaces` | the same handler, driving the replaced module |

For INV-ID-14 the same wallets pass `requireSigned` in both modules, the root, acting root,
payout address and freeze are the same, and every address that is or was a root names the
account in both. `AccountsInvariantTest` also has
`invariant_TheMoveFastPathAgreesWithRequireSigned`, which has no ID. It asserts that the wallet
`activeAuthorityOf` returns passes `requireSigned` and is a wallet of the account, and that
`activeAuthorityOf` returns zero while the account is frozen.

No campaign checks INV-ID-2 to INV-ID-13.
[ADR 0009](../adr/0009-second-permanence-pass.md), the second permanence pass, removed what
they covered: the restraint flag, activity and nonces, reservations, past authorities, the
standing snapshot, timers, the Independent Stream directory with LEFT, and the source acting
only for dormant artists. Unit tests check the contest, replacement and freeze rules
(`test_Contest_*` in `Accounts.t.sol`).

## Statements

[`StatementLog.invariant.t.sol`](../../test/records/StatementLog.invariant.t.sol) runs the real
`StatementLog` with a mock artist resolver, ERC-721 and ERC-1155. Its handler,
[`StatementLogHandler`](../../test/records/StatementLogHandler.sol), rebuilds each subject's
chain from the emitted events with
[`StatementModel`](../../test/records/StatementModel.sol). The test's `setUp` grants the AccessManager on the
initial mock resolver for every subject and gives it a balance of edition 7. It therefore
passes the ARTIST check under that resolver and the OWNER check on edition 7. The only entries
it signs are the GOVERNANCE_MANIFEST entries of INV-DSP-4.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-DSP-1 | Every touched subject's stored count and head equal the chain rebuilt from the events. | `invariant_CountAndHeadMatchEmittedEvents` | every append |
| INV-DSP-2 | `latestDisputeOutcome` equals the subject's last DISPUTE_OUTCOME entry rebuilt from events, or zero if none. | `invariant_LatestDisputeOutcomeMatchesEvents` | `appendPlatform` |
| INV-DSP-3 | Every event is well formed, gapless and recomputable, and no replayed, tampered, expired or unauthorized append succeeds, even by the admin, curator, platform or log itself. | `invariant_NoMalformedEventsReplaysOrUnauthorisedWrites` | `replay`, `tamperedRelay`, `expiredRelay`, `unauthorized` |
| INV-DSP-4 | Only the artist (or its wallet) signs ARTIST entries and only the owner OWNER entries. DISPUTE_OUTCOME appears only under PLATFORM and CURATION_EVIDENCE only under CURATOR. The AccessManager signs only GOVERNANCE_MANIFEST entries about itself, as PLATFORM. | `invariant_RolesAreSpokenOnlyByTheirHoldersAndReservedKindsStayReserved` | `reservedKindMisuse`, `governanceMisuse`, `appendGovernanceManifest` |
| INV-DSP-5 | Every ARTIST entry, and no other, records the resolver active when it was written, across resolver swaps. | `invariant_ArtistEntriesBindTheActiveResolver` | `swapResolver`, `appendArtist` |
| INV-DSP-6 | A relayed entry is followed by exactly one nonce event naming its entry, signer and nonce, and a direct entry by none. | `invariant_RelayedEntriesCarryTheirNonce` | `appendRelayed`, `appendRelayedByWallet` |
| INV-DSP-7 | A used or revoked nonce stays spent. | `invariant_SpentNoncesStaySpent` | `revokeNonce`, `appendRelayed`, `appendRelayedByWallet` |

## Entropy

[`VrfEntropyInvariant.t.sol`](../../test/entropy/VrfEntropyInvariant.t.sol), with handler
`EntropyHandler` in the same file, runs the real `VrfEntropyModule` with the mocks
`MockVrfCoordinator` and `EntropyPackageRegistryMock`. Items 0 to 3 are one package's VRF items, items 4 and 5 have seed
policies NONE and ARTIST, and items 6 and 7 are VRF revisions carrying the content of items 0
and 1.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-ENT-1 | With one exception, a request succeeds only for a VRF item of an approved package with unconsumed content. A delivery for any request the current coordinator issued never reverts, and one from another coordinator always does. | `invariant_EveryCallHadThePredictedOutcome` | `request`, `fulfill`, `setApproved`, `setConsumed`, `swap` |
| INV-ENT-2 | At most one delivery fixes a content's seed, and `isDelivered` and `seedOf` match the model from then on. | `invariant_AtMostOneSeedPerItemAndItNeverChanges` | `fulfill` |
| INV-ENT-3 | `requestOf(item)` is the last request its content's draw issued until delivery, then zero, and an unlinked or non-VRF item never has one. | `invariant_TheCurrentRequestIsTheLastIssued` | `request`, `fulfill` |
| INV-ENT-4 | Items that share a content hash read one seed once both are linked and the draw is delivered. | `invariant_ItemsThatShareContentReadOneSeed` | `request`, `fulfill` |
| INV-ENT-5 | A content's draw never has more requests to one coordinator in one tenure than the tenure's first plus every repeat made at its earliest backoff moment since then. | `invariant_TheBackoffBoundsTheRequestsOfAContent` | `request`, `swap` |

INV-ENT-1 also checks what each request does. A request issues a new VRF request only if the
content's draw is neither delivered nor pending. A repeat comes only after the content's
backoff wait, `retryDelay * 2^repeats` capped at 30 days (`MAX_RETRY_DELAY`), and the count
restarts after a coordinator swap. While the draw is delivered or pending, a request for an
item not yet linked links it to that draw and returns zero, and a request for a linked item
reverts. The exception is the VRF item that consumed its content: if it is not yet linked, its
request joins the delivered draw and returns zero.

## Governance

[`GovernanceInvariant.t.sol`](../../test/governance/GovernanceInvariant.t.sol), with handler
`GovernanceHandler` in the same file, runs the real `GovernanceConfigurator` and
`StreamAccessManager` with the mock `GovernedTargetMock`. Random actors, the network among
them, hand the network over, accept, try to grant themselves network roles, grant and revoke an
operational key, brake and run operations, and renounce roles. The handler catches refused
calls.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-GV-1 | Exactly one address holds the network roles (`ADMIN`, `NETWORK`, `PARAMETER_SETTER`, `FUNDS_SETTER`, `SUCCESSOR_SETTER`). It is `network()`, it carries each class's delay, and the configurator holds none ([GV-14](../spec/governance.md#rules-and-invariants)). | `invariant_ExactlyOneAddressHoldsTheNetworkRoles` | `transfer`, `accept`, `grantNetworkRole`, `grantOperational`, `brakeAndRun`, `renounce` |

## Content store

[`ContentStoreInvariant.t.sol`](../../test/content/ContentStoreInvariant.t.sol) is its own
handler and runs the real `ContentStore`. Its pool holds seven chunks, two of full size and
five shorter, and seven files over them. The layout rule gives every chunk but a file's last
the full size, so a shorter chunk fits only as a last chunk. The campaign writes chunks in any order and writes them again. It registers files again,
registers a file with another MIME type over the same chunks, and registers a file over chunks
that break the layout rule. It submits malformed manifests, and the store refuses each one. It reads over random ranges. One function asserts the
invariants after every fourth call (`check_interval = 4`) and after every call in the `deep`
profile. Every action checks its own outcome at once.

| ID | Invariant | Test | Handler actions |
| --- | --- | --- | --- |
| INV-CNT-1 | A chunk's pointer is set by its first write and never changes, and its code is a STOP byte (`0x00`) followed by exactly the chunk. | `invariant_contentStore` | `writeChunk` |
| INV-CNT-2 | A file's ID is the hash of its whole manifest, and its declared length, chunk list, encoding, MIME type and SHA-256 never change. | `invariant_contentStore` | `registerManifest`, `registerMalformed` |
| INV-CNT-3 | A file is complete exactly when every chunk it names is stored with the length the layout rule gives it, and `missingChunks` lists exactly the others, in order. | `invariant_contentStore` | `writeChunk`, `registerManifest` |
| INV-CNT-4 | A read returns exactly the bytes written over any range whose chunks are all stored with their layout lengths, and a range that touches a missing or mis-sized chunk never reads. | handler check: `readBack` (`violations`, asserted by `invariant_contentStore`) | `readBack` |

`ContentStoreInvariantTest.test_EveryActionRuns` is the non-vacuity test.

## Independent Stream sales

[The core campaigns](#the-permanent-core) run an Independent Stream pair's tokens. The English
auction campaign starts Independent Stream sales on a stand-in token that cooperates, so
INV-AUC-1 checks the ETH balance that INV-FSA-1 states. No stateful campaign checks INV-FSA-2
to INV-FSA-5. Unit and fuzz tests check them on scripted sales. Integration tests cover a
pair's sales on the deployed stack
([`IndependentPair.t.sol`](../../test/integration/IndependentPair.t.sol),
[`IndependentEditionSale.t.sol`](../../test/integration/IndependentEditionSale.t.sol)).

| ID | Invariant | Tests |
| --- | --- | --- |
| INV-FSA-1 | The auction's ETH balance equals every bidder's claimable credit plus the high bid of every unsettled sale. | campaign: `invariant_BalanceIsStandingBidsPlusCredits`, the function of INV-AUC-1 |
| INV-FSA-2 | On a sold Independent Stream sale the network's fee recipient receives exactly the share the sale stored at its start. It receives nothing from a sale with no bid, a delisted sale or a rescued work. | fuzz: `testFuzz_Settle_TheNetworkReceivesExactlyTheShareStoredInTheSale`; unit: `test_Independent_SoldPaysTheIndependentFeeRecipient`, `test_Settle_TheNetworkReceivesNothingWhenTheSaleDoesNotSell` |
| INV-FSA-3 | An unsold Independent Stream work stays in the sale contract. No wallet of the artist's account moves it, claims it, records an outcome for it, burns it or rescues it. It leaves only by being sold, to the winning bidder. | unit: `test_Unsold_TheArtistCannotTakeTheWorkOutOfTheSaleContract`, `test_Independent_AnUnsoldWorkStaysInCustodyWithNoOutcome`, `test_Independent_SoldPaysTheIndependentFeeRecipient` |
| INV-FSA-4 | A hostile token that starts a sale in the same auction leaves a 6529 Stream sale as it was. The curated work stays in custody, its bidder stands, and the sale settles to that bidder. | unit: `test_HostileToken_CannotTouchAStreamSale` |
| INV-FSA-5 | `settleOrRefund` closes an Independent Stream sale still open after its end plus the refusal delay. It settles when the token cooperates. When the token refuses, it credits the bid back and closes the sale. | unit: `test_SettleOrRefund_OnlyIndependentAndOnlyAfterTheDelay`, `test_SettleOrRefund_SettlesWhenTheTokenCooperates`, `test_SettleOrRefund_ClosesWithARefundWhenTheTokenRefuses`, `test_SettleOrRefund_OpensAtTheEndPlusTheCompiledRefusalDelay` |

What the tests of these rows do not check:

- INV-FSA-1: no campaign runs a pair's own tokens in the English auction.
- INV-FSA-2: the delisted sale is one whose token contract was delisted while the sale ran.
  No test reads the fee recipient's balance after `settleOrRefund` closes a sale as refused.
- INV-FSA-3: as first written, a person holds an Independent Stream work only if its sale is
  SOLD, and then it is the bidder who paid. No test reads every holder against the sales.
- INV-FSA-4: as first written, Independent Stream never touches 6529 Stream's supply, the
  curated token's owner or a curated artist's identity. The unit test reads one curated sale's
  custody and bidder. No test reads the supply or an identity.
- INV-FSA-5: as first written, every sale ends and the auction then owes only credits. No test
  runs every sale of a sequence to its end.

## The second fuzzer's harnesses under Forge

The four Medusa harnesses in [`test/medusa/`](../../test/medusa) share no code with the Forge
handlers and keep their own model of the rules
([Testing](../testing/README.md#second-fuzzer-medusa)). Forge runs each as a campaign too.
`invariant_MedusaPropertiesHold` in `LedgerMedusaTest`, `StreamCoreMedusaTest`,
`WorkFactsMedusaTest` and `LogMedusaTest` asserts every `property_*` function of its harness, at
64 runs of depth 64 in the default profile and 256 runs of depth 128 in the `deep` profile. The properties carry no ID of their own. They restate INV-ECO, INV-CORE and
INV-DSP rows against a second model. `test_HarnessActionsReachState` in each is the
non-vacuity test.

## Invariants removed or changed

[ADR 0009](../adr/0009-second-permanence-pass.md), the second permanence pass accepted on
16 November 2026, and [ADR 0010](../adr/0010-plain-permanent-core.md), the plain permanent core,
removed or changed the behavior these invariants checked. An ID marked "(old)" names a
different check today. No other ID in the table is reused. The specification's
[register](../spec/README.md#differences-from-the-adrs) records where the code differs from
the ADRs.

| ID | What it checked | Now |
| --- | --- | --- |
| INV-ID-1 (old) to INV-ID-13 | The single authority, the restraint flag, activity and dormancy, reservations, the standing snapshot, governed timers, the directory's LEFT state, and a source acting only for dormant artists | Removed. INV-ID-1 now checks the consolidated account ([Identity and recovery](#identity-and-recovery)) |
| INV-GV-2 to INV-GV-8; PROP-GV-1, PROP-GV-4 to PROP-GV-7 | Guardian cancel rules, suspensions, escalation, dead-admin recovery, seat caps | Removed with guardians, seats, suspension and recovery. INV-GV-1 and PROP-GV-8 check the single network |
| INV-STR-9 to INV-STR-11 | Stream's interned terms and their hashed positions; only the minting adapter marks a sale settled | Removed: the plain core keeps one plain struct per token. The settlement rule is INV-CORE-2 |
| INV-STR-14 (old) | A royalty rate never rises | Changed: a rate stays within 100,000 and is fixed once renounced |
| INV-EA-10 (old) | Withdrawals of bids placed before a 1/1 dispute pause | Changed: no edition bid is ever withdrawn |
| INV-EA-7 (old) | A per-sale close offset | Changed: every edition sale closes 15 minutes after its 1/1 |
| INV-STR-1 to INV-STR-8 | Stream and work records on the old `Stream6529` and `WorkRecords` | Replaced by INV-CORE-1 to INV-CORE-6 and INV-CORE-11 |
| INV-ED-1 to INV-ED-6 | The old `StreamEditions6529` contract | Replaced by INV-CORE-8 to INV-CORE-10 |
| INV-IND-1 to INV-IND-6 | The old Independent Stream templates | The Independent Stream tokens run the core code: INV-CORE-1 to INV-CORE-10 |

## Properties tested by fuzz and unit tests

These properties have no campaign of their own, or a test outside a campaign checks them more
directly. Fuzz tests (`testFuzz_*`, 256 runs) or unit tests (`test_*`) check them.

### Value conservation and money math

| ID | Property | Test |
| --- | --- | --- |
| PROP-ECO-1 | For 1 to 64 payees whose shares sum to 100,000, entitlements never exceed what the wallet observed and unpaid dust is at most the payee count minus one. | [`SplitMath.t.sol`](../../test/economics/SplitMath.t.sol) `testFuzz_EntitlementsNeverExceedObservedAndDustIsBounded` |
| PROP-ECO-2 | The entitlement equals a full-width `mulDiv(observed, share, 100,000)` for every `observed` up to `type(uint256).max` and is monotonic in `observed`. | `SplitMath.t.sol` `testFuzz_EntitlementMatchesMulDivOverTheFullRange`, `testFuzz_EntitlementIsMonotonic` |
| PROP-ECO-3 | Release timing and order do not change payees' totals, and released plus balance equals everything received. | `SplitMath.t.sol` `testFuzz_ReleaseTimingDoesNotChangeTotals` |
| PROP-ECO-4 | The factory accepts exactly the canonical payee lists. | `SplitMath.t.sol` `testFuzz_ValidationAcceptsExactlyCanonicalLists` |
| PROP-ECO-5 | Escrow credits and flushes conserve value: credits sum to `totalOwed`, which equals the escrow's balance. | [`RevenueEscrow.t.sol`](../../test/economics/RevenueEscrow.t.sol) `testFuzz_CreditsAndFlushesConserve` |
| PROP-ECO-6 | Every payment reaches the wallet or becomes its escrow credit. | [`RevenuePayment.t.sol`](../../test/economics/RevenuePayment.t.sol) `test_PayETHGoesStraightToTheWallet`, `test_PayETHFallsBackToEscrowWhenRefused`, `test_CallerCannotStarveETHPaymentIntoEscrow` |
| PROP-ECO-7 | Signed partial releases never exceed the entitlement. | [`ReleaseVerifier.t.sol`](../../test/economics/ReleaseVerifier.t.sol) `testFuzz_SignedPartialReleasesNeverExceedEntitlement` |
| PROP-ECO-8 | The royalty wallet's shares add up to 100,000. | [`EconomicsResolver.t.sol`](../../test/economics/EconomicsResolver.t.sol) `testFuzz_RoyaltySplitSharesAddUp` |
| PROP-ECO-9 | A predicted wallet address equals the deployed one. | [`SplitFactory.t.sol`](../../test/economics/SplitFactory.t.sol) `testFuzz_PredictionMatchesDeployment` |
| PROP-AUC-1 | A settlement splits the price exactly between seller and network: the seller's part is its share rounded down and the fee is the remainder. | [`EnglishAuction.t.sol`](../../test/sales/auction/EnglishAuction.t.sol) `testFuzz_Settle_TheSellersPartRoundsDown`, `testFuzz_Bid_IncrementRule` |
| PROP-EA-1 | On random books of bids and raises, capped and uncapped, under four margins, the edition auction's live clearing, every bid's outcome and the settlement order equal a brute-force per-unit reference. | [`EditionAuctionDifferential.t.sol`](../../test/integration/EditionAuctionDifferential.t.sol) `testFuzz_Clearing_EqualsTheBruteForceReference`, `test_Differential_ReachesARationedSweepWithDepartures` |
| PROP-EA-2 | The step ladder rises strictly and nests for every allowed steps-per-decade and base price. | [`StepLadder.t.sol`](../../test/interfaces/StepLadder.t.sol) `testFuzz_DecadesAndSteps`, `test_EveryLadderRisesAndNests` |
| PROP-STR-1 | The royalty receiver is the factory's wallet, the amount matches `mulDiv`, and `royaltyInfo` never returns zero for lack of gas. | [`StreamCorePolicyPorted.t.sol`](../../test/integration/StreamCorePolicyPorted.t.sol) `test_Mint_LogsTheFactsThePackageAndTheEconomicsDerive`; [`Editions.t.sol`](../../test/core/Editions.t.sol) `testFuzz_RoyaltyInfo_ExactForAnyPrice`; [`RoyaltyInfoGas.t.sol`](../../test/integration/RoyaltyInfoGas.t.sol) `test_RoyaltyInfo_FitsItsGasBudgetCold`, `test_RoyaltyInfo_RevertsWithTooLittleGasAndNeverAnswersZero` |

For PROP-AUC-1, the remainder is the exact fee rounded up, by less than 1 wei. The bid step is
the `mulDiv` ceiling, and the increment is the larger of the share and the floor. PROP-EA-1
also checks that settling and claiming every bid mints exactly the count and leaves the adapter
empty. It checks that other settlers' skipped, partial and reversed sweeps never block the
keeper or change an outcome.

### Single use, uniqueness and authorization

| ID | Property | Test |
| --- | --- | --- |
| PROP-CUR-1 | An item consumes once, even across packages that list it, uniqueness keys on the declared content hash, and an item outside the package is refused. | [`PackageRegistry.t.sol`](../../test/curation/PackageRegistry.t.sol) `test_consume_revertsDoubleConsume`, `test_consume_itemIsSingleUseAcrossPackages`, `test_consume_contentUniquenessKeysOnContentHash`, `test_consume_revertsItemNotInPackage` |
| PROP-CUR-2 | Merkle proofs verify, a foreign item is rejected, and revoking one move nonce leaves the others untouched. | `PackageRegistry.t.sol` `testFuzz_merkle_proofs`, `testFuzz_merkle_foreignItemRejected`, `testFuzz_revokeMove_bitmapIsolation` |
| PROP-CUR-3 | Only active signers' attestations count, and arbitrary signature bytes are never approved. | [`Eip712CurationVerifier.t.sol`](../../test/curation/Eip712CurationVerifier.t.sol) `testFuzz_isApproved_onlyActiveSignersCount`, `testFuzz_isApproved_neverRevertsOnGarbage` |
| PROP-ED-1 | An edition never mints beyond its creator's cap, and the edition auction's `open` refuses a tampered item. | [`Editions.t.sol`](../../test/core/Editions.t.sol) `testFuzz_Mint_NeverPassesTheMaximum`; [`UniformEditionAuction.t.sol`](../../test/sales/edition/UniformEditionAuction.t.sol) `test_Open_ChecksTheItem`; [`EditionAuction.t.sol`](../../test/integration/EditionAuction.t.sol) `test_EditionAuction_OpenChecksTheMaster` |
| PROP-ENT-1 | The first of many deliveries wins, only the coordinator delivers, an unissued request ID never delivers, and non-VRF items and items outside an approved package are always refused. | [`VrfEntropyFuzz.t.sol`](../../test/entropy/VrfEntropyFuzz.t.sol) `testFuzz_TheFirstDeliveryOfManyRequestsWins`, `testFuzz_OnlyTheCoordinatorMayFulfill`, `testFuzz_UnissuedRequestIdsNeverDeliver`, `testFuzz_NonVrfItemsAreAlwaysRefused`, `testFuzz_OnlyItemsOfAnApprovedPackageCanBeRequested` |
| PROP-GV-8 | Only the network holds a network role, for any account and network role. | [`NetworkAndBrake.t.sol`](../../test/governance/NetworkAndBrake.t.sol) `testFuzz_OnlyTheNetworkHoldsTheNetworkRoles` |
| PROP-GV-2 | A raise-only parameter moves by at most 2× per step and never above its ceiling, for any sequence of raises. | [`BoundedParameter.t.sol`](../../test/governance/BoundedParameter.t.sol) `testFuzz_RaiseMatchesSpecification`, `testFuzz_RaiseSequenceStaysBounded` |
| PROP-GV-3 | Only genesis selectors pass wiring validation. | [`GenesisWiringPorted.t.sol`](../../test/governance/GenesisWiringPorted.t.sol) `testFuzz_OnlyGenesisSelectorsPassValidation`, `test_GenesisSelectorsAreExactlyTheAllowList` |
| PROP-ID-1 | The six value rules hold for any input. | [`WorkRules.t.sol`](../../test/records/WorkRules.t.sol) `testFuzz_SetRoyaltyRate_AnyRateUpToTheCeiling`; [`StreamTerms.t.sol`](../../test/terms/StreamTerms.t.sol) `testFuzz_LowerFeeShare_LowerOnlyNeverAnUndeployedReceiver`; [`IndependentStreamRegistryGovernance.t.sol`](../../test/independent/IndependentStreamRegistryGovernance.t.sol) `testFuzz_LowerFeeShare_NeverRaises`; [`NetworkShare.t.sol`](../../test/economics/NetworkShare.t.sol) `testFuzz_EveryReleasePathPaysTheNetwork`, `testFuzz_AMarkNeverTakesLaterMoney`; [`UniformEditionAuctionWindow.t.sol`](../../test/sales/edition/UniformEditionAuctionWindow.t.sol) `testFuzz_Window_TheCloseIsTheOneOfOneEndPlusFifteenMinutes` |
| PROP-DSP-1 | Any append sequence matches the model, relays round-trip and never replay, and the nonce bitmap tracks exactly the spent nonces. | [`StatementLog.t.sol`](../../test/records/StatementLog.t.sol) `testFuzz_SequenceMatchesModel`, `testFuzz_RelayRoundTripAndReplay`, `testFuzz_NonceBitmapTracksExactlyTheSpentNonces` |
| PROP-HASH-1 | The item hash binds the collection and the shares and does not depend on the chain. | [`StreamHashing.t.sol`](../../test/interfaces/StreamHashing.t.sol) `testFuzz_itemHash_bindsCollection`, `testFuzz_itemHash_bindsShares`, `testFuzz_itemHash_independentOfChain` |
| PROP-STR-2 | Retired: Stream holds no dependencies and no artist registry. | none |
| PROP-STR-3 | `tokenURI` never falls back to another renderer: a finalized work uses its pin, an unfinalized one the RENDERER module, and a fault or shortfall reverts ([AUC-42](../spec/stream-and-auctions.md#rules-and-invariants)). | [`Stream.t.sol`](../../test/core/Stream.t.sol) `test_RendererOf_PinnedThenModuleThenNone`; [`StreamCorePolicyPorted.t.sol`](../../test/integration/StreamCorePolicyPorted.t.sol) `test_RendererOf_AFailingReadFailsClosed`, `test_RendererOf_ShortGasNeverServesAnotherRenderer`; [`StreamHostile.t.sol`](../../test/core/StreamHostile.t.sol) `test_Hostile_AsRenderer` |
| PROP-ECO-10 | A governed vault forwards what it holds only to its destination, which only a governed compare-and-set call changes ([ECO-41](../spec/economics-and-payouts.md#rules-and-invariants)). | [`GovernedVault.t.sol`](../../test/economics/GovernedVault.t.sol) `test_AnyoneForwardsETHToTheDestinationOnly`, `test_SetDestinationIsCompareAndSet`, `test_SetDestinationIsGovernedInTheFundsClass` |

The six value rules of PROP-ID-1, in the order of its tests:

1. A royalty rate up to 100,000 rises or falls with agreement.
2. A fee share only ever falls.
3. An Independent Stream share in force never exceeds the deployed share.
4. Every release path pays the network its share.
5. A mark never takes money that arrived after it.
6. Every edition sale closes 15 minutes after its 1/1.

For PROP-ECO-10, the [genesis policy](roles.md) maps `setDestination` to FUNDS_SETTER on the
network fee vault and to SUCCESSOR_SETTER on the museum vault.

### Content and rendering

| ID | Property | Test |
| --- | --- | --- |
| PROP-CNT-1 | Stored files round-trip, and ranged reads match a reference. | [`ContentStore.t.sol`](../../test/content/ContentStore.t.sol) `testFuzz_RoundTrip`, `testFuzz_Read_MatchesReference` |
| PROP-CNT-2 | The base64 attestation agrees with an oracle on arbitrary bytes and on one injected byte. | [`Base64Attest.t.sol`](../../test/content/Base64Attest.t.sol) `testFuzz_ArbitraryBytesMatchTheOracle`, `testFuzz_Attest_OneInjectedByteMatchesTheOracle` |
| PROP-RND-1 | The JSON scanner agrees with `serde_json`, every accepted record yields JSON every parser reads, and escaping is correct for any valid text, with inert output. | [`JsonScan.t.sol`](../../test/content/renderer/JsonScan.t.sol) `testFuzz_AgreesWithSerdeJson`; [`RendererRecords.t.sol`](../../test/content/renderer/RendererRecords.t.sol) `testFuzz_Record_AcceptedRecordsGiveJsonEveryParserReads`; [`Renderer.t.sol`](../../test/content/renderer/Renderer.t.sol) `testFuzz_Escaping_AnyValidText`; [`JsonEscape.t.sol`](../../test/libraries/JsonEscape.t.sol) `testFuzz_EscapedOutputIsInert` |

### Gas, state growth and the transaction cap

The gas budgets decision, [ADR 0004](../adr/0004-gas-budgets-under-glamsterdam.md#the-table),
holds the measured figures, and the [testing guide](../testing/README.md) holds the gas rules.
Forge measures every figure in Prague gas.

| ID | Property | Test |
| --- | --- | --- |
| PROP-GAS-1 | Every steady-state start row, with and without a bid, costs at most 370,000 Prague gas (`START_BUDGET` in `CoreIntegrationBase.sol`). A start with a bid of a VRF work, which also writes the seed, costs at most 400,000 (`VRF_START_BUDGET`). | [`GasReport.t.sol`](../../test/integration/GasReport.t.sol) `test_Gas_Start_SteadyState`, `test_Gas_StartWithBid_TwoPartyWork`, `test_Gas_Start_VrfWork`, `test_Gas_StartWithBid_VrfWork`, `test_Gas_Start_EditionMaster`, `test_Gas_StartWithBid_ArtistsFirstWork_TwoParty_Vrf_MaxParams`, `test_Gas_Start_FirstWorkInANewCollection`, `test_Gas_Start_FirstWorkEver`, `test_Gas_StartWithBid_FirstBid`, `test_Gas_SaleStarter_Start` |
| PROP-GAS-2 | Every measured operation creates exactly its stated number of new storage slots and accounts. A start row writes at most 8 new slots, bid or no bid (`START_MAX_SLOTS`), and a VRF work's start with a bid at most 9 (`VRF_START_MAX_SLOTS`). | every `test_Gas_*` in `GasReport.t.sol` |
| PROP-GAS-3 | Every other measured operation stays under its Prague test ceiling or regression ceiling. | every `test_Gas_*` in `GasReport.t.sol` |
| PROP-GAS-4 | The harness's cold-account correction is exact (a `start` from a fully cold state equals the corrected figure after warming every account), adds nothing for accounts already cold, and refuses storage it does not cool. | [`GasHarness.t.sol`](../../test/integration/GasHarness.t.sol) `test_GasHarness_TheColdAccountCorrectionIsExact`, `test_GasHarness_NothingIsAddedForAccountsAlreadyCold`, `test_GasHarness_RequireCooledRefusesStorageItDoesNotCool` |
| PROP-GAS-5 | The state-growth counter counts a slot once. It ignores overwrites, zero-to-zero, reverted writes, out-of-gas and `INVALID` frames and transient storage. It counts `CREATE` and ETH sent to a fresh account or an empty precompile as new accounts. | [`StateGrowth.t.sol`](../../test/helpers/StateGrowth.t.sol) (24 tests, among them `test_OneNewSlot`, `test_ZeroToZeroIsNotNew`, `test_WriteInARevertedCallIsNotNew`, `test_WriteInAFrameThatRanOutOfGasIsNotNew`, `test_WriteInAFrameThatHitInvalidIsNotNew`, `test_TransientStorageIsNeverASlot`, `test_CreateIsANewAccountWithItsSlots`, `test_EthToAnEmptyPrecompileIsANewAccount`) |
| PROP-GAS-6 | With every record, media and locator cap filled on the real stack, Stream's `tokenURI` and Editions' `uri` cost at most 8,000,000 Prague gas (`TOKEN_URI_BUDGET`) and create no state. | [`TokenUriBudget.t.sol`](../../test/integration/TokenUriBudget.t.sol) `test_Budget_*`; `GasReport.t.sol` `test_Gas_TokenURIBySize`; [`RendererGas.t.sol`](../../test/content/renderer/RendererGas.t.sol) `RendererGasTest`, `RendererGasBudgetTest` |
| PROP-GAS-7 | Worst-case bounded inputs fit the EIP-7825 cap of 16,777,216 gas, in Prague gas: claim batches, the largest payee list, `IMintPolicy.authorize`, `registerPackage`, manifest registration and attestation at `MAX_CHUNKS`, genesis `configure`, a work's own calls and both auctions' `settle`. | [`GasCap.t.sol`](../../test/economics/GasCap.t.sol) `test_WorstCaseAtomicClaimBatchFitsTheCap`, `test_WorstCaseAtomicSignedBatchFitsTheCap`, `test_MaximumWalletDeploymentFitsTheCap`; [`PackageRegistryGas.t.sol`](../../test/curation/PackageRegistryGas.t.sol) `test_txCap_consumeWorstCase`, `test_txCap_registerPackageMaxSignature`; `ContentStore.t.sol` `test_RegisterManifest_OneCallOf512FitsTheTransactionGasCap`; `Base64Attest.t.sol` `test_Attest_AtMaxChunksEveryCallFitsTheTransactionGasCap`; [`GenesisConfig.t.sol`](../../test/governance/GenesisConfig.t.sol) `test_GenesisConfig_ConfigureFitsTheTransactionCap`; [`GenesisPorted.t.sol`](../../test/integration/GenesisPorted.t.sol) `test_GenesisConfigureFitsTheTransactionCap`, `test_MaximumWiringFitsTheTransactionCap`; [`WorkGasCap.t.sol`](../../test/records/WorkGasCap.t.sol) `test_txCap_*`; [`UniformEditionAuctionGasCap.t.sol`](../../test/sales/edition/UniformEditionAuctionGasCap.t.sol) `test_txCap_everySettleCallOfTheWidestSale`; [`EnglishAuctionGasCap.t.sol`](../../test/sales/auction/EnglishAuctionGasCap.t.sol) `test_txCap_settleWithEveryFallback` |
| PROP-GAS-8 | The VRF callback creates no storage slot. `MIN_CALLBACK_GAS` is 100,000 gas, and the callback, repriced as ADR 0004 models Glamsterdam, uses at most half of it. | [`VrfEntropyModule.t.sol`](../../test/entropy/VrfEntropyModule.t.sol) `test_Callback_UsesUnderHalfTheFloorUnderGlamsterdam` |

The steady-state start rows of PROP-GAS-1 are one and two parties, a VRF work, an edition
master, an artist's first work and the first work in a new collection. The deployment's first
start ever, the auction's first bid and `SaleStarter.start` have regression ceilings of their
own (`FIRST_START_CEILING`, `FIRST_BID_CEILING` and `STARTER_CEILING` in `GasReport.t.sol`).

The tests of PROP-GAS-7 count intrinsic and calldata gas, with the EIP-7623 calldata floor.
`test_txCap_consumeWorstCase` measures `IMintPolicy.authorize` on the package registry, the
call that consumes an item.

`WorkGasCap.t.sol` has six tests of a work's own calls. `IStream.mint` and `IEditions.create`
have no loop. The other four run with every bound the contracts set on their input reached at
once:

- `IWorkFacts.open` with 32 media files, 16 parties and payees and a 64-byte license ID;
- `IWorkRules.relicense` with 16 consents and a license text of 16 full chunks;
- `IWorkDelivery.addLocator` with a 66-byte `ipfs://` URI, the longest the delivery contract
  accepts, as a file's sixteenth locator;
- `ILocators.preferredLocator` over a file's 16 locators.

`UniformEditionAuctionGasCap.t.sol` checks every `settle` call of one sale. The sale has 512
steps that each hold a bid, 2^32 - 1 units bid and a cap one unit lower. It has 400 departures
from the clearing step and a payout gas limit of 3,000,000. `EnglishAuctionGasCap.t.sol` checks one `settle` in which both
payouts and the delivery fail. In both, the seller's wallet and the fee recipient burn all the
gas they are given.

These three files measure each call in forge with the storage of the fixture's contracts
cooled. `vm.cool` cools storage and leaves a touched account warm. Each figure therefore adds
2,500 gas, the EIP-2929 difference between a cold and a warm account, for each account the
test names. `WorkGasCap.t.sol` names its 11 fixture contracts and 16 party wallets. The edition
test names eight contracts and two payout wallets, and the English test names nine accounts.
The tests price any other account as the test left it. The parties in
`WorkGasCap.t.sol` sign with keys: the contracts set no bound on the signature check of an
ERC-1271 wallet.

`test_ALargeWorkIsAttestedInPiecesThenMarkedComplete` in
`SyncOnChainResumePorted.t.sol` checks that `syncOnChain` of a large work completes in calls
that each use under 30% of the cap.

## Gaps

The tests do not cover these items in full. Where a campaign or a test covers part of an item,
the item names it. The [testing guide](../testing/README.md) reports coverage, mutation testing
and the Halmos proofs.

- Invariants with no stateful campaign of their own. Each has a table row that names the
  unit, fuzz, replay or integration tests and Halmos proofs that check it on scripted
  scenarios, and a list under the table says what those tests leave out:
  - the core's log replay, settings and hostile modules (INV-CORE-7, INV-CORE-14 to
    INV-CORE-16). Campaigns cover INV-CORE-14 and INV-CORE-15 in part;
  - the work powers, an arbitrary mint policy, what each event fixes in a work, and delivery
    contracts (INV-STR-12 to INV-STR-15, INV-STR-17, INV-STR-18, INV-WD-1 to INV-WD-4);
  - the English auction's invariants INV-AUC-2 to INV-AUC-6 and INV-AUC-8 to INV-AUC-12,
    except its balance, the age of its credits and what the deployed-stack campaigns check;
  - Independent Stream sales (INV-FSA-2 to INV-FSA-5).
- Invariants checked on modeled sales only. A bounded campaign checks INV-AUC-7 and
  INV-AUC-13 with one way of refusing settlement, bidders that receive their own purchases
  and no transfer after delivery ([English auction](#english-auction)). No test checks
  either for every token, every recipient or a later transfer.
- Edition sales outside the curated stack. The edition campaign runs the curated pair. An
  Independent Stream pair's edition auction, a sale whose 1/1 is offered again and the expiry
  of an edition credit have unit and integration tests only.
- Money past the auctions. No campaign follows a settlement's proceeds from an auction through
  the split vaults, the escrow and the governed vaults to the payees. The English auction
  campaign's seller and fee recipient are plain addresses, and it checks only the auction's
  balance and the age of its credits (INV-AUC-1, INV-AUC-14). The completion campaign reads
  the bidders' balances and credits, and nothing of the seller's or the network's receipts
  (INV-AUC-7, INV-AUC-13). The lifecycle campaign counts a settled bid as paid out and does not
  read who received it (INV-LIF-8). The edition campaign's
  `settle` action checks that the network's fee vault received exactly the fee of each edition
  settlement, and reads nothing of the seller's part. The economics campaign (INV-ECO-1 to
  INV-ECO-14) runs the ledger, vaults and escrow with a payment harness in place of the sales.
  Integration tests follow the proceeds of single scripted sales to the payees:
  `test_CuratedSale_StartBidAntiSnipeSettleAndRelease`,
  `test_IndependentEditionSale_BidsClearCopiesAreClaimedAndEveryWeiIsAccounted` and
  `test_Escrow_ARefusedSellerPayoutIsEscrowedThenFlushedAndReleased`.
- Hostile modules. The Stream, Editions and WorkFacts campaigns run the real permanent
  contracts with stand-in modules. The notes on INV-CORE-16 list the hostile calls those
  stand-ins make. The deployed-stack campaigns run the genesis modules with a stand-in second
  minter and renderer, and none of those is hostile.
- Execution-delay changes of a curation signer, which leave the signer inactive with its
  epoch unchanged. Only unit tests cover them.
- `DependencyRegistry` and `Renderer`, which have fuzz and unit tests only (PROP-RND-1). The
  content store has its campaign (INV-CNT-1 to INV-CNT-4).
- `ConsolidationAdapter` against the chain's own delegation contract. Every test that
  `forge test` and the pull-request checks run uses a mock of it. The fork suite
  [`DelegationFork.t.sol`](../../test/fork/DelegationFork.t.sol) reads the 6529 delegation
  contract of a forked chain through the deployed `ConsolidationAdapter` and `Accounts`. It
  checks the contract's code hash, which registrations count as a consolidation, and that a
  revocation ends one. It checks the bound on the read, that the mock answers as the contract
  does, and that a consolidated wallet acts for an artist's account. The mainnet suite needs
  `FORK_MAINNET_RPC` and the Sepolia suite needs `FORK_SEPOLIA_RPC`. A suite whose variable is
  not set is skipped.
- Deployment and readback (`DeployCore`, `VerifyCore`). The integration base
  (`CoreIntegrationBase.sol`) deploys with `DeployCore` and reads the deployment back with
  `VerifyCore` before any test runs, and `test/deploy/` holds the unit tests of both. None of
  those runs the deploy script against a chain's own accounts. The fork suite
  [`DeploySimulationFork.t.sol`](../../test/fork/DeploySimulationFork.t.sol) runs
  `script/DeployCore.s.sol` on a Sepolia fork with the public inputs of Sepolia r5. The run
  covers the guards, `deploy`, `install` and the read-back. The test then accepts the network
  by a prank of r5's Safe and reads the governance configuration back. It needs
  `FORK_SEPOLIA_RPC` and is skipped without it.
- Fork suites in pull requests. Every suite in [`test/fork/`](../../test/fork/README.md)
  skips in `setUp` unless its RPC variable is set. The pull-request checks set none, so a
  pull request that passes them has run no fork test. The nightly workflow's fork job sets the
  variables.
- Worst-case gas of a transaction on a chain. The tests of
  [PROP-GAS-7](#gas-state-growth-and-the-transaction-cap) measure in forge, and three of the
  files add a fixed surcharge for cold accounts in place of a cold transaction. No test bounds
  the signature check of a party's ERC-1271 wallet.
