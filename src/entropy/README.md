# entropy

`VrfEntropyModule` is the optional VRF module of 6529 Stream. It holds one Chainlink VRF v2.5
random word per work, keyed by the work's content hash, and the word must be delivered before
the work's auction can start. An item opts in with seed policy `VRF`. An item with an
artist-chosen seed carries the seed in its package and never reaches this module.

For a VRF work in an Independent Stream contract, the requester pays for the seed, and the
draw is keyed by the contract and the content hash (`requestIndependentSeed`, `ENT-20` to
`ENT-22`). `ENT-*` IDs name rules in [Entropy](../../docs/spec/entropy.md).

## Files

| File | What it is |
| --- | --- |
| `VrfEntropyModule.sol` | The module. It implements [`IEntropyModule`](../interfaces/IEntropyModule.sol). |
| `IVRFCoordinatorV2Plus.sol` | The one coordinator function the module calls, `requestRandomWords`, declared locally. |
| `IVRFV2PlusWrapper.sol` | The two functions of the VRF v2.5 wrapper that the module calls for an Independent Stream seed: the native quote and the paid request. |

The repository has no Chainlink dependency, which is why the two Chainlink interfaces are
declared here.

## Entry points

| Caller | Calls | Rules |
| --- | --- | --- |
| Anyone | `requestSeed(item, packageRoot, proof)` | `ENT-1`, `ENT-2`, `ENT-5`, `ENT-14`, `ENT-15`, `ENT-17`, `ENT-19` |
| A wallet of a listed Independent Stream contract's artist | `requestIndependentSeed{value}(token, item)` | `ENT-20`, `ENT-21` |
| The current coordinator, or the wrapper for its own requests | `rawFulfillRandomWords(requestId, randomWords)` | `ENT-4`, `ENT-6` to `ENT-8`, `ENT-13` |
| `PackageRegistry.authorize`, inside the auction's `start` | `isDeliveredContent(contentHash)`, `seedOfContent(contentHash)` | `ENT-12` |
| `IndependentStreamRegistry`, when it authorizes a mint | `independentSeedOf(token, contentHash)` | `IND-72` in [Independent Stream](../../docs/spec/independent-stream.md) |
| Anyone reading a seed by item hash | `seedOf(itemHash)`, `isDelivered(itemHash)` | `ENT-3` |
| The `PARAMETER_SETTER` role, 24 hours | `setConfig` | `ENT-10` |
| The `SUCCESSOR_SETTER` role, 7 days | `setCoordinator`, `lowerCallbackGasLimit`, `setWrapper` | `ENT-9`, `ENT-11`, `ENT-22` |

`requestSeed` accepts a `VRF` item that a proof places in an approved package and whose
content is not yet consumed. A call that fails this gate reverts with `NotRequestable`, with
one exception: after the content is consumed, the consuming item, if not yet linked, can
still link to the delivered seed, and that call requests nothing.

The call links an item not yet linked to the draw of its content. While the draw is undelivered, it asks the
coordinator for one word when the content has no request to the current coordinator, or when
its retry wait has passed. When the draw is delivered, or its wait is still
running, a call that linked the item returns zero. A call for an item already linked reverts
with `SeedAlreadyDelivered` when the draw is delivered, and with `RequestPending` while the
wait runs.

`requestIndependentSeed` needs a payment of at least the wrapper's quote. The module forwards
exactly the quote to the wrapper and returns the rest to the caller.

