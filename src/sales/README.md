# sales

A sale contract is a replaceable module. A token lets it mint only while it is an active
minter of that token, so a new sale method is a new contract. The
network adds a minter with `addMinter`, which takes effect after the token's `moduleDelay`,
and removes one with `removeMinter`, which takes effect at once.

`EnglishAuction` sells the 1/1s of 6529 Stream and of Independent Stream contracts.
`UniformEditionAuction` sells 6529 Stream Editions beside them, at one price per edition
([ADR 0005, the edition auction and 6529 Stream Editions](../../docs/adr/0005-stream-editions-auction.md),
[ADR 0010, a plain permanent core](../../docs/adr/0010-plain-permanent-core.md)). Every bid is
in ETH.

The `AUC-*` rules are in [Stream and auctions](../../docs/spec/stream-and-auctions.md).
`DSP-13` to `DSP-23` are in
[Disputes and statements](../../docs/spec/disputes-and-statements.md). The `EA-*` rules are in
[Editions and sales](../../docs/spec/editions-and-sales.md), and `CUR-24` is in
[Curation](../../docs/spec/curation.md).

The decisions behind these contracts are in
[ADR 0001, section 5, sales and auctions](../../docs/adr/0001-v1-scope.md#5-sales-and-auctions),
with [section 6, 6529 Editions](../../docs/adr/0001-v1-scope.md#6-6529-editions),
[section 12, disputes](../../docs/adr/0001-v1-scope.md#12-disputes) and
[section 16, 6529 Independent Stream](../../docs/adr/0001-v1-scope.md#16-6529-independent-stream).
[ADR 0003, sales and auctions](../../docs/adr/0003-build-time-decisions.md#sales-and-auctions-amends-adr-0001-5-6-and-9)
amends them. What the network must trust in an admitted sale contract is under
[admitted sale adapters](../../docs/audit/trust-assumptions.md#admitted-sale-adapters), and the
accepted limits are under
[sales and auctions](../../docs/audit/known-limitations.md#sales-and-auctions).

## Files

| File | What it is |
| --- | --- |
| `EnglishAuction.sol` | The English auction for 1/1 works. It implements [`IEnglishAuction`](../interfaces/IEnglishAuction.sol). |
| `UniformEditionAuction.sol` | The shared base `UniformEditionAuctionBase`, and the deployment for 6529 Stream Editions. |
| `UniformEditionAuctionLens.sol` | The views of the edition auction, and the checks its `open` and `abandon` consult. |
| `SaleStarter.sol` | A helper with no storage and no roles that starts a 6529 Stream sale in one transaction. |
| `UniformClearing.sol` | An internal library of pure functions that computes the uniform-price clearing. |

### `EnglishAuction`

Anyone starts a sale. `start` asks the token's mint policy
([`IMintPolicy`](../interfaces/core/IMintPolicy.sol)) and mints the work into the auction's own
custody with `IStream.mint`. The policy is the package registry for 6529 Stream, and the
directory's Independent Stream module for any other token.

A bid in the last window before the end moves the end later (`AUC-17`). An outbid bid becomes a
credit that only its payer claims (`AUC-18`). `settle` records the outcome in the token with
`recordPrimarySale`, pays the seller and the network, and delivers the work. A wallet that
refuses its payment is paid through the revenue escrow (`AUC-23`). A recipient that refuses
the work leaves a pending delivery, and the settlement still completes (`AUC-21`).

The auction answers its own views and has no lens.

### `UniformEditionAuction` and its lens

`UniformEditionAuctionBase` holds the writes of
[`IUniformEditionAuction`](../interfaces/IUniformEditionAuction.sol), and `lens` and
`storageAt` of
[`IUniformEditionAuctionStorage`](../interfaces/IUniformEditionAuctionStorage.sol). The
deployment for Independent Stream pairs is in [`src/independent`](../independent/README.md).

An edition sale follows the sale of its 1/1 master. It closes 15 minutes after the master's
sale ends (`CLOSE_OFFSET`, compiled), or later while its own soft close extends it (`EA-10`,
`EA-17`). Settlement runs in calls of bounded gas, each permissionless. Winners claim their copies, which
the auction mints with `IEditions.mint`. From 21 days after the close (`ABANDON_DELAY`),
anyone can abandon a sale that paid nothing and has nothing to settle against (`EA-19`).

[`IUniformEditionAuctionLens`](../interfaces/IUniformEditionAuctionLens.sol) holds every view,
the settings of the edition auction contract included. The code calls that contract the
adapter. The lens computes each view from the adapter's storage words. It has no storage and is bound to no adapter: it reads the words of its caller. It is
deployed in its own transaction, and the adapter's constructor pins its code hash and checks
its wiring. The adapter forwards its views to the lens through a fallback.

`open` calls the lens's `masterTerms`:

- It checks the package item against the master token and the 1/1's sale.
- For 6529 Stream Editions it asks the package registry whether the item's package is still
  approved (`isApprovedItem`, `CUR-24`).
- It reads the economics a new edition locks.
- It deploys the split wallets of the seller and the royalty receiver (`EA-20`).

`open` then creates the edition with `IEditions.create`, which makes the auction the
edition's only minter. At settlement the auction pays the network's fee to the recipient the
economics resolver names then, or to the recipient the sale named at open when the resolver
names none (`EA-12`).

### `SaleStarter`

`SaleStarter.start` starts the English auction of a 6529 Stream work and deploys the work's
seller vault, a split wallet. It deploys the royalty vault when the royalty receiver is not
the seller. It then opens the work's record in `StreamWorkFacts6529`. If one step fails, the
whole transaction reverts.
`start` and `startWithBid` on the auction stay permissionless.

### `UniformClearing`

`UniformClearing` computes the clearing on the prices of
[`StepLadder`](../interfaces/types/StepLadder.sol), the first-in-first-out split of the cut
step, and the what-if quote. The lens, the adapter's sweep and the Halmos proofs share it.

## Entry points

### `EnglishAuction`

| Caller | Calls | Rules |
| --- | --- | --- |
| Anyone | `start`, `startWithBid`, `bid`, `settle` | `AUC-3`, `AUC-14` to `AUC-17`, `AUC-20` to `AUC-24` |
| Anyone, for an Independent Stream sale | `settleOrRefund`, `restart` | `AUC-28`, `AUC-45` to `AUC-48`, `AUC-55` |
| Anyone | `expireCredit`, `sendRescuedToMuseum` | `AUC-51`, `AUC-58` |
| A bidder | `claim`, `withdrawBid`, `claimDelivery` | `AUC-18`, `AUC-21`, `AUC-59`, `DSP-15` |
| The `PAUSER` role, no delay | `pause(saleId, disputeRef)`, `pause()` | `AUC-13`, `AUC-26`, `DSP-13`, `DSP-14` |
| The `NETWORK` role, no delay | `resume`, `cancel`, `unpause` | `DSP-16` to `DSP-19` |
| The `PARAMETER_SETTER` role, 24 hours | `setConfig` | `AUC-30` |
| The `SUCCESSOR_SETTER` role, 7 days | `setStreamPolicy` | `AUC-30` |

`claim` pays a bidder its credits. `withdrawBid` is for the high bidder, and only while the
sale is paused for a dispute. `claimDelivery` sends a pending delivery: the winning bidder
sends it to any address, and the recipient it named sends it to itself, or to any address from
14 days after the end (`REDIRECT_DELAY`).

`expireCredit` sends the network the aged part of a credit once that part has waited the
directory's `unclaimedPeriod`. The opening bid and the increment floor are settings of the
asset allowlist and are not part of `setConfig`.

### `UniformEditionAuction`

| Caller | Calls | Rules |
| --- | --- | --- |
| Anyone | `open`, `bid`, `settle`, `claimBidFor`, `abandon`, `expireCredit`, the views | `EA-1`, `EA-4`, `EA-8` to `EA-13`, `EA-16`, `EA-17`, `EA-19`, `EA-20` |
| An edition bidder | `raise`, `claimBid`, `claim` | `EA-4`, `EA-5`, `EA-9`, `EA-16` |
| The `PAUSER` role, no delay | `pause()` | `EA-15` |
| The `NETWORK` role, no delay | `unpause()`, `adopt`, `closeEdition` | `EA-21` |
| The `PARAMETER_SETTER` role, 24 hours | `setConfig`, `setLimits` | `EA-15`, `EA-18` |
| The `SUCCESSOR_SETTER` role, 7 days | `setTarget` | |

An edition bid is firm: the auction has no function that withdraws one (`EA-5`).

Integrators find the call sequences and errors in
[Buying, bidding and settling](../../docs/integrators/buying-bidding-settling.md), and the
events with their order in
[Events and indexing](../../docs/integrators/events-and-indexing.md#englishauction). The role
matrix lists the selectors of [`EnglishAuction`](../../docs/audit/roles.md#englishauction) and
[`UniformEditionAuction`](../../docs/audit/roles.md#uniformeditionauction).

## Developer notes

### The English auction

- One sale is one `Sale` struct of up to five slots. Slot one holds the token and the token
  ID. Slot two is written at start and holds the seller and the fee share the policy answered,
  the end, the status and three flags. Slot three holds the high bidder and the bid, from the
  first bid. Slot four is written only for a recipient other than the bidder, or for a dispute
  pause. Slot five is written only when a work is offered again, and holds the time of the
  latest `restart`.
- A credit is one `AgedCredits.Credit` per account, in one storage word: `total` (104 bits),
  `aged` (104 bits) and `since` (48 bits). Only the aged part can expire. Money credited
  while a wait runs joins `total` only, and starts its own wait when the aged part leaves.
- At settlement the seller gets `floor(price × (100,000 − share) / 100,000)`, where `share` is
  the fee share stored in the sale. The policy answers it at the start, and a `restart` stores
  the share in force then. The network gets the rest, paid to the recipient the economics
  resolver names at settlement (`networkFeeRecipient(product)`).
- An unsold 6529 Stream work is recorded `UNSOLD` and sent to the museum the resolver names at
  settlement (`AUC-24`). An unsold Independent Stream work gets no outcome and stays in
  custody. Anyone can offer it again with `restart` while the Independent Stream module still
  serves the token (`isActive`), whether or not the auction can still mint new works.
- `restart` is accepted from 15 minutes after the last sale's end (`RESTART_DELAY`, the same
  15 minutes as the edition auctions' `CLOSE_OFFSET`). It reuses the sale ID, and `auctionClock`
  answers when it happened. `restart` reverts while starts are paused.
- From 2 days after the end of an Independent Stream sale (`REFUSAL_DELAY`), `settleOrRefund`
  calls `settle` on the auction itself with exactly `refusalGas`. `refusalGas` is the one
  governed gas bound of the auction, and `setConfig` can only raise it (`AUC-47`). If that call
  fails, the sale closes, the standing bid is credited back, and the work stays in custody for
  `restart`. `settleOrRefund` takes no reentrancy guard itself. It reverts when called inside
  a guarded call of the auction, or of the escrow, which it asks through the escrow's
  `locked()` view.
- When the network has rescued a work (`IStream.rescue`), `settle` closes the work's sale
  with the standing bid credited back. The sale ends `CANCELLED`, so an edition sale that
  followed it is void. A rescued work that the auction holds at that moment goes to the museum
  (`AUC-36`, `AUC-56`). `sendRescuedToMuseum` does the same for a rescued work that reaches the
  auction after its sale closed (`AUC-58`).
- `unpause`, `resume` and the dispute `cancel` add no wait of their own. The network can call
  `resume` and `cancel` at any moment of the dispute pause, which lasts at most 3 days
  (`MAX_PAUSE`, `DSP-16`). It lifts the start pause with `unpause` at once.
- The [audit scope](../../docs/audit/scope.md#sale-contracts-minters) lists `EnglishAuction`
  at 2,222 bytes under the EIP-170 limit.

### The edition auction

- The lens reads the adapter's words with `storageAt(slot)`. It computes each slot from the
  adapter's layout, in its `_SLOT_*` constants, so a change to the adapter's state variables
  must change the lens too. `test_StorageWord_TheLensFollowsTheAdaptersLayout` checks that
  they agree.
- Per sale the adapter stores a state word that every bid writes, a payout word written at
  open and a result word written at settlement. Live units take eight steps to a word, and
  each bid takes one word. Departure logs exist only in capped sales.
- `setConfig` writes one record per change, and a sale stores the 24-bit ID of its record. The
  payout gas shares the settings word. A sale's state word stores its times in 32 bits, and
  `_u32` reverts with `ClockOverflow` for a larger value.
- One call of `settle` scans at most 24 live words. The call that finishes the scan sweeps at
  most 16 departures, and each later call at most 96. Each settler's progress has its own
  slot: a call continues its caller's sweep (`settlementOrderFor`), and the first settler to
  sweep every departure settles the sale. An order that skips a departure stops only its own
  sender's progress (`EA-8`).
- A differential fuzz test checks the adapter's settlement, with its Yul scan, against
  `UniformClearing.clear`. The nightly workflow runs it 10,000 times.
- The edition auction's write path is 1,041 bytes under the EIP-170 limit in the audit scope.
  That is why its views are in a lens. `auctionClock`, from `IEnglishAuctionClock`, is what the
  edition auction reads of the English auction.
- The 1/1's end only moves later, so the sale caches it. A bid reads `auctionClock` only when
  it lands within the soft-close window of the cached close, or later. Settlement always reads
  it.
- A `restart` of a 1/1 comes at least 15 minutes after that 1/1's end as the English auction
  wrote it. From the restart, an edition sale opened before it reads its 1/1 as settled and
  keeps the end it recorded. The sale is closed by then unless a soft close is still running
  or it recorded a later end than the one written. A later sale of the work changes nothing
  in it (`EA-17`).
- When a dispute is upheld and the 1/1's sale is cancelled, the edition sale is void and every
  bid is refunded in full at its claim (`EA-13`).
- After the network has rebound an edition to this auction (`rebind` on the editions token),
  the network's `adopt` opens the sale of that edition when it has no copy minted and no
  seal (`EA-21`). `closeEdition` seals an edition the network moved here for which no sale
  was opened here.
- The lens reads a departure log four entries per storage word and sorts it with a heapsort
  whose sift-down is in Yul. `LIM-EA-17` in
  [known limitations](../../docs/audit/known-limitations.md#the-edition-auction) gives the
  sizes at which its whole-log views no longer fit a 50M `eth_call`: about 9,000 departures at
  one step for `clearing` and `quote`, and about 7,000 for `settlementOrder`. Those figures
  were measured through the adapter with the log in its worst order. The lens test `test_Lens_SixHundredDeparturesInReverseOrderStayCheap` builds a log of 600
  departures.

### Gas and tests

- [ADR 0004](../../docs/adr/0004-gas-budgets-under-glamsterdam.md#the-table) gives, for
  each operation, the gas under Prague pricing, its ceiling, the new storage slots and the gas
  of the Sepolia receipt. `UniformClearingGas.t.sol`
  measures a clearing over all 336 steps under Forge.
- `test/sales/` holds three folders. `auction/`
  holds the English auction's tests with its invariant suite. `edition/` holds the edition
  auction's tests on mocks, with its golden vectors. `uniform/` holds the tests of
  `UniformClearing`. `PauseWindow.t.sol` checks that `resume`, `cancel` and `unpause` add no wait
  after a pause.
- [Testing](../../docs/testing/README.md) gives the commands for each test layer. For one
  module's unit tests it is `forge test --match-path "test/<module>/*"`.
  [`test/integration/`](../../test/integration/README.md) runs both auctions with the other
  contracts deployed.
