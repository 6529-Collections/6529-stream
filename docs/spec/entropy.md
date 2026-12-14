# Entropy (optional VRF seeds)

A seeded 1/1 gets its [seed](../glossary.md#seed) from the artist, in the package, or from a draw
of Chainlink's verifiable random function ([VRF](../glossary.md#vrf)) v2.5, delivered before the
work's auction can start. `VrfEntropyModule` makes the draw. Each request asks for one random
word. The module stores the first delivery for a content hash as the seed, never overwrites it,
and answers `isDelivered` and `seedOf`.

The module is **replaceable**: the network points the mint policy at another module with
`PackageRegistry.setEntropyModule` (`SUCCESSOR_SETTER`, 7 days). The mint policy reads the
delivered seed at mint, and the token stores that seed (`Work.seed`). No function of the token
changes a stored seed, so replacing the module changes no existing work's seed. A work not yet
minted is not covered. The mint policy reads its seed from the module installed when its sale
starts (`PackageRegistry._seed`), so it no longer reads a seed that the replaced module delivered
([LIM-ENT-7](../audit/known-limitations.md#entropy)).

The module names one package registry, fixed at deployment (`packageRegistry`), and its request
gate asks that registry and no other. The module does not follow a replacement of the mint
policy. A new mint policy therefore comes with an entropy module deployed for it (ENT-23).

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`VrfEntropyModule`](../../src/entropy/VrfEntropyModule.sol) ([`IEntropyModule`](../../src/interfaces/IEntropyModule.sol)) | module | Takes gated seed requests, links items to draws, stores deliveries, and answers `isDelivered`, `seedOf` and `requestOf`. Takes paid Independent Stream requests through the VRF wrapper. The network governs its configuration, coordinator and wrapper. |
| [`IVRFCoordinatorV2Plus`](../../src/entropy/IVRFCoordinatorV2Plus.sol), [`IVRFV2PlusWrapper`](../../src/entropy/IVRFV2PlusWrapper.sol) | interfaces | The Chainlink functions the module calls, declared locally (no Chainlink dependency). |
| [`PackageRegistry`](../../src/curation/PackageRegistry.sol) | module | Answers the request gate (root approved, content consumed); at mint refuses a VRF item whose seed is not delivered and states the seed in the mint facts. |
| [`Stream6529`](../../src/core/Stream6529.sol) | permanent | Stores each work's seed at mint (`workOf(id).seed`). It makes no call to the module: the mint policy states the seed in the mint facts, and the sale contract passes them to `mint`. |

## Concepts

| [Seed policy](../glossary.md#seed-policy) | `seed` in the package | Source of the seed |
| --- | --- | --- |
| `NONE` | zero | No seed. |
| `ARTIST` | nonzero, chosen by the artist | The package (CUR-9). |
| `VRF` | zero | `VrfEntropyModule`, drawn before the start. |

The module makes one draw per content hash. Reads are keyed by item hash, through a link that
`requestSeed` records (`SeedLinked`). Every approved item that carries the same work reads the same
seed once it is linked: an item of a revised package, for example, or the rightful artist's item
after a content release. An item never linked reads as undelivered. An item that joins a delivered
draw only links, and `requestSeed` returns zero. So does an item that joins a pending draw while the
draw's backoff wait is running. Once that wait has passed, the joining call also repeats the
request, as any caller's would.

### The request gate

Each request spends subscription funds, so `requestSeed(item, packageRoot, proof)` accepts only a
curated item that needs a seed. Anyone can call it, and it takes no fee. The module checks four
conditions on every call, and a call that fails one reverts with `NotRequestable(itemHash)`:

1. `item.seedPolicy` is `VRF` and `item.contentHash` is nonzero (the module hashes the item
   itself);
2. the root is `APPROVED` in the package registry the module was deployed with, so
   `revokePackage` in that registry stops requests at once;
3. the proof has at most 32 hashes and places the item under the root;
4. no item has consumed the content.

One exception requests nothing: the item that consumed the content (`consumedItemOf`) can still
link to the content's delivered seed (ENT-19).

### First delivery wins

Chainlink VRF v2.5 does not expire a pending request on-chain, and a repeat never invalidates an
earlier one. Any outstanding request of the current coordinator can therefore deliver until the seed
is set. A delivery that arrives after that returns without reverting and changes nothing. While
several requests are outstanding, whoever can withhold or order their deliveries chooses which word
becomes the seed ([LIM-ENT-1](../audit/known-limitations.md#entropy)). The backoff bounds how many
requests there are.

### The seed is public before the start

A delivered seed is public before the work is minted, and nothing binds the work's makers to start
it. On 6529 Stream a start needs every party's acceptance of the package and the lead artist's
signed move, which the lead artist can revoke before it is used
([CUR-6, CUR-10, CUR-11](curation.md#rules-and-invariants)). So the makers choose whether a work
with that seed starts. The seed of that content stays as delivered (ENT-4).

An Independent Stream draw is keyed by the contract and the content hash, and needs no approved
item. An artist who has read a seed can therefore request another under a different content hash.
Independent Stream requests are off at launch
([LIM-ENT-8](../audit/known-limitations.md#entropy)). No test draws twice for one contract under
two content hashes.

On an Independent Stream contract, the `VRF` seed policy therefore says that the work's seed is a
word the wrapper delivered for that contract and content hash
([IND-72](independent-stream.md#rules-and-invariants)). It does not say that the artist drew only
once. The module emits `IndependentSeedRequested`, with the contract and the content hash, for
each request it records as pending, so a reader can look there for other content hashes drawn for
the same contract.

### Retry delay

`retryDelay` (immutable, 3 to 30 days) is the base of an exponential backoff. The module accepts the
k-th repeat for an undelivered content once `retryDelay * 2^(k-1)` has passed since the previous
request, with the wait capped at `MAX_RETRY_DELAY` (30 days). Once the capped wait has passed, it
accepts a repeat from any caller, provided the request gate still passes. At a 3-day base the
repeats fall no earlier than days 3, 9, 21 and 45 after the first request, then at least 30 days
apart, which gives at most 15 requests in a year. The count belongs to the content and to the
coordinator's tenure: after `setCoordinator`, the module accepts the first request to the new
coordinator at once.

### Independent Stream seeds (requester pays)

`requestIndependentSeed(token, item)` draws the seed of a VRF work of an Independent Stream
contract, and the caller pays for it. The module reads two modules from `StreamDirectory6529`
(`moduleOf`). The Independent Stream module (slot `INDEPENDENT_STREAM`) must list the contract
active. The caller must be a wallet of the contract's artist in the accounts module (slot
`ACCOUNTS`, `IAccounts.isWallet`). The caller pays at least the price the Chainlink VRF v2.5
wrapper quotes. The module reads the quote in the same call, forwards exactly that amount to the
wrapper, and returns anything paid above it to the caller as its last step. A caller that refuses
the return makes the whole call revert. The request spends nothing from the network's
subscription. The draw is keyed by `keccak256(abi.encode(token, contentHash))`, apart from curated
draws.

<a id="coordinator-change"></a>

## Flows

1. Anyone calls `requestSeed` for an approved VRF item.
2. The coordinator calls `rawFulfillRandomWords`. The first delivery stores the seed and emits
   `SeedDelivered` with the content hash.
3. To start the work, the sale contract calls `authorize` on the mint policy, which refuses an
   undelivered VRF item and states `seedOfContent(contentHash)` in the mint facts.
4. If nothing arrives, anyone repeats the request once the backoff wait has passed.
5. To change the coordinator, the network calls `setCoordinator` (`SUCCESSOR_SETTER`, 7 days),
   compare-and-set with a pinned code hash. Request IDs are scoped to their coordinator, so the old
   coordinator's requests can no longer deliver, and anyone can request each pending content again
   at once. If the network later restores an earlier coordinator, that coordinator's earlier
   requests can deliver again.
6. If Chainlink lowers its maximum callback gas, the network follows it with
   `lowerCallbackGasLimit` (`SUCCESSOR_SETTER`, 7 days).
7. To replace the mint policy, the network deploys an entropy module for the new policy and names
   it there with `setEntropyModule` (ENT-23).
   [Replacing a module](../operations/replacing-modules.md#mint-policy-packageregistry) gives the
   steps.

## Rules and invariants

| ID | Rule | Enforced in | Tested by |
| --- | --- | --- | --- |
| ENT-1 | Every call of `requestSeed` needs a `VRF` item with a nonzero content hash, placed by a proof of at most 32 hashes under an `APPROVED` root, whose content is unconsumed. ENT-19 is the one exception. | `VrfEntropyModule.requestSeed` | `test_Gate_RejectsAnUnknownOrRevokedPackage`, `test_Gate_RejectsAnItemThatIsNotInThePackage`, `test_Gate_ThePolicyCannotBeFlippedToVrf`, `test_Gate_RejectsAConsumedItem`, `test_Gate_RejectsAnItemWithoutAContentHash`, `test_Gate_RevocationStopsARepeatButNotTheReads`, `testFuzz_OnlyItemsOfAnApprovedPackageCanBeRequested`, `testFuzz_NonVrfItemsAreAlwaysRefused` |
| ENT-2 | One draw per content hash: every linked item carrying the content reads the same seed. Joining a delivered draw, or a pending one whose backoff wait is running, asks the coordinator nothing. | `VrfEntropyModule.requestSeed` | `test_Content_ASecondItemJoinsTheDeliveredDrawWithoutARequest`, `test_Content_ASecondItemJoinsAPendingDrawAndSharesItsClock`, `invariant_ItemsThatShareContentReadOneSeed` |
| ENT-3 | An item never linked reads as undelivered; `seedOf` reverts until delivery. | `VrfEntropyModule.isDelivered`, `seedOf` | `test_Content_AnUnlinkedItemReadsAsUndelivered`, `test_SeedOf_RevertsBeforeDelivery` |
| ENT-4 | The first delivery sets the seed, whichever outstanding request it answers, and nothing changes it afterwards. A later delivery for the content is a no-op that does not revert. No request is accepted after delivery. | `VrfEntropyModule.rawFulfillRandomWords`, `requestSeed` | `test_Fulfill_TheFirstDeliveryWinsInEitherOrder`, `test_Fulfill_ADoubleFulfilIsANoOp`, `test_NoRequestAfterDelivery`, `test_Repeat_TheFirstDeliveryStillWinsUnderTheBackoff`, `testFuzz_TheFirstDeliveryOfManyRequestsWins`, `testFuzz_SeedIsTheDeliveredWord`, `invariant_AtMostOneSeedPerItemAndItNeverChanges` |
| ENT-5 | The k-th repeat waits `retryDelay * 2^(k-1)`, capped at 30 days, for any caller, and is then accepted whenever the gate of ENT-1 passes. The count restarts with each coordinator. A repeat never invalidates an earlier request. | `VrfEntropyModule.requestSeed` | `test_Repeat_BeforeTheTimeoutReverts`, `test_Repeat_AfterTheTimeoutIsOpenToAnyone`, `test_Repeat_TheWaitDoublesForTheFirstFourRepeats`, `test_Repeat_TheWaitIsCappedAtTheMaximumRetryDelay`, `test_Repeat_ARepeatIsAlwaysEventuallyAccepted`, `testFuzz_Repeat_IsAcceptedOnceTheCappedWaitHasPassed`, `test_Repeat_NoCallerRepeatsBeforeTheCurrentWait`, `test_Repeat_ACoordinatorSwapRestartsTheBackoff`, `test_Repeat_WithoutASwapTheScheduleIsUnchanged`, `test_Repeat_ARestoredCoordinatorsEarlierRequestsMayDeliverAgain`, `test_Repeat_TheBoundHoldsPerCoordinatorTenure`, `test_Repeat_AtMostFifteenRequestsInAYearAtAThreeDayBase`, `test_Repeat_CreatesOnlyTheRequestRecord`, `test_Fulfill_AnEarlierRequestStillDeliversAfterARepeat`, `test_Fulfill_ARepeatCannotDiscardAPendingDelivery`, `test_Repeat_UsesTheCurrentConfiguration`, `testFuzz_RetryWindow`, `invariant_TheCurrentRequestIsTheLastIssued`, `invariant_TheBackoffBoundsTheRequestsOfAContent` |
| ENT-6 | Only the current coordinator, or the current wrapper for an Independent Stream request, delivers, and only a request it issued to this module. A delivery for a content with no seed yet must carry exactly one word. | `VrfEntropyModule.rawFulfillRandomWords` | `test_Fulfill_OnlyTheCoordinatorMay`, `test_Fulfill_AnUnissuedRequestIdReverts`, `test_Fulfill_ExactlyOneWordIsRequired`, `test_Fulfill_AMalformedDeliveryRevertsAndTheItemStaysUndelivered`, `testFuzz_OnlyTheCoordinatorMayFulfill`, `testFuzz_RequestIdsRouteToTheirOwnItems` |
| ENT-7 | The coordinator's pinned code hash is checked at install, at every request and at every delivery. | `Dependency.checkPinned`, `checkUnchanged` | `test_Constructor_PinsTheCoordinatorCodeHash`, `test_Pin_ACoordinatorWhoseCodeChangedIsRefused`, `test_SetCoordinator_PinsTheCodeHash` |
| ENT-8 | Request IDs are scoped to their coordinator. After a swap the old coordinator's requests cannot deliver, the new coordinator cannot deliver them, and delivered seeds stay. A coordinator restored later can deliver its earlier requests again. | `VrfEntropyModule.rawFulfillRandomWords` | `test_SetCoordinator_OldCoordinatorCanNoLongerDeliver`, `test_SetCoordinator_OrphanedRequestIsRerequestedThroughTheNewOne`, `test_SetCoordinator_RequestIdsAreScopedToTheirCoordinator`, `test_SetCoordinator_DeliveredSeedsSurviveTheSwap`, `test_Repeat_RequestIdsDoNotMixAcrossCoordinators` |
| ENT-9 | `setCoordinator` is compare-and-set and never a no-op. It refuses a coordinator that has no code, is an EIP-7702 delegated account, is the wrapper, or lacks the pinned code hash. | `VrfEntropyModule.setCoordinator`; genesis role map | `test_SetCoordinator_NeedsTheSuccessorClassRole`, `test_SetCoordinator_RejectsStaleAndCodelessValues`, `test_SetCoordinator_ASwapToTheCurrentCoordinatorIsRefused`, `test_SetCoordinatorIsInTheSuccessorClass`, `test_TheNetworkCancelsAPendingCoordinatorSwap` |
| ENT-10 | `setConfig` is compare-and-set on the whole configuration, within bounds; the callback gas limit only rises, at most doubling per step, never above 2,500,000. | `VrfEntropyModule.setConfig`; `BoundedParameter.raise` | `test_SetConfig_NeedsTheStandardClassRole`, `test_SetConfig_StaleExpectedValueReverts`, `test_SetConfig_GasLimitCanOnlyBeRaised`, `test_SetConfig_GasLimitAtMostDoublesPerStep`, `testFuzz_SetConfig_GasLimitRule`, `test_SetConfig_ScheduledThroughTheManagerAndStaleOperationsRevert`, `test_SetConfigIsInTheStandardClass` |
| ENT-11 | `lowerCallbackGasLimit` is compare-and-set, strictly lower, never below 100,000. | `VrfEntropyModule.lowerCallbackGasLimit` | `test_ALoweredCoordinatorMaximumIsFollowedInTheSuccessorClass`, `test_ALoweringStaysAboveTheFloorAndBelowTheCurrentLimit`, `test_OnlyTheSettersCanCallTheGovernedFunctions` |
| ENT-12 | A `VRF` work starts only once the seed of its item's content is delivered; the mint policy checks it and states the seed in the mint facts. | `PackageRegistry._seed` | `test_facts_vrfSeedOnlyOnceDelivered`, `test_VrfWork_SeedRequestedDeliveredThenStartedStoredAndRendered` |
| ENT-13 | The callback creates no storage slot and its cost stays at most half the 100,000 floor under Glamsterdam pricing. | `VrfEntropyModule.rawFulfillRandomWords` | `test_Callback_CreatesNoStorageSlot`, `test_Callback_UsesUnderHalfTheFloorUnderGlamsterdam`, `test_Callback_GasStaysUnderTheConfiguredLimit` |
| ENT-14 | A reentrant call during a request cannot deliver the new request or overwrite a seed delivered meanwhile. | `VrfEntropyModule.requestSeed` | `test_Request_ReentrancyFromTheCoordinatorFindsNothingToUse`, `test_Repeat_AnEarlierRequestDeliveredDuringTheRepeatIsNotOverwritten` |
| ENT-15 | A coordinator's request ID must be nonzero and unused; a failing coordinator leaves no state. | `VrfEntropyModule.requestSeed` | `test_Request_RejectsAZeroRequestId`, `test_Request_RejectsADuplicateRequestId`, `test_Request_CoordinatorFailureLeavesNoState` |
| ENT-16 | Installation checks: `retryDelay` within 3 to 30 days; a valid configuration; the registry has code, is not delegated, answers ERC-165 for `IPackageRegistry` and has its pinned code hash. | `VrfEntropyModule` constructor | `test_Constructor_RejectsBadRetryDelay`, `test_Constructor_TheMinimumRetryDelayIsThreeDays`, `test_Constructor_RejectsARegistryWithoutErc165Support`, `test_Constructor_PinsTheRegistryCodeHash`, `test_Constructor_RejectsADelegatedRegistry` |
| ENT-17 | Anyone can request a curated seed, and `requestSeed` is not payable. Only `requestIndependentSeed` takes a payment (ENT-20). | `VrfEntropyModule` | `test_AnyoneMayRequestASeedUnderTheRealManager`, `test_NothingIsPayable`, `test_Request_NoRoleIsNeeded`, `test_Request_IsNonPayable` |
| ENT-18 | A work's seed is stored in the token at mint and never changes; replacing the entropy module changes no existing work's seed. | `Stream6529.mint` (inherited from `StreamBase`) | `test_Mint_StoresFactsAndCountsSerial` |
| ENT-19 | Once a content is consumed, `requestSeed` reverts with `NotRequestable` for every item but one. The consuming item, if it is a `VRF` item and not yet linked, links to the delivered seed with no proof check, package check or request. | `VrfEntropyModule.requestSeed` | `test_Content_TheConsumingItemLinksToTheDeliveredSeedAfterConsumption`, `test_Gate_AfterConsumptionNoDrawIsRequested`, `test_Gate_AfterConsumptionOnlyTheConsumingItemLinksToItsOwnContent`, `test_Gate_RejectsAConsumedItem` |
| ENT-20 | `requestIndependentSeed` accepts only a `VRF` item with a nonzero content hash, for a contract the Independent Stream module lists active, from a wallet of its artist, with a wrapper set. The payment follows [Independent Stream seeds](#independent-stream-seeds-requester-pays). | `VrfEntropyModule.requestIndependentSeed` | `test_RequestIndependentSeed_AnArtistWalletPaysTheQuoteAndTheWrapperDelivers`, `test_RequestIndependentSeed_ForwardsTheQuoteAndReturnsTheRest`, `test_RequestIndependentSeed_ACallerThatRefusesTheReturnIsRefused`, `test_RequestIndependentSeed_RefusesLessThanTheQuote`, `test_RequestIndependentSeed_RefusesWithoutAProviderOrAVrfItemWithContent`, `test_RequestIndependentSeed_RefusesAnEmptySlotAnUnservedContractAndAStranger` |
| ENT-21 | An Independent Stream request never touches the network's subscription; only the wrapper that issued it delivers it. | `VrfEntropyModule.requestIndependentSeed`, `rawFulfillRandomWords` | `test_RequestIndependentSeed_AnArtistWalletPaysTheQuoteAndTheWrapperDelivers`, `test_Fulfill_TheProviderAloneDeliversItsRequests`, `test_Fulfill_ACuratedDrawNeverFillsAnIndependentSeed` |
| ENT-22 | `setWrapper` is compare-and-set and never a no-op. A nonzero wrapper must have code, no delegation and the pinned code hash, checked again at every request and delivery, and must not be the coordinator. Zero turns Independent Stream requests off. | `VrfEntropyModule.setWrapper` | `test_SetWrapper_IsGovernedCompareAndSetAndPinned`, `test_SetWrapper_RefusesADelegatedAccount`, `test_SetWrapper_RefusesAnAccountWithoutCode`, `test_RequestIndependentSeed_RefusesAProviderWhoseCodeChanged`, `test_SetWrapper_ZeroTurnsPaidDrawsOff` |
| ENT-23 | The request gate asks only the package registry the module was deployed with. A root approved only in a later mint policy is refused, and a root revoked only there still requests. | `VrfEntropyModule._requestable` (`packageRegistry` is immutable); before a replacement, `CheckReplacement.entropyModule` | `test_ReplacementCheck_AnEntropyModuleAsksOnlyThePolicyItWasDeployedWith`, `test_ReplacementCheck_AMintPolicyMustNameAnEntropyModule`, `test_ReplacementCheck_AMintPolicysEntropyModuleMustAskThatPolicy`, `test_ReplacementCheck_AVrfWorkStartsUnderANewPolicyAndItsEntropyModule` |

## Events

Signatures and topic0 are under
[VrfEntropyModule](../integrators/events-and-indexing.md#vrfentropymodule). `SeedDelivered` carries
the content hash of a curated draw: map items to it through `SeedLinked`. For an Independent Stream
draw it carries the draw's key, `keccak256(abi.encode(token, contentHash))`, which
`IndependentSeedRequested` emits with the token and the content hash.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| The oracle does not deliver (outage, unfunded subscription). | The work cannot start; nothing is in custody. | Fund the subscription; anyone repeats the request after the backoff wait. |
| Code at the coordinator's address changed. | Requests and deliveries revert (`DependencyCodeChanged`). | `setCoordinator` to a reviewed coordinator. |
| Chainlink lowers the coordinator's maximum callback gas below the configured limit. | Every request reverts at the coordinator. | `lowerCallbackGasLimit`, never below 100,000. |
| A hostile approved package requests many draws. | One draw per content plus repeats, until the root is revoked. | The network revokes the root. The subscription's balance is all the draws can spend ([LIM-ENT-2](../audit/known-limitations.md#entropy)). |
| A new mint policy names the entropy module of the policy it replaced. | A root approved only in the new policy gets no seed, so its `VRF` works do not start. A root revoked only there still requests. | `setEntropyModule` on the new policy, to a module deployed for it. `script/CheckReplacement.s.sol` refuses the policy before the switch (ENT-23). |

Use a dedicated subscription with this module as its only consumer. Its balance is the amount at
risk: a hostile approved package can spend it until the network revokes the root. As an example of
scale, the Sepolia subscription created for the r5 instance on 22 November 2026 was funded with
0.02 ETH and topped up with 0.3 ETH. Its first request stayed pending until the top-up. The
[deployment record](https://github.com/6529-Collections/6529-stream/blob/2b00cc53c05249080a05d7c9daf72530d9befdc1/deployments/11155111/README.md#sepolia-r5-22-november-2026-current)
gives the transactions. Keep a
subscription the module no longer uses funded until its pending requests deliver
([LIM-ENT-3](../audit/known-limitations.md#entropy)).

## Parameters and limits

| Parameter | Value | Source |
| --- | --- | --- |
| Callback gas limit | 100,000 to 2,500,000; raised at most 2x per `setConfig` | `MIN_CALLBACK_GAS`, `MAX_CALLBACK_GAS`, `BoundedParameter.raise` |
| Confirmations | 3 to 200 | `MIN_CONFIRMATIONS`, `MAX_CONFIRMATIONS` |
| `retryDelay` (immutable) | 3 to 30 days | `MIN_RETRY_DELAY`, `MAX_RETRY_DELAY` |
| Proof length | at most 32 hashes | `MAX_PROOF_LENGTH` |
| Deploy defaults | callback gas 200,000, 3 confirmations, `retryDelay` 3 days. No module is deployed when `VRF_COORDINATOR` is unset. | [`script/ScriptIO.sol`](../../script/ScriptIO.sol), [runbook](../../script/README.md) |

## References

- Code: [`src/entropy/README.md`](../../src/entropy/README.md).
- ADRs: [ADR 0001 §9](../adr/0001-v1-scope.md#9-seeded-and-generative-11s),
  [ADR 0003](../adr/0003-build-time-decisions.md#sales-and-auctions-amends-adr-0001-5-6-and-9).
- Tests: [`test/entropy/`](../../test/entropy/); how to run them: [testing](../testing/README.md).
- Related: [curation](curation.md), [stream and auctions](stream-and-auctions.md),
  [Independent Stream](independent-stream.md).