The first delivery for a content fixes its seed in this module and emits
[`SeedDelivered`](../../docs/integrators/events-and-indexing.md#vrfentropymodule). A later
delivery for the same content returns without reverting and changes nothing. A module or
coordinator replacement can redraw the seed of content not yet minted (`LIM-ENT-7` in
[known limitations](../../docs/audit/known-limitations.md#entropy)). A minted work keeps its
seed, which is stored in the token at mint (`ENT-18`).

The module names one package registry, fixed at deployment (`packageRegistry`). Its gate asks
that registry and does not follow a replacement of the mint policy, so a new mint policy needs
an entropy module deployed for it (`ENT-23`;
[Replacing a module](../../docs/operations/replacing-modules.md#mint-policy-packageregistry)).

In `start` (step 3 of the [flows](../../docs/spec/entropy.md#flows)), a `VRF` item whose
content has no delivered seed reverts with `SeedNotDelivered`. `PackageRegistry` and
`IndependentStreamRegistry` each store the module's address (`entropyModule`), and each has
its own governed `setEntropyModule`. The auction and `Stream6529` never call the module.

## Developer notes

- `_seeds[contentHash]` is one `Seed` of two words. The first holds the latest request ID
  until delivery and the seed after it. The second holds the request time, the delivered flag,
  the repeat count and the coordinator epoch of the latest request (`ENT-5`).
  `_coordinatorEpoch` shares the slot of `coordinator`.
- The callback overwrites a word that the request already made nonzero, so a delivery creates
  no storage slot. Keep it that way (`ENT-13`).
- `_contentOf[itemHash]` links an item to its content. `_requests[coordinator][requestId]`
  records every request under the coordinator or the wrapper that issued it, and no entry is
  removed.
- A content's first request creates four slots in the module: the link, the two words of the
  draw and the request record. An item that joins a delivered draw creates one.
  `test_Request_NewStorageSlots` pins both counts.
- A request is not part of the auction's `start`. `start` pays only for the two reads,
  `isDeliveredContent` and `seedOfContent`.
- `requestSeed` writes the request time, the repeat count and the epoch before it calls the
  coordinator, and the request ID after the call. A reentrant call therefore finds a pending
  draw and cannot deliver the new ID. Rerun the reentrancy tests if you reorder these writes.
- The k-th repeat for a content waits `retryDelay * 2^(k-1)` after the previous request, and
  the wait is capped at 30 days (`MAX_RETRY_DELAY`). The count is kept per content and per
  coordinator tenure. After `setCoordinator` changes the epoch, the count restarts and the
  first request to the new coordinator needs no wait. While several requests for a content are
  outstanding, whoever can withhold or order their deliveries (the oracle, a searcher or a
  block builder) chooses which of their random words becomes the seed. The backoff bounds how
  many there are: at a 3-day `retryDelay`, one coordinator tenure takes at most 15 requests
  for a content in a year. A coordinator restored after another can also deliver the requests
  of its earlier tenure (`LIM-ENT-1`).
- A callback for an undelivered content with a number of words other than one reverts with
  `InvalidRandomWords`, and anyone can request the content again once its retry wait has
  passed. Delivery is tracked by a flag, so a seed of zero is
  valid.
- The lowest callback gas limit is 100,000 (`MIN_CALLBACK_GAS`). The contract's NatSpec puts
  the callback's cost with every slot cold at about 20,000 gas under Prague pricing and about
  34,000 under Glamsterdam's. `test_Callback_UsesUnderHalfTheFloorUnderGlamsterdam` fails if
  the Glamsterdam cost passes half the floor (`ENT-13`). Measure both again if the callback
  changes
  ([ADR 0004, security impact](../../docs/adr/0004-gas-budgets-under-glamsterdam.md#security-impact)).
- Use a dedicated subscription with this module as its only consumer, and keep its balance
  modest ([failure modes and recovery](../../docs/spec/entropy.md#failure-modes-and-recovery)).
  After a deployment, the subscription owner adds the module as a consumer and funds the
  subscription ([runbook, after the broadcast](../../script/README.md#4-after-the-broadcast)).
- A [coordinator change](../../docs/spec/entropy.md#coordinator-change) orphans the old
  coordinator's pending requests (`ENT-8`). Chainlink's `migrate` cannot be used (`LIM-ENT-3`).
  Keep the old subscription funded until its requests deliver.
- `test/entropy/` holds unit and fuzz tests, an invariant suite, governance and setter tests,
  and the tests of Independent Stream requests. Run them with
  `forge test --match-path "test/entropy/*"`. `VrfEntropyManaged.t.sol` runs the module under
  the real `StreamAccessManager`, configured through `GovernanceConfigurator`. The mocks are in
  [`test/mocks/entropy/EntropyMocks.sol`](../../test/mocks/entropy/EntropyMocks.sol).
  `test/integration/VrfWork.t.sol` runs a VRF work from request to render on the deployed
  stack with the mock coordinator.
- `test/fork/VrfFork.t.sol` runs the module against the real VRF v2.5 coordinator on a Sepolia
  fork, when `FORK_SEPOLIA_RPC` is set. The coordinator accepts the request there. The test
  simulates the fulfilment, because the coordinator's own fulfilment needs the oracle's proof.

## Not in v1

Reveals after settlement, per-copy seeds and the ARRNG fallback are not in v1
([ADR 0001, section 9](../../docs/adr/0001-v1-scope.md#9-seeded-and-generative-11s) and its
non-goals). Independent Stream VRF is off at launch: the wrapper address is zero until the
network sets one with `setWrapper` (`LIM-ENT-8`).
