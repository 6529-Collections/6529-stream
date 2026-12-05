# Trust assumptions

One address, the network, holds every network role of 6529 Stream. The permanent contracts
limit what that address can do, and the same limits bind each operational key, each module and
each outside dependency. The contracts have not been audited
([project status](../../README.md#status)).

## The network and its limits

Until the TDH bridge exists the network is one 6529 Safe. It hands over with `transferNetwork`
(7 days) and the next address's `acceptNetwork`. The network chooses the modules, the sale
contracts, the settings and every governed parameter. Each restricted function has one role and
one delay, set at genesis ([role matrix](roles.md)).

The permanent contracts hold only ownership, the facts of a finished work and money already
owed. They are not proxies, and they have no function for the acts in this list. Nobody, the
network included, can:

- move, freeze or burn a token a collector holds;
- change who made a minted work, the item it was minted from, its media, its finalized record or
  a CC0 license;
- take money already owed in a split vault or the escrow, with three exceptions.

The first exception is unclaimed money. A marked split-vault share, or an aged escrow or auction
credit, can go to the network after the unclaimed period. The network changes that period at
once, zero allowed, and only money that has itself waited the period goes.

The second is `recover` (3 days). With it the network moves an escrow credit, only to a
replacement split vault of identical configuration or to the replacement the account itself
named. The role matrix calls the split vault a wallet. The network's own parked credits need no
consent.

The third exception is the accounts module, which names artists' payout addresses. A hostile one
can name another address for an artist's share, including a share already in a split vault.

The permanent contracts hold four kinds of waiting period. Each is a setting that the network
changes at once, zero allowed. `Stream6529`, `StreamEditions6529` and
`StreamDirectory6529` each hold their own `moduleDelay`.

| Setting | At launch |
| --- | --- |
| `moduleDelay` | 7 days |
| `rescueDelay` | 14 days |
| `rebindDelay` | 14 days |
| `unclaimedPeriod` | 180 days |

The AccessManager's role delays (none, 24 hours, 3 days and 7 days at genesis) are also the
network's: one 7-day action can remap a function or change a class. The network can change
every period, so none of them is a guarantee.

Modules are replaceable and trusted while installed. A permanent token accepts from its modules
only what the [seam](../glossary.md#seam) lists. The accounts module acts outside the seam: it
names artists' payout addresses ([Modules](#modules)).

## Governance roles

### What the network can do

| Power | What it affects | How fast (at genesis) |
| --- | --- | --- |
| Announce a module or add a sale contract to a permanent contract | Everyone, for new mints, new sales and unfinalized works. The accounts module also names artists' payout addresses | Usable after `moduleDelay` |
| Remove a module or a sale contract | The same | At once |
| Change `moduleDelay`, `rescueDelay`, `rebindDelay`, `unclaimedPeriod` | Additions announced later; rescues, rebinds, forfeits and expiries attempted later | At once |
| `rescue` a token a removed sale contract still holds unsold | That token only: one a removed sale contract holds with no sale outcome ever recorded. The English auction records the outcome before a work leaves it, so no work it sold is within reach ([`LIM-SAL-14`](known-limitations.md#sales-and-auctions)) | Once `rescueDelay` has passed since the removal |
| `rebind` an edition with no seal to another sale contract | That edition only | Once `rebindDelay` has passed since its sale contract's removal |
| Set the marketplace owner and the contract URI | Marketplace presentation | 3 days for the owner, 24 hours for the contract URI |
| Set the governed parameters of modules: fees for new works, auction timing within bounds, the museum and the recipients | New sales and new works. `setDestination` on the two governed vaults also moves the fees and museum works they hold | 24 hours, 3 days or 7 days; the [role matrix](roles.md) gives each function's delay |
| Change an existing work with `relicense`, `setRoyaltyRate`, `repinRenderer` or `lowerFeeShare` | That work. `relicense` and `setRoyaltyRate` also need every party's signed consent. `repinRenderer` is refused once the lead artist renounced the repin power. `lowerFeeShare` only lowers | 3 days, 3 days, 7 days and 24 hours |
| Freeze an artist account, cancel a replacement, revoke a package, disable a signer, cancel a dispute-paused sale | The account, package, signer or sale named | At once |
| Stage a replacement of an artist account's root with `stageReplacement` | That account. It needs the new root's acceptance, and any wallet of the account can contest it during the notice unless the account is frozen | 24 hours, then 14 days' notice |
| Remap any function to another class, or change a class | Every governed function | 7 days |
| Hand the network to another address | Everything | 7 days, then the new address accepts |

A work the English auction sent to the museum has a recorded outcome too, so `rescue` does not
reach it. A work the museum vault holds goes where the network sets with `setDestination`, after
7 days ([role matrix](roles.md)).

No power in the table reaches a locked royalty rate, a sealed edition's maximum, or anything in
the list under [The network and its limits](#the-network-and-its-limits).

A freeze lasts 14 days. While it lasts, no wallet of the account acts, its payouts read zero,
and nobody can contest a replacement of the account. The network can end a freeze and place
another.

The token contract does not record custody history, so `rescue` relies on the sale contract. A
sale contract admitted later must record the outcome before a token leaves it
([`LIM-SAL-14`](known-limitations.md#sales-and-auctions)).

### The network Safe and the brake

The network is a canonical Safe with a threshold of at least 2, plain-key owners, no module and
no guard. The deployment and every readback check this against the genesis file. A readback is
a run of `script/VerifyCore.s.sol`, which anyone can make against a deployment record. The
wallet's own code must be a Safe 1.3.0 or 1.4.1 proxy and its singleton a canonical one, each by
code hash.
Between readbacks nothing checks the Safe
([`LIM-GV-15`](known-limitations.md#trust-and-governance)).

No brake is set at launch. A brake, if the network sets one, can delay a scheduled network
action once, by 7 days. It has no other power.

### Operational keys

The operational keys are ordinary keys that the network grants and revokes at once.

| Key | Trusted to | Worst case if compromised | Recovery |
| --- | --- | --- | --- |
| Pauser | Pause new sales; pause a disputed 1/1 auction once, for at most 3 days | Pause new sales, and pause each running 1/1 auction once, for at most 3 days | The network unpauses or resumes at once and revokes the key |
| Curation signers (at least two) | Sign approvals only for packages curation approved | Approve any package until disabled; a sale still needs every party's signature before it starts | The network disables the signer at once and kills its approvals |
| Curator | Append curation evidence statements | Misleading evidence, which a later entry supersedes | The network revokes the key at once |
| Platform | Create collections, add locators and record dispute outcomes, which are the results of TDH votes | False dispute outcomes or junk locators | The network revokes the key at once; a new outcome supersedes the false one |
| Storage operator | Choose the preferred copy among registered copies, mark a locator dead, and record the store a file is complete in | Point works at a missing copy until switched back, or mark live locators dead, which every delivery tier then passes over | The network revokes the key at once |

<a id="admitted-sale-adapters"></a>

## Sale contracts

The sale contracts are each token's minters. A minter can mint, record a sale's outcome once
and burn a token it still holds unsold. It cannot reach a token after the outcome is recorded,
or any token it does not hold. A removed minter mints nothing new and still finishes what it
started. Once `rescueDelay` has passed since the removal, the network can `rescue` a token the
minter still holds with no outcome recorded. Once `rebindDelay` has passed since the removal, the
network can `rebind` an edition with no seal. The Independent Stream module
decides which sale contracts mint into an Independent Stream token.

<a id="resolvers-and-renderer-pins"></a>

## Modules

| Module | If it is missing, fails or is hostile |
| --- | --- |
| TERMS | A hostile one can change the receiver and an unlocked rate of future royalties; never royalties already paid, never a locked rate |
| RENDERER | `tokenURI` of an unfinalized work reverts; a finalized work is drawn only by its pinned renderer, which `tokenURI` checks by code hash. The network can repin the renderer with `repinRenderer` (7 days), unless the lead artist renounced the repin power |
| RECORDS | Can change an unfinalized record and license within the rules of `StreamWorkFacts6529`; never media, never a finalized record, never away from CC0, never past a lock |
| ACCOUNTS | Names artists' payout addresses. A hostile one can name another address for an artist's share, including a share already in a split vault. A missing or failing one makes releases revert, and the money stays in the vault |
| INDEPENDENT_STREAM | Decides which sale contracts mint for Independent Stream tokens; cannot move, burn or re-record a sold token |
| Mint policy, economics resolver | Decide what new works may be minted and on what terms; nothing about existing tokens |

<a id="points-of-care-for-the-network"></a>

### Known limitations that affect the network's actions

- An Independent Stream token accepts the network's `rescue`, `setRescueDelay`, `rebind` and
  `setRebindDelay` only from a holder of `NETWORK` who calls directly, with no delay. A delay on
  that role would lock these four functions
  ([`LIM-GV-31`](known-limitations.md#trust-and-governance)).
- A module deployed as a replacement names the one it replaces. A new accounts module deployed
  that way serves the existing accounts, and a new mint policy deployed that way refuses the
  roots the old one revoked. A module deployed with no predecessor inherits nothing. Either way,
  a new mint policy starts with no approvals, content releases or tombstones. The network repeats
  each content release that has not been used
  ([`LIM-GV-32`](known-limitations.md#trust-and-governance);
  [Replacing a module](../operations/replacing-modules.md)).
- The replaceable delivery module names the off-chain copies of a finalized work. The content
  hashes stay in `StreamWorkFacts6529`
  ([`LIM-CNT-23`](known-limitations.md#content-records-and-rendering)).
- A sale contract can close an edition for good by sealing it at zero
  ([`LIM-EA-21`](known-limitations.md#the-edition-auction)).
- The unclaimed share of a payee who cannot release, because the artist's account is frozen or
  unresolved, can still be marked and forfeited after the unclaimed period
  ([`LIM-ECO-13`](known-limitations.md#economics-and-payouts)).

## Actors

Artists, collaborators and collectors are trusted only with their own works, signatures and
money. When a copier mints someone else's content, the pauser pauses the auction. The pause
happens once per auction and lasts at most 3 days. The platform key records an upheld dispute
outcome, and the network cancels the sale during the pause, which burns the unsold token and
refunds the bid. Keepers and relayers are trusted only
for liveness: every upkeep call is permissionless, so anyone else can make it.

## External dependencies

| Dependency | Trusted to | If it fails |
| --- | --- | --- |
| 6529 delegation contract, through the consolidation adapter | Report consolidations of an artist's wallets | Only the account's root acts until it is fixed or the adapter replaced |
| Chainlink VRF v2.5 | Deliver an unbiased seed | A VRF work cannot start without its seed. Anyone can repeat the request after the backoff, which starts at `retryDelay` and doubles up to 30 days, or the network changes the coordinator (7 days) |
| Safe wallets | Execute only what a threshold signs | Whoever controls the network Safe holds every power under [What the network can do](#what-the-network-can-do) |
| Arweave and IPFS | Keep the bytes each locator names | Wallets show missing media. Hashes and records do not change. Anyone can pay to put the work on-chain |
| 6529 waves and the TDH vote (off-chain) | Decide approvals, disputes and contested replacements | The chain sees only the signed or recorded result |
| The CC0 1.0 legal text | Be the official legal code | Nothing changes on chain. The text is fixed per deployment, and the deployment and every readback refuse any other text |

The contracts assume Prague bytecode (transient storage, EIP-7702 detection) and the EIP-7825
transaction gas cap.
