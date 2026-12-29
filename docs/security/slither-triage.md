# Slither triage

The Static analysis CI job runs Slither on the Foundry project. The gate,
[`tools/check_slither.py`](../../tools/check_slither.py), fails on every High or Medium
impact finding that has no row in the [dispositions table](#dispositions). It counts Low,
Informational and Optimization findings in the job log and does not fail on them.

The gate ignores findings whose files are all under `lib/`, `test/` or `script/`, judged
on the repository-relative path, and fails if Slither did not analyze every
`src/**/*.sol` file. It does not use the path filter in
[`slither.config.json`](../../slither.config.json). Slither matches that filter against
absolute paths, so it hides every finding in a checkout under a directory such as
`content-attest/`, whose name contains `test/`. The filter in the config file is for a hand-run `slither .`.

The hash-locked [`requirements-tools.lock`](../../requirements-tools.lock) pins Slither's
version. A version bump can change what a detector reports, so run the job again and triage
its findings in the same pull request.

## Format

Each disposition is one table row of four cells: `detector`, `location`, `disposition` and
`reason`.

- `detector` is Slither's check name, for example `reentrancy-eth`.
- `location` is `path.sol:Contract.function`. A coarser location (`path.sol:Contract`
  or `path.sol`) covers every finding of that detector under it. A location has no line
  number, so a row survives unrelated edits. The gate locates a finding by its first
  element that is not under `lib/`, `test/` or `script/`. Slither lists the primary element
  first.
- `disposition` is `false-positive` (the detector is wrong here) or `accepted` (the
  detector is right, the behavior is intended, and the reason says why it does no harm).
- `reason` says why in sentences a reviewer can check. Where a test or a section of an
  architecture decision record (ADR) covers the reason, the reason names it. A reason must not contain a pipe character. A reason
  that needs more than 40 words continues under [Longer reasons](#longer-reasons).

A real finding is fixed in code and gets no row. Use the narrowest location: a file-wide
row for a High detector hides new findings. For a row that matches no current finding, the
job log prints a `note` line that ends "matches no finding". Remove the row.

```markdown
| detector | src/path/File.sol:Contract.function | false-positive | Why, and the test that proves it. |
```

## Dispositions

| Detector | Location | Disposition | Reason |
| --- | --- | --- | --- |
| `reentrancy-no-eth` | `src/entropy/VrfEntropyModule.sol:VrfEntropyModule.requestSeed` | false-positive | The coordinator chooses the request ID, so it is stored after the call. The guard `requestedAt` is written before the call, so a reentrant `requestSeed` for the same item reverts with `RequestPending`. `test_Request_ReentrancyFromTheCoordinatorFindsNothingToUse` covers it. |
| `unused-return` | `src/entropy/VrfEntropyModule.sol:VrfEntropyModule._requestable` | false-positive | `packageOf` returns the package status, its evidence hash and the curation signer. Only the status gates a seed request, so the other two are deliberately not read. `test_Gate_RejectsAnUnknownOrRevokedPackage` covers the unknown and revoked statuses. |
| `unused-return` | `src/libraries/SignatureVerifier.sol:SignatureVerifier.isValidECDSA` | false-positive | The ignored value is the third result of `ECDSA.tryRecover`, which OpenZeppelin uses only to build its custom errors. The error code is returned in `err` and checked, and a failed recovery returns `false`. `test/libraries/SignatureVerifier.t.sol` covers malformed, high-s and wrong-signer signatures. |
| `unused-return` | `src/curation/PackageRegistry.sol:PackageRegistry.acceptPackage` | false-positive | The ignored value is the end of the account's freeze, the second result of `IArtistRegistry.artist`. Acceptance compares only the profile fields of the returned identity and reverts with `ProfileMismatch` when they differ. `test_acceptPackage_revertsProfileMismatch` in `test/curation/PackageRegistry.t.sol` covers it. |
| `unused-return` | `src/curation/PackageRegistry.sol:PackageRegistry._fill` | false-positive | The decoder validates the tagged envelope. `_fill` uses its primary share and forwards the complete params to the sale adapter for payload and explicit-flag handling. `test/curation/PrimarySharePolicy.t.sol` and `test/integration/EnglishPrimaryShare.t.sol` cover it. |
| `reentrancy-no-eth` | `src/sales/EnglishAuction.sol:EnglishAuction.startWithBid` | false-positive | The writes after the external calls are the new sale, which needs the token ID `mint` returns, and the first bid. The sale does not exist until `mint` returns, so the token cannot reach it. `test/sales/auction/EnglishAuctionHostile.t.sol` covers reentry. |
| `unused-return` | `src/sales/EnglishAuction.sol:EnglishAuction._pay` | false-positive | The ignored value is the `escrowed` flag of `RevenuePayment.payETH`. Either route completes the payment to that wallet, directly or as an escrow credit, and any other outcome reverts. `test/sales/auction/EnglishAuction.t.sol` and `EnglishAuctionHostile.t.sol` cover both routes. |
| `divide-before-multiply` | `src/economics/Splits.sol:Splits.entitlement` | false-positive | `(o / D) * s + (o % D) * s / D` equals `floor(o * s / D)`: the remainder term restores what the first division drops. `testFuzz_EntitlementMatchesMulDivOverTheFullRange` in `test/economics/SplitMath.t.sol` checks it against `Math.mulDiv`. |
| `unused-return` | `src/content/Renderer.sol:Renderer._str` | false-positive | The ignored value is the cap flag of `DataUri.escape`, which is always true here because the cap is `type(uint256).max`. `test_Percent_TheHitCapIsInclusive` in `test/content/renderer/TextHelpers.t.sol` covers the cap. |
| `incorrect-shift` | `src/content/HtmlScript.sol:HtmlScript.neutralize` | false-positive | The detector reads `shl(bits, 1)` as a swapped `1 << bits`. Yul puts the shift first, so `shl(sub(255, shl(3, i)), 1)` is the flag bit of byte `i` of a word. `test/content/renderer/TextHelpers.t.sol` checks the neutralizer against a byte-loop oracle. |
| `incorrect-shift` | `src/content/DataUri.sol:DataUri.escape` | false-positive | The same reading of `shl(sub(255, shl(3, i)), 1)`, the flag bit of byte `i` cleared once that `%` or `#` is escaped. `test/content/renderer/TextHelpers.t.sol` checks the escaper against a byte-loop oracle (fuzz, the hit cap at every offset, bytes past the end). |
| `divide-before-multiply` | `src/content/Renderer.sol:Renderer._reserved` | false-positive | `div(not(0), 255)` is exactly `0x0101...01`, the byte-wise ones word of a word-at-a-time scan for a backslash. The products after it are of that constant, so nothing is rounded. `test_TraitNames_ABackslashIsFoundAtEveryOffset` covers it. |
| `unused-return` | `src/curation/Eip712CurationVerifier.sol:Eip712CurationVerifier.signerEpoch` | false-positive | Of the four values `IAccessManager.getAccess` returns, the epoch needs only the grant's `since`. `test_signerEpoch_isTheGrantTimeTheSaltAndTheChangeCount` in `test/curation/Eip712CurationVerifier.t.sol` covers it. |
| `divide-before-multiply` | `src/interfaces/types/StepLadder.sol:StepLadder.price` | false-positive | The two divisions before the product are index arithmetic: the stride into the mantissa table and the decade. The only division of a price, by `MANTISSA_SCALE`, comes last. `test/interfaces/StepLadder.t.sol` pins the prices to vectors computed in exact integers. |
| `divide-before-multiply` | `src/interfaces/types/StepLadder.sol:StepLadder.mantissa` | false-positive | `q = j / 24` picks the packed word and `(j - q * 24) * 10` is the bit offset of field `j % 24` inside it: index arithmetic on an integer below 192. `test_MantissasMatchTheGoldenVector` in `test/interfaces/StepLadder.t.sol` pins all 192 mantissas. |
| `divide-before-multiply` | `src/sales/UniformClearing.sol:UniformClearing._scan` | false-positive | Two of the divisions are index arithmetic. The third, `scale * mantissa / MANTISSA_SCALE`, is the step's price, floored exactly as `StepLadder.price` floors it. `testFuzz_Clear_MatchesTheBruteForceOverUnits` in `test/sales/uniform/UniformClearing.t.sol` checks the result. |
| `divide-before-multiply` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._price` | false-positive | As `StepLadder.price`: `(step % N) * (192 / N)` is a table index, `step / N` is the step's decade and `10 ** (step / N)` is that decade's scale. The price itself divides last. `test_StepPrices_MatchStepLadder` compares every step of every ladder with `StepLadder.price`. |
| `divide-before-multiply` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._scan` | false-positive | `((cursor << 3) - 1) / N * N` is the first step of the decade the scan resumes in, an intended floor, and `basePrice * 10 ** decade` its scale. `test_Settlement_AtTheNumericLimits` and `testFuzz_Settlement_EqualsTheLibraryClearing` compare the settlement with `UniformClearing.clear`. |
| `divide-before-multiply` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._scanWords` | false-positive | `div(scale, 10)` lowers the decade scale by one decade while the decade is at least 1, so it is exact. `div(mul(scale, mantissa), 100)` is the step's price, floored as `StepLadder.price` floors it. `UniformEditionAuctionVectors.t.sol` and `testFuzz_Settlement_EqualsTheLibraryClearing` check both. |
| `incorrect-equality` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase` | false-positive | Every flagged strict equality compares an enum, or a counter the adapter writes itself, never a balance or a timestamp. `test_Coupling_PausedOneOfOneAcceptsBidsWithoutExtending` and `test_Settle_ACancelledOneOfOneVoidsAndSealsAtZero` cover the 1/1's states. |
| `unused-return` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._pay` | false-positive | As for `EnglishAuction._pay`: the ignored value is `RevenuePayment.payETH`'s `escrowed` flag. Either route completes the payment to that wallet, and any other outcome reverts. `test_Settle_RefusedPayoutsGoToTheEscrow` and `test_RefusingAndReentrantWalletsAreEscrowed` cover the escrow route. |
| `unused-return` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._liveClock` | false-positive | The sale reads the 1/1's state, its end and when it was last offered again from `auctionClock`. The third value, the dispute-pause start, is not needed: the state shows a pause. `test_Window_FifteenMinutesAfterTheOneOfOne` and `test_Restarted_TheSaleReadsItsOneOfOneAsSettledAndKeepsItsClose` cover the values read. |
| `unused-return` | `src/independent/IndependentEditionAuction.sol:IndependentEditionAuction._liveClock` | false-positive | As for `UniformEditionAuctionBase._liveClock`: the lens's `clock` passes `auctionClock`'s four values on, and the sale does not need the dispute-pause start. `test_Restart_AnEditionSaleKeepsItsCloseWhenItsOneOfOneIsOfferedAgain` covers the values read. |
| `unused-return` | `src/independent/IndependentEditionAuctionLens.sol:IndependentEditionAuctionLens._sells` | false-positive | The check needs one field of the master's entry: its partner, the master's editions contract. The form, artist, template version, code hash, fee share and status are not part of it. `test_Open_RefusedUnlessTheMasterNamesThisEditionsContract` and `test_OnePair_ASecondEditionsContractListedThroughTheReplacedModuleOpensNoSale` cover the value read. |
| `unused-return` | `src/sales/UniformEditionAuctionLens.sol:UniformEditionAuctionLensBase.lowestWinningStep` | false-positive | The binary search needs only the units a hypothetical bid wins; the clearing `UniformClearing.quote` also returns is not used. The golden vectors' lowest winning steps and `test_Lens_NoWinningStepWhenTheCapIsFilledAtTheTop` cover it. |
| `unused-return` | `src/sales/UniformEditionAuctionLens.sol:UniformEditionAuctionLensBase.masterTerms` | false-positive | `itemHash` commits to the full envelope; the lens only needs the primary share. Edition parameters are validated separately, while the unused 1/1 payload and restart flag do not affect edition terms. `test/integration/EditionPrimaryShare.t.sol` covers it. |
| `incorrect-equality` | `src/economics/SplitLedger.sol:SplitLedger._release` | false-positive | `amount == 0` only rejects an empty release. `wallet.balance != balance - amount` is the intended exact outcome check: the vault's ETH balance must fall by exactly the amount. `test_ReleaseFromAnUndeployedWalletRevertsAndMovesNothing` in `SplitVault.t.sol` covers it. |
| `incorrect-equality` | `src/economics/GovernedVault.sol:GovernedVault.forward` | false-positive | The comparisons are `sent == type(uint256).max` (the caller asks for the whole balance) and `sent == 0` (nothing to forward), neither a balance compared for equality; the vault only ever pays its destination. `GovernedVault.t.sol` (`test_AnyoneForwardsETHToTheDestinationOnly`, `test_ARefusingDestinationKeepsTheFunds`) covers it. |
| `uninitialized-local` | `src/content/ContentStore.sol:ContentStore.linkChunk` | false-positive | `total` and `filled` are running sums that start at zero by Solidity's default; the link is re-verified on every read. `ContentStorePermanence.t.sol` (`test_Link_IsTheSameChunkAsAWholeWrite`, `testFuzz_Link_AnySplitGivesTheSameChunk`, `test_Link_ReadsDetectTamperedParts`) covers it. |
| `uninitialized-local` | `src/content/ContentStore.sol:ContentStore._load` | false-positive | `filled` is the copy offset into the linked chunk's buffer, starting at zero by default. `ContentStorePermanence.t.sol` (`test_Gas_ReadLinkedFromMaxParts`, `test_Link_MaxPartsBuildAFullChunk`) covers it. |
| `uninitialized-local` | `src/economics/Splits.sol:Splits.validate` | false-positive | `lastId` and `lastAccount` hold the previous payee for the strictly ascending order check and start at zero by default, below any valid payee. `SplitFactory.t.sol` (`test_RejectsUnsortedAndDuplicatePayees`, `test_RejectsEmptyAndOversizedPayeeLists`) covers it. |
| `uninitialized-local` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._claim` | false-positive | `unitPrice` stays zero unless the sale settled with a nonzero count and the bid's step is at or above the clearing step, where it is set to the clearing price. `EditionAuction.t.sol` covers it. |
| `uninitialized-local` | `src/curation/Eip712CurationVerifier.sol:Eip712CurationVerifier.signerEpoch` | false-positive | `grants` is the manager's grant count. It stays zero when the manager refuses the read: a stock AccessManager has no counter. An answer that is not one word, or exceeds `uint32`, reverts. `test/integration/CurationSignerPorted.t.sol` and the tests on `test/curation/CurationBase.sol` cover it. |
| `uninitialized-local` | `src/economics/RevenueEscrow.sol:RevenueEscrow.recover` | false-positive | `consentUsed` is false by default and set only on the path that spends a recorded consent; it is then emitted in `Recovered`. `test/economics/RevenueEscrow.t.sol` and `test/integration/EscrowRecovery.t.sol` assert the event on both paths. |
| `uninitialized-state` | `src/stream/WorkDelivery.sol:WorkDelivery` | false-positive | `_locators` is a mapping of arrays written only through a storage pointer, which the detector does not follow: `Locator[] storage list = _locators[token][tokenId][fileId]`, then `list.push(...)` in `addLocator`. `WorkDelivery.t.sol` adds, reads and prefers locators through it. |
| `uninitialized-local` | `src/sales/UniformEditionAuctionLens.sol:UniformEditionAuctionLensBase._slotOf` | false-positive | `nested` starts false by Solidity's default, which is right for a flat space, and is set to true for the nested families. `test_StorageWord_TheLensFollowsTheAdaptersLayout` covers it. |
| `unused-return` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry` | false-positive | The ignored values are the account ID `registerIndependent` returns in `_identify`, and the signing wallet that `requireConsent` returns in `register` and `requireSigned` returns in `_checkParties`. `test_Register_RefusesAConsentByANonWallet` covers the consent. |
| `incorrect-equality` | `src/economics/SplitLedger.sol:SplitLedger.mark` | false-positive | `configOf[wallet] == bytes32(0)` refuses an undeployed wallet and `due == 0` refuses an empty mark; neither compares a balance or an amount someone else can move. `NetworkShare.t.sol` covers marks. |
| `incorrect-equality` | `src/economics/SplitLedger.sol:SplitLedger._payNetwork` | false-positive | `due == 0` skips an empty push, and `_balance(wallet, asset) != balance` is the intended exact check after a refused push: a refusal that moved funds anyway reverts. `NetworkShare.t.sol` (`test_ATokenRefusingTheVaultDoesNotBlockTheRelease`) covers it. |
| `uninitialized-local` | `src/sales/UniformEditionAuction.sol:UniformEditionAuctionBase._pay` | false-positive | `feeRecipient` stays zero when the fee is zero, when no fee is paid, and is the lens's answer otherwise; the event reports that value. `test_Settle_PaysTheFeeRecipientCurrentAtSettlement` covers it. |
| `unused-return` | `src/governance/GovernanceConfig.sol:GovernanceConfig.verify` | false-positive | `getAccess`'s first value (the grant time) is not part of the check; the delays and the effect time are compared. `GovernanceConfigurator.t.sol` covers `verify`. |
| `arbitrary-send-eth` | `src/sales/EnglishAuction.sol:EnglishAuction._send` | accepted | The two callers are `claim`, which sends the caller's own credit to the address the caller names, and `expireCredit`, which sends an aged credit to the network fee recipient. Both run under the reentrancy guard. `EnglishAuction.t.sol` and `EnglishAuctionCredits.t.sol` cover them. |
| `incorrect-equality` | `src/core/Modules.sol` | false-positive | In `activateModule`, `isMinter` and `_addMinter` the equalities compare a stored time with zero, which means not set (`readyAt`, `removedAt`, `firstActiveFrom`). None compares a balance or a value a caller can move by a wei. |
| `incorrect-equality` | `src/core/EditionsBase.sol:EditionsBase.rebind` | false-positive | `removedAt == 0` means the minter was never reported removed; it is a sentinel, not an amount. `test_Rebind_AfterFourteenDaysOnlyUnsealed` covers the rule. |
| `incorrect-equality` | `src/core/StreamBase.sol:StreamBase.rescue` | false-positive | `removedAt == 0` means the minter was never removed; it is a sentinel, not an amount. `test_Rescue_*` in `Stream.t.sol` cover the rule. |
| `incorrect-equality` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry.setAdapter` | false-positive | `removedAt == 0` and `addedAt != 0` are the stored state of a sale contract (zero means never), not amounts. |
| `incorrect-equality` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry.canMint` | false-positive | As `setAdapter`: zero times are sentinels, and the form comparison is between two enums. |
| `incorrect-equality` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry.saleContractOf` | false-positive | `addedAt == 0` means this module holds no record and the predecessor is asked. It is a sentinel, not an amount. |
| `reentrancy-no-eth` | `src/records/WorkRules.sol:WorkRules.setRecord` | false-positive | The call before the state write goes to `StreamWorkFacts6529`, the permanent contract named at construction, which calls nothing back. `_bump` then counts the change. `WorkRulesHostile.t.sol` drives the module with hostile tokens and modules. |
| `reentrancy-no-eth` | `src/records/WorkRules.sol:WorkRules.finalize` | false-positive | As `setRecord`: the only call before `_bump` that is not a view is to `StreamWorkFacts6529`, which calls nothing back. |
| `reentrancy-no-eth` | `src/records/WorkRules.sol:WorkRules.relicense` | false-positive | As `setRecord`; the consent checks are static calls to the accounts module. |
| `reentrancy-no-eth` | `src/records/WorkRules.sol:WorkRules.repinRenderer` | false-positive | As `setRecord`. |
| `reentrancy-no-eth` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry.register` | false-positive | The calls before the listing is written go to protocol contracts and the token. A second `register` of the same token from inside any of them would pass the same checks and write the same listing. |
| `uninitialized-local` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry._seed` | false-positive | `delivered` is false unless the entropy module says otherwise, which is the intended default: no module means not delivered, and the function reverts. |
| `uninitialized-local` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry.register` | false-positive | `partner` stays zero for an ERC-721 listing, which has no partner yet; that is the value stored. |
| `uninitialized-local` | `src/records/WorkRules.sol:WorkRules.setFileStore` | false-positive | `inWork` starts false and is set when the file is found among the work's media; false is the intended default and reverts. |
| `uninitialized-local` | `src/sales/EnglishAuction.sol:EnglishAuction._settleSold` | false-positive | `feeRecipient` is assigned only when the fee is not zero and stays zero otherwise. `_pay` with a zero amount pays nobody, and the event reports a zero recipient for a zero fee. |
| `unused-return` | `src/independent/IndependentStreamMembership.sol:IndependentStreamMembership._requireNetwork` | false-positive | Only an immediate permission is accepted, so the delay `canCall` also returns is not needed: a delayed permission is refused. `test_IndependentRescue_*` and `test_SetRescueDelay_OnlyTheNetworkAndLogsOldAndNew` in `IndependentStream6529.t.sol` cover it. |
| `unused-return` | `src/terms/StreamTerms.sol:StreamTerms.lowerFeeShare` | false-positive | `ownerOf` is called for its revert on a burned or unminted token; the owner is not needed. |
| `unused-return` | `src/records/WorkRules.sol:WorkRules._work` | false-positive | `ownerOf` is called for its revert on a burned or unminted token; the owner is not needed. |
| `unused-return` | `src/records/WorkRules.sol:WorkRules._checkConsents` | false-positive | `requireSigned` reverts unless the signature is the account's; the wallet it returns is not needed here. |
| `unused-return` | `src/sales/SaleStarter.sol:SaleStarter.start` | false-positive | Only the terms of the policy's preview are used (the vaults to deploy); the facts come back from the start itself. |
| `unused-return` | `src/curation/PackageRegistry.sol:PackageRegistry._isLive` | false-positive | `ownerOf` is called in a `try` for whether it answers; the owner is not needed. |
| `write-after-write` | `src/content/Renderer.sol:Renderer._locator` | false-positive | `ok` and `ret` are reused for three reads in a row; each pair is consumed (`_address`, `_servable`) before the next read overwrites it. |
| `unused-return` | `src/core/EditionsBase.sol:EditionsBase.create` | false-positive | `ownerOf` is called for its revert when the master token does not exist or is burned; the owner is not needed. `test_Create_*` in `Editions.t.sol` cover it. |
| `unused-return` | `src/records/WorkRules.sol:WorkRules.renounce` | false-positive | `requireSigned` reverts unless the signature is the artist account's; the wallet it returns is not needed here. |
| `uninitialized-state` | `src/independent/IndependentStreamRegistry.sol:IndependentStreamRegistry` | false-positive | `_items` is written only through the storage pointer `_item` returns, which the detector does not follow: `approveItem` and `revokeItem` set the approval through it and `authorize` sets `used`. `IndependentStreamRegistryPolicy.t.sol` approves, revokes and uses items. |

## Longer reasons

Each paragraph continues the row with the same detector and location.

`reentrancy-no-eth` in `VrfEntropyModule.requestSeed`. A reentrant `requestSeed` for an
unlinked item of the same content only links the item and returns zero. A reentrant delivery
of the new ID finds no recorded ID. A reentrant delivery of an earlier request is valid, and `delivered` is
checked again after the call, so the new request is then not announced.
`test_Request_ReentrancyFromTheCoordinatorFindsNothingToUse` and
`test_Repeat_AnEarlierRequestDeliveredDuringTheRepeatIsNotOverwritten` run both cases with an
attacking coordinator.

`reentrancy-no-eth` in `EnglishAuction.startWithBid`. The first bid's payment arrives with
the call, as `msg.value`, and `_bid` records it after `_start` returns. One transient
reentrancy guard covers ten state-changing entry points that need no role (`start`,
`startWithBid`, `restart`, `bid`, `withdrawBid`, `settle`, `sendRescuedToMuseum`,
`claimDelivery`, `claim` and `expireCredit`) and the dispute functions
(`pause(saleId, disputeRef)`, `resume` and `cancel`). The eleventh, `settleOrRefund`, is not
`nonReentrant`: it reverts while that guard is entered or the escrow is locked, then calls
`settle`, which enters the guard. The other governed functions (`pause()`, `unpause()`, `setConfig` and
`setStreamPolicy`) are `restricted`. `EnglishAuctionHostile.t.sol` re-enters through a winner,
a seller wallet, a claimer and a token callback, and the invariant campaigns in
`test/sales/auction/invariant/` cover the money paths.

`unused-return` in `EnglishAuction._pay`. When the wallet refuses the payment, the escrow
records the credit with its own `Credited` event, so the settlement has nothing to branch on.

`divide-before-multiply` in `Splits.entitlement`. The form is exact and overflow-free. The
token contracts' `royaltyInfo` computes the same floor with OpenZeppelin's `Math.mulDiv`.
`Splits.validate` requires the shares to sum to 100,000, so every canonical payee's share `s`
is at most 100,000 and neither term overflows for any `observed`. Here the form replaces a full-width `mulDiv`. `test_EntitlementAtTheExtremes` in the
same test file checks `type(uint256).max` at shares of 100,000, 99,999, 1 and 0. The fuzz test
draws `observed` from all of `uint256` and the share from 0 to 100,000.

`unused-return` in `Renderer._str`. No input has more hits than the cap, and the strings come
from size-capped reads. `test_Escaping_PercentAndHashInStreamAndSatelliteStrings` in
`RendererRecords.t.sol` covers the escaping of Stream, satellite and locator strings.

`incorrect-shift` in `HtmlScript.neutralize`. The flag bit of byte `i` is cleared once the `<` at that byte is handled. The oracle test fuzzes the input and also
runs every offset in a word, bytes past the end and a large input
(`test_Script_LargeInputIsLinearAndExact`).

`divide-before-multiply` in `Renderer._reserved`. 2^256 - 1 is 255 times `0x0101...01`. The
test, in `test/content/renderer/RendererRecords.t.sol`, puts a backslash at every offset of
names of up to 70 bytes, across word boundaries.

`unused-return` in `Eip712CurationVerifier.signerEpoch`. `getAccess` returns the grant's
`since`, the current and pending execution delays and the delay's effect time. A revocation
deletes `since` and a new grant sets another. `isSignerActive` reads whether the signer is
active, delay included, through `hasRole`.
`test_isApproved_regrantingDoesNotReviveOlderApprovals` covers the epoch across grants.

`divide-before-multiply` in `StepLadder.price`. `MANTISSAS / stepsPerDecade` is exact for the
four allowed ladders, because 24, 48, 96 and 192 all divide 192 and callers validate with
`isStepsPerDecade`. It is the stride into the mantissa table. `step / stepsPerDecade` is the
decade, an intended floor. The ladder belongs to the edition auction, whose decision record is
[ADR 0005](../adr/0005-stream-editions-auction.md). The
test file pins every price of the default ladder, every mantissa and the first prices of each
allowed ladder to `test/fixtures/edition-auction/ladder.json`, which
`tools/edition_auction_ref.py` computes in exact integers. `testFuzz_DecadesAndSteps` checks
that each decade is ten times the one below.

`divide-before-multiply` in `StepLadder.mantissa`. No value is rounded. The test pins the
mantissas to `test/fixtures/edition-auction/ladder.json`.
`check_mantissa_isBoundedAndStrictlyIncreasing` in
`test/symbolic/UniformClearingSymbolic.t.sol` is a symbolic check that every index decodes to
a value from 100 to 988, strictly rising.

`divide-before-multiply` in `UniformClearing._scan`. `192 / perDecade` is the table stride,
exact for the four ladders `isValidLadder` admits before the scan. `(i - 1) / perDecade` times
`perDecade` is the first step of the top decade, an intended floor. The floored price is the
price a winner pays. The edition auction's decision record, [ADR 0005](../adr/0005-stream-editions-auction.md#context), defines revenue(k) as k times
the k-th highest bid, so `revenue = count * p` is that revenue at that price, with no rounded
product. `testFuzz_Clear_MatchesTheBruteForceOverUnits` and
`testFuzz_Clear_MatchesTheStepReferenceForLargeBooks` check the result, `price` and
`bestRevenue` against a brute force over unit bids priced by `StepLadder.price`, also on bases
that are not multiples of 100. `test_Clear_MatchesTheGoldenVectors` checks them against the
golden vectors.

`divide-before-multiply` in `UniformEditionAuctionBase._price`. `192 / N` is exact for the
allowed ladders.

`divide-before-multiply` in `UniformEditionAuctionBase._scan`.
`test_Settlement_AtTheNumericLimits` runs a 512-step ladder, and
`testFuzz_Settlement_EqualsTheLibraryClearing` runs random books.

`divide-before-multiply` in `UniformEditionAuctionBase._scanWords`. The decade scale is
`basePrice * 10 ** decade`. The revenue is a count times the floored price, as in the per-unit
definition of revenue in the edition auction's decision record,
[ADR 0005](../adr/0005-stream-editions-auction.md#context).
`testFuzz_Settlement_EqualsTheLibraryClearing` compares the settlement with
`UniformClearing.clear`, and the nightly `deep` profile runs it 10,000 times.

`incorrect-equality` in `UniformEditionAuctionBase`. `_requireStatus` compares the sale's
status with `NONE`. `_extend` compares the 1/1's state with `PAUSED` and with `CANCELLED`, and
`_begin` compares it with `CANCELLED`. `bid` compares the sale's live units with zero: the
first bid in an empty book sets both step bounds.

`unused-return` in `IndependentStreamRegistry`. In `_identify` the ID equals the `artistId`
the registry already holds, the account's address as a number. `requireConsent` and
`requireSigned` revert unless the signature is the account's, so neither caller needs the
wallet.

`uninitialized-local` in `UniformEditionAuctionBase._claim`. `unitPrice` is read only in the
winning branch's refund and in the mint, which runs only when `unitsWon != 0`.

`incorrect-equality` in `SplitLedger._release`. A call to an address without code succeeds and
moves nothing, so the balance check reverts it, as it reverts any other balance change during
the move. `SplitWallet.t.sol` (`test_NothingToReleaseAndUnknownPayeeRevert`,
`test_UndeployedWalletIsAFailure`) and the economics invariant campaign also cover it.

`uninitialized-local` in `Eip712CurationVerifier.signerEpoch`.
`test/integration/CurationSignerPorted.t.sol` runs the real manager. The curation tests built
on `test/curation/CurationBase.sol` run a stock OpenZeppelin `AccessManager`.

`arbitrary-send-eth` in `EnglishAuction._send`. `expireCredit` reads the network fee recipient
from the economics resolver. Both callers take the amount out of the credit before the send.
The `test_Claim_*` tests in `EnglishAuction.t.sol` cover `claim`, and the `test_Expire_*` tests
in `EnglishAuctionCredits.t.sol` cover `expireCredit`.

`reentrancy-no-eth` in `IndependentStreamRegistry.register`. The calls go to the template's
deployer, the token, the directory, the accounts module, the economics resolver and, when one is
set, the predecessor module. The token is code of an approved template, checked through its
deployer. A signature check of a contract account is a static
call.
