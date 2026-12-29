# Economics and payouts

A primary sale or a royalty on 6529 Stream is divided between the network and the work's payees when the network's fee share is above zero. At a zero share the royalty goes to the seller alone. Split vaults hold the money, and the split ledger computes each payee's share. Payees release their shares directly, by signature or in a batch. A payment that an account refuses waits in the escrow as a credit to that account.

Money already owed sits in the split vaults and the escrow. The split ledger holds no funds: it keeps each vault's accounting and instructs each release. All three are [permanent contracts](../glossary.md#permanent-contract). The ledger and the escrow are deployed once, and each vault once for its payee list and salt. None contains `delegatecall` or `selfdestruct`, so no call replaces its code. The ledger has no owner. The escrow has two governed functions. `recover` is bound by ECO-28. `sweepExcess` moves at most the escrow's balance of the asset it names less `totalOwed` of that asset (ECO-40). That bound is for each token address. It does not protect credits in a token with two addresses over one balance, or in a token that rebases, and the network does not sweep such tokens. The policies that decide the terms of new works are replaceable modules.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`SplitLedger`](../../src/economics/SplitLedger.sol) | permanent, unowned | Deploys split vaults, keeps every vault's accounting, executes releases, signed releases and forfeits, and records marks. Its payout resolver is `StreamDirectory6529`. |
| [`SplitVault`](../../src/economics/SplitVault.sol) | permanent (one per payee list and salt) | 66 bytes: accepts ETH from anyone and moves funds only on its ledger's instruction. |
| [`RevenueEscrow`](../../src/economics/RevenueEscrow.sol) | permanent | Holds credits for refused payments; anyone flushes a credit to its account; `locked()` says whether a call holds its reentrancy guard. |
| [`StreamDirectory6529`](../../src/core/StreamDirectory6529.sol) | permanent | Answers creators' payout addresses (from the accounts module) and holds `unclaimedPeriod`. |
| [`GovernedVault`](../../src/economics/GovernedVault.sol) | permanent | The network fee vault and the museum vault. Each moves what it holds only to a destination the network sets. |
| `StreamTerms` ([`ITerms`](../../src/interfaces/core/ITerms.sol)) | module (`TERMS`) | Sets a token's royalty receiver and rate, locks the rate, lowers the network's fee share. |
| [`EconomicsResolver`](../../src/economics/EconomicsResolver.sol) | module | Per-product fee recipient, fee share, royalty rate, default license, the museum. |
| [`AssetAllowlist`](../../src/economics/AssetAllowlist.sol) | module | ETH's opening bid and increment floor for the auction. |
| [`ClaimRouter`](../../src/economics/ClaimRouter.sol) | neither permanent nor a module | Batch claims across vaults. It has no owner and no storage, and no module slot names it. Anyone can deploy another one. |

## Launch terms

Rates and shares are out of 100,000, so the 6.529% royalty is exactly 6,529.

