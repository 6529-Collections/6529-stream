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
owed. They are not proxies. Nobody, the network included, can:

- move, freeze or burn a token a collector holds;
- change who made a minted work, the item it was minted from, its media, its finalized record or
  a CC0 license;
- take money already owed in a split vault or the escrow, with three exceptions.

The permanent contracts have no function for the first two acts.

The first exception is unclaimed money. A marked split-vault share, or an aged escrow or auction
credit, can go to the network after the unclaimed period. The network changes that period at
once, never under 30 days, and a forfeit or expiry reads the period when it is attempted. A
share marked 30 days ago can be forfeited as soon as the period is 30 days
([`LIM-ECO-11`](known-limitations.md#economics-and-payouts)).

The second is `recover` (3 days). With it the network moves an escrow credit, only to a
replacement split vault of identical configuration (a "wallet" in the role matrix) or to the
replacement the account itself named. To move its own parked credits the network needs no
consent.

The third exception is the naming of artists' payout addresses, which the accounts module does.
A hostile module can name another address for an artist's share, including a share already in a
split vault. Under the module in force the network reaches the same share with
`stageReplacement`, which replaces an account's root and its payout address after 24 hours and
14 days' notice. Any wallet of the account can contest the replacement during the notice, unless
the account is frozen ([`LIM-ID-27`](known-limitations.md#identity-and-recovery)).

The permanent contracts hold four kinds of waiting period. Each is a setting that the network
changes at once. Zero is allowed for the first three, and `unclaimedPeriod` is never under 30
days. `Stream6529`, `StreamEditions6529` and `StreamDirectory6529` each hold their own
`moduleDelay`.

| Setting | At launch |
| --- | --- |
| `moduleDelay` | 7 days |
| `rescueDelay` | 14 days |
| `rebindDelay` | 14 days |
| `unclaimedPeriod` | 180 days (never under 30) |

The AccessManager's class delays are none, 24 hours, 3 days and 7 days, each a constant in
`Roles`. A network role can be granted to nobody (`NetworkRoleNotGrantable`). With one
7-day action, ADMIN can remap a function to another class, set a role's grant delay or set a
target's admin delay. Neither a class delay nor a waiting period is a guarantee, apart from
the 30-day minimum of `unclaimedPeriod`.

Modules are replaceable and trusted while installed. A permanent token accepts from its modules
only what the [seam](../glossary.md#seam) lists. The accounts module acts outside the seam: it
names artists' payout addresses ([Modules](#modules)).

## Governance roles

### What the network can do

| Power | What it affects | How fast (at genesis) |
| --- | --- | --- |
| Announce a module or add a sale contract to a permanent contract | Everyone, for new mints, new sales and unfinalized works. The accounts module also names artists' payout addresses | Usable after `moduleDelay` |
| Remove a module or a sale contract | The same. Removing the Independent Stream module also ends running Independent Stream sales unsold, with bids credited back ([`LIM-IND-11`](known-limitations.md#independent-stream)) | At once |
| Change `moduleDelay`, `rescueDelay`, `rebindDelay`, `unclaimedPeriod` (never under 30 days) | Additions announced later; rescues, rebinds, forfeits and expiries attempted later | At once |
| `rescue` a token a removed sale contract still holds unsold | That token only: one a removed sale contract holds with no sale outcome ever recorded. The English auction records the outcome before a work leaves it, so no work it sold is within reach ([`LIM-SAL-14`](known-limitations.md#sales-and-auctions)) | Once `rescueDelay` has passed since the removal |
| `rebind` an edition with no seal to another sale contract | That edition only | Once `rebindDelay` has passed since its sale contract's removal |
| Set the marketplace owner and the contract URI | Marketplace presentation | 3 days for the owner, 24 hours for the contract URI |
| Set the governed parameters of modules: fees for new works, auction timing within bounds, the museum and the recipients | New sales and new works, and each later bid of a running English auction ([`AUC-15`](../spec/stream-and-auctions.md#rules-and-invariants)). `setDestination` on the two governed vaults also moves the fees and museum works they hold | 24 hours, 3 days or 7 days; the [role matrix](roles.md) gives each function's delay |
| Change an existing work with `relicense`, `setRoyaltyRate`, `repinRenderer` or `lowerFeeShare` | That work. `relicense` and `setRoyaltyRate` also need every party's signed consent. `repinRenderer` is refused once the lead artist renounced the repin power. `lowerFeeShare` only lowers | 3 days, 3 days, 7 days and 24 hours |
| Freeze an artist account, cancel a replacement, revoke a package, disable a signer, cancel a dispute-paused sale | The account, package, signer or sale named | At once |
| Stage a replacement of an artist account's root with `stageReplacement` | That account. It needs the new root's acceptance, and any wallet of the account can contest it during the notice unless the account is frozen | 24 hours, then 14 days' notice |
| Remap any function to another class | Every governed function | 7 days |
| Hand the network to another address | Everything | 7 days, then the new address accepts |

A running English auction stores its seller, its fee share and its end. It reads every other
governed value when it uses it
([`AUC-15`](../spec/stream-and-auctions.md#rules-and-invariants)). So each bid meets the opening
bid, the increment and the extension window in force when it is placed. An auction resumed after
a dispute pause runs on the duration and the window in force when it resumes
([`AUC-27`](../spec/stream-and-auctions.md#rules-and-invariants)).

A work the English auction sent to the museum has a recorded outcome too, so `rescue` does not
reach it. A work the museum vault holds goes where the network sets with `setDestination`, after
7 days ([role matrix](roles.md)).

None of the network's powers reaches the locked royalty rate of a 1/1 or of an edition, or a
sealed edition's maximum.
None moves, freezes or burns a token a collector holds. None changes who made a minted work,
the item it was minted from, its media, its finalized record or a CC0 license. Three reach
money already owed: a change of `unclaimedPeriod`, the naming of an artist's payout address, and
`recover` (3 days) ([The network and its limits](#the-network-and-its-limits)). A new accounts
module names a payout address, and so does `stageReplacement` in the module in force.

A freeze lasts 14 days. While it lasts, no wallet of the account acts, its payouts read zero,
and nobody can contest a replacement of the account. The network can end a freeze and place
another.

The token contract does not record custody history, so `rescue` relies on the sale contract. A
sale contract admitted later must record the outcome before a token leaves it. A token that
leaves one with no outcome recorded is within reach of `rescue` whenever a contract the network
has added and then removed as a minter holds it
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
| Pauser | Pause new sales; pause a disputed 1/1 auction once, for at most 3 days | Pause new sales, and pause each running 1/1 auction once, for at most 3 days. In that pause the high bidder can withdraw, and the bidding then starts again from the opening bid ([DSP-15](../spec/disputes-and-statements.md#rules-and-invariants)) | The network unpauses or resumes at once and revokes the key |
| Curation signers (at least two keys; one signer's attestation approves a package) | Sign approvals only for packages curation approved | Approve any package until disabled; a sale still needs every party's signature before it starts | The network disables the signer at once and kills its approvals |
| Curator | Append curation evidence statements | Misleading evidence, which a later entry supersedes | The network revokes the key at once |
| Platform | Create collections, add locators and record dispute outcomes, which are the results of TDH votes | False dispute outcomes or junk locators. A newer outcome also voids a scheduled `resolveContested` ([`LIM-GV-29`](known-limitations.md#trust-and-governance)) | The network revokes the key at once; a new outcome supersedes the false one |
| Storage operator | Choose the preferred copy among registered copies, mark a locator dead, and record the store a file is complete in | Point works at a missing copy until switched back, or mark live locators dead, which every delivery tier then passes over | The network revokes the key at once |

<a id="admitted-sale-adapters"></a>

## Sale contracts

The sale contracts are each token's minters. A minter can mint, record a sale's outcome once
and burn a token it still holds unsold. An active editions minter can also create the edition
of any existing master that has none. It chooses the royalty receiver, the rate and the
maximum. The rate is at most 100%, and a nonzero rate needs a nonzero receiver
([`LIM-GV-36`](known-limitations.md#trust-and-governance)). A minter cannot reach a token after the outcome is recorded,
or any token it does not hold. A removed minter mints nothing new. It can still record the outcome of a token it holds in
primary sale, or burn it, and mint the editions it sealed before its removal, up to the seal. Once `rescueDelay` has passed since the removal, the network can `rescue` a token the
minter still holds with no outcome recorded. Once `rebindDelay` has passed since the removal, the
network can `rebind` an edition with no seal. The Independent Stream module
decides which sale contracts mint into an Independent Stream token.

<a id="resolvers-and-renderer-pins"></a>

## Modules

| Module | If it is missing, fails or is hostile |
| --- | --- |
| TERMS | A hostile one can change the receiver of a 1/1's future royalties, and their rate while it is unlocked. The same holds for an edition, whose rate has its own lock ([`LIM-GV-34`](known-limitations.md#trust-and-governance)). It cannot reach royalties already paid |
| RENDERER | `tokenURI` of an unfinalized work reverts; a finalized work is drawn only by its pinned renderer, which `tokenURI` checks by code hash. The network can repin the renderer with `repinRenderer` (7 days), unless the lead artist renounced the repin power |
| RECORDS | A hostile one can change an unfinalized record, finalize it, repin a finalized work, change a license and set both locks for good ([`LIM-GV-35`](known-limitations.md#trust-and-governance)). It cannot change media, a finalized record, a CC0 license or anything past a lock |
| ACCOUNTS | Names artists' payout addresses. A hostile one can name another address for an artist's share, including a share already in a split vault. A missing or failing one makes releases revert, and the money stays in the vault |
| INDEPENDENT_STREAM | Decides which sale contracts mint for Independent Stream tokens. While it is missing, nothing new is minted, created or sealed there, and running Independent Stream sales end unsold. It cannot move, burn or re-record a sold token |
| Mint policy, economics resolver | Decide what new works may be minted and on what terms; nothing about existing tokens |

<a id="points-of-care-for-the-network"></a>

### Known limitations that affect the network's actions

- An Independent Stream token accepts the network's `rescue`, `setRescueDelay`, `rebind`,
  `setRebindDelay` and `setModuleDelay` only from a holder of `NETWORK` who calls directly, with no delay. A delay on
  that role would lock these five functions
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
money. When a copier mints someone else's content, a pauser key can pause the auction, once per
auction and for at most 3 days. If the platform key records an upheld dispute outcome, the
network can cancel the sale during the pause, which burns the unsold token and refunds the
bid. Keepers and relayers are trusted only
for liveness: every upkeep call is permissionless, so anyone else can make it.

## External dependencies

| Dependency | Trusted to | If it fails |
| --- | --- | --- |
| 6529 delegation contract, through the consolidation adapter | Report consolidations of an artist's wallets | Only the account's root acts until it is fixed or the adapter replaced |
| Chainlink VRF v2.5 | Deliver an unbiased seed | A VRF work cannot start without its seed. Anyone can repeat the request after the backoff, which starts at `retryDelay` and doubles up to 30 days, or the network changes the coordinator (7 days) |
| Safe wallets | Execute only what a threshold signs | Whoever controls the network Safe holds every power under [What the network can do](#what-the-network-can-do) |
| Arweave and IPFS | Keep the bytes each locator names | Wallets show missing media. Hashes and records do not change. Anyone can pay to put the work on chain |
| 6529 waves and the TDH vote (off-chain) | Decide approvals, disputes and contested replacements | The chain sees only the signed or recorded result |
| The CC0 1.0 legal text | Be the official legal code | Nothing changes on chain. The text is fixed per deployment, and the deployment and every readback refuse any other text |

The contracts assume Prague bytecode (transient storage, EIP-7702 detection) and the EIP-7825
transaction gas cap.
