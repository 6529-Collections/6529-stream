# core

These are the permanent contracts of 6529 Stream
([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). They run on Sepolia only and have
not been audited. Their code has no upgrade function, no `delegatecall` and no `selfdestruct`,
so no call replaces it. The network can still replace the modules they call, remove a minter
and change the waiting periods.

They store who owns each token and each copy of an edition, the collection of each work, and
the facts of each work and edition, with its royalty receiver and rate. They also store the
module slots, the minter lists, the marketplace owner, the contract URI and the network's
waiting-period settings. Sale terms, fee shares, identity and the rules for editing a record
live in replaceable modules. The network announces each module for a named slot, and anyone
installs it once the waiting period has passed.

The code uses OpenZeppelin's token contracts with one struct per work, edition or collection.
It has no assembly, no hand-packed storage words, no gas numbers and no `try`/`catch`. The
contracts' own interfaces are in [`interfaces/core/`](../interfaces/core/).
`IArtistPayoutResolver` is in [`economics/interfaces/`](../economics/interfaces/), and the ERC
interfaces are OpenZeppelin's.

## Files

| File | What it is |
| --- | --- |
| `Modules.sol` | `ModuleSlots`, the named module slots, and `Modules`, which adds the minter list. |
| `Installable.sol` | The install check for a module, a minter and a pinned renderer: code that is not an EIP-7702 delegation. |
| `StreamBase.sol` | The ERC-721 of works. `Stream6529` and each `IndependentStream6529` inherit it. |
| `Stream6529.sol` | 6529 Stream: `StreamBase` with `Modules`. |
| `EditionsBase.sol`, `StreamEditions6529.sol` | The ERC-1155 of editions, built the same way ([`src/editions`](../editions/README.md)). |
| `StreamWorkFacts6529.sol` | The record of each work: media, record file, license, pinned renderer and locks. |
| `StreamDirectory6529.sol` | The address of the network's shared modules, and the `unclaimedPeriod` setting. |

The constructor writes the genesis modules. After that, `proposeModule` announces a module for
a slot, and anyone calls `activateModule` to install it once `moduleDelay`, as it stood at the
announcement, has passed. `cancelModule` withdraws an announcement and leaves the slot as it
is. `removeModule` empties a slot at once. Nothing else writes a slot.

`StreamBase` ends with seven internal hooks that decide who mints, which artists the token
takes, where the modules are and who administers. `Stream6529` overrides six of them and keeps
the default of `_takesArtist`, which accepts every artist.

`StreamWorkFacts6529` has no owner and no setting. Anyone opens a work's record with the exact
item the token was minted from, and anyone marks it on-chain complete once the content store
reports every media file complete. Every other change comes from the token's RECORDS module,
and the contract refuses any that breaks its fixed rules. The media never change. After
finalize the descriptive record never changes. A locked license never changes. A finalized
work's renderer changes only by a repin, and never once the repin is locked.

`StreamDirectory6529` holds four slots: ACCOUNTS, INDEPENDENT_STREAM, INDEPENDENT_TERMS and
INDEPENDENT_RECORDS. The split ledger is deployed with it as its payout resolver, and every
Independent Stream token is deployed with it as its gate.

## Entry points of `Stream6529`

| Caller | Calls | What the contract checks |
| --- | --- | --- |
| An active minter (a sale contract) | `mint(to, facts)` | A nonzero item hash, content hash and artist ID, a royalty within its limit, an existing collection, and content no live token has. |
| A minter, active or removed, that holds the token | `recordPrimarySale(id, sold, buyer, price)`, `burn(id)` | The caller holds the token, is or was an active minter, and the outcome is `NONE`. |
| The TERMS module | `setRoyalty(id, receiver, rate)`, `lockRoyaltyRate(id)` | A live token, or an existing edition. For `setRoyalty`, also a rate of at most 100,000, a nonzero receiver for a nonzero rate, and no change to a locked rate. |
| The TERMS module, the RECORDS module, `StreamWorkFacts6529` | `emitMetadataUpdate(from, to)` | The caller only. |
| A caller the AccessManager admits | `addMinter`, `removeMinter`, `proposeModule`, `cancelModule`, `removeModule`, `setModuleDelay`, `setRescueDelay`, `rescue(id, to)`, `createCollection`, `setOwner`, `setContractURI` | The role and delay the [role matrix](../../docs/audit/roles.md#stream6529) gives each function. |
| Anyone | `activateModule(slot)`, ERC-721 transfers and approvals, the views | `activateModule` reverts before the announced time. Transfers and approvals follow OpenZeppelin's ERC-721 rules, unchanged. |

`mint` reverts unless all of these hold:

- the item hash, the content hash and the artist ID are nonzero;
- the artist ID fits 160 bits;
- the royalty rate is at most 100,000, and a nonzero rate has a nonzero receiver;
- the collection exists;
- no live token has the same content hash.

The token ID is the next in one sequence from 1, and the serial is the next in its collection.
`mint` makes no receiver callback.

`recordPrimarySale` records `SOLD` or `UNSOLD` once. For `SOLD`, `PrimarySale` logs the buyer
and the price the minter states. For `UNSOLD` it logs a zero buyer and a zero price. The
contract does not store the price.

`rescue` moves a token only when its holder is a removed minter, no outcome is recorded, and
`rescueDelay` has passed since the removal. It reads `rescueDelay` when it is called.

`transferFrom`, approvals, `ownerOf` and `royaltyInfo` make no external call.
`safeTransferFrom` makes one, OpenZeppelin's ERC-721 acceptance check on the receiver.

## Waiting periods

Each waiting period is a stored setting with a value at deployment. The network changes it in
one call with no delay, and can set it to zero. On an Independent Stream token the caller must
be one the directory's AccessManager lets call the same function on the directory with no
delay. Each change emits an event with the old and the new value.

| Setting | At deployment | Where | A change applies to |
| --- | --- | --- | --- |
| `moduleDelay` | 7 days | `Stream6529`, `StreamEditions6529`, `StreamDirectory6529`, each `IndependentStream6529` | Modules announced and minters added after it |
| `rescueDelay` | 14 days | `Stream6529`, each `IndependentStream6529` | Every rescue attempted after it |
| `rebindDelay` | 14 days | `StreamEditions6529`, each `IndependentStreamEditions6529` | Every rebind attempted after it |
| `unclaimedPeriod` | 180 days, never under 30 | `StreamDirectory6529` | Every forfeit or expiry attempted after it |

A module already announced, or a minter already added, keeps the time it was given. A lowered
`rescueDelay` also applies to minters removed before the change. The split ledger, the revenue
escrow and both auctions read `unclaimedPeriod`. The escrow also reads it at every deposit and
recovery, and an amount it has already counted as aged stays aged.

## If a module is missing, hostile or out of gas

`ownerOf`, transfers, approvals and `royaltyInfo` call no module. `mint` needs an active
minter.

`tokenURI` reverts if its renderer is missing, reverts or runs out of gas. For a finalized
work it also reverts if the pinned renderer's code has changed. It does not fall back to
another renderer.

`StreamDirectory6529.payoutAddress` reverts if the ACCOUNTS module is missing or its call
fails, and the split ledger then leaves the money where it is. These contracts have no path
that catches a failed call and answers a default.

## Tests

| Suite | What it covers |
| --- | --- |
| `test/core/Stream.t.sol` | Unit and fuzz tests of `Stream6529`: its functions, its reverts by selector and its events. |
| `test/core/StreamSettings.t.sol` | `moduleDelay` through `Stream6529` and `StreamDirectory6529`, and the waits of minters. |
| `test/core/StreamHostile.t.sol` | A hostile contract as TERMS, RECORDS and RENDERER, as a minter (active, pending, removed) and as a receiver that re-enters. |
| `test/core/Directory.t.sol` | Genesis wiring, `payoutAddress` forwarding with no default, and `unclaimedPeriod`. |
| `test/core/invariant/` | Stateful invariants of `Stream6529`, driven by a handler that keeps a model. |
| `test/core/CoreSeam.t.sol` | Smoke tests across the core contracts and their settings. |
| `test/symbolic/StreamCoreSymbolic.t.sol` | Halmos proofs of what `mint` accepts, the royalty rules and the rescue predicate. |
| `test/medusa/StreamCoreMedusa*.sol` | The Medusa harness, which also runs under Forge. |
| `test/replay/StreamCoreIndexer.sol`, `LogReplayStream.t.sol` | The getters of `Stream6529` and `StreamDirectory6529` rebuilt from logs alone. |

`test/core/` also holds the suites of `Modules`, the editions token and `StreamWorkFacts6529`.
[Testing](../../docs/testing/README.md) gives the command for one module's tests:
`forge test --match-path "test/core/*"`.