| Product | Network fee share at launch | Royalty rate |
| --- | --- | --- |
| 6529 Stream | 25,000 (25%) | 6,529 |
| 6529 Stream Editions | 25,000 (25%) | 6,529 |
| Independent Stream | 10,000 (10%), recorded per token at listing, only lowered | Set by the creator for each item, from 0 to 100,000 ([IND-11](independent-stream.md#rules-and-invariants)) |

These are values of the replaceable resolver, except an Independent Stream work's royalty rate. A change applies to new works only. The resolver also stores a royalty rate for Independent Stream, which no Independent Stream contract reads.

## Per-work primary network share

A package item with an explicit per-work network share carries the versioned primary-terms envelope in `PackageItem.sale.params`, defined by [ADR 0011](../adr/0011-per-work-primary-network-share.md). Only an exact first-word tag identifies the envelope; other parameter bytes remain opaque legacy adapter data and retain existing validation. Curated Stream and editions use a share from 25,000 through 100,000. Independent Stream and editions use a share from 10,000 through 100,000. The selected share is committed by the item hash and applies to its 1/1 and edition primary sales.

At settlement, the creator-side amount is `floor(P × (100000 − S) / 100000)` from paid amount `P`, and the network receives the remainder. Existing collaborator payee shares divide the creator-side amount using cumulative floor accounting. Any rounding dust stays in the split vault; it is never assigned as a remainder to the last payee. A share of 100,000 sends all paid primary proceeds to the network and leaves no creator-side primary amount. Unpaid sales create no proceeds. Secondary-sale royalties continue under their existing rules.

## Flows

In a primary sale, the sale contract pays the seller, which is the split vault of the item's payees, and pays the network its share. A payout that an account refuses goes to the escrow, credited to that account.

Each token stores its royalty receiver and rate. The receiver at mint is the vault of `Splits.royaltyPayees(seller, feeRecipient, feeShare)` (salt zero), or the seller at a zero share. Marketplaces pay the stored receiver directly.

At a nonzero share the royalty vault's two payees are the seller vault and the network fee recipient, both fixed payees. A royalty then reaches the item's payees in two releases. Anyone can release the seller vault's share of the royalty vault, which pays the seller vault and pushes the network its share. The item's payees then release from the seller vault (`test_Releases_TheSellersRoyaltyReleasePaysTheNetworkInTheSameCall`).

<a id="payee-lists-wallets-and-the-split-ledger"></a>

### Payee lists, vaults and the split ledger

A payee list is canonical: 1 to 64 entries, sorted by `(artistId, account)`, shares summing to 100,000. Its vault's address is a CREATE2 prediction over the ledger, the list and a salt. The code calls a split vault a wallet: anyone deploys one with `createWallet`, and money sent before deployment is split once the vault exists.

<a id="an-artists-signed-pull-through-the-claim-router"></a>

### A creator's signed pull through the claim router

A creator's payout address can sign a `ReleaseAuthorization` that anyone submits, alone or in a `ClaimRouter` batch. The authorization works once per nonce, only for the vault, chain and ledger it names, up to and including its deadline.

<a id="wallet-payments-and-the-escrow"></a>

### Payments to a vault and the escrow

A payer pays a vault directly. If the vault refuses the ETH, the payer deposits it in the escrow as a credit under that vault. The payer reverts unless it can forward the vault its full gas allowance, so a caller cannot force the escrow route by supplying too little gas.

An ERC-20 deposit counts only a `transferFrom` that returns `true`. A flush counts a `transfer` that returns `true` or nothing, because a credit leaves the escrow by no other call. Both require the two balances to move by exactly the amount (ECO-23). A flush that does not move exactly the credit reverts, and the credit is kept.

### Releases

Anyone can release a fixed payee's share with `release`, which pays only that payee's own account. A creator-resolved payee is released only by the creator's current payout address, directly or by signature. The ledger asks `StreamDirectory6529` for that address, and the directory asks the accounts module. If the accounts module is missing or fails, the release reverts and the money stays in the vault.

A release or forfeit of another payee's share also pushes the network fee vault its due share, when the vault lists the fee vault as a fixed payee (ECO-43). A release or forfeit of the fee vault's own index pushes nothing more. A forfeit of that index pays the marked level only, and money that arrived after the mark stays due to the fee vault. No test forfeits the fee vault's own index.

### Lowering the network's share

Only the network can call `lowerFeeShare` on the `TERMS` module. The call lowers a work's fee share and reverts on an equal or higher one. The network states the seller, the fee recipient and the current share. The module checks that these give the stored receiver and that the fee recipient is the network fee vault (`ISplitFactory.network()`). For an Independent Stream token the new share is at most the Independent Stream module's `feeShareOf` for the contract the call names. An Independent Stream editions contract has its own listing, so its own share bounds the share of its editions, and the share of its 1/1 contract does not. An editions contract the module does not list, which the network paired with `setEditions`, is bound by the share of its 1/1 contract (ECO-49). The module sets the new receiver on the token: the seller at a zero share, otherwise the new vault, which it deploys first. It sets the same receiver on the token's edition when the edition's stored receiver is the work's old receiver.

For an Independent Stream token, `StreamTerms` reads the token's share from the module in the directory's `INDEPENDENT_STREAM` slot. It reads the token's edition there too, unless the network paired the token with `setEditions`. While that slot is empty, a call that needs either reading reverts with `IndependentStreamModuleMissing`: `lowerFeeShare` for every Independent Stream token, and `setRoyaltyRate` for one the network did not pair. Neither the master nor its edition changes (ECO-48). The view `editionsOf` answers zero for an unpaired token while the slot is empty.

## Unclaimed money

`StreamDirectory6529.unclaimedPeriod` is the network's setting, 180 days at launch. A change takes effect at once. A period under 30 days is refused with `UnclaimedPeriodTooShort`: this minimum is fixed in permanent code. `UnclaimedPeriodSet` carries the old and new values. The ledger and the escrow **read it when the action is attempted**, so a change applies to marks and credits already running. A change moves only the time at which money becomes due. It never adds to the amount: the network receives only money that has itself waited the period.

### A share in a split vault

Anyone can mark a payee's releasable share (`mark`). The mark stores a level: the released total the payee reaches by releasing all of that share. Once the unclaimed period in force has passed since the mark, anyone can send the network the part of the marked level that is still unreleased (`forfeit`). The ledger never takes money that arrived after the mark.

A mark on the seller vault's share of a royalty vault runs whatever the item's payees release from the seller vault. Anyone can release that share into the seller vault, and a release made before the forfeit keeps the share from it. If nobody releases it, the forfeit sends the share to the network (`test_Releases_AForfeitPaysTheMarkedShareAndTheNetworksOwn`).

### A credit in the escrow

The escrow groups the credits to an account in one asset in windows. A credit that finds no open window opens one. The window takes every credit for one unclaimed period from its first credit, and all of it is due one period after its last credit. A window's due time is therefore at least one period after its first credit and, for a period above zero, less than two periods after it. Money expires only after it has itself waited the period.

Anyone can deposit into an open window. Such a deposit can move the window's due time later, within that bound, and never earlier. A deposit made once an amount has waited the period never joins that amount's window, so it cannot move the time that amount is due.

The escrow stores what has aged at every deposit, recovery and expiry. An amount it has stored as aged stays aged if the network raises the period afterwards. An amount not yet stored as aged takes the period in force when the escrow next reads it. The network fee vault's own credit never expires; every other account's does, the museum vault's included, and it goes to the fee vault.

### When the period cannot be read

If reading the period fails, a forfeit, an expiry, an escrow deposit or a recovery reverts, and the money stays where it is. A flush reads no period.

## Compiled limits

| Limit | Value |
| --- | --- |
| Payees per vault | 1 to 64 |
| Vault code | 66 bytes |
| Batch sizes (claim router) | 50 plain or 20 signed when one failure reverts the batch; 8 of either with `continueOnFailure` |
| Signature bytes in a signed batch with `continueOnFailure` | 131,072 in all |

Under Glamsterdam's gas schedule a full batch of first releases can exceed one transaction. It then reverts whole, and the caller splits it.

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| ECO-1 | Rates and shares are out of 100,000; the launch royalty 6,529 is exactly 6.529%. | `test_RoyaltyRateIsExact`, `test_LaunchDefaults` |
| ECO-2 | A product's fee share is below 100,000 and its royalty rate at most 100,000. Its fee recipient is never zero, even at a zero share: a running sale pays the share it stored to the recipient named when it settles. | `test_ConstructorEmitsAndValidates`, `test_SetFeeTermsIsCompareAndSet`, `testFuzz_SetFeeTerms_RefusesAZeroRecipientAtAnyShare`, `test_Settle_ARunningSaleSettlesAfterTheShareIsLoweredToZero` |
| ECO-3 | The fee recipient is never the resolver, its dependencies or a recognized protocol contract. | `test_FeeRecipientMustBePayable`, `test_FeeRecipient_RefusesSystemContracts`, `test_SetFeeTermsIsCompareAndSet` |
| ECO-4 | Every governed setter of `EconomicsResolver` is compare-and-set on its own revision, and so is `GovernedVault.setDestination`. | `test_SetRoyaltyRateIsCompareAndSetOnItsOwnRevision` |
| ECO-5 | Setters are restricted to their roles and non-payable. | `test_RolesAndDelaysThroughAccessManager`, `check_everyGovernedWrite_needsItsRole` |
| ECO-6 | Economics changes apply to new works only. | `test_ChangesApplyToNewWorksOnly` |
| ECO-7 | The royalty receiver is the salt-zero vault of `Splits.royaltyPayees`, or the seller at a zero share; the policy, the terms module and the resolver derive the same address. | `test_RoyaltyReceiverMatchesTheSharedDerivation`, `test_ZeroFeeShareOmitsTheFeePayee` |
| ECO-8 | A payee list is canonical: 1 to 64 entries, sorted, shares summing to 100,000. | `test_RejectsUnsortedAndDuplicatePayees`, `testFuzz_ValidationAcceptsExactlyCanonicalLists` |
| ECO-9 | A vault's address is the documented CREATE2 derivation; the deployed vault is always at the prediction. | `test_AddressIsTheDocumentedCreate2Derivation`, `testFuzz_PredictionMatchesDeployment` |
| ECO-10 | `createWallet` is permissionless, writes one word and logs the whole list. | `test_AnyoneCreatesAWalletForAnyCanonicalList` |
| ECO-11 | Funds sent to a predicted address before deployment are split once the vault exists. | `test_FundsSentBeforeDeploymentAreSplitAfterwards` |
| ECO-12 | The ledger pins no code hash of its resolver; the resolver must have code at deployment. | `test_CreateWalletIgnoresTheResolversCodeHash` |
| ECO-13 | A payee's releases never exceed its entitlement; dust stays below the payee count. Both bounds are for each token address: they do not cover a token with two addresses over one balance. | `invariant_ReleasedWithinEntitlement`, `invariant_DustIsBounded` |
| ECO-14 | For each vault and asset, the released total plus the balance is what the ledger counts as received (`observed`), and the payees' releases sum to the total released. The test checks the first against deposits, except for a rebasing token. | `invariant_WalletConservesValue` |
| ECO-15 | Anyone releases a fixed payee with `release`, only to its own account. A fixed payee that can neither receive ETH nor call blocks only its own share. | `test_AnyoneMayReleaseAFixedPayeeButOnlyToItsAccount`, `test_MutePayeeBlocksOnlyItsOwnShare` |
| ECO-16 | Only a creator's current payout address releases a creator-resolved payee. | `test_ArtistPayeeIsPullOnly`, `test_ArtistPayeeFollowsResolverAtReleaseTime` |
| ECO-17 | `releaseTo` is callable only by the payee's current payout address; no release pays the zero address, the vault it releases from or the ledger. | `test_ReleaseToRequiresTheCurrentPayoutAddress` |
| ECO-18 | While the payout is unresolved, only the creator-resolved payees stop. | `test_UnresolvedOrFailingResolverBlocksOnlyTheArtistPayee` |
| ECO-19 | A split vault and protocol contracts that cannot pull never become a payout address. | `test_NestedWalletCannotBeAnArtistPayoutAddress` |
| ECO-20 | A signed release works once per nonce, only in the vault, chain and ledger it names, up to and including its deadline. | `test_ReplayAndRevokedNoncesRevert`, `test_ExpiredAuthorizationReverts` |
| ECO-21 | Replay protection is keyed on the nonce; one revocation covers every vault. | `test_ReplayIsKeyedOnTheNonceNotTheSignatureBytes`, `test_OneRevocationCoversEveryWallet` |
| ECO-22 | A signed release that reverts leaves its nonce unused. | `test_FailedPaymentRollsBackNonce` |
| ECO-23 | Every ERC-20 move in the ledger and escrow changes both balances by exactly the amount. A release and a flush count a `transfer` that returns `true` or nothing; an escrow deposit counts only a `transferFrom` that returns `true`. | `test_FeeOnTransfer_EscrowDepositReverts`, `test_NoReturn_ReleasePaysEachPayeeInFull`, `test_NoReturn_FlushPaysTheExactCredit`, `test_NoReturn_FlushThatIsNotExactRevertsAndKeepsCredit`, `test_NoReturn_EscrowDepositReverts` |
| ECO-24 | When a vault's balance of an ERC-20 plus everything released from it falls below the recorded value (`recordedObserved`), releases of that asset from that vault revert with `ObservedDecreased`, and the vault keeps its balance. | `test_ShrinkingBalanceFailsClosedUntilRecovered` |
| ECO-25 | Withdrawals never read the allowlist. | `test_NeverAdmittedAssetsStayWithdrawable` |
| ECO-26 | A payment reaches the vault or a credit under it, never anywhere else. | `test_PayETHGoesStraightToTheWallet`, `test_PayETHFallsBackToEscrowWhenRefused`, `test_CallerCannotStarveETHPaymentIntoEscrow` |
| ECO-27 | The escrow's balance of each asset covers `totalOwed`. A flush pays only the credited account, the whole credit or nothing. A negative rebase leaves the last flush of that token short; ECO-40 gives the sweep's limits. | `invariant_EscrowIsSolventAndMatchesTheModel`, `check_flush_paysOnlyTheCreditedWallet`, `test_NoReturn_FlushPaysTheExactCredit`, `test_ReturnsFalse_FlushRevertsAndKeepsCredit`, `test_FeeOnTransfer_FlushRevertsAndKeepsCredit` |
| ECO-28 | `recover` moves a vault's credit only to an equivalent vault, a network account's credit anywhere but zero, the escrow or itself, and any other account's credit only to the replacement that account consented to, once per consent. | `test_RecoverMovesCreditsToAnEquivalentReplacement`, `test_TheNetworkCannotMoveAnotherAccountsCredit` |
| ECO-29 | The claim router keeps no funds and cannot redirect a release. | `invariant_IntermediariesHoldNothing` |
| ECO-30 | Batches are bounded: 50 plain claims or 20 signed, and 8 of either with `continueOnFailure`. | `test_BatchesUpToMaxClaimsAndRejectsMore` |
| ECO-31 | The worst-case batches and the 64-payee vault deployment fit Fusaka's per-transaction gas cap of 16,777,216 gas (EIP-7825). The tests measure them on Foundry's `prague` EVM, which does not enforce the cap. | `test_WorstCaseAtomicClaimBatchFitsTheCap`, `test_MaximumWalletDeploymentFitsTheCap` |
| ECO-32 | Retired: the auction is ETH only; no asset admission. | |
| ECO-33 | Retired: no asset deprecation or readmission. | |
| ECO-34 | Retired: no default currency. | |
| ECO-35 | A CC0 default license names the CC0 text the resolver was deployed with. | `test_ACc0DefaultLicenseNamesThePinnedText` |
| ECO-36 | Retired: no ERC-20 settlement payouts. | |
| ECO-37 | The museum is set at deployment and is never zero or a protocol contract. The network changes it by compare-and-set. | `test_Museum_SetAtDeployment`, `test_SetMuseum_IsCompareAndSet` |
| ECO-38 | ETH is always active: no function deprecates it, and no other asset can be admitted. | `test_NoOtherAssetCanBeAdmitted` |
| ECO-39 | A split vault is the 66-byte code and obeys only its ledger. | `test_RuntimeIsTheDocumentedSixtySixBytes`, `check_vault_obeysOnlyItsLedger`, `SplitVaultDifferential.t.sol` (every call shape against a plain Solidity vault) |
| ECO-40 | `sweepExcess` moves at most the escrow's balance of the asset it names less `totalOwed` of that asset. The bound is for each token address: it does not cover a token with two addresses over one balance, or one that rebases. | `test_SweepExcess_TakesOnlyWhatNobodyIsOwed`, `invariant_EscrowExcessIsExactlyTheUnowed` |
| ECO-41 | A governed vault moves what it holds only to its destination, which only the network changes. | `test_AnyoneForwardsETHToTheDestinationOnly`, `invariant_HoldingsLeaveOnlyToTheDestination` |
| ECO-42 | The ledger's code holds no gas constant. A call that runs out of gas up to eight call frames deep reverts (`BoundedCall`), so the ledger does not count it as a refusal. | `test_GasRule_ThePushToTheNetworkIsNeverSkippedForGas` |
| ECO-43 | A release or forfeit of another payee's share also pushes the network fee vault its due share, when the vault lists that fee vault as a fixed payee. A refused push leaves the release standing and the share due. | `test_ReleaseFromARoyaltyWalletAlsoPaysTheFeeVault`, `testFuzz_EveryReleasePathPaysTheNetwork`, `test_AForfeitAlsoPaysTheNetworksOwnShare` |
| ECO-44 | Anyone can mark a payee's share. Once the unclaimed period in force has passed since the mark, anyone can send the network the part of the marked level still unreleased, never money that arrived later. | `test_AShareClaimedInTimeIsNotForfeited`, `testFuzz_AMarkNeverTakesLaterMoney`, `test_ARunningMarkCannotBeRestarted` |
| ECO-45 | Only aged escrow money expires: its window's last credit is at least one unclaimed period old. A deposit moves a due time later only, within two periods of the window's first credit. The fee vault's credit never expires. | `test_ExpireRefusals`, `test_AStrangersDepositMovesAWindowsDueTimeByLessThanOnePeriod`, `testFuzz_ExpiryGuaranteesUnderAnyInterleaving`, `test_Credits_EscrowAStreamOfCreditsCannotHoldAWindowOpen` |
| ECO-46 | `unclaimedPeriod` is the network's setting in `StreamDirectory6529`, 180 days at launch. A change takes effect at once, and a period under 30 days is refused. The ledger and the escrow read it when the action is attempted. | `test_UnclaimedPeriod_OneEightyDaysAtDeploymentOnlyTheNetworkSetsIt`, `testFuzz_SetUnclaimedPeriod_RefusesAPeriodBelowTheMinimum`, `test_AtTheShortestPeriodAMarkWaitsThirtyDays` |
| ECO-47 | The escrow's `locked()` is true exactly while it is inside a guarded call. | `test_Locked_IsTrueOnlyWhileACallHoldsTheGuard` |
| ECO-48 | While the directory's `INDEPENDENT_STREAM` slot is empty, `StreamTerms` reverts with `IndependentStreamModuleMissing` on `lowerFeeShare` for an Independent Stream token, and on `setRoyaltyRate` for one the network did not pair with `setEditions`. Neither the master's royalty nor its edition's changes. | `test_IndependentPair_ARateChangeRevertsWhileThePairingCannotBeRead`, `test_IndependentPair_APairTheNetworkSetIsFollowedWithTheSlotEmpty`, `test_IndependentPair_LowerFeeShareRevertsWhileTheListingCannotBeRead`, `test_IndependentPair_AMastersRateChangeReachesItsEdition` |
| ECO-49 | For an Independent Stream token, `lowerFeeShare` reverts with `InvalidFeeShare` when the new share is above the module's `feeShareOf` for the contract named. An editions contract the module does not list is bound by its 1/1 contract's share. | `test_LowerFeeShare_AnEditionIsBoundByItsOwnContractsShare`, `test_LowerFeeShare_AnEditionIsNotBoundByItsMastersShare`, `test_LowerFeeShare_AnUnlistedEditionsContractIsBoundByItsMastersShare` |
| ECO-50 | A tagged per-work primary share applies to paid primary proceeds only; the network receives the share and creator-side proceeds are split by cumulative floors, with rounding dust retained in the split vault. A 100,000 share leaves no creator-side primary proceeds and does not change the contract royalty receiver or rate. | `test_signedFullNetworkShareKeepsContractRoyaltyShare`, `test_fullNetworkSharePaysWholeRealizedPrice`, `test_fullNetworkSharePaysOnlyOnActualSale`, `testFuzz_paidShareUsesCreatorFloor`, `test_explicitShareSurvivesLoweredListingAndRestart`, `test_EditionSalePaysSignedFullNetworkShareAndKeepsRoyaltyTerms`, `test_EditionSaleKeepsSignedShareAfterProductFeeChanges`, `testFuzz_PaidEditionRevenueMatchesSignedShareAndRoyaltyIsSeparate` |

## Events

The ledger logs `WalletCreated`, every release, mark and forfeit, and every nonce used or revoked (`NonceUsed`). The escrow logs every credit, flush, recovery and expiry, every recovery consent (`RecoveryConsentSet`) and every sweep of excess (`ExcessSwept`). `StreamDirectory6529` logs `UnclaimedPeriodSet`. A change by the `TERMS` module to a receiver or rate logs `RoyaltySet` on the token, and `lowerFeeShare` also logs `FeeShareLowered` on the module. The [events page](../integrators/events-and-indexing.md) gives each signature.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| An account refuses an ETH payout | The escrow credits the account | Anyone flushes the credit to the account. The flush reverts with `ETHTransferFailed` while the account still refuses ETH; `recover` moves the credit as ECO-28 allows. |
| a creator's account is frozen, or a pending change would move its payout | The accounts module answers no payout address, and the creator's share waits in the vault | The creator releases once the freeze or the change has ended. |
| The accounts module is missing or fails | creator releases revert; money stays | The network installs a module in `StreamDirectory6529`. |
| A payee never claims | The share waits | Anyone marks the share; once the unclaimed period in force has passed since the mark, anyone can send it to the network. |
