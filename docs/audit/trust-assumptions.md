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

Nobody, the network included, can:

- move, freeze or burn a token a collector holds;
- change who made a minted work, the item it was minted from, its media, its finalized record or
  a CC0 license;
- take money already owed in a split vault or the escrow, with three exceptions. Unclaimed money
  goes to the network after the unclaimed period, as the ledger and escrow rules allow. The
  network changes that period at once, zero allowed, and only money that has itself waited the
  period goes. With `recover` (3 days) the network moves an escrow credit, only to a replacement
  wallet of identical configuration or to the replacement the account itself named. The accounts
  module names artists' payout addresses, and a hostile one can name another address for an
  artist's share, including a share already in a split vault.

Waiting periods are the network's settings. The permanent contracts hold four, which the network
changes at once, zero allowed:

| Setting | At launch |
| --- | --- |
| `moduleDelay` | 7 days |
| `rescueDelay` | 14 days |
| `rebindDelay` | 14 days |
| `unclaimedPeriod` | 180 days |

The AccessManager's role delays (none, 24 hours, 3 days and 7 days at genesis) are also the
network's: one 7-day action can remap a function or change a class. The network can change
every period, so each one is public notice only for as long as it is in force.

Modules are replaceable and trusted while installed. A permanent token accepts from its modules
only what the [seam](../glossary.md#seam) lists. The accounts module acts outside the seam: it
names artists' payout addresses ([Resolvers and renderer pins](#resolvers-and-renderer-pins)).

## Governance roles

### What the network can do

| Power | What it affects | How fast (at genesis) |
| --- | --- | --- |
| Announce a module or add a sale contract to a permanent contract | Everyone, for new mints, new sales and unfinalized works. The accounts module also names artists' payout addresses | Usable after `moduleDelay` |
| Remove a module or a sale contract | The same | At once |
| Change `moduleDelay`, `rescueDelay`, `rebindDelay`, `unclaimedPeriod` | Additions announced later; rescues, rebinds, forfeits and expiries attempted later | At once |
| `rescue` a token a removed sale contract still holds unsold | That token only: one a removed sale contract holds with no sale outcome ever recorded. The English auction records the outcome before a work leaves it, so no work it sold is within reach ([LIM-SAL-14](known-limitations.md#sales-and-auctions)) | Once `rescueDelay` has passed since the removal |
| `rebind` an edition with no seal to another sale contract | That edition only | Once `rebindDelay` has passed since its sale contract's removal |
| Set the marketplace owner and the contract URI | Marketplace presentation | 3 days for the owner, 24 hours for the contract URI |
| Set the governed parameters of modules: fees for new works, auction timing within bounds, the museum and the recipients | New sales and new works. `setDestination` on the two governed vaults also moves the fees and museum works they hold | 24 hours, 3 days or 7 days; the [role matrix](roles.md) gives each function's delay |
| Freeze an artist account, cancel a replacement, revoke a package, disable a signer, cancel a dispute-paused sale | The account, package, signer or sale named | At once |
| Remap any function to another class, or change a class | Every governed function | 7 days |
| Hand the network to another address | Everything | 7 days, then the new address accepts |

`rescue` does not reach a token whose first sale has a recorded outcome, which covers every work
the English auction sold or sent to the museum. A work the museum vault holds goes where the
network sets with `setDestination`, after 7 days ([role matrix](roles.md)).

No power of the network reaches:

- a token a collector holds;
- who made a minted work, the item it was minted from, its media, a finalized record and a CC0
  license;
- a locked royalty rate and a sealed edition's maximum;
- money owed in a vault or the escrow, before the unclaimed period, outside the three exceptions
  under [The network and its limits](#the-network-and-its-limits). A freeze makes an account's
  payouts read zero for 14 days, and the network can end a freeze and place another.

The token contract does not record custody history. A sale contract admitted later must record
the outcome before a token leaves it, or that token stays within reach of `rescue`
([LIM-SAL-14](known-limitations.md#sales-and-auctions)).

### The network Safe and the brake

The network is a canonical Safe with a threshold of at least 2, plain-key owners, no module and
no guard. The deploy and every readback check this against the genesis file: the wallet's own
code must be a Safe 1.3.0 or 1.4.1 proxy and its singleton a canonical one, each by code hash.
Between readbacks nothing checks the Safe
([LIM-GV-15](known-limitations.md#trust-and-governance)).

No brake is set at launch. A brake, if the network sets one, can delay a scheduled network
action once, by 7 days. It has no other power.

### Operational keys

The operational keys are ordinary keys that the network grants and revokes at once.

| Key | Trusted to | Worst case if compromised | Recovery |
| --- | --- | --- | --- |
| Pauser | Pause new starts; pause a disputed 1/1 auction once, for at most 3 days | Pause new starts, and pause each running 1/1 auction once, for at most 3 days | The network unpauses or resumes at once and revokes the key |
| Curation signers (at least two) | Sign approvals only for packages curation approved | Approve any package until disabled; a start still needs every party's signature | The network disables the signer at once and kills its approvals |
| Curator | Append curation evidence statements | Misleading evidence, which a later entry supersedes | Revoke at once |
| Platform | Create collections, add locators and record dispute outcomes, which are the results of TDH votes | False dispute outcomes or junk locators | Revoke at once; a new outcome supersedes |
| Storage operator | Choose the preferred copy among registered copies, mark a locator dead, and record the store a file is complete in | Point works at a missing copy until switched back, or mark live locators dead, which every delivery tier then passes over | Revoke at once |

## Admitted sale adapters

The sale contracts are each token's minters. A minter can mint, record a sale's outcome once
and burn a token it still holds unsold. It cannot reach a token after the outcome is recorded,
or any token it does not hold. A removed minter mints nothing new and still finishes what it
started. Once `rescueDelay` has passed since the removal, the network can `rescue` a token the
minter still holds with no outcome recorded. Once `rebindDelay` has passed since the removal, it
can `rebind` an edition with no seal. The Independent Stream module
decides which sale contracts mint into an Independent Stream token.

## Resolvers and renderer pins

| Module | If it is missing, fails or is hostile |
| --- | --- |
| TERMS | A hostile one can change the receiver and an unlocked rate of future royalties; never royalties already paid, never a locked rate |
| RENDERER | `tokenURI` of an unfinalized work reverts; a finalized work is drawn only by its pinned renderer, which `tokenURI` checks by code hash |
| RECORDS | Can change an unfinalized record and license within the rules of `StreamWorkFacts6529`; never media, never a finalized record, never away from CC0, never past a lock |
| ACCOUNTS | Names artists' payout addresses. A hostile one can name another address for an artist's share, including a share already in a split vault. A missing or failing one makes releases revert, and the money stays in the vault |
| INDEPENDENT_STREAM | Decides which sale contracts mint for Independent Stream tokens; cannot move, burn or re-record a sold token |
| Mint policy, economics resolver | Decide what new works may be minted and on what terms; nothing about existing tokens |

### Points of care for the network

- An Independent Stream token accepts the network's `rescue`, `setRescueDelay`, `rebind` and
  `setRebindDelay` only from a holder of `NETWORK` who calls directly, with no delay. A delay on
  that role would lock these four functions
  ([LIM-GV-31](known-limitations.md#trust-and-governance)).
- A replacement module names the one it replaces. A new accounts module deployed that way serves
  the existing accounts, and a new mint policy refuses the roots the old one revoked. Deployed
  with no predecessor, neither inherits anything. A new mint policy starts with no approvals,
  content releases or tombstones, and the network releases again what is still to be minted
  ([LIM-GV-32](known-limitations.md#trust-and-governance);
  [Replacing a module](../operations/replacing-modules.md)).
- The replaceable delivery module names the off-chain copies of a finalized work. The content
  hashes stay in `StreamWorkFacts6529`
  ([LIM-CNT-23](known-limitations.md#content-records-and-rendering)).
- A sale contract can close an edition for good by sealing it at zero
  ([LIM-EA-21](known-limitations.md#the-edition-auction)).
- The unclaimed share of a payee who cannot release, because the artist's account is frozen or
  unresolved, can still be marked and forfeited after the unclaimed period
  ([LIM-ECO-13](known-limitations.md#economics-and-payouts)).

## Actors

Artists, collaborators and collectors are trusted only with their own works, signatures and
money. When a copier mints someone else's content, the pauser pauses the auction, the platform
key records an upheld dispute outcome, and the network cancels the sale, which burns the unsold
token. Keepers and relayers are trusted only
for liveness: every upkeep call is permissionless, so anyone else can make it.

## External dependencies

| Dependency | Trusted to | If it fails |
| --- | --- | --- |
| 6529 delegation contract, through the consolidation adapter | Report consolidations of an artist's wallets | Only the account's root acts until it is fixed or the adapter replaced |
| Chainlink VRF v2.5 | Deliver an unbiased seed | A VRF work cannot start without its seed. Anyone repeats the request after the backoff, or the network changes the coordinator (7 days) |
| Safe wallets | Execute only what a threshold signs | Whoever controls the network Safe holds every power under [What the network can do](#what-the-network-can-do) |
| Arweave, IPFS and the storage monitor | Keep the bytes each locator names | Wallets show missing media. Hashes and records do not change. Anyone can pay to put the work on-chain |
| 6529 waves and the TDH vote (off-chain) | Decide approvals, disputes and contested replacements | The chain sees only the signed or recorded result |
| The CC0 1.0 legal text | Be the official legal code | Fixed per deployment; deploy and readback refuse any other text |

The contracts assume Prague bytecode (transient storage, EIP-7702 detection) and the EIP-7825
transaction gas cap.
