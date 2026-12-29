# Stream and auctions

6529 Stream is one shared ERC-721, `Stream6529`, holding every curated 1/1. The contract is plain: it keeps who owns each token, the facts fixed at mint and how the first sale ended. It has no proxy, so the code at its address does not change ([ADR 0010, the plain permanent core](../adr/0010-plain-permanent-core.md)). Rendering, royalty terms and record edits are in replaceable modules, and sales are in replaceable minters. The network changes the modules, the minters and Stream's two waiting periods, sets the marketplace owner and the contract URI, and can [`rescue`](#rescue) a token that a removed minter still holds unsold. The holder of the `PLATFORM` role creates collections. The 1/1s sell through `EnglishAuction`, a replaceable sale contract that Stream lists as a minter. Payments are in ETH only.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`Stream6529`](../../src/core/Stream6529.sol) on [`StreamBase`](../../src/core/StreamBase.sol) | permanent | ERC-721, ERC-2981, ERC-4906. Mints for an active minter, records the outcome of the first sale, `royaltyInfo`, `tokenURI`, `rescue`, module slots and minters ([`Modules`](../../src/core/Modules.sol)). Interface: [`IStream`](../../src/interfaces/core/IStream.sol), [`IModules`](../../src/interfaces/core/IModules.sol). |
| [`EnglishAuction`](../../src/sales/EnglishAuction.sol) | replaceable minter | Starts a sale by asking the mint policy and minting into its own custody; bids, pull credits, settlement, the dispute pause, the emergency pause, the Independent Stream refusal exit. Stores each sale's seller and fee share. |
| Mint policy: [`PackageRegistry`](../../src/curation/PackageRegistry.sol) | module | Decides what can be minted and answers the mint facts and sale terms ([`IMintPolicy`](../../src/interfaces/core/IMintPolicy.sol), [Curation](curation.md)). Holds the releases of burned works' content and the [tombstones](../glossary.md#tombstone) that bar an item for good (`isBarred`). |
| `TERMS` module: `StreamTerms` | module | Sets a token's royalty receiver and rate, locks the rate, lowers the network's fee share ([Economics and payouts](economics-and-payouts.md)). |
| `RENDERER` module: [`Renderer`](../../src/content/Renderer.sol) | module | Draws a work that is not finalized ([Rendering](rendering-and-tokenuri.md)). |
| `RECORDS` module: `WorkRules` | module | Edits a work's record within what `StreamWorkFacts6529` allows ([Works and storage](works-and-storage.md)). |

<a id="the-seam"></a>

## What minters and modules can do

A minter, a module or the facts contract can do these things in Stream, and nothing more:

1. An active minter mints a new token and states its facts. A minter, active or removed, that holds a token with no outcome recorded can record the outcome once, or burn the token.
2. The TERMS module sets a token's royalty receiver and rate, and can lock the rate, after which the rate never changes (AUC-6).
3. The RENDERER module draws a work that is not finalized. A finalized work is drawn by the renderer pinned in `StreamWorkFacts6529`.
4. The facts contract (`facts()`), the RECORDS module and the TERMS module emit ERC-4906 metadata updates through `emitMetadataUpdate`.

The RECORDS module changes a work's record in `StreamWorkFacts6529`, within what that contract allows.

No module can move a token or change a fact fixed at mint. The split ledger, its vaults and the escrow read no module slot, so no module of Stream can move money they hold. The split ledger asks the directory for payout addresses, and the directory answers from its ACCOUNTS module (`payoutAddress`), so that module names each creator's payout address. If the ACCOUNTS module is missing or reverts, the call reverts and the ledger leaves the money where it is. The escrow's two governed functions, `recover` and `sweepExcess`, answer to the AccessManager. A token moves by its owner or an address its owner approved, with one exception: the network's [`rescue`](#rescue).

## Settings and fixed numbers

Stream's two waiting periods are settings. The network changes either one at once, to any value including zero. Each change emits an event with the old and the new value.

| Setting | Launch value | What it governs |
| --- | --- | --- |
| `moduleDelay` | 7 days | Between announcing a module or adding a minter and its first use. An addition already announced keeps the time it was given. Removal is immediate. |
| `rescueDelay` | 14 days | Between a minter's removal and a `rescue` of a token it still holds unsold. Read when the rescue is attempted. |

The auction is replaceable. Its timers and gas values are compiled constants or governed values of that contract, so a later sale contract can carry other values. The auction reads the opening bid and the increment floor from the asset allowlist, and the unclaimed period from the directory.

