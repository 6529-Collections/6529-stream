# Buying, bidding, settling and claiming

Anyone can start, bid on and settle a 6529 Stream auction, and every sale is in ETH. A
marketplace, wallet, relayer or keeper calls the contracts to run the 1/1 auction and the
edition auction, to claim what is owed and to read royalties.

> Pre-audit. See the [project status](../../README.md#status).

The sale contracts are replaceable modules, and a replacement can change a function signature
or an error. Take both from the exported ABIs ([`abi/`](../../abi)), which describe the code on
`main`. Each rule has an ID in the specification: `AUC-n` in
[Stream and auctions](../spec/stream-and-auctions.md#rules-and-invariants), `ED-n` and `EA-n`
in [Editions and sales](../spec/editions-and-sales.md#rules-and-invariants), and `ECO-n` for
payouts in [Economics and payouts](../spec/economics-and-payouts.md#rules-and-invariants).
Each specification page names the Foundry tests beside the rule they cover. Sales also ran on
Sepolia. The log of each run lists every transaction and what did not run:
[round r7](../../deployments/11155111/flows-r7.md),
[round r8](../../deployments/11155111/flows-r8.md) and
[round r10](../../deployments/11155111/flows-r10.md).

## Contracts you call

| Contract | You call it to |
| --- | --- |
| `EnglishAuction` | start, bid, settle, claim credits, claim a pending delivery |
| `UniformEditionAuction` | open an edition's sale, bid, raise, settle, abandon, claim. It forwards its views to `UniformEditionAuctionLens`, so call them on the auction's address with `abi/full/UniformEditionAuction.json` |
| `SaleStarter` | start a 1/1, deploy its payout vaults and open its record in one transaction; the reference keeper uses it |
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

Check that:

- the root is `APPROVED`, and every party accepted it;
- the move is unexpired and its nonce unused;
- no live token holds the content (`Stream6529.tokenOfContent`), and content that a burned
  work held was released for this artist (`PackageRegistry.releasedTo`);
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
- the media files, which `StreamWorkFacts6529.open` checks against the item's `mediaHash`.

### The move signature

Any wallet of the lead artist's account signs
`MoveToStream(bytes32 packageRoot,bytes32 itemHash,uint256 nonce,uint64 deadline)` in the
package registry's EIP-712 domain. `PackageRegistry.moveDigest` returns the digest. A nonce
is a bit in a per-artist bitmap, so any unused nonce works, in any order. You can count up from 0. Any wallet of the account revokes an unused nonce with `revokeMove`.

## Bidding

- The first bid is at least the opening bid. Each later bid adds at least the larger of a
  share of the high bid and a floor.
  `minimumBid(saleId)` returns the smallest bid the auction accepts now, and a lower bid
  reverts with `BidTooLow`.
- A bid in the last `extensionWindow` seconds moves the end to `extensionWindow` seconds after
  the bid. Read the window from `config()`.
- The auction credits an outbid bid to its payer and does not send it. The payer calls
  `claim(to)`.
- The network can pause a live auction once for a dispute, for at most 3 days. During the
  pause the auction refuses bids. The high bid stays unless the high bidder calls
  `withdrawBid(saleId)`: the auction then credits the bid back, and the sale has no bid. The
  withdrawn amount is no reserve. After the pause the first bid is again at least the opening
  bid, and the auction does not restore a bid the withdrawn one outbid: its bidder bids again.

The opening bid, the increment share, the increment floor and the window are governed
settings, read when each bid is placed. At launch they are 0.05 ETH, 5%, 0.001 ETH and
15 minutes.

## Settling

Anyone settles after the end, with `settle(saleId)`.

- With a bid, the auction pays the seller and the network, and delivers the work to the bid's
  recipient. If the recipient's wallet refuses the work or hands it back, it waits as a
  pending delivery. The winning bidder can call `claimDelivery(saleId, to)` with any `to` at
  any time. The recipient can claim to itself at any time, and to another address only from
  14 days after the auction's end. A claim delivers once the work has left the auction: a `to`
  that hands it back reverts with `InvalidRecipient`, and the delivery stays pending. A
  payment a wallet refuses goes to the revenue escrow.
- With no bid, a 6529 Stream work goes to the museum. An unsold Independent Stream work stays
  in the auction, and anyone can offer it again with `restart(saleId)` from 15 minutes after
  the sale's end. An earlier call reverts with `RestartTooEarly`.

### Gas the caller must forward

`settle` reverts with `DeliveryInsufficientGas` when the caller does not forward the delivery
gas (300,000) in full, and with `PaymentInsufficientGas` when it does not forward the payout
gas (100,000 per wallet). Both figures are constants of `EnglishAuction` on `main`.

### A sale whose token refuses to settle

From 2 days after the sale's end, anyone can call `settleOrRefund(saleId)` on an Independent
Stream sale. Forward the refusal gas (`config().refusalGas`) in full. The call attempts the
settlement. If the attempt fails, the sale closes and the auction credits the bid back. An
earlier call reverts with `RefusalTooEarly`, and a call for a 6529 Stream sale reverts with
`SaleNotRefusable`.

### Keeper checklist

- Settle every ended sale.
- Flush each `RevenueEscrow` credit to the wallet it is owed to.
- After a start that did not go through `SaleStarter`, create each missing vault with
  `SplitFactory.createWallet` and open the record with `StreamWorkFacts6529.open`.
- Expire only credits that have waited the unclaimed period in force.

The [reference keeper](../../keeper/README.md) lists every step it takes and when each is due.

## Edition auctions

1. Open the sale. Anyone can call `open(token, id, data)` from the 1/1's start until the
   edition sale's close. `token` is the edition contract and `id` is the master's token ID.
   For 6529 Stream Editions, `data` is
   `abi.encode(PackageItem item, bytes32 packageRoot, bytes32[] proof)`: the master's item and
   the package it was approved in, which must still be approved. Opening creates the edition.
   A second `open` reverts with `AuctionExists`. One with less than `softWindow` (5 minutes
   at launch) left before the close reverts with `BiddingClosed`, unless the 1/1 is paused.
2. Bid a quantity on a step of the price ladder, and pay exactly
   `quantity × stepPrice(saleId, step)` as `msg.value`. In a capped sale
   (`auction(saleId).maxCount` above zero) a quantity above the cap reverts with
   `InvalidQuantity`, in `bid` and in both views below. `quote(saleId, step, quantity)` says
   how many copies a new bid would win if the sale closed now.
   `lowestWinningStep(saleId, quantity)` returns the lowest step at which a new bid of
   `quantity` copies would win at least one copy. At the cut step such a bid can win fewer
   than `quantity`. `raise` moves a whole bid to a higher step for the difference. Bids
   cannot be lowered or withdrawn.
3. Check the 1/1 before you wait. A cancelled 1/1 voids its edition sale, and
   `endTimes(saleId).oneOfOneState` reads `CANCELLED` for it. A 1/1 sale that closed because
   the network rescued its work (`RescuedSaleClosed`) counts as cancelled too. While the
   edition sale is still `OPEN`, anyone can call `settle(saleId, order)` with an empty `order`
   at once, whatever the time (EA-11). That call voids the sale and returns `true`. Then go to
   step 6: every bid is refunded in full. Do not call `settle` on a sale that is already
   `VOID`, because the call reverts with `InvalidAuctionState`. `auction(saleId).status` gives
   the status.
4. Otherwise wait for the close. The sale closes 15 minutes after the 1/1's final end, or at
   the end of a soft-close extension if that is later. `endTimes(saleId)` returns both.
5. Settle. Anyone can call `settle(saleId, order)` once the sale has closed and the 1/1 is
   settled. Settlement can take several calls, so call until `settle` returns `true`. Pass an
   empty `order` unless the sale is rationed, which `clearing(saleId).rationed` says. In a
   rationed sale, pass `settlementOrder(saleId)` on your first call. On each later call, pass
   what `settlementOrderFor(saleId, settler)` returns for your address.
6. Claim each bid. `claimBid(saleId, bidId, to)` mints the copies won to `to` and sends the
   refund there. Anyone can call `claimBidFor(saleId, bidId)` in the bidder's place: it mints
   the copies to the bidder and credits the refund to the bidder.

## Claiming

| What | How |
| --- | --- |
| Auction credits | the credited account calls `claim(to)` on `EnglishAuction`, or `claim(currency, to)` on an edition auction |
| Escrow credits | anyone calls `flush(wallet, asset)`; the escrow pays only `wallet` |
| A fixed payee's vault share | anyone calls `release` for it; it pays only that payee |
| An artist's vault share | the artist's current payout address calls `release` or `releaseTo`, or signs a release someone else submits |
| Several vault shares in one transaction | call `ClaimRouter` |

Anyone can call `expireCredit(account)` on `EnglishAuction`, or
`expireCredit(account, currency)` on an edition auction, once a credit has waited longer than
the unclaimed period in force (180 days at launch). The call sends the network's fee recipient
only the part that has itself waited that long.

## Royalties for marketplaces

`royaltyInfo(tokenId, price)` on Stream and Editions returns the stored receiver and exactly
`floor(price × rate / 100,000)`. It asks no other contract. The receiver is a split vault: pay it
ETH directly, or ERC-20s by transfer. The rate is 6.529% at launch.
