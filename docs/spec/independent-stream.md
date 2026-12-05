# Independent Stream

An Independent Stream artist has their own pair of token contracts: a 1/1 contract
(`IndependentStream6529`) and an editions contract (`IndependentStreamEditions6529`). They are **the
same plain token code as 6529 Stream and 6529 Stream Editions** (`StreamBase`, `EditionsBase`) with
a different gate. An ownerless deployer deploys each copy as a full contract, with no proxy and
no clone, so the code at a copy's address does not change. The rules of Independent Stream live
in the replaceable Independent Stream module, `IndependentStreamRegistry`, which sits in the
`INDEPENDENT_STREAM` slot of the permanent `StreamDirectory6529`. Those rules are who can mint,
the network's fee share, item approval, consent and delisting.

> Pre-audit. See the [project status](../../README.md#status).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`IndependentStream6529`](../../src/independent/IndependentStream6529.sol), [`IndependentStreamEditions6529`](../../src/independent/IndependentStreamEditions6529.sol) | permanent (per artist) | The plain token bases. The 1/1 contract creates its one collection in its constructor. |
| [`IndependentStreamDeployer`](../../src/independent/IndependentStreamDeployer.sol) | permanent, ownerless | Deploys copies of the approved token code and records each copy. |
| [`IndependentStreamRegistry`](../../src/independent/IndependentStreamRegistry.sol) ([`IIndependentStreamGate`](../../src/interfaces/core/IIndependentStreamGate.sol), [`IMintPolicy`](../../src/interfaces/core/IMintPolicy.sol)) | module (`StreamDirectory6529.INDEPENDENT_STREAM`) | The per-token directory, delisting, fee shares, the list of Independent Stream sale contracts, item approval with the royalty rate, collaborator consent, and `authorize` for Independent Stream mints (vaults deployed there). |
| `EnglishAuction`, [`IndependentEditionAuction`](../../src/independent/IndependentEditionAuction.sol) | modules (Independent Stream sale contracts) | Sell Independent Stream 1/1s and editions. |

## How an Independent Stream token differs from 6529 Stream

| | 6529 Stream / Editions | Independent Stream copy |
| --- | --- | --- |
| Who can mint | The contract's own minter list, set by the network | The callers the current Independent Stream module admits for this contract (`canMint`). Delisting stops minting at once. |
| Removed minters (for `rescue`) | The contract's own list | A sale contract that has minted on the 1/1 contract (`hasMinted`), with the removal time the Independent Stream module answers (`minterRemovedAt`) |
| Who administers the collection page and the RENDERER slot | The network | Any wallet of the artist's account, asked from the accounts module through `StreamDirectory6529`. Only the 1/1 contract has a RENDERER slot. |
| TERMS and RECORDS modules | The contract's own slots | The network's shared Independent Stream modules, read from `StreamDirectory6529` (`INDEPENDENT_TERMS`, `INDEPENDENT_RECORDS`). The editions contract answers the TERMS slot only. |
| Records | `StreamWorkFacts6529` | The same `StreamWorkFacts6529` |

The token itself has no records, items, locators, vaults, custody or fee terms. The network adds
or removes an Independent Stream sale contract in the module at once (`setAdapter`). Replacing
the module itself in `StreamDirectory6529` waits `moduleDelay` (7 days at launch).

## How an Independent Stream sale flows

1. The artist approves an item in the Independent Stream module and sets its royalty rate. Each
   collaborator consents to `Core.independentConsent(itemHash, royaltyRate)`, which is
   `keccak256(abi.encode(keccak256("6529STREAM_INDEPENDENT_CONSENT_V1"), itemHash, royaltyRate))`,
   so a collaborator signs the rate their income depends on.
2. Anyone starts the sale. The auction asks the Independent Stream module (`authorize`), which
   checks the listing, the approval and the consents, deploys the vaults, and answers the mint facts
   and the fee share recorded for the token.
3. The auction mints into its own custody. At settlement the network receives the fee share
   stored in the sale.
4. **An unsold Independent Stream work stays in the network's sale contract** and can be offered
   again there for the same item. The artist cannot take it out without a sale. If the token refuses
   to settle, `settleOrRefund` closes the sale with refunds from 2 days after the end.

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| IND-1 | A copy is genuine only if the approved deployer recorded it (IND-64); its code is the approved code. | `test_Deploy_ACopyRunsTheApprovedCode`, `test_Register_RefusesATokenTheDeployerDidNotRecord`, `test_Register_RefusesAnUnapprovedDeployer` |
| IND-2 | Retired: the token holds no fee terms; the fee share is the Independent Stream module's (IND-73). | |
| IND-3 | Every artist power on the token asks the accounts module, through `StreamDirectory6529`, whether the caller is a wallet of the artist's account now; none while frozen. | `test_ArtistPowers_AnyWalletOfTheAccountAndNoneWhileFrozen`, `test_ArtistPowers_AWalletNoLongerOfTheAccountIsRefusedAtOnce`, `test_ProposeModule_OnlyAWalletOfTheArtist`, `test_Admin_RefusedForOthersAndForAnEmptyAccountsSlot` |
| IND-4 | The network reaches an Independent Stream token only through `StreamDirectory6529` (its authority and modules) and the Independent Stream module. | `test_Network_IsTheDirectorysAuthorityForTheSameSelectorAtOnce`, `test_Network_ACallRelayedThroughTheManagerIsRefused`, `test_ModuleOf_SharedSlotsAreTheDirectorysAndFollowIt`, `test_Flow_ReplacingTheIndependentStreamModuleChangesEveryTokensGateAtOnce` |
| IND-5 | Retired: the token has no minters of its own (IND-7). | |
| IND-6 | A token is listed through the Independent Stream module with a wallet of the artist's account consenting to its facts. | `test_Register_StreamOfANewArtistCreatesItsIdentity`, `test_Register_AConsolidatedWalletOfANewArtistMayConsent`, `test_Register_RefusesAConsentByANonWallet`, `test_IndependentPair_ListedWithTheArtistsConsent` |
| IND-7 | Minting a new work, and creating or minting an edition with no seal, needs the Independent Stream module's `canMint` for the caller. A delisted contract, or one of a suspended or revoked template, takes none of these. A sealed edition is minted by its own sale contract whatever the module answers. | `test_Start_ADelistedSuspendedOrRevokedContractMintsNothing`, `test_Mint_RefusedForAContractTheGateDoesNotAdmit`, `test_Authorize_CallerMustBeAnActiveSaleContract` |
| IND-8 | A listed contract stays listed. `setStatus` sets it ACTIVE or DELISTED and refuses NONE. | `test_NoExit_ADelistedContractStaysListed`, `test_SetStatus_SkipsUnlistedAndRefusesNone` |
| IND-9 | Retired: there are no minters of the artist's own. | |
| IND-10 | A work is a `PackageItem` with its media list; `itemHash` is `StreamHashing.itemHash`. | `test_Flow_MintRecordFinalizeAndRender`, `test_Authorize_MediaHashMustCommit`, `test_Authorize_MediaCountBounds` |
| IND-11 | The artist approves one mint per approval in the Independent Stream module and sets the work's royalty rate (at most 100,000); a revoke withdraws it. | `test_ApproveItem_ByAnyWalletLoggedAndBounded`, `test_Authorize_AnItemMintsOnce`, `test_RevokeItem_BeforeMintStopsIt`, `test_Authorize_NeedsAnApproval` |
| IND-12 | Retired: the mint request is the Independent Stream module's `authorize` input. | |
| IND-13 | Retired: the record opens in `StreamWorkFacts6529` (WS-2). | |
| IND-14 | The Independent Stream module deploys the seller and royalty vaults before the mint. | `test_Authorize_DeploysTheVaultsAndAnswersExactly`, `test_IndependentPair_ACollaboratedWorkIsMintedAndSold` |
| IND-15 | Retired: the sale contract stores each sale's terms. | |
| IND-16 | Retired: the same token code as Stream (AUC-8). | |
| IND-17 | An unsold Independent Stream work stays in the sale contract's custody and can be started again there for the same item; the artist cannot take it out without a sale. | `test_Unsold_TheArtistCannotTakeTheWorkOutOfTheSaleContract`, `test_Independent_AnUnsoldWorkStaysInCustodyWithNoOutcome`, `test_Restart_OffersAnUnsoldWorkAgainAndSellsIt`, `test_IndependentPair_AnUnsoldWorkStaysInCustodyAndRestarts` |
| IND-18 | Retired: a restart is a new start in the sale contract (IND-17). | |
| IND-19 | Retired: a refused settlement leaves the work in the sale contract (IND-17). | |
| IND-20 | Retired: the token holds no custody. | |
| IND-21 | Retired: the same token code as Stream (AUC-37). | |
| IND-22 | Retired: the same token code as Stream (AUC-9). | |
| IND-23 | Retired: the same token code as Stream (AUC-7). | |
| IND-24 | Retired: rate changes follow the Independent Stream TERMS and RECORDS modules (WS-14). | |
| IND-25 | Retired: records live in `StreamWorkFacts6529` (WS rules). | |
| IND-26 | Retired: the renderer reads plain views (rendering page). | |
| IND-27 | Retired: locators live in the delivery module (WS-18 to WS-22). | |
| IND-28 | Retired: on-chain completeness is `StreamWorkFacts6529` (WS-17). | |
| IND-29 | Retired: an editions contract names its partner at construction. | |
| IND-30 | On a token, a missing or failing Independent Stream module stops minting and new edition seals. Ownership, transfers and existing works never call it, and copies of an edition sealed before still mint. | `test_Mint_AnEmptyIndependentStreamSlotStopsMintingOnly`, `test_RevertingGate_StopsMintingOnly`, `test_GasBurningGate_RevertsTheMintAndNothingElse` |
| IND-31 | Retired: the edition sale contract creates the edition (ED-1). | |
| IND-32 | Retired: the same token code as Editions (ED-5). | |
| IND-33 | Retired: the same token code as Editions (ED-25). | |
| IND-34 | Retired: the same token code as Editions (ED-25, ED-26). | |
| IND-35 | Retired: the edition sale contract pays as EA-12 and IND-54 say. | |
| IND-36 | Retired: the same token code as Editions. | |
| IND-41 | The Independent Stream module holds the per-token directory: listing, status, fee share and the Independent Stream sale contracts. | `test_Entry_FieldsOfAListedPair`, `test_SetAdapter_AddRemoveReAdd`, `test_Gate_TokensAskTheRegistry`, `test_LowerFeeShare_LowersAndLogs` |
| IND-42 | `isActive`: listed ACTIVE, its account not delisted, its template approved or suspended. `canMint`: a listed sale contract of the token's form that is not removed; the token listed ACTIVE, its account not delisted and its template approved; and for editions the same of the partner. | `testFuzz_GateMatrix`, `test_Editions_MintOnlyWhileTheirStreamIsMintable`, `test_Form_ASaleContractMintsOnlyItsForm`, `test_SetAccountDelisted_DelistsEveryContractOfTheAccount` |
| IND-43 | Retired: listing is IND-6. | |
| IND-44 | A template version is approved once per deployer (the version's ownerless deployer, which alone creates its copies), with its version number and its form, only by the network; the deployer must have code. | `test_ApproveTemplate_RecordsAndLogs`, `test_ApproveTemplate_OncePerDeployer`, `test_Governance_EveryWriterIsRestricted` |
| IND-45 | Suspension stops new joins, new works and new edition sales. Running sales finish, and an unsold work already in the auction's custody can still be offered again. | `test_SuspendedVersion_NoNewWorkOrContractAndTheRunningSaleSells`, `test_Register_RefusesASuspendedOrRevokedDeployer`, `test_SuspendedVersion_ItsRunningSaleStillSells`, `testFuzz_GateMatrix`, `test_Restart_AnUnsoldWorkOfASuspendedVersionIsOfferedAgain` |
| IND-46 | Revocation stops serving the contracts; running sales end unsold with refunds; the network can reverse it. | `test_RevokedVersion_ARunningSaleEndsUnsoldWithARefundUntilReinstated`, `test_Templates_TransitionsAndTheirRefusals`, `testFuzz_GateMatrix` |
| IND-47 | Retired: there is no revocation propagation call. | |
| IND-48 | The network delists and relists by contract, at most 256 contracts per `setStatus` call, or by account in one call. | `test_SetStatus_DelistsAndRelistsWithEvents`, `test_SetStatus_BatchBound`, `test_SetAccountDelisted_DelistsEveryContractOfTheAccount` |
| IND-49 | The network lists Independent Stream sale contracts; removal stops new works; the module answers which were minters and when they were removed. | `test_SetAdapter_AddRemoveReAdd`, `test_SetAdapter_Refusals`, `test_Authorize_CallerMustBeAnActiveSaleContract` |
| IND-50 | A delisting or revocation never touches tokens, ownership, records, vaults or credits. | `test_Delisting_TouchesNoTokenRecordVaultOrCredit`, `test_Flow_DelistingStopsMintingAndTouchesNothingHeld` |
| IND-51 | Independent Stream never changes 6529 Stream or a curated artist's identity. | `test_SetAccountDelisted_LeavesIdentityPayoutAndStreamAlone` |
| IND-52 | On every sold Independent Stream sale the network receives exactly its share at the stored share, and nothing on any other outcome. | `testFuzz_Settle_TheNetworkReceivesExactlyTheShareStoredInTheSale`, `test_Settle_TheNetworkReceivesNothingWhenTheSaleDoesNotSell`, `test_IndependentPair_ACollaboratedWorkIsMintedAndSold` |
| IND-53 | The Independent Stream edition auction sells any contract the Independent Stream module serves; its master is the contract's partner. | `test_IndependentEditionSale_BidsClearCopiesAreClaimedAndEveryWeiIsAccounted`, `test_Open_CreatesTheEditionWithTheIndependentStreamModulesShare`, `test_Open_RefusedUnlessTheModuleLetsThisAuctionMint` |
| IND-54 | Its fee is the Independent Stream module's share, stored at open, never the token's answer. | `test_Open_TheStoredShareIsNotMovedByLaterAnswers`, `test_Open_CreatesTheEditionWithTheIndependentStreamModulesShare` |
| IND-55 | A sale of a contract the module stops serving is void with full refunds; bidding closes at the delisting. | `test_Delisted_BidsRefusedAndTheSaleVoidsWithAZeroSeal`, `test_Delisted_ARaiseIsRefused`, `test_Delisted_DuringTheScanVoids`, `test_DelistedMaster_VoidsTheEditionSale` |
| IND-56 | An Independent Stream edition sale follows only the 1/1 sale it was opened in. A restart alone voids nothing, and a clearing that has paid stands. `abandon` is the shared rule (EA-19). | `test_Restart_AnEditionSaleKeepsItsCloseWhenItsOneOfOneIsOfferedAgain`, `test_Restart_RepeatedRestartsNeverMoveTheEditionSalesClose`, `test_Restart_ASettlementInSeveralCallsSpansARestart`, `test_Restart_AfterARefusedSettlementWithABid`, `test_Restart_ASaleOpenedAfterARestartFollowsTheRestartedOneOfOne`, `test_Restart_NoSaleOpensAgainstTheEndedOneOfOneOnceItMayBeOfferedAgain`, `test_Restart_AnAdoptedSaleFollowsTheOneOfOneItWasAdoptedIn`, `test_Restart_ACancelAfterTheRestartVoidsAnUnsettledEditionSale`, `test_Restart_ADelistingAfterTheRestartVoidsAnUnsettledEditionSale`, `test_Restart_TheClockAnswersWhenTheWorkWasOfferedAgain`, `test_Abandon_AfterTheOneOfOneIsCancelledAndTheWaitItSealsAtZero`, `test_Restart_ACancelBetweenUnpaidSettleCallsVoidsWithFullRefunds`, `test_Restart_ADelistingBetweenUnpaidSettleCallsVoidsWithFullRefunds`, `test_Restart_APausedRestartBetweenSettleCallsKeepsTheScan`, `test_Restart_ACancelAfterTheClearingPaidLeavesItStanding`, `test_Cancelled_DuringTheScanVoidsWithFullRefunds`, `test_Restarted_DuringTheScanTheSettlementGoesOn`, `test_Adopted_AScanInProgressDoesNotReadTheOneOfOne`, `test_Settle_AClearingThatPaidStandsThroughADelisting` |
| IND-57 | Every other rule of the edition auction is the shared base's (EA-1 onward). | `test_Sale_SettlesPaysAndTheWinnersClaim`, `test_Adopted_ASaleThatRunsOnItsOwnSettlesWhileListed`, `test_IndependentEditionSale_BidsClearCopiesAreClaimedAndEveryWeiIsAccounted` |
| IND-58 | Once the module stops serving a sale's contract (or its master's), the sale's own views report its 1/1 as cancelled and bidding as closed, as bids and settlement treat it; the 1/1's own auction still answers for the 1/1 itself. | `test_Delisted_TheSalesViewsReportTheOneOfOneCancelled`, `test_Delisted_BidsRefusedAndTheSaleVoidsWithAZeroSeal` |
| IND-59 | Retired: there is no exit, so no left contract. | |
| IND-60 | An item's first party is the contract's artist; every artist-resolved payee has a payout address now. | `test_Authorize_FirstPartyIsTheArtist`, `test_Authorize_AnArtistResolvedPayeeNeedsAPayoutAddressNow`, `test_Authorize_ArtistResolvedPayeeMustBeAPartyWithAPayout` |
| IND-61 | Retired: no raw storage reads; the renderer reads plain views. | |
| IND-62 | Retired: the abandonment wait is a fixed 21 days. | |
| IND-63 | Genesis installs the Independent Stream module in `StreamDirectory6529`, lists both shared sale contracts in it and approves the two token versions. | `test_GenesisWiring_EveryWiredCallTookEffectAtGenesis`, `test_GenesisModulesAndMintersAreConstructorArguments` |
| IND-64 | A copy joins only if the approved, ownerless deployer recorded it. | `test_Register_RefusesATokenTheDeployerDidNotRecord`, `test_Register_RefusesAnUnapprovedDeployer`, `test_Register_RefusesTheWrongEditionsDeployer` |
| IND-65 | A listing needs a consent to its facts signed by a wallet of the artist's account. | `test_Register_RefusesAConsentByANonWallet`, `test_Register_RefusesAConsentToAnotherShare`, `test_Register_RefusesAConsentToAnotherPartner`, `test_ListingSubject_CommitsToEveryField` |
| IND-66 | Retired: a listed contract's status is ACTIVE or DELISTED (IND-8). | |
| IND-67 | A pair is listed 1/1 contract first. An editions contract joins only while the 1/1 contract it names is listed ACTIVE, is the same artist's and has no editions contract yet. | `test_Register_RefusesEditionsBeforeTheirStream`, `test_Register_RefusesEditionsOfADelistedStream`, `test_Register_RefusesEditionsOfAnotherArtistsStream`, `test_Register_RefusesASecondEditionsForAStream`, `test_Register_EditionsRecordThePartnerBothWays`, `test_Editions_MintOnlyWhileTheirStreamIsMintable` |
| IND-68 | Retired: content checks are `StreamWorkFacts6529`' (WS-2). | |
| IND-69 | Retired: `StreamDirectory6529` names the one current Independent Stream module. | |
| IND-70 | Each genesis selector of the governance wiring reaches only a target that declares the interface it is admitted for, with the two exceptions in the notes after this table. | `test_IndependentStreamRegistrySelectorsNeedTheirInterface`, `test_GenesisWiring_AGenesisSelectorReachesOnlyATargetDeclaringItsInterface`, `test_GenesisSelectorsReachOnlyTheirTargets` |
| IND-71 | Each party after the first consents to `Core.independentConsent(itemHash, royaltyRate)` for the token: a wallet of its account signs the accounts module's `consentDigest(token, ...)`, checked with `requireSigned`. | `test_Authorize_ACollaboratorConsentsToTheItemAndTheRate`, `test_Authorize_AConsentToAnotherRateFails`, `test_Authorize_AConsentForAnotherTokenOrItemFails`, `test_Authorize_OneConsentPerCollaborator` |
| IND-72 | A VRF item mints only once its seed is delivered; the seed is stored in the token at mint. | `test_Authorize_VrfNeedsADeliveredSeed`, `test_RequestIndependentSeed_AnArtistWalletPaysTheQuoteAndTheWrapperDelivers` |
| IND-73 | The share in force is the Independent Stream module's `feeShareOf(token)`, recorded at listing and only ever lowered. | `test_Register_ShareIsTheEconomicsShareAtListing`, `test_FeeShare_LaterEconomicsChangeLeavesListingAlone`, `testFuzz_LowerFeeShare_NeverRaises`, `test_Restart_TakesTheLoweredShare` |
| IND-74 | The network can reinstate a revoked template. | `test_Templates_TransitionsAndTheirRefusals`, `test_RevokedVersion_ARunningSaleEndsUnsoldWithARefundUntilReinstated`, `test_Register_RefusesASuspendedOrRevokedDeployer` |
| IND-75 | An account delisting reports every contract of the account DELISTED, with no batch. | `test_SetAccountDelisted_DelistsEveryContractOfTheAccount`, `test_Flow_AccountDelistingStopsEveryContractOfTheAccount` |
| IND-76 | A hostile Independent Stream module can mint junk into an Independent Stream token but cannot move, burn or re-record a sold token. | `test_LyingGate_MintsJunkButReachesNoHeldToken`, `test_LyingGate_EditionsMintJunkButNeverPastASealOrAnothersCopies`, `test_Rescue_ALyingGateCannotMakeACollectorRescuable` |
| IND-77 | The artist sets an Independent Stream token's RENDERER slot the way other module slots are set: a wallet of the artist's account proposes a module, and anyone activates it once `moduleDelay` has passed. | `test_ProposeModule_TheArtistAnnouncesARendererThatAnyoneInstallsAfterTheWait`, `testFuzz_ModuleDelay_AnActivationBeforeThePeriodIsRefused`, `test_ProposeModule_OnlyAWalletOfTheArtist` |
| IND-78 | The Independent Stream edition auction opens a sale only for the editions contract that its master's entry names (`entry(master).partner`). A master has one edition, whichever module listed its editions contracts. | `test_OnePair_ASecondEditionsContractListedThroughTheReplacedModuleOpensNoSale`, `test_Open_RefusedUnlessTheMasterNamesThisEditionsContract`, `test_OnePair_TheOrdinaryPairSells`, `test_OnePair_APairListedBeforeAReplacementStillSells`, `test_OnePair_APairListedThroughASuccessorSells`, `test_OnePair_AFirstEditionsContractListedThroughTheReplacedModuleSells`, `test_OnePair_ARetiredModuleTakesNoMoreListings`, `test_OnePair_RetiringKeepsASuspendedAndARevokedVersionAsTheyWere` |
| ID-12 | A directory entry is written once per token by the Independent Stream module, with a wallet of the account's consent to its facts, never for a delisted account; status changes need no signature. | `test_List_*` |
| ID-13 | An account delisting covers every contract of the account and blocks new listings; identity and payout are untouched. | `test_SetAccountDelisted_LeavesIdentityPayoutAndStreamAlone`, `test_SetAccountDelisted_DelistsEveryContractOfTheAccount`, `test_Register_RefusesADelistedAccount` |
| ID-14 | A listing's recorded fee share only lowers. | `testFuzz_LowerFeeShare_NeverRaises`, `test_IndependentPair_TheShareIsOnlyLoweredForNewWorks` |

### Notes on the rules

IND-30. While the `INDEPENDENT_STREAM` slot is empty, a rescue waits and no edition is rebound.
The sale contracts treat an empty slot as a delisting (AUC-28, IND-55).

IND-56. A work is offered again only from 15 minutes after its last sale's end (AUC-55). By then
an edition sale that followed that 1/1 has reached its close, and the English auction answers
when the work was offered again. From then the edition sale reads its 1/1 as settled and keeps
the close it recorded. Anyone settles it and its bidders claim, whatever the work's later sales
do. The same holds when the 1/1 was closed after a refused settlement and when the settlement
takes several calls. A sale opened or adopted after a restart follows the restarted 1/1.

A cancelled 1/1 or a delisting voids a sale that has paid nothing (IND-55). Every settle call of
a sale that follows a 1/1, made before the clearing is paid, reads that 1/1 again, so the sale
can be voided between two calls of a settlement that takes several. An adopted sale that runs on
its own (EA-21) never reads the 1/1, so a cancelled 1/1 does not void it. A delisting voids it
while it has paid nothing.

IND-67. An editions contract mints only while its partner can mint too. Each module applies the
rule to its own listings, and IND-78 holds across a replacement.

IND-70. Two selectors pass on any configured target, because only one contract declares each
and neither contract implements ERC-165. They are the asset allowlist's `setOpeningBid` and the
statement log's `appendGovernanceManifest`.

IND-78. A second editions contract listed for the same master through a module that was
replaced is served by the successor but opens no sale, and the auction never mints on it. A pair
listed before a replacement, through the successor, or first through the replaced module sells
as before.

## The nine template guarantees, as met

[ADR 0008](../adr/0008-independent-stream.md) names the guarantees a template must meet for the
English auction's refused-settlement exit. A copy meets them through these rules:

- The approved, ownerless deployer records every genuine copy (IND-64), and a copy runs the
  approved code (IND-1).
- The network reaches a copy only through `StreamDirectory6529` and the Independent Stream
  module (IND-4), and a listed contract stays listed (IND-8).
- A new work is minted only when the Independent Stream module admits the caller (IND-7).
- Delisting and revocation leave tokens, records, vaults and credits as they are (IND-50).
- The network's fee is the module's share, stored in each sale (IND-52, IND-54).

## Residual leakage (accepted)

Marketplaces that ignore ERC-2981, a 0% royalty rate, and private sales outside the sale
contracts pay the network nothing. The Independent Stream module cannot see them.

## Waits and limits

| Value | Launch | Kind |
| --- | --- | --- |
| Installing a new Independent Stream module in `StreamDirectory6529` | 7 days | network setting (`moduleDelay`) |
| `settleOrRefund`, when the token refuses to settle | from 2 days after the 1/1's end | compiled in the auction |
| `abandon` of an edition sale | from 21 days after the edition close | compiled in the auction |
| Contracts in one `setStatus` call | at most 256 | compiled in the module (`MAX_BATCH`) |

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| The Independent Stream module is missing or fails | Independent Stream tokens mint no new work. Ownership and transfers are unaffected. | The network installs a module (after `moduleDelay`). |
| An Independent Stream token refuses to settle | `settle` reverts | `settleOrRefund` from 2 days after the end. |
| An account is delisted | Its contracts mint nothing new; running sales end with refunds | The network relists. |

While the `INDEPENDENT_STREAM` slot is empty, a running 1/1 sale takes no bids and settles unsold
with its high bid refunded, an edition sale is void with refunds, and `restart` reverts.