| Auction value | Launch value | Kind |
| --- | --- | --- |
| Duration | 24 hours (1 hour to 7 days) | governed |
| Anti-snipe window (`extensionWindow`) | 15 minutes (1 minute to 1 day) | governed |
| Increment | 5% of the high bid, at least 0.001 ETH | governed |
| Opening bid | 0.05 ETH | governed |
| Dispute pause | at most 3 days, once per auction | compiled |
| Independent Stream refusal exit | 2 days after the end | compiled |
| Recipient's redirect of a pending delivery | 14 days after the end | compiled |
| Unclaimed credit | the unclaimed period in force (180 days at launch), counted from when that money itself started waiting | network setting read by the auction |
| Delivery gas; ETH payout gas | 300,000; 100,000 per wallet | compiled |

## Primary proceeds

The signed item terms may carry the per-work primary network share defined in [ADR 0011](../adr/0011-per-work-primary-network-share.md). Settlement divides only the amount paid: the creator-side amount is the floor of the paid amount times the creator share, and the network receives the remainder. A 100,000 network share leaves zero creator-side primary proceeds. Collaborator payee shares apply to the creator-side amount using cumulative floor accounting. Rounding dust stays in the split vault and is never assigned to the last payee. Parameters without the exact envelope tag retain existing adapter behavior. An explicit share stays fixed through restarts; legacy restarts continue to follow the lowerable Independent listing share. Secondary royalties are unchanged.

## How a sale flows

1. Start (anyone). The auction calls `policy.authorize(token, request)`. The policy checks the approved item, the creator's signature and the content rules, and spends the nonce of the creator's signed move. An item mints once because Stream refuses a second live token with the same content hash. The policy answers `MintFacts` (with the royalty receiver and rate) and `MintTerms` (seller, fee recipient, fee share). The auction checks the terms it sells by: the sale kind, empty params, the seller and the fee share. It does not read the terms' fee recipient or creator. It then calls `Stream.mint(address(this), facts)`, stores the seller and the fee share in the sale, and opens the clock. `startWithBid` also places the first bid.
2. Bid (anyone). A bid must reach the minimum, and a bid in the last window extends the end. The opening bid, the increment and the window are the governed values in force when the bid is placed, whatever they were at the start. An outbid bid is credited to its payer, never pushed.
3. Settle (anyone, after the end). With a bid, the auction calls `recordPrimarySale(tokenId, true, buyer, price)` on the sale's token, pays the seller and the network, and delivers the token. The seller's part rounds down and the fee is the remainder, paid to the recipient the economics resolver names at that moment. A refused payout goes to the escrow, and a failed delivery waits as a pending delivery.

With no bid, the auction records `UNSOLD` for a 6529 Stream work and transfers it to the museum the economics resolver names at that moment. For an Independent Stream work it records no outcome: the work stays in the auction and can be offered again there (`restart`) for the same item.
4. Cancel after an upheld dispute (network). The auction credits the standing bid back and calls `burn(tokenId)` on the sale's token.

Stream stores only the outcome. The price is in the `PrimarySale` log.

<a id="unclaimed-credits-one-rule-for-both-auctions"></a>

### Unclaimed credits

The English auction and both edition auctions keep credits by one shared rule, [`AgedCredits`](../../src/libraries/AgedCredits.sol). Each account has a total, a waiting part and the time that part started waiting. A credit to an account with nothing starts a wait for that amount, and a credit while a wait runs joins the total only.

The unclaimed period is `StreamDirectory6529.unclaimedPeriod()`, read when an expiry is attempted. Once that period has passed since the wait started, anyone can send the waiting part, and nothing else, to the network (`expireCredit`). The rest starts a new wait at that moment. The account's own claim takes everything. Money goes to the network only after it has itself waited the period in force when the expiry is attempted. When the network changes the period, the change applies to waits already running. Apart from that change, only the account's own claim changes when a running wait ends: a later credit neither shortens nor postpones it.

The revenue escrow ([Economics and payouts](economics-and-payouts.md)) also sends money to the network only after it has itself waited the period, by another rule. It groups credits in windows that stay open for one period and expire a period after their last credit. A deposit into an open window can move the window's due time later, to less than two periods after the window's first credit. An amount in the escrow stays its account's for at least one period after it was credited. While the period stays the same, it becomes due less than two periods after that credit, and from then it can move to the network. Its due time can be computed without anyone calling `expire`.

The auctions' credits are refunds that their owner can claim at once. A later credit starts its own wait only when someone calls `expireCredit` for the earlier amount, so it can wait longer than one period. An `AgedCredits` credit is one storage word with three fields. The escrow keeps four words for each account and asset.

<a id="a-token-that-will-not-settle"></a>

### A token that refuses to settle

