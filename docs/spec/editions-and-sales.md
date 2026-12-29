# Editions and sales

6529 Stream Editions (`StreamEditions6529`) is the one shared ERC-1155. Each edition belongs to a 6529 Stream work of kind 1 (the master) and has the master's token ID. `StreamEditions6529` records who owns each copy and each edition's supply. It is a [permanent contract](../glossary.md#permanent-contract) ([ADR 0010](../adr/0010-plain-permanent-core.md)): it is deployed once, and it contains no `delegatecall` and no `selfdestruct`, so no call replaces its code. What the contract stores for an edition still changes. Its minter mints copies up to the maximum and seals its supply. The `TERMS` module sets its royalty receiver and rate. The network rebinds it to another minter while it has no seal.

The rules for creating and selling an edition are in its sale contract, the replaceable `UniformEditionAuction`, which sells copies beside the master's 1/1 auction.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`StreamEditions6529`](../../src/core/StreamEditions6529.sol) on [`EditionsBase`](../../src/core/EditionsBase.sol) ([`IEditions`](../../src/interfaces/core/IEditions.sol)) | permanent | ERC-1155, ERC-2981 and ERC-4906. An active minter calls `create` and becomes the edition's only minter, which calls `mint` and `seal`. The network calls `rebind`. Holders `burn` their own copies. The `TERMS` module sets royalties. The master's renderer draws `uri`. |
| [`UniformEditionAuction`](../../src/sales/UniformEditionAuction.sol) and its lens | module (minter) | Opens an edition's sale: checks the master, works out the seller, fee share and royalty receiver, deploys the split wallets and creates the edition. Takes bids on a price ladder, clears at one price, and mints copies as winners claim. |
| [`EditionRules`](../../src/editions/EditionRules.sol) | library | Checks an edition's terms: a nonzero sale kind and at most 64 bytes of params (`isValid`). |
| [`IndependentEditionAuction`](../../src/independent/IndependentEditionAuction.sol) | module (minter) | The same auction for an Independent Stream creator's editions ([Independent Stream](independent-stream.md)). |

## Primary proceeds

An edition sale uses the primary network share committed by its master's signed item terms, including for Independent Stream editions. Settlement applies that share only to paid proceeds. The creator-side amount uses floor rounding and the network receives the remainder; collaborator payee shares divide the creator-side amount using cumulative floor accounting. Rounding dust stays in the split vault and is never assigned to the last payee. A 100,000 network share leaves no creator-side primary proceeds. Parameters without the exact envelope tag retain existing adapter behavior, and secondary royalties are unchanged.

## The edition token

The sale contract creates an edition once, in one call: `create(editionId, maxSupply, royaltyReceiver, royaltyRate)`. Only an active minter can create one, and the edition's minter is that sale contract.

Only the edition's minter mints: `mint(to, editionId, amount, unitPrice)`. The unit price is logged and not stored. The token checks the amount against the room left and sets no minimum: a mint of zero copies moves nothing and logs `EditionMinted` with amount 0. No test mints zero. The uniform auction mints only for a bid that won at least one copy. Copies minted never exceed the maximum, and burned copies still count as minted.

The minter seals the supply once, at a number between the copies minted and the maximum. A sealed maximum never grows. A removed minter seals nothing, and it mints only an edition it sealed before its removal. Winners of a sale that sealed its edition therefore still claim their copies after the sale contract is removed.

If the minter of an unsealed edition was removed, the network can `rebind` the edition to another active minter once `rebindDelay` has passed since the removal. Copies already minted stay. The network can then have the new sale contract `adopt` the edition and open its sale, if no copy was minted (EA-21).

The royalty receiver and rate are stored for each edition. They are set at creation, with the master's rate, and changed only by the `TERMS` module. `royaltyInfo` asks no module.

| Setting (network's, changed at once, zero allowed) | Launch value |
| --- | --- |
| `moduleDelay` (adding a module or minter) | 7 days |
| `rebindDelay` (after a minter's removal, before `rebind`) | 14 days, read when the rebind is attempted |

## The edition auction

The auction is a replaceable module. Each of its numbers is compiled into the auction or governed within bounds in its code.

### Create an edition

Anyone opens a sale from the 1/1's start until `softWindow` before the edition close, and at any time while the 1/1 is paused. Every sale therefore has at least `softWindow` for bids (EA-25). A later `open` reverts with `BiddingClosed` and creates no edition. The auction checks the item against the master's stored item hash (`IStream.workOf(id).itemHash`) and checks that the master's kind is 1. The resolver supplies the seller, royalty receiver and rate, and the default primary share; the master's tagged signed terms override only that primary share when present. The auction deploys the split wallets, calls `StreamEditions6529.create` and stores the seller and effective primary share. For a 6529 Stream master, the package the item was approved in must still be approved in the package registry and must contain the item (`isApprovedItem`, CUR-24).

The package registry checks an edition's terms when it admits the master: a nonzero sale kind and at most 64 bytes of params (`EditionRules.isValid`, ED-4). The sale contract checks the terms of its own kind when it opens. The uniform auction takes its own kind, ETH and empty params.

### The step ladder

Bids sit on fixed price steps. Step `i` costs `basePrice × M[(i mod N) × 192 / N] × 10^(i div N) / 100`, where `M` is one table of 192 mantissas and `N` the governed number of steps per decade (24, 48, 96 or 192). Prices are exact and strictly increasing.

A bid pays `quantity × stepPrice(step)` in ETH. Bids are firm: the bidder can raise a bid and can never lower or withdraw it. An upheld dispute on the 1/1 voids the sale and refunds every bid.

A sale counts its live units in 32 bits, so its bids hold at most 2^32 - 1 units together. In a capped sale a bid asks for at most the cap, the most copies the sale sells. A sale with no cap sets no other limit on a bid.

### The clearing

With `P(k)` the k-th highest unit price, the count sold is the largest `k`, within the creator's cap, whose revenue `k × P(k)` is within the margin of the best revenue. The best revenue is the highest revenue of any count up to the cap. The margin is a share out of 100,000 (`marginShare`): a count passes when `revenue × 100,000 >= bestRevenue × (100,000 - marginShare)`. Every winner pays `P(k)`.

The margin is zero at launch ([ADR 0005 §17](../adr/0005-stream-editions-auction.md#17-amendment-14-december-2026-the-breadth-margin-launches-at-zero)). The count sold is then the largest count with the best revenue.

### The cut step

When a cap binds inside the clearing step, that step fills in order of entry. A raise rejoins at the back of its new step and leaves a departure in its old step's log, which records its old position and quantity. Settlement sweeps the clearing step's departures in position order, so exactly the capped count is sold. The call that finishes the scan of the book sweeps at most 16 departures, and each later call at most 96. Each caller's sweep keeps its own progress. The first caller to sweep every departure fixes the cutoff; the sale is then settled and claims open.

### Timing beside the 1/1

The sale closes 15 minutes after the end of its 1/1, a number compiled in the auction. A soft close can extend it up to a backstop, so the sale ends at the close or at its soft end, whichever is later (EA-10). Settlement waits for the 1/1 to settle or be cancelled.

An edition sale follows the 1/1 sale it was opened in. `IEnglishAuction.restart` offers an Independent Stream work again, and no other work, from 15 minutes after the end of the work's last sale (AUC-55). By the time a restart is allowed, 15 minutes have passed since the end of that last sale as the English auction wrote it. An edition sale that followed that sale is therefore closed, unless its soft close is still running or it recorded a later end than the one written. That later end is the end of a dispute pause that ran out, read before the auction's duration was lowered. When its 1/1 restarts after the edition sale opened, the edition sale reads the 1/1 as settled and keeps the end it recorded. A restart does not move its close or shorten its bidding. A cancelled 1/1 still reads as cancelled (EA-17).

A 1/1 sale that closed because the network rescued its work reads as cancelled (EA-22). An edition sale that followed it is void as EA-13 says: every bid is refunded in full and no copy is minted. After the rescue, `open` opens no edition sale for that master.

An Independent Stream work keeps one sale ID across restarts. A rescue during a later sale of the work therefore also voids an edition sale that was opened in an earlier one and has paid nothing, as a cancellation does (IND-56). An edition sale that has paid stands. An adopted sale whose master's sale already has an outcome, a rescue included, runs on its own (EA-21).

### Settlement, payouts and claims

Settlement pays `count × price` once, to the seller and the network, and seals the edition at the count sold. A payout that an account refuses goes to the revenue escrow. Each winner then claims, which mints its copies and refunds the rest of its bid.

A void sale mints and pays nothing and refunds every bid. When a sale becomes void, the auction seals its edition at zero if the edition has no seal and the auction is still its minter and is not reported removed. Otherwise the auction leaves the edition as it is. An edition the network moved to another minter is left to that minter, and one whose minter is reported removed stays unsealed for the network's rebind (ED-25, ED-30).

A sale contract that was removed and then added again cannot seal while it waits to become active. It is no longer reported removed, and `seal` refuses it until it is active, which takes `moduleDelay` (ED-25). During that wait a `settle` or `abandon` that has to seal reverts with `NotEditionMinter`, and it goes through once the wait ends.

From 21 days after the scheduled close, anyone can abandon a sale that paid nothing and has nothing to settle against (EA-19). The scheduled close is the 1/1's end plus 15 minutes. The 1/1's end is the one its auction answers when that is later than the end the edition auction last stored, and the stored end otherwise. A soft-close extension of the edition sale does not move it. A sale has nothing to settle against when its 1/1 was cancelled, when the 1/1's auction has no sale for it, or when that auction gives no usable answer. Abandoning voids the sale, which refunds every bid in full. A sale whose 1/1 answers that it is running, paused, ended or settled is never abandoned, however late: anyone settles the ended 1/1 and then the sale. A 1/1 offered again since the sale opened counts as settled, so anyone settles the sale. An adopted sale that runs on its own is never abandoned either: anyone settles it after its close. An adopted sale that still follows its 1/1 can be abandoned on the same conditions as an opened one.

A bidder claims with `claimBid`, which sends the copies and the refund to the address the bidder names and reverts with `ClaimFailed` if that address refuses the refund. Anyone can call `claimBidFor`, which mints the copies to the bidder and credits the refund to the bidder's claimable ETH. Only credited money that has itself waited the unclaimed period in force (180 days at launch) can go to the network. A third party's `claimBidFor` never makes a new refund count as having already waited. Both auctions share this rule ([Unclaimed credits](stream-and-auctions.md#unclaimed-credits-one-rule-for-both-auctions)).

### Adopting an edition after a rebind

After the network's `rebind`, the network can have the new auction `adopt` the edition and open its sale (EA-21). The auction must be the edition's minter, and the edition must have no copy minted, no seal and a maximum that covers the sale's cap. Otherwise `adopt` reverts with `InvalidSaleTerms`.

What `adopt` does next depends on the outcome the master's token records (`IStream.workOf(id).outcome`, EA-23):

- **Sold, unsold or rescued.** The adoption proceeds. The adopted sale runs on its own for one day (`ADOPTED_RUN`), closes 15 minutes later and settles without the 1/1. A rescued master is in this case: its 1/1 sale reads as cancelled once it is closed (EA-22), and `adopt` does not read that sale.
- **No outcome, and the English auction answers running, paused, ended or settled for the 1/1 sale.** The adoption proceeds. The adopted sale follows that 1/1 sale as an opened sale does, and closes 15 minutes after its end. `adopt` reverts with `BiddingClosed` when less than `softWindow` is left before that close and the 1/1 sale is not paused (EA-25).
- **No outcome, and the 1/1 sale was cancelled or the English auction gives no usable answer for it.** `adopt` reverts with `NoOneOfOneAuction`. A sale the network cancels after an upheld dispute is in this case: the master is burned and no outcome is recorded. The network closes such an edition with `closeEdition`, which seals it at the copies it already has.

Adoption is the network's call alone. The network decides whether an edition of a rescued master is sold or closed.

### Auction values

| Auction value | Launch value | Kind |
| --- | --- | --- |
| Edition close | 15 minutes after the 1/1's end | compiled |
| Run of an adopted sale whose master's sale already has an outcome | 1 day, then the 15 minutes | compiled |
| Steps on the ladder | 336 (up to 953 ETH) | governed: 64 to 512, with a top step of at least 10 ETH |
| Abandon delay | 21 days after the close | compiled |
| Steps per decade | 48 | governed: 24, 48, 96 or 192 |
| Base price (step 0) | 0.0001 ETH | governed: a power of ten, from 10^12 to 10^28 wei |
| Margin | 0 of 100,000 | governed: at most 50,000 |
| Soft-close window | 5 minutes | governed: 1 minute to 1 hour |
| Backstop (the close plus the maximum extension) | 24 hours after the close | governed: 1 hour to 7 days |
| Payout gas | 100,000 | governed: 30,000 to 3,000,000; only raised, at most doubled per change |

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| ED-1 | Only an active minter creates an edition, for an existing master, once; the edition's minter is that caller. | `test_Edition_CreateMintSealAndTheSealNeverGrows` |
| ED-2 | An edition's ID is its master's token ID; an edition is created at most once. | `test_Create_StoresTheEditionAndLogsIt`, `test_Create_RefusesAMissingOrBurnedMaster`, `test_Create_OnceOnlyEvenByAnotherMinter` |
| ED-3 | Retired: one edition per master (ED-2) makes a separate content check unnecessary. | |
| ED-4 | The package registry admits a master only with edition terms of a nonzero sale kind and at most 64 bytes of params (`EditionRules.isValid`). The uniform auction opens only its own kind, in ETH, with empty params. | `test_invalidItem_masterEditionTerms`, `test_invalidItem_masterEditionTermsSharedRule`, `test_Open_ChecksTheItem` |
| ED-5 | Only the edition's own minter mints. | `test_Edition_CreateMintSealAndTheSealNeverGrows` |
| ED-6 | Copies minted never exceed the maximum; burns never free room. | `test_Mint_UpToTheCapExactlyAndNotOneMore`, `testFuzz_Mint_NeverPassesTheMaximum`, `test_Burn_AHolderBurnsItsOwnCopiesAndTheyStillCount` |
| ED-7 | Royalty receiver and rate are set at creation and changed only by the TERMS module. | `test_Create_StoresTheEditionAndLogsIt`, `test_SetRoyalty_OnlyTheTermsModule`, `test_HostileTerms_ReachesOnlyRoyaltiesAndMetadata` |
| ED-32 | Only the TERMS module locks an edition's royalty rate. A locked rate never changes, under any later TERMS module; the receiver still can. | `test_LockRoyaltyRate_OnlyTheTermsModuleAndAnExistingEdition`, `testFuzz_LockRoyaltyRate_TheRateNeverChangesTheReceiverStillCan`, `test_LockRoyaltyRate_ALaterTermsModuleCannotChangeTheRate` |
| ED-33 | Locking a work's royalty rate sets its unlocked edition to the work's rate and locks it. An edition already locked keeps its rate. Anyone can lock the edition of a rate-locked work, and nobody the edition of another. | `test_LockRoyaltyRate_TheEditionIsLockedAtTheWorksRate`, `test_LockRoyaltyRate_AnEditionAlreadyLockedKeepsItsRate`, `test_LockEditionRoyaltyRate_AnyoneOnceTheWorksRateIsLocked`, `test_LockEditionRoyaltyRate_RefusedWhileTheWorksRateIsNotLocked`, `test_LockEditionRoyaltyRate_AnUnpairedTokenLocksNothing` |
| ED-8 | A holder burns only its own copies; burned copies still count as minted. | `test_Burn_AHolderBurnsItsOwnCopiesAndTheyStillCount`, `test_Burn_NeverMoreThanTheCallersOwn` |
| ED-25 | The minter seals once, between the copies minted and the maximum, and a sealed maximum never grows. A removed minter seals nothing and mints only what it sealed before removal. A minter added again gains nothing until it is active. | `test_Edition_CreateMintSealAndTheSealNeverGrows` |
| ED-26 | Every mint logs `EditionMinted(editionId, to, amount, unitPrice)`. | `test_Mint_MintsCountsAndLogsThePrice`, `test_Claims_MintThroughEditionsWithTheClearingPrice` |
| ED-27 | The state of `StreamEditions6529` can be rebuilt from its events alone. | `test_Editions_EveryEventReplaysToTheSameState`, `test_Editions_ReplayFailsOnStateNoLogExplains`, `test_Editions_ReplayFailsOnADroppedLog` |
| ED-28 | Retired: `StreamEditions6529` holds no gas figure and asks no module for a mint. | |
| ED-29 | The `TERMS` module can lower an edition's fee share with its master's, and can never raise it. | `test_LowerFeeShare_AnEditionsShareGoesDownAndNeverUp`, `test_LowerFeeShare_AnEditionOnItsMastersReceiverIsLoweredWithIt`, `test_LowerFeeShare_TheEditionMovesWhenItSharesTheReceiver` |
| ED-30 | The network can `rebind` only an edition with no seal, whose minter was removed at least `rebindDelay` ago, to an active minter. | `test_Rebind_AfterFourteenDaysOnlyUnsealed`, `testFuzz_Rebind_RefusedBeforeTheLaunchPeriod`, `test_RemovedEditionMinter_AnEditionWithCopiesAndNoSealIsRebound` |
| ED-31 | `rebindDelay` is the network's setting (14 days at launch), changed at once, zero allowed, with old and new in `RebindDelaySet`. | `test_RebindDelay_FourteenDaysAtDeploymentOnlyTheNetworkSetsIt` |
| EA-1 | Anyone opens an edition's sale once, from its 1/1's start until `softWindow` before the close (EA-25), with the master's stored item, in ETH. | `test_Open_LocksTermsAndEmits`, `test_Open_ChecksTheItem`, `test_Open_Timing` |
| EA-2 | A sale stores at open the cap, the configuration, the seller and the fee share. | `test_Open_LocksTermsAndEmits`, `test_SetConfig_CompareAndSetAndLocksPerSale` |
| EA-3 | Step prices follow the ladder formula, exact and strictly increasing. | `test_MantissasMatchTheGoldenVector`, `test_EveryLadderRisesAndNests` |
| EA-4 | A bid pays exactly `quantity × stepPrice(step)`; a raise pays exactly the difference. | `test_Bid_EscrowsExactlyAndEmits`, `test_Raise_PaysTheDifferenceAndMoves` |
| EA-5 | Bids are firm; an upheld dispute voids the sale and refunds every bid in full. | `test_FirmBids_StayDuringADisputeAndAreRefundedWhenUpheld` |
| EA-6 | The clearing equals the per-unit definition; every winner pays one price. | `test_Vector_03_Trace2DefaultLadder`, `test_Vector_17_Trace2NoMargin` |
| EA-7 | A cap inside a step fills in order of entry; a raise rejoins at the back. | `test_Raise_RejoinsAtTheBackInACappedSale`, `test_Vector_14_FifoHoles` |
| EA-8 | Settlement sweeps the clearing step's departures in order; each settler sweeps on its own. | `test_Settle_CapWithFifoAndHoles_ChunkedSweep`, `test_Settle_RejectsAnOutOfOrderSweep` |
| EA-9 | Exactly `count` copies have been minted once every winner has claimed. The winners of a sale that sealed its edition still claim after the sale contract is removed. | `test_Settle_PaysAndClaimsMintExactlyK` |
| EA-10 | The sale ends at the later of the 1/1's end plus 15 minutes and the soft end. | `test_SoftClose_ExtendsOnlyInTheWindow`, `test_Coupling_FollowsTheOneOfOneAntiSnipe` |
| EA-11 | Settlement waits for the sale's end and a settled 1/1. A cancelled 1/1 voids a sale still open at the next `settle` call, whatever the time. | `test_Settle_NotReady`, `test_Settle_ZeroBidsMintsNothing` |
| EA-12 | Settlement pays `count × price` once, to the seller and the network; a refused payout goes to the revenue escrow. | `test_Settle_RefusedPayoutsGoToTheEscrow`, `test_Settle_PaysTheFeeRecipientCurrentAtSettlement` |
| EA-13 | A cancelled 1/1 voids its edition sale: nothing minted or paid, every bid refunded. | `test_Settle_VoidOnCancel` |
| EA-14 | The auction holds exactly the unclaimed escrow plus its credits. | `test_Holdings_AreTheUnclaimedEscrowPlusTheCredits`, `invariant_editionAuction` |
| EA-15 | `setConfig` is compare-and-set within bounds in code; `pause` stops new opens only. | `test_SetConfig_Bounds`, `test_Pause_BlocksOpensOnly` |
| EA-16 | A refusing wallet blocks no claim: `claimBid` pays an address the bidder names, and `claimBidFor` credits the refund. Claims are not re-entered. Only money that has itself waited the unclaimed period in force goes from a credit to the network. | `test_Claims_RejectAndCredit` |
| EA-17 | An edition sale closes 15 minutes after the end of the 1/1 it was opened in. After a later restart, it reads that 1/1 as settled and keeps the end it recorded. A cancelled 1/1 still reads as cancelled. | `test_Window_FifteenMinutesAfterTheOneOfOne`, `test_Restarted_TheSaleReadsItsOneOfOneAsSettledAndKeepsItsClose`, `test_Restarted_ABidNearTheCloseDoesNotRecordTheLaterEnd`, `test_Restarted_ARestartNotLaterThanTheOpeningIsTheSaleItFollows`, `test_Restarted_ACancelledOneOfOneStillVoidsTheSale`, `test_Restarted_ARestartTimePastSixtyFourBitsIsNoUsableAnswer`, `test_AThreeWordClockAnswerIsNoUsableAnswer`, `test_NotRestarted_ALaterEndStillMovesTheClose`, `test_Restart_AfterAResumedPauseTheEditionSaleKeepsItsLastFifteenMinutes`, `test_Restart_AfterAPauseRanOutTheEditionSaleKeepsItsLastFifteenMinutes`, `test_Restart_AfterABidWithdrawnInAPauseTheEditionSaleKeepsItsLastFifteenMinutes`, `test_Restart_ALateBidAfterAPauseIsTakenAndRecordsTheRealEnd` |
| EA-18 | `setLimits` is compare-and-set within bounds; payout gas only rises. | `test_SetLimits_CompareAndSetBoundsAndEvent` |
| EA-19 | From 21 days after its close, anyone can abandon an unpaid sale with nothing to settle against. A sale whose 1/1 answers running, paused, ended or settled is never abandoned, nor an adopted sale that runs on its own. | `test_Abandon_TheFixedWaitThenVoidAndSealAtZero`, `test_Abandon_ACancelledMaster`, `test_Abandon_AMalformedAnswerCountsAsARefusal`, `test_Abandon_ABrokenEnglishAuction`, `test_Abandon_NeverWhileTheOneOfOneAnswersUsably`, `test_Abandon_NeverAPaidSale`, `test_Abandon_AScanInProgressWhoseOneOfOneStoppedAnswering`, `test_Abandon_TheAdapterRefusesALensThatAnswersEarly`, `test_Adopt_AfterRebind_RunsOnItsOwnAndSettlesWithoutTheOneOfOne` |
| EA-20 | No payment reaches an undeployed wallet: `open` deploys the split wallets first. | `test_PayoutGas_IsTheGovernedFigure` |
| EA-21 | After a `rebind`, the network can have the new auction `adopt` its edition, with no copy minted and no seal, and open its sale. If the master's token records an outcome, the adopted sale settles without the 1/1. | `test_Adopt_AfterRebind_RunsOnItsOwnAndSettlesWithoutTheOneOfOne`, `test_Adopt_TheNetworkOnly`, `test_Adopt_RefusesAnEditionThatIsNotItsOwn`, `test_Rebind_TheNetworkMovesAnUnsoldEditionAndTheNewAdapterSellsIt` |
| EA-22 | A 1/1 sale that closed because the network rescued its work reads as cancelled: an edition sale that followed it and has paid nothing is void (EA-13), and `open` opens no edition sale for that master afterwards. | `test_RescuedSale_WorkWithItsRecipient_TheEditionSaleIsVoid`, `test_RescuedSale_WorkWithItsRecipientAndNoBid_TheEditionSaleIsVoid`, `test_RescuedSale_RescuedToTheAuctionItself_TheEditionSaleIsVoid`, `test_RescuedSale_RescuedToTheAuctionItselfAndNoBid_TheEditionSaleIsVoid`, `test_RescuedSale_SentBackToTheAuction_TheEditionSaleIsVoid`, `test_RescuedSale_NoEditionSaleOpensAfterTheClose`, `test_RescuedIndependentSale_WorkWithItsRecipient_TheEditionSaleIsVoid`, `test_RescuedIndependentSale_RescuedToTheAuctionItself_TheEditionSaleIsVoid`, `test_RescuedIndependentSale_SentBackWithNoBid_TheEditionSaleIsVoid`, `test_Restart_ARescueOfTheRestartedOneOfOneVoidsAnUnpaidEditionSale`, `test_RescuedIndependentSale_ClosedBySettleOrRefund_TheEditionSaleIsVoid` |
| EA-23 | `adopt` proceeds for a master whose token records an outcome, a rescue included, although the rescued 1/1 sale reads as cancelled. For a master with no recorded outcome whose 1/1 sale was cancelled, `adopt` reverts with `NoOneOfOneAuction`. | `test_Adopt_AfterARescue_RunsOnItsOwn`, `test_Adopt_RefusedAfterADisputeCancellation_TheNetworkClosesTheEdition`, `test_CloseEdition_AMovedEditionWhoseMasterWasCancelled` |
| EA-24 | A bid asks for at least one unit and, in a capped sale, at most the cap. `quote` and `lowestWinningStep` refuse the same quantities. A sale's live units never pass 2^32 - 1. | `test_Bid_ACappedSaleRefusesAQuantityAboveTheCap`, `test_Quote_ACappedSaleRefusesAQuantityAboveTheCap`, `test_Bid_UnitsStayBelow2To32` |
| EA-25 | `open` and `adopt` need `softWindow` of bidding left before the close, unless the 1/1 is paused. A later call reverts with `BiddingClosed` and creates no edition, so a later sale contract can still open it. | `test_Open_LeavesAtLeastTheSoftWindowForBids`, `test_Open_Timing`, `test_Restart_NoSaleOpensAgainstTheEndedOneOfOneOnceItMayBeOfferedAgain` |

| ED-34 | An edition sale uses its master's tagged signed primary network share for paid proceeds; the 100,000 case pays all realized primary proceeds to the network and leaves royalty terms unchanged. | `test_EditionSalePaysSignedFullNetworkShareAndKeepsRoyaltyTerms`, `test_EditionSaleKeepsSignedShareAfterProductFeeChanges`, `testFuzz_PaidEditionRevenueMatchesSignedShareAndRoyaltyIsSeparate` |

## Events

`StreamEditions6529` emits `EditionCreated`, `EditionMinted`, `EditionSupplySealed`, `EditionRebound`, `RoyaltySet`, `RebindDelaySet`, `MinterAdded`, `MinterRemoved`, `ModuleProposed`, `ModuleCancelled`, `ModuleSet`, `ModuleDelaySet`, `OwnershipTransferred`, `ContractURISet`, `ContractURIUpdated` and `AuthorityUpdated` (from OpenZeppelin's `AccessManaged`), and the ERC-1155 and ERC-4906 events. The [events page](../integrators/events-and-indexing.md) gives each signature.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| The edition's sale contract was removed before it sealed the edition | The sale is void when it is settled, with every bid refunded, and the edition stays unsealed | The network rebinds it after `rebindDelay`. If no copy was minted, the new auction adopts it. |
| The sale contract was removed after sealing | Winners still claim their copies | None needed. |
| The 1/1 is cancelled | The edition sale is void once someone settles it; bids are then refunded | Anyone settles the edition sale. |
| The network rescued the master before its 1/1 was settled | The 1/1 closes as cancelled; the edition sale is void and its bids are refunded | Anyone settles the 1/1, then the edition sale. |
| Nobody settles | The sale waits | Anyone settles the 1/1 and then the sale. |
| The 1/1's auction has no sale for the master or stops answering | The sale cannot settle | From 21 days after the close anyone can abandon a sale that paid nothing: every bid is refunded. |
