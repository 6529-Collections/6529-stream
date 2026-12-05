# Buying, bidding, settling and claiming

Anyone can start, bid on and settle a 6529 Stream auction, and every sale is in ETH. A
marketplace, wallet, relayer or keeper needs four flows: the 1/1 auction, the edition auction,
claiming what is owed, and reading royalties.

> Pre-audit. See the [project status](../../README.md#status).

The sale contracts are replaceable modules. A replacement keeps the flow described here, and can
change a function signature or an error, so take those from the exported ABIs
([`abi/`](../../abi)). The rules behind each step have IDs in the specification:
`AUC-n` in [Stream and auctions](../spec/stream-and-auctions.md#rules-and-invariants), and
`ED-n` and `EA-n` in [Editions and sales](../spec/editions-and-sales.md#rules-and-invariants).
The payout rules are `ECO-n` in
[Economics and payouts](../spec/economics-and-payouts.md#rules-and-invariants).
[Events and indexing](events-and-indexing.md) lists what each step logs.

## Contracts you call

| Contract | You call it to |
| --- | --- |
| `EnglishAuction` | start, bid, settle, claim credits, claim a pending delivery |
| `UniformEditionAuction` | open an edition's sale, bid, raise, settle, abandon, claim |
| `SaleStarter` | start a 1/1 with its payout vaults and record in one transaction (the network's keeper uses it) |
| `Stream6529` ([`IStream`](../../src/interfaces/core/IStream.sol)) | read works (`workOf`, `ownerOf`), `royaltyInfo`, check minters (`isMinter`) |
| `StreamEditions6529` ([`IEditions`](../../src/interfaces/core/IEditions.sol)) | read editions (`editionOf`), `royaltyInfo` |
| `PackageRegistry` ([`IMintPolicy`](../../src/interfaces/core/IMintPolicy.sol)) | check approvals, acceptances and move nonces; `preview` a start; get the move digest |
| `VrfEntropyModule` | request a VRF seed |
| `RevenueEscrow` | flush refused payouts |
| `SplitLedger`, `ClaimRouter` | release split-vault shares, singly or in batches |

Simulate every write with `eth_call` and take the gas limit from `eth_estimateGas`.

## Starting an auction

Starting is permissionless. One transaction asks the mint policy, mints the work into the
auction's custody and starts the clock:

```solidity
function start(address token, bytes calldata request) external returns (uint256 saleId);
function startWithBid(address token, bytes calldata request, address recipient)
    external payable returns (uint256 saleId);
function saleIdOf(address token, uint256 tokenId) external pure returns (uint256);
```

- `request` is `abi.encode(StreamMintRequest)`, which the mint policy reads: the approved
  package root, the item exactly as published, its Merkle proof (at most 32 nodes), and the
  lead artist's move signature (nonce, deadline, `abi.encodePacked(wallet, signature)`).
- The sale ID is `uint256(keccak256(abi.encode(token, tokenId)))`.
- `startWithBid` also places the first bid. `msg.value` is the bid.

### Check before you submit

Before you send a start, check that:

- the root is `APPROVED`, and every party accepted it;
- the move is unexpired and its nonce unused;
- no live token holds the content (`Stream6529.tokenOfContent`), or the content was released
  for this artist;
- for a VRF item, the seed is delivered;
- the lead artist's account is not frozen or changing;
- the auction is not paused.

`PackageRegistry.preview` answers the mint facts and terms a start would get.

### Check each item before anyone signs

The item rules are enforced when a sale starts. Approval and acceptance do not check them, and
a signed package cannot be corrected: a broken item means a new package and new signatures. So
call `PackageRegistry.preview(stream, abi.encode(StreamMintRequest))` for every item first.

`preview` reads only the item and the package root of the request, so the proof and the move
can be empty. It works before any party has accepted: a party with no identity yet counts as
the artist its first acceptance creates. It runs every item check a start runs and reverts
with the same errors. The checks cover:

- the sale kind and currency;
- the seed policy and seed;
- the license ID;
- the content and edition fields;
- the party and payee rules (`InvalidItem`).

The party and payee rules are:

- the lead is an `ARTIST`, and the parties are distinct artists;
- there are no more payees than parties, and every payee is a party, by account or by artist
  ID;
- payees are strictly ascending by `(artistId, account)`, with exactly one of the two set;
- no share is zero, and the shares sum to 100,000;
- no fixed payee equals the lead artist's account.

`preview` cannot check what exists only once the package is signed, or what the chain decides
at the start:

- the approval of the root, the proof, the acceptances and the move;
- the content rules. An item whose content a live token already holds, or whose content is
  reserved after a burn, passes the preview and is refused at the start. Read
  `Stream6529.tokenOfContent` and `PackageRegistry.releasedTo`;
- that a VRF item's seed is delivered;
- the media files, which the record checks when it is opened.

### The move signature

Any wallet of the lead artist's account signs
`MoveToStream(bytes32 packageRoot,bytes32 itemHash,uint256 nonce,uint64 deadline)` in the
package registry's EIP-712 domain. `PackageRegistry.moveDigest` returns the digest. Use nonces
in order from 0. Any wallet of the account revokes an unused nonce with `revokeMove`.

## Bidding

- The first bid is at least the opening bid (0.05 ETH at launch). Each later bid adds at least
  the larger of 5% of the high bid and 0.001 ETH. Read `minimumBid(saleId)`.
- A bid in the last 15 minutes moves the end to 15 minutes after the bid.
- An outbid bid is credited to its payer. Claim it with `claim`. Credits are never pushed.
- During a dispute pause the auction refuses bids, and the high bid stays.

## Settling

Anyone settles after the end, with `settle(saleId)`.

- **With a bid**, the work goes to the winner, and the auction pays the seller and the network.
  If the recipient's wallet refuses the work, it waits as a pending delivery, claimed with
  `claimDelivery`. A payment a wallet refuses goes to the escrow.
- **With no bid**, a 6529 Stream work goes to the museum. An unsold Independent Stream work
  stays in the auction, and anyone can offer it again with `restart(saleId)` from 15 minutes
  after the sale's end.

### Gas the caller must forward

Take the gas limit from `eth_estimateGas`. The auction refuses a settler that does not forward
the delivery gas (300,000) and the payout gas (100,000 per wallet).

An Independent Stream token that refuses to settle can be closed with `settleOrRefund(saleId)`
from 2 days after the end. The bid is credited back.

### Keeper checklist

- Settle every ended sale.
- Flush escrow credits to their wallets.
- Deploy vaults before they are named (the policy does this at start).
- Expire only credits that have waited the unclaimed period in force.

## Edition auctions

- **Open** (anyone) from the 1/1's start until its close. The keeper batches it with the start.
  Opening creates the edition.
- **Bid** on a step of the price ladder with a quantity, and pay exactly
  `quantity × stepPrice`.
  `quote` and `lowestWinningStep` say what a new bid would win. **Raise** moves a whole bid up for
  the difference. Bids cannot be lowered or withdrawn.
- **Close** 15 minutes after the 1/1's final end, plus any soft-close extension.
- **Settle** after the 1/1 settles or is cancelled. A capped sale with holes can take several
  calls: pass the departure order `settlementOrderFor` returns.
- **Claim** each bid with `claimBid`, or let anyone claim it for you with `claimBidFor`. The
  claim mints the copies won and refunds the rest.
- A cancelled 1/1 voids its edition sale and refunds every bid. A 1/1 sale that closed because
  the network rescued its work (`RescuedSaleClosed`) reads as cancelled too.

## Claiming

| What | How |
| --- | --- |
| Auction credits | `claim(...)` by the account |
| Escrow credits | anyone flushes a credit to its own wallet |
| A fixed payee's vault share | anyone calls `release` for it; it pays only that payee |
| An artist's vault share | the artist's current payout address calls `release`, `releaseTo`, or signs a release someone else submits |
| Batches | `ClaimRouter` |

Anyone can send the network money that has waited unclaimed longer than the unclaimed period
in force (180 days at launch). Only the part that has itself waited that long moves.

## Royalties for marketplaces

`royaltyInfo(tokenId, price)` on Stream and Editions returns the stored receiver and exactly
`floor(price × rate / 100,000)`. It asks no other contract. The receiver is a split vault: pay it
ETH directly, or ERC-20s by transfer. The rate is 6.529% at launch.