An Independent Stream token can fail a call that `settle` makes into it. From 2 days after the sale's end (`REFUSAL_DELAY`, compiled in the auction), anyone can call `settleOrRefund(saleId)`. The call attempts the whole settlement in a frame with the governed refusal gas. If the attempt fails, the sale closes with the standing bid credited back and the work left in the auction. A 6529 Stream sale has no such exit: `settleOrRefund` reverts for it with `SaleNotRefusable`.

A settlement that completes within the refusal gas goes through as `settle` would. After a failed attempt the network is paid no fee, because its fee is paid only on a completed sale.

### What an Independent Stream template must guarantee

An Independent Stream token runs the same token code as Stream (`StreamBase`), so the `StreamBase` rules in [Rules and invariants](#rules-and-invariants) hold for it. Its minters are the accounts the Independent Stream module admits for it (`IIndependentStreamGate.canMint`). A template must settle within the refusal gas, and its settlement must not depend on a reentrancy guard that a third party can hold.

### Rescue

If the network removes a minter that still holds a token with no outcome, the network can call `rescue(tokenId, to)` once `rescueDelay` has passed since the removal. The outcome becomes `RESCUED`. A rescue reaches only a token with no outcome that the removed minter itself holds.

Re-adding a removed minter does not let its running sales finish at once. `addMinter` clears the removal and makes the minter active only after `moduleDelay`. Until then the minter can neither record the outcome of a token it holds nor burn it (`NotInPrimarySale`), and no rescue reaches that token, because the minter no longer reads as removed. A zero `moduleDelay` removes the wait.

The English auction mints every work to itself and records its outcome before the work leaves it (AUC-57). A rescue therefore reaches no work the auction sold, sent to the museum or holds for a pending delivery.

`rescue` reverts unless the caller is the network, the token is live, and the recipient is neither the zero address nor the token contract itself. To decide whether the token can be rescued, it reads the token's recorded outcome, when its holder was removed as a minter, and `rescueDelay`. `Stream6529` does not store who minted a token or where the token has been. A later sale contract's works are out of a rescue's reach only if that contract also records each outcome before the work leaves it. The network checks this before it adds a sale contract as a minter ([LIM-SAL-14](../audit/known-limitations.md#sales-and-auctions)).

A sale whose work was rescued closes with refunds only. `settle` reads the outcome the token recorded, credits the standing bid back and ends the sale CANCELLED, so an edition sale that followed it is void with every bid refunded (EA-22). By then the work is with the rescue's recipient, unless the network named the auction as the recipient or the recipient sent the work back. In those two cases the sale closes the same way and the auction sends the work to the museum (AUC-56). Anyone can send a rescued work that arrives after its sale closed to the museum with `sendRescuedToMuseum` (AUC-58).

### Royalties

`royaltyInfo` reads the token's receiver and rate from Stream's own storage, and it asks no module. The receiver at mint is the split wallet for the seller and the network's fee share, or the seller when the share is zero.

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| AUC-1 | Only an active minter mints: added, past the `moduleDelay` it was given, and not removed. Genesis minters are active at once. | `test_Mint_OnlyAMinterAndOneLiveTokenPerContent`, `testFuzz_AddMinter_NeverActiveBeforeTheWait`, `test_Genesis_ModuleAndMinterAreActiveAtOnce` |
| AUC-2 | A mint needs a nonzero item hash and content hash, a nonzero creator ID of at most 160 bits, a rate of at most 100,000, a royalty receiver unless the rate is zero, and an existing collection. | `test_Mint_StoresFactsAndCountsSerial`, `test_Mint_OnlyAMinterAndOneLiveTokenPerContent` |
| AUC-3 | Every start asks the mint policy in the same call; a policy revert reverts the start and mints nothing. | `test_Start_AsksTheMintPolicyInTheSameCall`, `test_HostilePolicy_RevertingMintsNothing`, `test_StartWithBid_APolicyRevertMintsNothingAndTakesNoBid` |
| AUC-4 | A VRF work mints only once its seed is delivered; the seed is stored in the token at mint and never changes. | `test_VrfWork_SeedRequestedDeliveredThenStartedStoredAndRendered`, `test_VrfWork_RetryAfterTheDelayAndTheFirstDeliveryWins` |
| AUC-5 | Token IDs are one sequence from 1, never reused; serials count per collection from 1; `totalSupply` is minted minus burned. | `test_Mint_StoresFactsAndCountsSerial` |
| AUC-6 | A token's royalty receiver and rate change only through the TERMS module; a locked rate never changes again. | `test_Hostile_NoSeamPositionReachesACollectorsToken` |
| AUC-7 | `royaltyInfo` returns the stored receiver and exactly `floor(price × rate / 100,000)` for any price, asking no module. | `testFuzz_RoyaltyInfo_ExactForAnyPrice`, `test_RoyaltyInfo_NeedsNoModule`, `test_RoyaltyInfo_EdgesAndUnminted` |
| AUC-8 | Only the minter holding a token records SOLD or UNSOLD, and only once. For SOLD the token logs the buyer and the price the minter states, and checks neither. An outcome never changes. | `test_Sold_TheMinterCanDoNothingMore`, `test_RecordPrimarySale_TheLoggedBuyerCanBeZero` |
| AUC-9 | Only the minter holding a token burns it, and only before an outcome, even after its removal. | `test_Sold_TheMinterCanDoNothingMore` |
| AUC-13 | The emergency pause stops `start`, `startWithBid` and `restart`. Bids, settlements and claims go on. | `test_Pause_StopsStartsOnly`, `test_Start_RefusedWhileStartsArePaused` |
| AUC-14 | A start refuses terms it cannot sell by. It does not read the terms' fee recipient or creator. | `test_Start_RefusesTermsItCannotSellBy`, `test_HostilePolicy_LyingTermsAreRefused`, `test_HostileToken_AMintThatLandsElsewhereIsRefused`, `test_Start_ReadsNeitherTheFeeRecipientNorTheCreatorOfTheTerms`, `test_Settle_TheFeeGoesToTheRecipientNamedAtSettlement`, `test_FeeRecipient_RefusesSystemContracts` |
| AUC-15 | A sale stores its seller, its fee share and its end at start, and nothing else of the settings. Each other governed value is read when it is used. | `test_Bid_ARunningSaleFollowsTheSettingsInForceWhenTheBidIsPlaced`, `test_Bid_FirstBidReachesTheOpeningBidReadWhenBidding`, `test_Independent_TheFeeShareIsTheModulesKeptFromTheStart` |
| AUC-16 | The first bid is at least the larger of the opening bid and 1 wei. A withdrawn bid leaves no reserve. A later bid adds at least the larger of the increment share and the floor. | `test_Bid_FirstBidReachesTheOpeningBidReadWhenBidding`, `test_Bid_ZeroIsNeverABid`, `test_WithdrawBid_LeavesNoReserveForTheResumedSale`, `testFuzz_Bid_IncrementRule` |
| AUC-17 | A bid in the last window moves the end to the bid's time plus the window; no bid is accepted at or after the end. | `test_Bid_InTheLastWindowExtendsTheEnd`, `test_Bid_BeforeTheWindowDoesNotExtend`, `test_Bid_RefusedAfterTheEnd` |
| AUC-18 | Outbid bids are credited to their payer, never pushed; only that account claims them. | `test_Bid_AnOutbidBidIsCreditedNotPushed`, `test_Claim_OnlyTheCreditedAccountClaimsItsCredit`, `test_Claim_SendsTheWholeCredit` |
| AUC-20 | The auction's ETH balance equals the standing bids of its sales that are not settled or cancelled plus every account's credit; a sale is settled or cancelled at most once after each start or `restart`. | `test_Balance_EqualsStandingBidsPlusCredits`, `invariant_BalanceIsStandingBidsPlusCredits`, `test_Settle_RefusedBeforeTheEndAndOnce`, `test_Cancel_ThenNothingSettles` |
| AUC-21 | Settlement never depends on the recipient accepting the token: a failed delivery leaves a pending delivery. | `test_Settle_ARecipientThatRefusesLeavesAPendingDelivery`, `test_Settle_ARecipientThatBurnsGasLeavesAPendingDelivery` |
| AUC-22 | A settler that does not forward the delivery and payout gas is refused. | `test_Settle_RefusesASettlerThatWithholdsThePayoutOrDeliveryGas` |
| AUC-23 | A refused payout goes to the escrow for that wallet. | `test_Settle_ASellerThatRefusesIsPaidThroughTheEscrow`, `test_HostileFeeRecipient_IsPaidThroughTheEscrow` |
| AUC-24 | With no bid, a 6529 Stream work goes to the museum the economics resolver names at settlement; the auction transfers it. | `test_Settle_UnsoldStreamWorkGoesToTheMuseum`, `test_Settle_TheMuseumIsReadAtSettlement`, `test_Museum_UnbidWorkGoesToTheMuseum` |
| AUC-26 | A dispute pause is once per live auction and lasts at most 3 days (a compiled value of the auction). | `test_Pause_OncePerSale`, `test_Pause_OnlyALiveSale`, `test_Pause_EndsByItselfAfterMaxPause` |
| AUC-27 | A resumed auction runs at least the longer of the governed duration and the governed anti-snipe window, both as they stand when it resumes. | `test_Resume_GivesBackAtLeastTheDuration`, `testFuzz_Resume_RunsAtLeastTheLongerOfTheDurationAndTheWindow`, `test_Pause_EndsByItselfAfterMaxPause` |
| AUC-28 | An Independent Stream token sells only while the Independent Stream module reports it active; an unsold Independent Stream work stays in the auction and can be started again there for the same item. | `test_Independent_AnUnlistedTokenCannotStart`, `test_Delisted_RefusesBidsAndEndsUnsoldWithARefund`, `test_Independent_AnUnsoldWorkStaysInCustodyWithNoOutcome`, `test_Restart_OffersAnUnsoldWorkAgainAndSellsIt` |
| AUC-29 | The auction refuses every safe transfer into it except its own mint. | `test_OnERC721Received_RefusesEverySafeTransferIn`, `test_OnERC721Received_AcceptsOnlyItsOwnMintDuringAStart` |
| AUC-30 | Governed auction parameters stay within bounds and are compare-and-set. | `test_SetConfig_WithinBoundsAndCompareAndSet`, `test_SetStreamPolicy_CompareAndSetAndChecked` |
| AUC-31 | Every function of the auction that moves ETH or a token runs under the auction's reentrancy guard, so a reentrant call into one reverts. `settleOrRefund` reverts while that guard or the escrow's is held. | `test_HostilePolicy_CannotReenter`, `test_HostileToken_CannotReenterFromItsMint`, `test_HostileRecipient_ReenteringOnDeliveryChangesNothing`, `test_ExpireCredit_AReentrantClaimIsBlocked` |
| AUC-32 | Starts and the first bid stay within test budgets for gas and new storage slots. Forge tests assert the budgets, and no contract enforces them. | `test_Gas_Start_SteadyState`, `test_Gas_StartWithBid_TwoPartyWork`, `test_Gas_StartWithBid_VrfWork`, `test_Gas_StartWithBid_ArtistsFirstWork_TwoParty_Vrf_MaxParams`, `test_Gas_Start_FirstWorkInANewCollection`, `test_Gas_Start_FirstWorkEver`, `test_Gas_StartWithBid_FirstBid`, `test_Gas_SaleStarter_Start` |
| AUC-33 | An unsold 6529 Stream work is never a pending delivery: the auction moves it with a plain transfer, no receiver callback. | `test_Settle_AnUnsoldStreamWorkIsMovedWithoutAskingTheMuseum` |
| AUC-35 | The network can `rescue` a token only while a removed minter holds it with no outcome, once `rescueDelay` has passed since the removal. Re-adding the minter clears the removal and starts a new `moduleDelay` for it. | `test_Rescue_AfterFourteenDaysOnlyTheNetworkOnlyUnsold`, `testFuzz_Rescue_RefusedBeforeThePeriodInForce` |
| AUC-36 | A sale whose work was rescued closes with refunds only, and ends CANCELLED: the standing bid is credited back once, and nothing is recorded, paid or delivered. | `test_Settle_ARescuedWorkClosesWithRefunds`, `test_Museum_RescueOfAWorkARemovedMinterHoldsAndTheSaleCloses`, `test_RescuedSale_WorkWithItsRecipient_TheBidIsRefunded`, `test_RescuedIndependentSale_WorkWithItsRecipient_TheBidIsRefunded`, `test_Settle_ARescueDuringTheSaleRefundsEveryBidOnce`, `test_Settle_ARescuedSaleDoesNotRefundAWithdrawnBidAgain` |
| AUC-37 | An outcome is NONE until recorded, then SOLD, UNSOLD or RESCUED for good. | `test_Sold_TheMinterCanDoNothingMore` |
| AUC-38 | The mint policy decides new mints only; Stream never calls it, and no answer of it changes an existing token. | `test_MintPolicy_DecidesNewMintsOnlyAndIsNeverCalledForAnExistingToken`, `test_ModuleSwap_TheMintPolicyComesOnlyFromTheNewRegistry` |
| AUC-40 | `supportsInterface` answers ERC-165, ERC-721, ERC-721 Metadata, ERC-2981, ERC-4906, `IStream`, `IModules` and `IModuleSlots`, and nothing else. | `StreamTest.test_SupportsInterface`, `testFuzz_SupportsInterface_NothingElse` |
| AUC-41 | `rescueDelay` is the network's setting (14 days at launch), changed at once, zero allowed, with old and new in `RescueDelaySet`. | `test_RescueDelay_FourteenDaysAtDeploymentOnlyTheNetworkSetsIt`, `testFuzz_Rescue_RefusedBeforeThePeriodInForce` |
| AUC-42 | `tokenURI` of a finalized work uses the renderer pinned in `StreamWorkFacts6529`; otherwise the RENDERER module. A missing, failing or changed renderer reverts; there is no fallback. | `test_RendererOf_PinnedThenModuleThenNone`, `test_RendererOf_AFailingReadFailsClosed`, `test_RendererOf_ShortGasNeverServesAnotherRenderer`, `test_Hostile_AsRenderer` |
| AUC-43 | `WorkMinted` carries the whole `MintFacts`; Stream's state can be rebuilt from its logs alone. | `test_Mint_EmitsTransferAndWorkMintedWithEveryFact`, `test_Stream_EveryEventReplaysToTheSameState`, `test_Stream_ReplayFailsOnADroppedLog` |
| AUC-44 | One live token per content hash: a content mints again only after the token it names is burned, and then only as the mint policy allows. | `test_Mint_OnlyAMinterAndOneLiveTokenPerContent` |
| AUC-45 | `settleOrRefund` is for Independent Stream sales only, from 2 days after the end; a failed attempt closes the sale with the bid credited back. | `test_SettleOrRefund_OnlyIndependentAndOnlyAfterTheDelay`, `test_SettleOrRefund_ClosesWithARefundWhenTheTokenRefuses`, `test_SettleOrRefund_SettlesWhenTheTokenCooperates` |
| AUC-46 | The refusal delay is 2 days, compiled in the auction. | `test_SettleOrRefund_OpensAtTheEndPlusTheCompiledRefusalDelay`, `test_SettleOrRefund_OnlyIndependentAndOnlyAfterTheDelay` |
| AUC-47 | The refusal gas is governed, from 3,000,000 to 15,000,000. A change can raise it, by at most double, and never lower it. | `test_SetConfig_RefusalGasIsRaiseOnlyAtMostDoubledWithinItsBounds`, `test_SetConfig_WithinBoundsAndCompareAndSet` |
| AUC-48 | An Independent Stream sale stores an explicit signed per-work share at start and keeps it on restart. Without the exact envelope tag, the sale stores the listing share at start and reads the lowerable listing share again at each `restart`; the fee goes to the recipient the economics resolver names. | `test_Independent_TheFeeShareIsTheModulesKeptFromTheStart`, `test_Independent_SoldPaysTheIndependentFeeRecipient`, `test_Restart_TakesTheLoweredShare`, `test_fullNetworkSharePaysWholeRealizedPrice`, `test_fullNetworkSharePaysOnlyOnActualSale`, `testFuzz_paidShareUsesCreatorFloor`, `test_explicitShareSurvivesLoweredListingAndRestart` |
| AUC-50 | The TERMS module can lower a work's fee share and never raise it, and it deploys the new split wallet before naming it. | `test_LowerFeeShare_DeploysTheNewVaultFirstAndKeepsTheRate`, `testFuzz_LowerFeeShare_LowerOnlyNeverAnUndeployedReceiver`, `testFuzz_LowerFeeShare_TheFeeVaultsShareNeverRises` |
| AUC-51 | Only money that has itself waited the unclaimed period in force goes from a credit to the network. A later credit neither shortens nor postpones a running wait. A change of the period applies to running waits. | `test_Expire_TakesOnlyTheMoneyThatWaitedThePeriod`, `test_AThirdPartyCanNeitherShortenNorPostponeAWait`, `testFuzz_NeverTakesMoneyYoungerThanThePeriod` |
| AUC-53 | Removing a minter is immediate: it mints nothing new but still records the outcome of a token it holds, or burns it. | `test_RemoveMinter_AtOnceKeepsItsRecord` |
| AUC-54 | `moduleDelay` is the network's setting (7 days at launch), changed at once, zero allowed; a pending addition keeps its time. | `test_SetDelay_OnlyTheNetworkAtOnceWithOldAndNew`, `test_SetDelay_PendingAdditionsKeepTheirTime`, `test_SetDelay_ZeroIsAllowed` |
| AUC-55 | An unsold Independent Stream work is offered again (`restart`) only from 15 minutes after its last sale's end, with no later limit. Before that, `restart` reverts with `RestartTooEarly`. | `test_Restart_RefusedBeforeTheRestartDelay`, `test_Restart_RefusedUntilTheEditionCloseOffsetAfterTheEnd`, `test_Restart_OffersAnUnsoldWorkAgainAndSellsIt` |
| AUC-56 | The auction knows a rescue by the outcome the token recorded, wherever the work is. A rescued work in its custody at settlement goes to the museum, and the sale is never offered again. | `test_Settle_AWorkRescuedToTheAuctionItselfClosesWithRefunds`, `test_Settle_ARescuedWorkSentBackClosesWithRefunds`, `test_Settle_ARescuedWorkBackInCustodyWithNoBidGoesToTheMuseum`, `test_RescuedSale_RescuedToTheAuctionItself_TheBidIsRefundedAndTheWorkGoesToTheMuseum`, `test_RescuedSale_SentBackToTheAuction_TheBidIsRefundedAndTheWorkGoesToTheMuseum`, `test_RescuedSale_BackInCustodyWithNoBid_ClosesAndTheWorkGoesToTheMuseum`, `test_RescuedSale_ClosesTheSameAfterTheAuctionIsAddedAgain`, `test_Rescued_ToTheAuctionItselfClosesAtOnceAndNeverRestarts`, `test_Rescued_SentBackWithNoBidClosesAndGoesToTheMuseum`, `test_RescuedIndependentSale_RescuedToTheAuctionItself_ClosesAtTheEnd`, `test_RescuedIndependentSale_SentBackWithNoBid_ClosesAndGoesToTheMuseum` |
| AUC-57 | The English auction mints every work to itself and records the work's outcome before the work leaves it: SOLD before the delivery, UNSOLD before the transfer to the museum. | `test_Rescue_NeverReachesAWorkTheAuctionSold`, `test_Rescue_NeverReachesAWorkTheAuctionSentToTheMuseum`, `test_Rescue_NeverReachesAWorkWaitingForItsDelivery` |
| AUC-58 | Anyone can send a rescued work that the auction holds to the museum, with `sendRescuedToMuseum(saleId)`. The call checks only that the sale exists and that the work's recorded outcome is RESCUED. | `test_SendRescuedToMuseum_AWorkRescuedIntoTheAuctionAfterItsSaleClosed`, `test_SendRescuedToMuseum_ARescuedWorkSentBackAfterItsSaleClosed`, `test_SendRescuedToMuseum_OnlyARescuedWork`, `test_SendRescuedToMuseum_RefusesAPendingDeliveryAndAnUnsoldWork` |
| AUC-59 | A collection's name is at most 128 bytes (`Limits.MAX_COLLECTION_NAME_BYTES`): `createCollection` reverts with `CollectionNameTooLong` for a longer one. The name of an Independent Stream token has the same bound, because its one collection carries it. | `test_CreateCollection_ANameAtTheBoundIsStoredAndOneByteMoreIsRefused`, `testFuzz_CreateCollection_RefusesEveryLongerName`, `testFuzz_CreateCollection_AcceptsEveryNameWithinTheBound`, `test_IndependentToken_ItsNameIsBoundedBecauseItsCollectionCarriesIt` |
| AUC-60 | The work is delivered once it has left the auction's custody, at settlement and in `claimDelivery`. A claim whose `to` hands it back reverts with `InvalidRecipient` and stays pending. A `to` that passes it on is delivered. | `test_ClaimDelivery_AWorkHandedBackStaysPending`, `test_ClaimDelivery_ARecipientThatPassesTheWorkOnIsDelivered`, `test_Settle_ARecipientThatPassesTheWorkOnIsDelivered` |
| AUC-61 | When an English auction uses a tagged primary share, settlement applies it only to paid proceeds; a full network share leaves creator-side primary proceeds at zero, and restart keeps the explicit share. | `test_fullNetworkSharePaysWholeRealizedPrice`, `test_fullNetworkSharePaysOnlyOnActualSale`, `testFuzz_paidShareUsesCreatorFloor`, `test_explicitShareSurvivesLoweredListingAndRestart` |

### Notes on the rules

AUC-14. A start is refused in each of these cases:

- a sale kind other than the English auction;
- untagged nonempty params, malformed tagged params, or tagged params whose decoded adapter params are not empty;
- a zero seller, or the escrow or the auction itself as seller;
- a fee share above 100,000;
- a token not in the auction's custody after the mint.

The fee goes to the recipient the economics resolver names at settlement, which is checked where it is set (ECO-3). The creator is the mint policy's own answer. For 6529 Stream it is the wallet whose signed move the package registry accepted (CUR-10).

AUC-15. The opening bid, the increment share, the increment floor and the anti-snipe window are read when a bid is placed, so a running sale follows the governed values in force at each bid. The duration and the window are read again when a pause ends (AUC-27). The refusal gas is read when `settleOrRefund` is called. `restart` reads the duration in force then. It preserves an explicit signed share and reads the current listing share only for a legacy item.

AUC-32. The budgets are ceilings in Forge tests on the Prague EVM. A steady-state start, with or without a bid, costs at most 370,000 gas and writes at most 8 new slots, with one exception. A start with a bid of a VRF work also writes the seed, so it costs at most 400,000 gas and writes at most 9 new slots. The ceilings are constants of the gas tests: [`CoreIntegrationBase.sol`](../../test/integration/CoreIntegrationBase.sol) holds the start budgets and [`GasReport.t.sol`](../../test/integration/GasReport.t.sol) the regression ceilings. Two one-time cases and the `SaleStarter.start` call have regression ceilings of their own:

| Case | Gas ceiling | New slots |
| --- | --- | --- |
| The deployment's first start ever | 357,000 | 9 |
| The auction's first bid | 353,000 | 8 |
| `SaleStarter.start` at steady state: it starts the sale, confirms both vaults, which the creator's earlier sale created, and opens the record | 579,000 | 13 |

AUC-36. A rescued sale that is still running takes bids until its end, and each is credited back once.

AUC-55. The 15 minutes are `RESTART_DELAY`, compiled in the auction. They are the time an edition sale stays open after its 1/1's end (EA-17), so a sale that followed the ended sale has closed before the work has a new sale and a new end.

AUC-56. A rescued work is in the auction's custody when its sale is settled if the network named the auction as the recipient, or the recipient sent the work back. The sale closes as AUC-36 says, and the auction sends the work to the museum the economics resolver names then, with a plain transfer. Adding the auction as a minter again changes nothing.

AUC-57. A work waiting for a pending delivery stays with SOLD recorded, whatever the network does to the minter list.

AUC-58. The call is for a work that was rescued to the auction, or sent back, after its sale closed, when no settlement is left to forward it. It does not check that the sale has closed. An unsold Independent Stream work waits in the auction with its sale SETTLED. Because only RESCUED qualifies, a work waiting for a sale, a restart or a pending delivery is never moved, and no sale or credit changes.

### Retired rule IDs

A retired ID is not reused.

| ID | Rule | Tests |
| --- | --- | --- |
| AUC-10 | Retired: content release moved to the mint policy (CUR rules). | |
| AUC-11 | Retired: Stream takes its modules and minters in its constructor and stores no address of the editions contract. | |
| AUC-12 | Retired: Stream does not check what a collection's name holds, only its length (AUC-59). The renderer treats a name it cannot use as no name (RND-6). | |
| AUC-19 | Retired: ETH only; no ERC-20 payments. | |
| AUC-25 | Retired: no currency freeze (ETH only). | |
| AUC-34 | Retired: the English auction's read functions are part of the auction contract. | |
| AUC-39 | Retired: the rule fixed the creator registry and the split factory in Stream at deployment. Stream stores neither. | |
| AUC-49 | Retired: no separate contract adds read functions to the English auction. | |
| AUC-52 | Retired: ETH only; no permit payments. | |

## Events

Stream emits `WorkMinted`, `PrimarySale` (outcome, buyer, price), `WorkRescued`, `RoyaltySet`, `RoyaltyRateLocked`, `CollectionCreated`, `MinterAdded`, `MinterRemoved`, `ModuleProposed`, `ModuleSet`, `ModuleCancelled`, `ModuleDelaySet`, `RescueDelaySet`, `OwnershipTransferred`, `ContractURISet`, `ContractURIUpdated`, OpenZeppelin's `AuthorityUpdated`, and the ERC-721 and ERC-4906 events ([signatures and topics](../integrators/events-and-indexing.md)).

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| Start while paused | `SalePaused` | Wait for `unpause`. |
| The policy refuses | The policy's error; nothing mints | Fix the item or wait (a frozen account, an undelivered seed). |
| Bid too low or late | `BidTooLow(required, offered)`, `InvalidAuctionState` | Read `minimumBid(saleId)`. |
| Recipient refuses the token or hands it back | `DeliveryPending`; settlement completes | The winner calls `claimDelivery` with another address. A claim to an address that hands the work back reverts with `InvalidRecipient` (AUC-60). |
| A payout wallet refuses ETH | Credited in the escrow | Anyone flushes the escrow to the wallet. |
| An Independent Stream token refuses to settle | `settle` reverts | `settleOrRefund` from 2 days after the end. |
| The minter holding a work was removed | The minter mints nothing new. It can still record the work's outcome or burn it (AUC-53). | The minter finishes the sale, or the network rescues after `rescueDelay`. Re-adding the minter stops both for `moduleDelay` ([Rescue](#rescue)). |
| The network rescued a work whose sale was not settled | `settle` closes the sale CANCELLED (`RescuedSaleClosed`): the bid is credited back, a rescued work in the auction's custody goes to the museum, and an edition sale that followed is void | Anyone calls `settle`; the bidders claim. |
| `tokenURI`'s renderer is missing or fails | Reverts | Install a RENDERER module, or finalize to pin one. |
