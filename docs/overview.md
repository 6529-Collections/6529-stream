# 6529 Stream overview

A few permanent contracts hold who owns each 6529 Stream token, the facts of a finished work
and money already owed. Replaceable modules, which the network adds and removes, run
everything else.

> Pre-audit. The [project status](../README.md#status) links the record of the test runs and the
> list of what is not tested.

## 1. What it is

6529 Stream is the 6529 network's protocol for 1/1s (ERC-721) and 1/x editions (ERC-1155) on
Ethereum, and the name of the family of contracts that runs it. It has two shared token
contracts:

- **The curated 1/1 contract** (`Stream6529`) is one shared ERC-721 for curated 1/1s. A
  work gets in only after the network's curation approves it and every party named in it has
  signed. A work "in 6529 Stream", or "a Stream work", is a work in this contract.
- **6529 Stream Editions** is one shared ERC-1155. Each edition is anchored by a Stream work,
  its master, and sells in a uniform-price auction. That auction closes 15 minutes after the
  master's sale ends, or later when a bid in its soft-close window extends it.

Beside them, **6529 Independent Stream** and **6529 Independent Stream Editions** are an artist's
own token pair, built from the same code and listed by the network without the curation vote.

Sales are in ETH. Anyone may start an approved work's English auction, and anyone may settle it.
Proceeds and royalties collect in split vaults, whose payee lists never change. A release pays
a payee's share from its vault. Anyone may release a fixed payee's share to that payee's own
account. Only an artist's current payout address releases an artist's share, directly or by a
signature that `SplitLedger` checks, which anyone may submit. A release that fails reverts, and
the share stays in the vault. A sale payment that its recipient refuses waits in an escrow for
its owner.

Content is addressed by hash and stored on Arweave and IPFS, and anyone can put a work's files
on-chain.

The **network** is one address: a 2-of-n Safe today, and the account governed by
[TDH](glossary.md#tdh) once the TDH bridge exists. It is the authority over everything that is not fixed. It chooses the modules,
the sale contracts and the settings.

## 2. The permanent core and its promise

A few contracts are deployed once and never replaced. They hold who owns which token (and the
collection's address), the facts of a finished work, and money already owed. They also store
the network's settings for its waiting periods.

| Permanent contract | What it keeps |
| --- | --- |
| `Stream6529` | Ownership of each 1/1, the facts fixed at mint (item, artist, collection, serial, seed), how the first sale ended, and the royalty receiver and rate |
| `StreamEditions6529` | Ownership of each copy, and each edition's maximum, count minted and seal |
| `StreamWorkFacts6529` | Each work's media files, descriptive record, license and pinned renderer, for Stream and every Independent Stream token |
| `StreamDirectory6529` | Where the network's shared modules are (accounts, Independent Stream, the Independent Stream tokens' terms and records), and the unclaimed period |
| `SplitLedger` and its vaults | Money owed to payees. Nobody owns the ledger |
| `RevenueEscrow` | Payments that failed, held for their owner |
| `GovernedVault`, deployed twice | What the network fee recipient and the museum hold. Each moves it only to a destination the network sets |
| `ContentStore` | Bytes put on-chain, which it never removes |

The four `src/core/` contracts are plain: OpenZeppelin tokens, one struct per token, no
assembly, no hand-written decoders, no gas numbers. Some of the other permanent contracts use
assembly. `SplitLedger` uses it for its transient lock, `ContentStore` uses it to read chunks
from contract code, and `GovernedVault` has one assembly block. The libraries `BoundedCall` and
`TokenTransfer` use it too, low-level token calls included. `RevenueEscrow` imports both
libraries, and its own file has no assembly. The two Independent Stream token files have none.
The [glossary](glossary.md#permanent-contract) lists the permanent contracts.

The decision record [ADR 0010, a plain permanent core](adr/0010-plain-permanent-core.md),
states what "permanent" promises:

1. Your token is yours. Once you hold it, nobody can move, freeze or burn it: the network
   cannot, and no module can. A transfer depends on no module and on no other contract of the
   protocol. The one call it makes outside the token is the standard check that a receiver
   with code accepts the token.
2. The work is fixed. Who made it and the item it was minted from never change, and its media
   files never change. Its description never changes once finalized, and a CC0 license can
   never be taken back.
3. Everything else is run by replaceable modules, which the network adds and removes. Waiting
   periods are the network's settings and no promise: at launch an added module waits 7 days
   before it takes effect. Permanent code pays out money already in a split vault or the
   escrow.

**The seam.** A permanent token accepts four things from modules:

- An active minter mints, and records how a sale ended or burns a token it still holds unsold.
- The TERMS module sets the royalty receiver and rate, and may lock the rate.
- The RENDERER module draws a work that is not finalized.
- The RECORDS module edits a work's record within what `StreamWorkFacts6529` allows. It never
  edits the media, never edits after finalize, never moves a work away from CC0 and never
  edits past a lock.

A token accepts nothing else from a module. The one move by anyone but the owner is `rescue`:
the network may move a token that a removed sale contract still holds unsold.

## 3. The modules and who can change them

| Module (replaceable) | Its job |
| --- | --- |
| `EnglishAuction` | The 1/1 sale: start (mint into its custody), bids, credits, settlement, the dispute pause |
| `PackageRegistry` (mint policy) | What may be minted: the approved item, the artist's signature, content rules, the sale terms |
| `UniformEditionAuction` | Creates an edition when it opens, sells it, mints to winners, seals the supply |
| `StreamTerms` (TERMS) | Royalty receiver and rate, and lowering the network's fee share (only down) |
| `WorkRules` (RECORDS) and `WorkDelivery` | Who may edit a record and when, finalize, consent to relicense, and where files are served from |
| `Renderer` (RENDERER) | Builds `tokenURI` for a work that is not finalized |
| `Accounts` (in `StreamDirectory6529`) | Artist accounts, wallets, replacement and recovery, and each artist's payout address, which is where the artist's owed share is paid |
| `IndependentStreamRegistry` (in `StreamDirectory6529`) | Independent Stream listings, delisting, which sale contracts may mint for an Independent Stream token |
| `EconomicsResolver` | Fee recipients and defaults |
| `StatementLog` | Disputes and statements |
| `DependencyRegistry` | Libraries for generative works |
| The entropy module | VRF seeds |

[Architecture](architecture.md) shows the contracts and how they call each other.

**Who changes them.** The network announces a module or adds a sale contract, and anyone
installs it once the waiting period has passed. It removes one at once. Each permanent contract
counts the wait itself. One slot is not the network's: an Independent Stream artist chooses
their own token's RENDERER module, after that token's `moduleDelay`, which the network sets.

**Waiting periods.** Every wait in a permanent contract is a stored value with a launch value.
The network changes it at once, and each change emits an event that carries the old and the
new value. Three of the four have no floor, and zero is allowed. `unclaimedPeriod` is never
under 30 days.

| Setting | Where | Launch value | What a change does to what is already running |
| --- | --- | --- | --- |
| `moduleDelay` | Each token contract and `StreamDirectory6529` | 7 days | An addition already announced keeps the time it was given |
| `rescueDelay` | `Stream6529` (each Independent Stream token has its own) | 14 days | Read when a rescue is attempted |
| `rebindDelay` | `StreamEditions6529` | 14 days | Read when a rebind is attempted |
| `unclaimedPeriod` | `StreamDirectory6529`, read by `SplitLedger`, `RevenueEscrow` and both auctions | 180 days, never under 30 | Read when a forfeit or expiry is attempted |

The escrow also reads `unclaimedPeriod` at every deposit and recovery, and an amount it has
already counted as aged stays aged.

**Numbers compiled into replaceable contracts.** These numbers are fixed in the current
modules. They change only when the network installs a different module.

| Module | Constant | Value |
| --- | --- | --- |
| `Accounts` | `OWN_CHANGE_DELAY`, the wait before an account's own change | 2 days |
| `Accounts` | `REPLACEMENT_NOTICE`, the public notice before a network replacement | 14 days |
| `Accounts` | `CONTEST_LAPSE`, after which a contested replacement lapses unless the network resolves it | 90 days |
| `Accounts` | `FREEZE_PERIOD`, the length of one freeze | 14 days |
| `WorkRules` | `FINALIZE_NOTICE`, the finalize notice | 14 days |
| `EnglishAuction` | `MAX_PAUSE`, the longest dispute pause | 3 days |
| `EnglishAuction` | `REFUSAL_DELAY`, after which a refused settlement may close an Independent Stream sale | 2 days |
| `UniformEditionAuction` | `CLOSE_OFFSET`, the edition close after the 1/1's end | 15 minutes |
| `UniformEditionAuction` | `ABANDON_DELAY`, the wait after its close before an edition sale may be abandoned | 21 days |

Limits on the work of one transaction (payees per vault, chunks per file, name lengths) are
compiled into every contract that has them, permanent or replaceable.

**Role delays.** The network acts through one OpenZeppelin `AccessManager`, with delay classes
of none, 24 hours, 3 days and 7 days. These are the network's too: one 7-day action can remap a
function or change a class, so a class's delay holds until such a remap changes it. The
[role matrix](audit/roles.md) is the full map, and
[trust assumptions](audit/trust-assumptions.md) says what the network can do, to whom and how
fast.

## 4. How a sale flows

The [specification](spec/README.md) states the rule behind each step, by rule ID.

**A curated 1/1.**
1. Curation approves the work, and the artist and every party sign the item.
2. Anyone calls `start` on `EnglishAuction`, or on `SaleStarter`, which also deploys the work's
   split vaults and opens its record in the same transaction. The auction asks the mint policy,
   which checks the item and returns the mint facts and the sale terms. The auction mints the
   token into its own custody and opens a 24-hour clock (a governed value).
3. Bidders bid in ETH. An outbid bid becomes a credit its owner claims.
4. Anyone calls `settle` after the end. The auction records the sale on `Stream6529` (the price
   is logged), delivers the token, and pays the seller's split vault and the network. An unsold
   token goes to the museum the network names.
5. A release pays each payee's share from the split vault. Royalties on later sales arrive at
   the receiver `Stream6529` stores.

**An edition.** When the master's sale is open, the edition auction calls
`StreamEditions6529.create` once with the maximum and royalty and takes bids at one clearing
price. It closes 15 minutes after the master, or at its soft end if that is later, seals the supply and mints each winner's copies
when they claim.

**An Independent Stream work.** The artist's own token mints only through sale
contracts the Independent Stream module allows. Collaborators consent to the item and its royalty
rate. An unsold Independent Stream work waits in the network's sale contract and can be offered
again there.

**A finished work.** The artist finalizes the record. Once the first sale has an outcome, anyone
can record a notice and finalize the record 14 days later. `StreamWorkFacts6529` then freezes the
description and pins the renderer that draws it. A CC0 license never changes.
