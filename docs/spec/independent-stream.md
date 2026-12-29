# Independent Stream

An Independent Stream creator has their own pair of token contracts: a 1/1 contract (`IndependentStream6529`) and an editions contract (`IndependentStreamEditions6529`). They are **the same plain token code as 6529 Stream and 6529 Stream Editions** (`StreamBase`, `EditionsBase`) with a different gate. An ownerless deployer deploys each copy as a full contract, with no proxy and no clone, so the code at a copy's address does not change. The rules of Independent Stream live in the replaceable Independent Stream module, `IndependentStreamRegistry`, which sits in the `INDEPENDENT_STREAM` slot of the permanent `StreamDirectory6529`. Those rules are who can mint, the network's fee share, item approval, consent and delisting.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`IndependentStream6529`](../../src/independent/IndependentStream6529.sol), [`IndependentStreamEditions6529`](../../src/independent/IndependentStreamEditions6529.sol) | permanent (per creator) | The creator's 1/1 token and editions token. Each inherits a plain token base (`StreamBase`, `EditionsBase`). The 1/1 contract creates its one collection in its constructor. |
| [`IndependentStreamDeployer`](../../src/independent/IndependentStreamDeployer.sol) | permanent, ownerless | Deploys copies of the approved token code and records each copy. |
| [`IndependentStreamRegistry`](../../src/independent/IndependentStreamRegistry.sol) ([`IIndependentStreamGate`](../../src/interfaces/core/IIndependentStreamGate.sol), [`IMintPolicy`](../../src/interfaces/core/IMintPolicy.sol)) | module (the `INDEPENDENT_STREAM` slot of `StreamDirectory6529`) | The per-token directory, delisting, fee shares, the list of Independent Stream sale contracts, item approval with the royalty rate, and collaborator consent. Its `authorize` checks each Independent Stream mint and deploys the vaults. |
| `EnglishAuction`, [`IndependentEditionAuction`](../../src/independent/IndependentEditionAuction.sol) | replaceable (Independent Stream sale contracts) | Sell Independent Stream 1/1s and editions. |

## How an Independent Stream token differs from 6529 Stream

| | 6529 Stream / Editions | Independent Stream copy |
| --- | --- | --- |
| Who can mint | The contract's own minter list, set by the network | The callers the current Independent Stream module admits for this contract (`canMint`). A delisting stops minting from the block in which it executes. |
| Removed minters (for `rescue`) | The contract's own list | A sale contract that has minted on the 1/1 contract (`hasMinted`), with the removal time the Independent Stream module answers (`minterRemovedAt`) |
| Who administers the collection page and the RENDERER slot | The network | Any wallet of the creator's account. The token asks the accounts module that `StreamDirectory6529` names. Only the 1/1 contract has a RENDERER slot. |
| TERMS and RECORDS modules | The contract's own slots | The network's shared Independent Stream modules, read from `StreamDirectory6529` (`INDEPENDENT_TERMS`, `INDEPENDENT_RECORDS`). The editions contract answers the TERMS slot only. |
| Records | `StreamWorkFacts6529` | The same `StreamWorkFacts6529` |

The token itself has no records, items, locators, vaults, custody or fee terms.

A change of who can mint Independent Stream tokens waits. The network adds or removes a sale contract with `setAdapter`, which genesis maps to the 7-day class. It delists or relists a contract or an account with `setStatus` or `setAccountDelisted`, at the 24-hour class. A new Independent Stream module in `StreamDirectory6529` waits the directory's `moduleDelay` (7 days at deployment). Of these calls, only `removeModule` on the directory has no wait. It empties the slot (IND-30). The 7 days are a setting of the network, which changes `moduleDelay` with `setModuleDelay`, with no wait and zero allowed. A change applies to modules announced after it, and a module already announced keeps the time it was given.

## How an Independent Stream sale flows

1. The creator approves an item in the Independent Stream module and sets its royalty rate. The module records the wallet that approved it (IND-80). Each collaborator consents to `Core.independentConsent(itemHash, royaltyRate)`, which is `keccak256(abi.encode(keccak256("6529STREAM_INDEPENDENT_CONSENT_V1"), itemHash, royaltyRate))`, so a collaborator signs the rate their income depends on.
2. Anyone starts the sale. The auction asks the Independent Stream module (`authorize`), which checks the listing, the approval and the consents, deploys the vaults, and answers the mint facts and the fee share recorded for the token.
3. The auction mints into its own custody. At settlement the network receives the fee share stored in the sale.
4. **An unsold Independent Stream work stays in the network's sale contract** and can be offered again there for the same item. The creator cannot take it out without a sale. If the token refuses to settle, `settleOrRefund` closes the sale with refunds from 2 days after the end.

## Per-work primary network share

A new Independent Stream item can set its primary network share from 10,000 through 100,000 in the signed primary-terms envelope described by [ADR 0011](../adr/0011-per-work-primary-network-share.md). The creator's consent binds the item and selected share, while item parameters without the exact envelope tag remain opaque legacy adapter data and keep existing listing-share behavior. An explicit per-work choice stays fixed through restarts. The selected share applies to the item's 1/1 and edition primary sales and is evaluated on paid proceeds at settlement. Secondary-sale royalties are unchanged.

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| IND-1 | The Independent Stream module lists a copy only if the approved deployer recorded it (IND-64); its code is the approved code. | `test_Deploy_ACopyRunsTheApprovedCode`, `test_Register_RefusesATokenTheDeployerDidNotRecord`, `test_Register_RefusesAnUnapprovedDeployer` |
| IND-3 | Every creator power on the token asks the accounts module, through `StreamDirectory6529`, whether the caller is a wallet of the creator's account now. No wallet passes while the account is frozen or being replaced. For an item's approver, see IND-80. | `test_ArtistPowers_AnyWalletOfTheAccountAndNoneWhileFrozen`, `test_ArtistPowers_AWalletNoLongerOfTheAccountIsRefusedAtOnce`, `test_ProposeModule_OnlyAWalletOfTheArtist`, `test_Admin_RefusedForOthersAndForAnEmptyAccountsSlot` |
| IND-4 | The network acts on an Independent Stream token in three ways only: as a caller that the AccessManager of `StreamDirectory6529` admits, through the shared modules the directory names, and through the Independent Stream module. | `test_Network_IsTheDirectorysAuthorityForTheSameSelectorAtOnce`, `test_Network_ACallRelayedThroughTheManagerIsRefused`, `test_ModuleOf_SharedSlotsAreTheDirectorysAndFollowIt`, `test_Flow_ReplacingTheIndependentStreamModuleChangesEveryTokensGateAtOnce` |
| IND-6 | A token is listed through the Independent Stream module with a consent signed by a wallet of the creator's account (IND-65). | `test_Register_StreamOfANewArtistCreatesItsIdentity`, `test_Register_AConsolidatedWalletOfANewArtistMayConsent`, `test_Register_RefusesAConsentByANonWallet`, `test_IndependentPair_ListedWithTheArtistsConsent` |
| IND-7 | Minting a new work, and creating or minting an edition with no seal, needs the Independent Stream module's `canMint` for the caller. A sealed edition is minted by its own sale contract whatever the module answers. | `test_Start_ADelistedSuspendedOrRevokedContractMintsNothing`, `test_Mint_RefusedForAContractTheGateDoesNotAdmit`, `test_Authorize_CallerMustBeAnActiveSaleContract` |
| IND-8 | A listed contract stays listed. `setStatus` sets it ACTIVE or DELISTED and refuses NONE. | `test_NoExit_ADelistedContractStaysListed`, `test_SetStatus_SkipsUnlistedAndRefusesNone` |
| IND-10 | A work is a `PackageItem` with its media list; `itemHash` is `StreamHashing.itemHash`. | `test_Flow_MintRecordFinalizeAndRender`, `test_Authorize_MediaHashMustCommit`, `test_Authorize_MediaCountBounds` |
| IND-11 | A wallet of the creator's account approves an item for one mint in the Independent Stream module, which records the wallet, and sets the work's royalty rate, at most 100,000 out of 100,000. `revokeItem` withdraws the approval before the mint. | `test_ApproveItem_ByAnyWalletLoggedAndBounded`, `test_Authorize_AnItemMintsOnce`, `test_RevokeItem_BeforeMintStopsIt`, `test_Authorize_NeedsAnApproval` |
| IND-14 | The Independent Stream module deploys the seller vault before the mint, and the royalty vault unless the contract's fee share is zero. At a zero share the seller vault is the royalty receiver. | `test_Authorize_DeploysTheVaultsAndAnswersExactly`, `test_IndependentPair_ACollaboratedWorkIsMintedAndSold` |
| IND-17 | An unsold Independent Stream work stays in the sale contract's custody and can be started again there for the same item; the creator cannot take it out without a sale. | `test_Unsold_TheArtistCannotTakeTheWorkOutOfTheSaleContract`, `test_Independent_AnUnsoldWorkStaysInCustodyWithNoOutcome`, `test_Restart_OffersAnUnsoldWorkAgainAndSellsIt`, `test_IndependentPair_AnUnsoldWorkStaysInCustodyAndRestarts` |
| IND-30 | On a token, a missing or failing Independent Stream module stops minting and new edition seals. Transfers do not call it, and copies of an edition sealed before still mint. | `test_Mint_AnEmptyIndependentStreamSlotStopsMintingOnly`, `test_RevertingGate_StopsMintingOnly`, `test_GasBurningGate_RevertsTheMintAndNothingElse` |
| IND-41 | The Independent Stream module holds the per-token directory: listing, status, fee share and the Independent Stream sale contracts. | `test_Entry_FieldsOfAListedPair`, `test_SetAdapter_AddRemoveReAdd`, `test_Gate_TokensAskTheRegistry`, `test_LowerFeeShare_LowersAndLogs` |
| IND-42 | `isActive(token)` is true when the token is listed ACTIVE, its account is not delisted and its template is approved or suspended. | `testFuzz_GateMatrix`, `test_Editions_MintOnlyWhileTheirStreamIsMintable`, `test_Form_ASaleContractMintsOnlyItsForm`, `test_SetAccountDelisted_DelistsEveryContractOfTheAccount` |
| IND-44 | A template version is approved once per deployer (the version's ownerless deployer, which alone creates its copies), with its version number and its form, only by the network; the deployer must have code. | `test_ApproveTemplate_RecordsAndLogs`, `test_ApproveTemplate_OncePerDeployer`, `test_Governance_EveryWriterIsRestricted` |
| IND-45 | Suspension stops new joins, new works and new edition sales. Running sales finish, and an unsold work already in the auction's custody can still be offered again. | `test_SuspendedVersion_NoNewWorkOrContractAndTheRunningSaleSells`, `test_Register_RefusesASuspendedOrRevokedDeployer`, `test_SuspendedVersion_ItsRunningSaleStillSells`, `testFuzz_GateMatrix`, `test_Restart_AnUnsoldWorkOfASuspendedVersionIsOfferedAgain` |
| IND-46 | Revocation stops serving the contracts; running sales end unsold with refunds; the network can reverse it. | `test_RevokedVersion_ARunningSaleEndsUnsoldWithARefundUntilReinstated`, `test_Templates_TransitionsAndTheirRefusals`, `testFuzz_GateMatrix` |
| IND-48 | The network delists and relists by contract, at most 256 contracts per `setStatus` call, or by account in one call. | `test_SetStatus_DelistsAndRelistsWithEvents`, `test_SetStatus_BatchBound`, `test_SetAccountDelisted_DelistsEveryContractOfTheAccount` |
| IND-49 | The network lists Independent Stream sale contracts; removal stops new works; the module answers when each was added and removed (`saleContractOf`, `minterRemovedAt`). | `test_SetAdapter_AddRemoveReAdd`, `test_SetAdapter_Refusals`, `test_Authorize_CallerMustBeAnActiveSaleContract` |
| IND-50 | A delisting or revocation never touches tokens, ownership, records, vaults or credits. | `test_Delisting_TouchesNoTokenRecordVaultOrCredit`, `test_Flow_DelistingStopsMintingAndTouchesNothingHeld` |
| IND-51 | Independent Stream never changes 6529 Stream or a curated creator's identity. | `test_SetAccountDelisted_LeavesIdentityPayoutAndStreamAlone` |
| IND-52 | On every Independent Stream sale that sells, the network receives the explicit signed per-work share when present, or the legacy listing share stored in the sale, plus the wei the seller's part rounds down by in the English auction. On every other outcome it receives nothing. An explicit share remains fixed through a lower listing share and restart, and does not change the royalty receiver or rate. | `testFuzz_Settle_TheNetworkReceivesExactlyTheShareStoredInTheSale`, `test_Settle_TheNetworkReceivesNothingWhenTheSaleDoesNotSell`, `test_IndependentPair_ACollaboratedWorkIsMintedAndSold`, `test_signedFullNetworkShareKeepsContractRoyaltyShare`, `test_fullNetworkSharePaysPriceAndKeepsRoyaltyReceiver`, `test_explicitShareSurvivesLoweredListingAndRestart`, `test_legacyShareTracksLoweredListingOnRestart`, `test_changedSignedShareRequiresNewIndependentApproval` |
| IND-53 | The Independent Stream edition auction sells an editions contract that the Independent Stream module serves and that its master's entry names (IND-78); its master is the contract's partner. | `test_IndependentEditionSale_BidsClearCopiesAreClaimedAndEveryWeiIsAccounted`, `test_Open_CreatesTheEditionWithTheIndependentStreamModulesShare`, `test_Open_RefusedUnlessTheModuleLetsThisAuctionMint` |
| IND-54 | An Independent Stream edition sale stores its master's tagged signed primary share when present; otherwise it stores the Independent Stream module's listing share. The auction does not read the primary share from token royalty fields. | `test_Open_TheStoredShareIsNotMovedByLaterAnswers`, `test_Open_CreatesTheEditionWithTheIndependentStreamModulesShare`, `test_EditionSalePaysSignedFullNetworkShareAndKeepsRoyaltyTerms`, `test_EditionSaleKeepsSignedShareAfterProductFeeChanges` |
| IND-55 | A sale that has paid nothing, of a contract the module stops serving, is void with full refunds; bidding closes at the delisting. | `test_Delisted_BidsRefusedAndTheSaleVoidsWithAZeroSeal`, `test_Delisted_ARaiseIsRefused`, `test_Delisted_DuringTheScanVoids`, `test_DelistedMaster_VoidsTheEditionSale` |
| IND-56 | An Independent Stream edition sale follows only the 1/1 sale it was opened in. A restart alone voids nothing, and a clearing that has paid stands. `abandon` follows EA-19. | `test_Restart_AnEditionSaleKeepsItsCloseWhenItsOneOfOneIsOfferedAgain`, `test_Restart_RepeatedRestartsNeverMoveTheEditionSalesClose`, `test_Restart_ASettlementInSeveralCallsSpansARestart`, `test_Restart_AfterARefusedSettlementWithABid`, and the tests listed in the note on IND-56 |
| IND-57 | The Independent Stream edition auction follows every other rule of the shared edition auction base, from EA-1 onward. | `test_Sale_SettlesPaysAndTheWinnersClaim`, `test_Adopted_ASaleThatRunsOnItsOwnSettlesWhileListed`, `test_IndependentEditionSale_BidsClearCopiesAreClaimedAndEveryWeiIsAccounted` |
| IND-58 | Once the module stops serving a sale's contract or its master's, the sale's views report its 1/1 as cancelled and bidding as closed, as bids and settlement treat it. The 1/1's own auction still answers for the 1/1. | `test_Delisted_TheSalesViewsReportTheOneOfOneCancelled`, `test_Delisted_BidsRefusedAndTheSaleVoidsWithAZeroSeal` |
| IND-60 | An item's first party is the contract's creator; every creator-resolved payee has a payout address now. | `test_Authorize_FirstPartyIsTheArtist`, `test_Authorize_AnArtistResolvedPayeeNeedsAPayoutAddressNow`, `test_Authorize_ArtistResolvedPayeeMustBeAPartyWithAPayout` |
| IND-63 | Genesis installs the Independent Stream module in `StreamDirectory6529`, lists both shared sale contracts in it and approves the two token versions. | `test_GenesisWiring_EveryWiredCallTookEffectAtGenesis`, `test_GenesisModulesAndMintersAreConstructorArguments` |
| IND-64 | A copy joins only if the approved, ownerless deployer recorded it. | `test_Register_RefusesATokenTheDeployerDidNotRecord`, `test_Register_RefusesAnUnapprovedDeployer`, `test_Register_RefusesTheWrongEditionsDeployer` |
| IND-65 | A listing needs a consent signed by a wallet of the creator's account. The consent commits to the token, its form, its partner, the fee share and a deadline (`listingSubject`). | `test_Register_RefusesAConsentByANonWallet`, `test_Register_RefusesAConsentToAnotherShare`, `test_Register_RefusesAConsentToAnotherPartner`, `test_ListingSubject_CommitsToEveryField` |
| IND-67 | The 1/1 contract of a pair is listed first. An editions contract joins only while the 1/1 contract it names is listed ACTIVE, is the same creator's and has no editions contract yet. | `test_Register_RefusesEditionsBeforeTheirStream`, `test_Register_RefusesEditionsOfADelistedStream`, `test_Register_RefusesEditionsOfAnotherArtistsStream`, `test_Register_RefusesASecondEditionsForAStream`, `test_Register_EditionsRecordThePartnerBothWays`, `test_Editions_MintOnlyWhileTheirStreamIsMintable` |
| IND-70 | Each genesis selector of the governance wiring reaches only a target that declares the interface it is admitted for, except the asset allowlist's `setOpeningBid` and the statement log's `appendGovernanceManifest`. | `test_IndependentStreamRegistrySelectorsNeedTheirInterface`, `test_GenesisWiring_AGenesisSelectorReachesOnlyATargetDeclaringItsInterface`, `test_GenesisSelectorsReachOnlyTheirTargets` |
| IND-71 | Each party after the first consents to `Core.independentConsent(itemHash, royaltyRate)` for the token: a wallet of its account signs the accounts module's `consentDigest(token, ...)`, checked with `requireSigned`. | `test_Authorize_ACollaboratorConsentsToTheItemAndTheRate`, `test_Authorize_AConsentToAnotherRateFails`, `test_Authorize_AConsentForAnotherTokenOrItemFails`, `test_Authorize_OneConsentPerCollaborator` |
| IND-72 | A VRF item mints only once its seed is delivered; the seed is stored in the token at mint. | `test_Authorize_VrfNeedsADeliveredSeed`, `test_RequestIndependentSeed_AnArtistWalletPaysTheQuoteAndTheWrapperDelivers` |
| IND-73 | For legacy items, the share in force is the Independent Stream module's `feeShareOf(token)`, recorded at listing and only ever lowered. A tagged per-work share takes precedence and stays fixed through restart. | `test_Register_ShareIsTheEconomicsShareAtListing`, `test_FeeShare_LaterEconomicsChangeLeavesListingAlone`, `testFuzz_LowerFeeShare_NeverRaises`, `test_Restart_TakesTheLoweredShare`, `test_explicitShareSurvivesLoweredListingAndRestart` |
| IND-74 | The network can reinstate a revoked template. | `test_Templates_TransitionsAndTheirRefusals`, `test_RevokedVersion_ARunningSaleEndsUnsoldWithARefundUntilReinstated`, `test_Register_RefusesASuspendedOrRevokedDeployer` |
| IND-75 | An account delisting reports every contract of the account DELISTED in one call. | `test_SetAccountDelisted_DelistsEveryContractOfTheAccount`, `test_Flow_AccountDelistingStopsEveryContractOfTheAccount` |
| IND-76 | A hostile Independent Stream module can mint junk into an Independent Stream token. It cannot move, burn or re-record a token another account holds or one that is sold. | `test_LyingGate_MintsJunkButReachesNoHeldToken`, `test_LyingGate_EditionsMintJunkButNeverPastASealOrAnothersCopies`, `test_Rescue_ALyingGateCannotMakeACollectorRescuable` |
| IND-77 | A wallet of the creator's account proposes a module for an Independent Stream token's RENDERER slot, and anyone activates it once the token's own `moduleDelay` has passed. | `test_ProposeModule_TheArtistAnnouncesARendererThatAnyoneInstallsAfterTheWait`, `testFuzz_ModuleDelay_AnActivationBeforeThePeriodIsRefused`, `test_ProposeModule_OnlyAWalletOfTheArtist` |
| IND-78 | The Independent Stream edition auction opens a sale only for the editions contract that its master's entry names (`entry(master).partner`). The auction sells one editions contract per master, whichever module listed its editions contracts. | `test_OnePair_ASecondEditionsContractListedThroughTheReplacedModuleOpensNoSale`, `test_Open_RefusedUnlessTheMasterNamesThisEditionsContract`, `test_OnePair_TheOrdinaryPairSells`, `test_OnePair_APairListedBeforeAReplacementStillSells`, `test_OnePair_APairListedThroughASuccessorSells`, `test_OnePair_AFirstEditionsContractListedThroughTheReplacedModuleSells`, `test_OnePair_ARetiredModuleTakesNoMoreListings`, `test_OnePair_RetiringKeepsASuspendedAndARevokedVersionAsTheyWere` |
| IND-79 | An announced RENDERER module is installed only while the wallet that announced it (`pendingModuleAnnouncer`) is a wallet of the creator's account; otherwise `activateModule` reverts with `AnnouncerNotArtist`. A freeze or a pending replacement therefore holds an announcement. | `test_AFreezeHoldsAnAnnouncedRenderer`, `test_AFreezeThatEndsLeavesTheAccountsOwnAnnouncementUsable`, `test_AnAnnouncementByAWalletThatLeftTheAccountIsNeverInstalled`, `test_AReplacementHoldsTheOldRootsAnnouncement`, `test_ActivateModule_RefusedWhileTheAnnouncerIsNoWalletOfTheArtist`, `test_ActivateModule_RefusedWithAnEmptyAccountsSlot`, `test_PendingModuleAnnouncer_IsTheWalletOfTheLastAnnouncement`, `test_PendingModuleAnnouncer_IsClearedByCancelRemoveAndActivate` |
| IND-80 | An item approval mints only while its approver is a wallet of the creator's account at the mint. An approval by a replaced root or a removed wallet mints nothing, also when the change and the start share one transaction. | `test_Authorize_AnApprovalOfAReplacedRootMintsNothing`, `test_Authorize_AReplacementAndAStartInOneTransactionMintNothing`, `test_Authorize_AnApprovalOfARemovedWalletMintsNothing`, `test_Authorize_AnApprovalOfAWalletStillInTheAccountMints`, `test_Authorize_AnApprovalStandsWhileTheOldRootStaysAWallet` |
| ID-12 | The Independent Stream module writes a token's listing once, with a consent signed by a wallet of the creator's account (IND-65), and never for a delisted account. Status changes need no signature. | `test_Register_RefusesAListedContract`, `test_Register_RefusesAConsentByANonWallet`, `test_Register_RefusesADelistedAccount`, `test_SetStatus_DelistsAndRelistsWithEvents` |
| ID-13 | An account delisting covers every contract of the account and blocks new listings; identity and payout are untouched. | `test_SetAccountDelisted_LeavesIdentityPayoutAndStreamAlone`, `test_SetAccountDelisted_DelistsEveryContractOfTheAccount`, `test_Register_RefusesADelistedAccount` |
| ID-14 | A listing's recorded fee share only lowers. | `testFuzz_LowerFeeShare_NeverRaises`, `test_IndependentPair_TheShareIsOnlyLoweredForNewWorks` |

### Notes on the rules

IND-7. A delisted contract, or a contract of a suspended or revoked template, takes no new work, no new edition and no mint of an edition with no seal.

IND-30. While the `INDEPENDENT_STREAM` slot is empty, `canMint` is false for every contract, so no new work is minted and no edition is created or sealed. Copies of an edition sealed before still mint. A rescue waits and no edition is rebound. The sale contracts treat an empty slot as a delisting (AUC-28, IND-55). When an installed module fails, each call that asks it reverts.

IND-42. `canMint(token, minter)` is true when all of these hold. The minter is a listed sale contract of the token's form and has not been removed. The token is listed ACTIVE, its account is not delisted and its template is approved. For an editions contract, its partner 1/1 contract is also listed ACTIVE, with its account not delisted and its template approved.

IND-55. Reversing a delisting or a revocation (IND-46, IND-48, IND-74) does not bring back an edition sale that was voided meanwhile. Anyone can call `settle` while the module does not serve the sale's contract or its master's, also before the close. That call voids a sale that has paid nothing and seals its edition at zero, on the conditions under [Settlement, payouts and claims](editions-and-sales.md#settlement-payouts-and-claims); the sale stays void, and the edition never mints a copy ([`LIM-EA-21`](../audit/known-limitations.md#the-edition-auction)).

IND-56. A work is offered again only from 15 minutes after its last sale's end (AUC-55). By then an edition sale that followed that 1/1 has reached its close, and the English auction answers when the work was offered again. From then the edition sale reads its 1/1 as settled and keeps the close it recorded. Anyone settles it and its bidders claim, whatever the work's later sales do. The same holds when the 1/1 was closed after a refused settlement and when the settlement takes several calls. A sale opened or adopted after a restart follows the restarted 1/1.

A cancelled 1/1 or a delisting voids a sale that has paid nothing (IND-55). Every settle call of a sale that follows a 1/1, made before the clearing is paid, reads that 1/1 again, so the sale can be voided between two calls of a settlement that takes several. An adopted sale that runs on its own (EA-21) never reads the 1/1, so a cancelled 1/1 does not void it. A delisting voids it while it has paid nothing.

The other tests of IND-56:

- `test_Restart_ASaleOpenedAfterARestartFollowsTheRestartedOneOfOne`
- `test_Restart_NoSaleOpensAgainstTheEndedOneOfOneOnceItMayBeOfferedAgain`
- `test_Restart_AnAdoptedSaleFollowsTheOneOfOneItWasAdoptedIn`
- `test_Restart_ACancelAfterTheRestartVoidsAnUnsettledEditionSale`
- `test_Restart_ADelistingAfterTheRestartVoidsAnUnsettledEditionSale`
- `test_Restart_TheClockAnswersWhenTheWorkWasOfferedAgain`
- `test_Abandon_AfterTheOneOfOneIsCancelledAndTheWaitItSealsAtZero`
- `test_Restart_ACancelBetweenUnpaidSettleCallsVoidsWithFullRefunds`
- `test_Restart_ADelistingBetweenUnpaidSettleCallsVoidsWithFullRefunds`
- `test_Restart_APausedRestartBetweenSettleCallsKeepsTheScan`
- `test_Restart_ACancelAfterTheClearingPaidLeavesItStanding`
- `test_Cancelled_DuringTheScanVoidsWithFullRefunds`
- `test_Restarted_DuringTheScanTheSettlementGoesOn`
- `test_Adopted_AScanInProgressDoesNotReadTheOneOfOne`
- `test_Settle_AClearingThatPaidStandsThroughADelisting`

IND-67. The module admits a caller for an editions contract (`canMint`) only while the partner 1/1 contract is listed ACTIVE, its account is not delisted and its template is approved (IND-42). A sealed edition still mints (IND-7). Each module applies the rule to its own listings, and IND-78 holds across a replacement.

IND-70. Two selectors pass on any configured target, because only one contract declares each and neither contract implements ERC-165. They are the asset allowlist's `setOpeningBid` and the statement log's `appendGovernanceManifest`.

IND-76. Only an account that minted on the token records an outcome or burns, and only while it holds that token with no outcome.

IND-77. The network sets the token's `moduleDelay`, which is 7 days at deployment.

IND-78. A second editions contract listed for the same master through a module that was replaced is served by the successor but opens no sale, and the auction never mints on it. A pair listed before a replacement, through the successor, or first through the replaced module sells as before.

IND-80. `approveItem` records its caller as the item's approver, and `itemOf` returns it. At the mint, `authorize` asks the accounts module whether the approver is a wallet of the creator's account (`IAccounts.isWallet`), and reverts with `ItemNotApproved` when it is not. `preview` makes the same check. The question is asked in the call that mints, so a replacement executed earlier in the same transaction ends the old root's approvals.

- An approval ends when another wallet replaces the account's root and the old root is not consolidated with the new one. It also ends when the approving wallet is no longer consolidated with the root. Any wallet of the account then approves the item again.
- An approval stands while its approver stays a wallet of the account. That includes a change of root the account makes itself, when the old root stays consolidated with the new one.
- While the account is frozen or a replacement is pending, `authorize` reverts with `AccountCannotAct` before it reads the approver. The approval is neither used nor ended.
- A wallet that left the account and is consolidated with its root again has its unused approvals back ([`LIM-IND-12`](../audit/known-limitations.md#independent-stream)).

### Retired rule IDs

A retired ID is not reused. IND-37 to IND-40 were never assigned.

| ID | Rule | Tests |
| --- | --- | --- |
| IND-2 | Retired: the token holds no fee terms; the fee share is the Independent Stream module's (IND-73). | |
| IND-5 | Retired: the token has no minters of its own (IND-7). | |
| IND-9 | Retired: there are no minters of the creator's own. | |
| IND-12 | Retired: the mint request is the Independent Stream module's `authorize` input. | |
| IND-13 | Retired: the record opens in `StreamWorkFacts6529` (WS-2). | |
| IND-15 | Retired: the sale contract stores each sale's terms. | |
| IND-16 | Retired: the same token code as Stream (AUC-8). | |
| IND-18 | Retired: a restart is a new start in the sale contract (IND-17). | |
| IND-19 | Retired: a refused settlement leaves the work in the sale contract (IND-17). | |
| IND-20 | Retired: the token holds no custody. | |
| IND-21 | Retired: the same token code as Stream (AUC-37). | |
| IND-22 | Retired: the same token code as Stream (AUC-9). | |
| IND-23 | Retired: the same token code as Stream (AUC-7). | |
| IND-24 | Retired: rate changes follow the Independent Stream TERMS and RECORDS modules (WS-14). | |
| IND-25 | Retired: records live in `StreamWorkFacts6529` (WS rules). | |
| IND-26 | Retired: the renderer reads plain views ([Rendering and tokenURI](rendering-and-tokenuri.md)). | |
| IND-27 | Retired: locators live in the delivery module (WS-18 to WS-22). | |
| IND-28 | Retired: on-chain completeness is recorded in `StreamWorkFacts6529` (WS-17). | |
| IND-29 | Retired: an editions contract names its partner at construction. | |
| IND-31 | Retired: the edition sale contract creates the edition (ED-1). | |
| IND-32 | Retired: the same token code as Editions (ED-5). | |
| IND-33 | Retired: the same token code as Editions (ED-25). | |
| IND-34 | Retired: the same token code as Editions (ED-25, ED-26). | |
| IND-35 | Retired: the edition sale contract pays as EA-12 and IND-54 say. | |
| IND-36 | Retired: the same token code as Editions. | |
| IND-43 | Retired: listing is IND-6. | |
| IND-47 | Retired: there is no revocation propagation call. | |
| IND-59 | Retired: a listed contract stays listed (IND-8). | |
| IND-61 | Retired: the renderer reads plain views. | |
| IND-62 | Retired: the abandonment wait is a fixed 21 days. | |
| IND-66 | Retired: a listed contract's status is ACTIVE or DELISTED (IND-8). | |
| IND-68 | Retired: `StreamWorkFacts6529` makes the content checks (WS-2). | |
| IND-69 | Retired: `StreamDirectory6529` names the one current Independent Stream module. | |

<a id="the-nine-template-guarantees-as-met"></a>

## Template guarantees

[ADR 0008, Independent Stream](../adr/0008-independent-stream.md) gives a template nine guarantees to meet, so that the English auction's refused-settlement exit stays fair. A copy is the Stream token code (`StreamBase`). Guarantees 3, 4, 5 and 7 have no numbered rule among the Independent Stream rules. They rest on the code, and no rule or test states them.

| # | Guarantee | Where it stands now |
| --- | --- | --- |
| 1 | The whole settlement fits the refusal gas | A [template requirement](stream-and-auctions.md#what-an-independent-stream-template-must-guarantee). AUC-47 bounds the refusal gas. No rule here measures a copy's settlement |
| 2 | The outcome reads NONE until the sale contract records it | AUC-37, AUC-8 |
| 3 | Settlement depends on no reentrancy guard a third party can hold | The same template requirement. No numbered rule |
| 4 | Settlement runs no code of the buyer or the recipient | `recordPrimarySale` calls no other contract. A recipient that refuses the delivery leaves a pending delivery (AUC-21). No numbered rule for the token |
| 5 | A sold settlement depends on no identity state | `recordPrimarySale` reads only the token's own storage. No numbered rule |
| 6 | The payees are fixed for the sale | The sale stores its seller and fee share at start (AUC-15, IND-52, IND-54), and `restart` preserves an explicit signed share or refreshes the legacy listing share (AUC-48). The network's fee recipient is not stored: the auction reads it from the economics resolver at settlement |
| 7 | `ownerOf` and the transfer are honest | A copy runs the approved code (IND-1, IND-64). Its `ownerOf`, approvals and transfers are OpenZeppelin's ERC-721, unchanged. No numbered rule states this |
| 8 | Only the minting sale contract settles, once | AUC-8. An unsold work stays in the sale contract (IND-17) |
| 9 | The code is fixed | IND-1, IND-64 |

<a id="residual-leakage-accepted"></a>

## Sales that pay the network nothing

A marketplace that ignores ERC-2981, a royalty at a 0% rate, and a private sale outside the sale contracts pay the network nothing. The Independent Stream module cannot see these sales.

## Waits and limits

| Value | At deployment | Kind |
| --- | --- | --- |
| Installing a new Independent Stream module in `StreamDirectory6529` | 7 days | network setting (the directory's `moduleDelay`) |
| Activating a proposed RENDERER module on a 1/1 contract | 7 days | network setting (the token's `moduleDelay`) |
| `settleOrRefund`, when the token refuses to settle | from 2 days after the 1/1's end | compiled in the auction |
| `abandon` of an edition sale | from 21 days after the edition close, which is the stored end of the 1/1 plus 15 minutes | compiled in the auction |
| Contracts in one `setStatus` call | at most 256 | compiled in the module (`MAX_BATCH`) |
| `setAdapter` | 7 days | role delay (`SUCCESSOR_SETTER`) |
| `setStatus`, `setAccountDelisted` and the template calls | 24 hours | role delay (`PARAMETER_SETTER`) |

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| The Independent Stream module is missing or fails | Independent Stream tokens mint no new work. Ownership and transfers are unaffected. | The network installs a module (after `moduleDelay`). |
| An Independent Stream token refuses to settle | `settle` reverts | `settleOrRefund` from 2 days after the end. |
| An account is delisted | Its contracts mint nothing new. A running sale takes no bids, and one settled during the delisting ends with refunds. A 1/1 sale that nobody settles before a relisting sells to its standing bid (AUC-28) | The network relists, at the 24-hour class. |

While the `INDEPENDENT_STREAM` slot is empty, a running 1/1 sale takes no bids and settles unsold with its high bid refunded, and `restart` reverts. An edition sale that has paid nothing is void with full refunds, and a clearing that has paid stands.

The English auction asks at each bid and at settlement whether the module serves the contract. So the outcome of a 1/1 sale depends on when `settle` is called: during the delisting the sale ends unsold with its bid refunded, and after a relisting it sells. No test relists a contract between a sale's end and its settlement.
