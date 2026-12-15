# Works and storage

A work's **facts** live in `StreamWorkFacts6529`, which serves 6529 Stream and every Independent
Stream token, keyed by token contract and token ID. The contract has no owner, and no function
of it is reserved for the network. The **rules** for changing a work live in the token's
`RECORDS` module, `WorkRules`, which the network can replace. The rules say who edits a work,
when, and with whose consent. The bytes of a work live in `ContentStore`, which also has no
owner. `WorkDelivery`, which the network can replace, lists the other places that serve copies.

`StreamWorkFacts6529` and `ContentStore` cannot be replaced for a token. A token stores the
address of its facts contract as an immutable, and `StreamWorkFacts6529` stores the address of
the content store and the file ID of the CC0 text as immutables. Neither contract has an
upgrade path. The network can still replace the RECORDS module, which changes a work only
within the limits `StreamWorkFacts6529` enforces (WS-55).

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`StreamWorkFacts6529`](../../src/core/StreamWorkFacts6529.sol) ([`IWorkFacts`](../../src/interfaces/core/IWorkFacts.sol)) | no owner, no setting | Media, descriptive record, license, finalize flag, pinned renderer, locks, on-chain-complete flag. Anyone opens a record and marks it on-chain complete. Every other change comes only from the token's RECORDS module, within the limits this contract enforces. |
| `WorkRules` ([`IWorkRules`](../../src/interfaces/core/IWorkRules.sol)) | module (RECORDS) | The rules for editing, finalizing, relicensing, repinning and renouncing, with the state hash, the added stores and the delivery pointer. It serves every token whose RECORDS slot names it: 6529 Stream, and Independent Stream tokens through the directory's `INDEPENDENT_RECORDS` slot. |
| [`WorkDelivery`](../../src/stream/WorkDelivery.sol) ([`ILocators`](../../src/interfaces/core/ILocators.sol)) | delivery contract, replaced through `IWorkRules.setDelivery` | Locators (Arweave and IPFS addresses) and the preferred location of each file. |
| [`ContentStore`](../../src/content/ContentStore.sol) | no owner, no governance | Chunks, manifests, file IDs, verified reads, base64 attestation, completeness attestation. |
| [`DependencyRegistry`](../../src/content/DependencyRegistry.sol) | governed through the AccessManager | Names and versions of script libraries, each one complete file. |

## Concepts

### Facts: what never changes

`StreamWorkFacts6529` holds these whatever any module does:

- A record opens only with the exact item the token was minted from (checked against
  `IStream(token).itemHashOf`), and its media are the files that item committed to. Anyone can
  open it. Media never change.
- After finalize the descriptive record never changes.
- A CC0 license is never left. A locked license never changes, and a license locks only
  when finalize would accept it (WS-57).
- Finalize pins the token's current RENDERER module and its code hash. After that the renderer
  changes only by `repin`, and never once the pin is locked. A pinned renderer whose code
  changed is refused, so `tokenURI` reverts and never falls back to another renderer.
- Locks are one-way.
- Anyone can mark a work on-chain complete. The call makes one `isComplete` read per media file
  in the content store and reverts with `NotOnChainComplete` if a file has a chunk that is not
  stored. `isComplete` walks the chunks that `attestComplete(fileId, maxChunks)` has not attested
  yet. When a file has more unattested chunks than `isComplete` can walk within one
  transaction's gas cap, anyone attests it first with `attestComplete`. Each call attests at
  most `maxChunks` chunks.

### Rules: who changes a work (WorkRules)

- Any wallet of the lead artist's account, as the accounts module answers, sets the record and
  finalizes, against the current state hash. Once the first sale has an outcome, anyone can
  record a finalize notice and finalize 14 days later (`FINALIZE_NOTICE`, a compiled constant of
  this module). The artist can still finalize at any time while a notice runs.
- A `WorkRules` contract records a notice, and finalizes on one, only while it is the token's
  RECORDS module (WS-56). In any other instance, such as an announced successor or a removed
  module, the call of anyone but the artist reverts with `NotRecordsModule`. Each instance
  keeps its own notices, so a successor starts every work without one. A notice stays as
  recorded: if the network removes a module and later installs the same instance again, the
  notice counts from its original time.
- A relicense and a royalty-rate change each need the network's call and every party's
  signature, counted by account, before a deadline and bound to the state hash. CC0 is never
  left. A rate change goes through the TERMS module to the token.
- The network alone can repin a finalized work's renderer, at the 7-day class, until the artist
  locks the pin.
- The artist can renounce the royalty-rate, relicense or repin power, and a renounced power does
  not come back for that work (WS-38). Renouncing the royalty-rate or relicense power also needs
  the network's call. Renouncing the royalty-rate power calls `ITerms.lockRoyaltyRate`, which
  locks the work's rate and its edition's ([ED-33](editions-and-sales.md)), and
  renouncing the relicense or repin power calls `StreamWorkFacts6529.lock`.
- Every applied change to a work's record, license, royalty rate, renderer or powers bumps the
  version, which changes the state hash, so no signature applies twice. Choosing a file's store
  bumps nothing. A successor module starts every work at a new state hash.
- Each call the network makes waits the delay of its class. A relicense and a royalty-rate
  change wait 3 days. The network's part in a renounce waits 24 hours, and so does retiring a
  store. A repin, a new store and a new delivery contract wait 7 days.
- The network adds stores, each pinned by its code hash, and retires them. The list is
  append-only and holds at most 15 stores (`MAX_STORES`). The network also replaces the delivery
  contract.

### Add a locator and switch the preferred location

The artist (before finalize) and the platform add locators to the delivery contract. A locator
is a canonical `ar://` or `ipfs://` content address. Before finalize each side adds at most 8
per file. After finalize only the platform adds, up to 16 per file in all. The storage operator
chooses a file's preferred locator among its registered locators that are not marked dead. It
chooses the on-chain copy only as a preferred kind, for a token contract or for a collection. Each change emits ERC-4906 through the token.

## Storage

<a id="upload-and-register-a-file"></a>

### Files and chunks

Uploads are permissionless and in any order. A file is a manifest of chunks of at most 24,575
bytes; its ID commits to the whole manifest and nothing else. Reads check every chunk against its
hash and never return partial data. A file with more chunks than one `attestComplete` call
covers is attested complete in several transactions. After that, completeness is one read.

### Limits

| Limit (compiled) | Value |
| --- | --- |
| Chunk size | 24,575 bytes |
| Chunks per file | 1 to 4,096 |
| Parts per linked chunk | 1 to 256 |
| Media files per work | 1 to 32 |
| Record file | one complete chunk, `Identity`, SHA-256 digest |
| License ID | 1 to 64 bytes of `[A-Za-z0-9.+-]` |
| Locators per file | 16; 8 by the artist and 8 by the platform before finalize |
| Finalize notice | 14 days (WorkRules, replaceable) |

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| WS-1 | Every call the RECORDS module makes to change a work in `StreamWorkFacts6529` reverts with `RecordNotOpen` until the record is opened, and so does `markOnChainComplete`. A caller that is not the module reverts with `NotRecordsModule` first. | `test_ModuleCalls_EveryChangeWaitsForTheRecordToOpen`, `test_ModuleCalls_NeedAnOpenRecord`, `test_MarkOnChainComplete_OnlyWhenEveryFileIsStored` |
| WS-2 | `open` is permissionless and accepts only the item the token was minted from and its committed media: 1 to 32 files, the primary first, each declared SHA-256 equal to the store's. | `test_Open_AnyoneOpensWithTheMintedItemAndItsMedia`, `test_Open_RefusesAnotherItem`, `test_Open_TheMostMediaFilesOpenAndOneMoreIsRefused`, `test_Open_RefusesADigestOtherThanTheStoresDeclaration` |
| WS-3 | A record opens once, for a live token. | `test_Open_RefusesTwice`, `test_Open_RefusesABurnedToken`, `test_Open_RefusesATokenNeverMinted` |
| WS-4 | `open` stores the item's record file and a non-CC0 license as the item states them, without checking them, so neither can keep a minted work from opening. | `test_SetRecord_ApprovedRecordsTheRulesRefuseOpenAndAreFixable`, `test_Open_KeepsAnUnregisteredLicenseTextThatFinalizeRefuses`, `test_Relicense_RepairsAnUnregisteredApprovedText` |
| WS-5 | A CC0 license names the deployment's CC0 text. | `test_Open_ACc0LicenseMustNameTheDeploymentText`, `test_SetLicense_ACc0WorkStaysCc0InAnyCase`, `test_Open_TheCc0TextUnderAnotherIdentifierAndCc0WithAnotherTextEitherWay` |
| WS-6 | The media list never changes after `open`. | `test_Record_MediaNeverChange`, `test_Hostile_ARecordsModuleCannotBreakAnyGuarantee` |
| WS-7 | Until a work is finalized, any wallet of the lead artist's account sets the record or finalizes, against the current state hash. Once the first sale has an outcome, anyone records a notice and finalizes 14 days after it. | `test_SetRecord_FollowsTheAccountsWallets`, `test_Finalize_TheArtistsStateHashIsChecked`, `test_Finalize_NobodyElseBeforeTheFirstSaleEnds`, `test_Finalize_AnyoneFourteenDaysAfterANoticeOnceSold` |
| WS-8 | `WorkRules.setRecord` and `finalize` accept a record file only if it is registered, `Identity`, SHA-256, one chunk and complete. `open` stores the item's record file unchecked (WS-4). | `test_SetRecord_Refusals`, `test_SetRecord_ApprovedRecordsTheRulesRefuseOpenAndAreFixable`, `test_Finalize_TheRecordIsOneCompleteChunkStoredAsItIs`, `test_DigestKind_EveryFileNeedsSha256` |
| WS-9 | Finalize needs an installed RENDERER module (`NoRenderer`), a valid license identifier and a complete license text. It pins the token's current RENDERER module with its code hash. | `test_Finalize_TheLicenseTextMustBeStored`, `test_Finalize_PinsTheTokensRendererModuleOnce`, `test_Finalize_TheDeploymentsCc0TextMustBeCompleteToo` |
| WS-10 | The state hash is `keccak256(abi.encode(...))` of ten values, in the order the note gives. | `test_StateHash_Golden`, `test_StateHash_FollowsTheRendererModuleOnlyBeforeFinalize` |
| WS-11 | Every change `WorkRules` applies to a work's record, license, royalty rate, renderer or powers bumps the work's version. A call that changes nothing leaves the version as it is, and so does choosing a file's store (`setFileStore`). | `test_SetRecord_TheArtistReplacesItAndTheVersionMoves`, `test_SetRecord_TheSameRecordIsANoOp`, `test_StateHash_IsThisModulesOwnAndIgnoresPermissionlessActions`, `test_Finalize_ANoticeLeavesTheVersionAndTheStateHash` |
| WS-12 | CC0 is never left, whatever module asks. | `testFuzz_SetLicense_CC0IsNeverLeft`, `test_Relicense_ACc0WorkStaysCc0`, `test_Hostile_ARecordsModuleCannotBreakAnyGuarantee` |
| WS-13 | A relicense needs the network's call and every party's signature, by a wallet of that party's account, before the deadline. | `test_Relicense_WithEveryConsentAndTheNetwork`, `test_Relicense_TheNetworkOnly`, `test_Relicense_RefusesMissingOrBadConsents`, `test_Relicense_RefusesAnExpiredDeadlineAndAStaleState` |
| WS-14 | A royalty-rate change needs the network's call and every party's signature, counted by account; it reaches the token through the TERMS module. | `test_SetRoyaltyRate_WithEveryConsentUpOrDown`, `test_SetRoyaltyRate_TheSameRateIsANoOpAndTheNetworkOnly`, `test_SetRoyaltyRate_EveryPartyByAccountThenThroughTheTermsModule` |
| WS-15 | The network alone repins a finalized work's renderer, against the current state hash, until the pin is locked. | `test_RepinRenderer_TheNetworkAloneAfterFinalize`, `test_RepinRenderer_RefusesAStaleState`, `test_Renounce_TheRepinPowerByTheArtistsSignatureAloneAfterFinalize` |
| WS-16 | A pinned renderer is held with its code hash. If the code at that address changes, `rendererOf` reverts with `RendererCodeChanged`, and so `tokenURI` reverts. | `test_Finalize_PinsTheTokensRendererModuleOnce`, `test_RendererOf_RefusesAPinnedRendererWhoseCodeChanged`, `test_RendererOf_RefusesMovedCodeEitherWay` |
| WS-17 | On-chain complete is one-way and set by anyone once every media file reads complete in the content store. | `test_MarkOnChainComplete_OnlyWhenEveryFileIsStored`, `test_ALargeWorkIsAttestedInPiecesThenMarkedComplete` |
| WS-18 | A locator is a canonical `ar://` or `ipfs://` content address; one spelling per address. | `test_AddLocator_RefusesNearMisses`, `test_Locator_OnlyContentAddressesAreAccepted`, `test_Locator_OneSpellingPerAddress` |
| WS-19 | Before finalize the artist adds at most 8 locators per file and the platform at most 8. After finalize only the platform adds, up to 16 per file in all. | `test_AddLocator_SeparateQuotasThenThePlatformTakesTheRestAfterFinalize`, `test_AddLocator_ThePlatformHasHalfBeforeFinalizeAndTheRestAfter`, `test_AddLocator_TheArtistBeforeFinalizeThePlatformAlways` |
| WS-20 | Locators are append-only and belong to one of the work's files; a locator marked dead is never served again. | `test_AddLocator_Refusals`, `test_MarkLocatorDead_AllDeadServesTheOnChainCopyAndTheUriStaysTaken`, `testFuzz_PreferredLocator_MatchesTheModel` |
| WS-21 | A file's preferred location is the first of these that matches: its preferred index, the collection's preferred kind, the token contract's preferred kind, the first live locator, the on-chain copy. A dead locator is never chosen. | `test_PreferredLocator_TheMostSpecificLiveChoiceWins`, `test_PreferredLocator_TheImplicitOnChainCopyNeverAsksTheStore`, `testFuzz_PreferredLocator_MatchesTheModel` |
| WS-22 | For a file, the storage operator chooses only among that file's registered locators that are not marked dead. It chooses the on-chain copy only as the preferred kind of a token contract or a collection. | `test_Setters_TheStorageOperatorOnlyAndTheyRefresh`, `test_SetFilePreference_RefusesEveryIndexPastTheList`, `test_PreferredLocator_OnChainOnlyOnceRecordedComplete`, `test_Stack_OnlyTheStorageOperatorMarksALocatorDead` |
| WS-23 | `StreamWorkFacts6529` emits ERC-4906 through the token when a record opens and when it is marked on-chain complete. `WorkRules` and the delivery contract emit it for the other changes they make to what `tokenURI` returns, except a new delivery contract. | `test_Refresh_EveryVisibleChangeEmitsThroughTheToken`, `test_Open_AnyoneOpensWithTheMintedItemAndItsMedia`, `test_SetRecord_TheArtistReplacesItAndTheVersionMoves`, `test_Setters_RefreshTheTokenAndItsEditions` |
| WS-24 | A chunk is at most `CHUNK_SIZE` bytes; writing is idempotent. | `test_WriteChunk_AcceptsMaxAndRejectsOneMore`, `test_WriteChunk_IsIdempotent` |
| WS-25 | The file ID commits to the whole manifest and nothing else; registering again is a no-op. | `test_FileId_CommitsToWholeManifest`, `test_RegisterManifest_IsIdempotent` |
| WS-26 | A manifest has 1 to 4,096 chunks and a length that fits them. | `test_RegisterManifest_ChunkCountBounds`, `testFuzz_RegisterManifest_LengthFitsIffInRange` |
| WS-27 | A chunk counts only at the length the layout requires. A broken manifest never completes, and no read that touches a missing or mis-sized chunk succeeds. A range whose chunks are all sound still reads (INV-CNT-4). | `test_WrongLengthChunkNeverCompletesOrReads`, `test_Read_ASoundRangeOfAnIncompleteFileReads` |
| WS-28 | Reads fail closed: every chunk is checked against its hash, and a read that needs a missing chunk reverts. | `test_ReadsDetectTamperedChunkCode`, `testFuzz_Read_MatchesReference` |
| WS-29 | Uploads are permissionless and in any order; nothing accepts value. | `test_OutOfOrderUploads_CompleteTheFile`, `test_NothingAcceptsValue` |
| WS-30 | The declared digest is never recomputed; `sha256Of` returns it. | `test_Sha256Of_IsTheDeclaredDigest` |
| WS-31 | `attestBase64` attests only a file whose bytes are valid base64. It resumes across calls, and a file is attested once. | `test_Attest_LargeFileTakesSeveralCalls`, `test_Attest_LengthMustBeAMultipleOfFour` |
| WS-32 | Every store operation has a form that fits the EIP-7825 transaction gas cap of 2^24 (16,777,216) gas. | `test_Constants_ArePinned`, `test_Attest_AtMaxChunksEveryCallFitsTheTransactionGasCap` |
| WS-33 | The Python uploader (`tools/content`) computes the same chunk hashes, file IDs and calldata as the contract, and the media SHA-256 that the manifest declares (the contract never recomputes it, WS-30). | `test_Inline_ChunkHashesFileIdAndCalldataMatch` |
| WS-34 | A registered dependency `(name, version)` maps to one complete file, and no function rewrites or removes the entry. | `test_Register_VersionsAreImmutable`, `test_Register_RequiresCompleteContent` |
| WS-35 | Deprecating a dependency is a one-way flag; nothing is deleted. | `test_Deprecate_IsAFlagOnly` |
| WS-36 | The governed selectors of the RECORDS module and of `DependencyRegistry` match the role map. | `test_RoleMap_EveryRestrictedFunctionIsMapped`, `test_RoleMap_NothingIsMappedThatDoesNotExist`, `test_EveryListedFunctionIsInstalledAndRestricted` |
| WS-37 | `renounce` needs the artist's signature on the current state hash. Renouncing the royalty-rate or relicense power also needs the network's call. | `test_Renounce_TheRepinPowerByTheArtistsSignatureAloneAfterFinalize`, `test_Renounce_TheRoyaltyAndLicensePowersNeedTheNetwork`, `test_Renounce_TheNetworkAloneCannot`, `test_Renounce_RefusesAnExpiredOrStaleSignatureAndNeverAppliesTwice` |
| WS-38 | Once a power is renounced for a work, every call the network makes of that power's function for the work reverts with `PowerRenounced`, a call that would change nothing included. | `test_Renounce_EveryCallOfARenouncedPowerRevertsANoOpIncluded`, `test_Renounce_SurvivesEveryReplacementOfTheModule` |
| WS-39 | The network replaces the delivery contract by naming the current one and the next one, and the call reverts with `DeliveryMismatch` if the current one differs. A hostile delivery contract changes no fact. | `test_SetDelivery_TheNetworkSwapsToASuccessorThatNamesThisModule`, `test_SetDelivery_AHostileDeliveryChangesNoFact`, `test_NoFactChanges` |
| WS-40 | A served locator is printable ASCII without a space, `"` or `\`, from 1 to `Limits.MAX_URI_BYTES` (2,048) bytes; anything else is "no locator". The renderer applies this check. | `test_Delivery_EveryBadAnswerIsNoLocator`, `test_Token_AnOversizedLocatorIsNoLocator` |
| WS-41 | Added stores are append-only, each pinned by its code hash. No file can choose a retired store, and files that chose it keep their record. | `test_Stores_TheNetworkAddsAndRetires`, `test_FileStore_ARetiredStoreKeepsWhatFilesChose`, `test_FileStore_AStoreWhoseCodeChangedIsRefusedEitherWay` |
| WS-44 | `StreamWorkFacts6529` emits an event for every change, and an indexer can rebuild its state from those events alone. | `test_WorkFacts_EveryEventReplaysToTheSameState`, `test_WorkFacts_ReplayFailsOnStateNoLogExplains`, `test_WorkFacts_ReplayFailsOnADroppedLog` |
| WS-45 | Item kinds, seed policies and roles are open `uint8`s, so a future policy's item still opens. | `test_Open_ItemValuesTodaysEnumsDoNotName` |
| WS-50 | A linked chunk reads exactly as the same bytes written whole. | `test_Link_IsTheSameChunkAsAWholeWrite`, `testFuzz_Link_AnySplitGivesTheSameChunk` |
| WS-51 | `registerManifestList` registers the same file as `registerManifest`. | `test_List_GivesTheSameFileAsOneCall` |
| WS-52 | `firstMissing` returns the first chunk in a range that a source does not serve. | `test_FirstMissing_RangesAndCursor` |
| WS-53 | `chunkData` returns a chunk's verified bytes or reverts. | `test_ChunkData_RevertsForAnUnknownChunk` |
| WS-54 | Encodings and digest kinds are open IDs. The store records them, and they are part of the file ID. | `testFuzz_RegisterManifest_RecordsAnyEncodingId` |
| WS-55 | A RECORDS module, however hostile, cannot change media, a finalized record, a locked license or a locked pin, and cannot move a work off CC0. | `test_Hostile_NoSeamPositionReachesACollectorsToken` |
| WS-56 | `WorkRules` records a finalize notice, and finalizes on one, only while it is the token's RECORDS module; otherwise the call of anyone but the artist reverts with `NotRecordsModule`. A notice stands when its instance is removed and installed again. | `test_ModuleSwap_AFinalizeNoticeCountsOnlyInTheActiveRules`, `test_ModuleSwap_AFinalizeNoticeStandsWhenItsRulesAreInstalledAgain` |
| WS-57 | `StreamWorkFacts6529.lock` locks a license only when finalize would accept it: a valid identifier and a complete, registered SHA-256 text of at most 16 chunks. So no lock keeps a work from finalizing. | `test_Lock_RefusesALicenseTextThatIsNotComplete`, `test_Lock_AcceptsTheSameTextOnceItIsStored`, `testFuzz_Lock_ALockedLicenseFinalizes`, `test_Lock_ALicenseLocksOnlyWithAValidIdentifierAndText`, `test_Renounce_TheLicensePowerOnlyForALicenseFinalizeCouldAccept` |

### Notes on the rules

WS-10. The ten values are, in order:

1. the domain `keccak256("6529STREAM_WORK_STATE_V2")`;
2. the address of `WorkRules`;
3. the token contract;
4. the token ID;
5. the version;
6. the record file;
7. the license key;
8. the license text file;
9. the royalty rate;
10. the renderer, which is the token's RENDERER module before finalize and the pinned renderer
    after.

WS-11. Setting the record the work already has is a no-op. Marking a record on-chain complete
and recording a finalize notice, which anyone can do, leave the version and the state hash as
they are. The finalize that anyone can make once the notice period has passed is an applied
change and bumps the version.

WS-21. A preferred kind of `ARWEAVE` or `IPFS` matches the first live locator of that kind. A
preferred kind of `ONCHAIN` matches the on-chain copy when the work is on-chain complete, and
nothing when it is not. A preferred kind of `NONE` matches nothing. The on-chain copy at the
end of the order also needs an on-chain complete work. A preferred index that names a dead
locator is passed over.

WS-23. `StreamWorkFacts6529` itself emits nothing on the token for `setRecord`, `setLicense`,
`finalize`, `repin` and `lock`. Today's `WorkRules` sends the refresh after `setRecord`,
`setLicense`, `finalize` and `repin`, and sends none after `lock`. With each refresh it sends the
same event through the token's editions contract, when the TERMS module pairs one that names the
token as its `stream()` ([RND-30](rendering-and-tokenuri.md#rules)). A successor RECORDS module
that sent none would make those changes with no ERC-4906 event. The calls that emit ERC-4906 through the token are opening a record, marking it on-chain
complete, setting the record, finalizing, relicensing, repinning, choosing a file's store, and
every change in the delivery contract. A royalty-rate change and a renounce emit no ERC-4906 event from `WorkRules`. For a
rate change the token emits `RoyaltySet`. For a renounced royalty-rate power the token emits
`RoyaltyRateLocked`, and for a renounced relicense or repin power `StreamWorkFacts6529` emits
`Locked`. Replacing the delivery contract (`setDelivery`) changes where `tokenURI` reads its
locators, and emits `DeliverySet` and no ERC-4906 event.

WS-38. For a burned token, `setRoyaltyRate` reverts with the ERC-721 error before it reaches
`PowerRenounced`.

WS-55. `StreamWorkFacts6529` enforces these limits on every call, whichever module the token
names. A hostile RECORDS module can still do what the contract allows any RECORDS module:

- replace the record of a work that is not finalized;
- replace a license that is not locked with any license the contract accepts;
- finalize a work;
- repin a finalized work's renderer until the pin is locked;
- lock the license or the pin.

### Retired rule IDs

A retired ID is not reused. WS-47 to WS-49 were never assigned.

| ID | Rule | Tests |
| --- | --- | --- |
| WS-42 | Retired: the rule set how a ranged call (`syncOnChain`) checked each store for a file's chunks. `attestComplete` in the content store attests completeness. | |
| WS-43 | Retired: the rule set the two walks that completed a work's files across stores. `attestComplete` in the content store attests completeness. | |
| WS-46 | Retired: the rule set how opening a record read a work's seed for each seed policy. The seed is stored in the token at mint, and `open` does not interpret seed policies. | |

## Events

`StreamWorkFacts6529` emits `RecordOpened`, `RecordSet`, `LicenseSet`, `Finalized`,
`RendererRepinned`, `Locked` and `OnChainComplete`. `WorkRules` emits `VersionBumped`,
`FinalizeNoticeRecorded`, `PowersRenounced`, `DeliverySet`, `StoreAdded`, `StoreRetired` and
`FileStoreSet`. `WorkDelivery` emits `LocatorAdded`, `LocatorDead`, `PreferredKindSet`,
`CollectionPreferredKindSet` and `FilePreferenceSet`. The
[events page](../integrators/events-and-indexing.md) gives each signature.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| Record file incomplete, or not one `Identity` chunk with a SHA-256 digest | `finalize` reverts with `InvalidRecord`; `WorkRules.setRecord` reverts with `InvalidRecordFile` | Upload the missing chunk, or set a record file that is one complete `Identity` chunk with a SHA-256 digest. |
| License text incomplete, or longer than 16 chunks | `finalize` reverts with `InvalidLicense` | Upload the missing chunks, then finalize again. A text over 16 chunks needs a relicense to a shorter text. |
| License text incomplete when the relicense power is renounced | `WorkRules.renounce` reverts with `InvalidLicense`, from `StreamWorkFacts6529.lock` | Upload the missing chunks, or relicense to a text that is complete, then renounce again. |
| License identifier not valid | `finalize` reverts with `InvalidRecord` | Relicense to a valid identifier. |
| Record or license text file not registered in the store | The store reverts with `ContentFileUnknown` | Register the file's manifest. |
| A media file has a chunk that is not stored | `markOnChainComplete` reverts with `NotOnChainComplete` | Write the missing chunks, which `missingChunks` lists, then call `markOnChainComplete` again. |
| A media file has more unattested chunks than `isComplete` can walk within one transaction's gas cap | `markOnChainComplete` exceeds the gas cap and reverts | Call `attestComplete(fileId, maxChunks)` until it returns true, then call `markOnChainComplete` again. |
| The token has no RECORDS module | `setRecord`, `setLicense`, `finalize`, `repin` and `lock` in `StreamWorkFacts6529` revert with `NotRecordsModule`. No `WorkRules` records a finalize notice. Anyone can still open a record and mark it on-chain complete. Stored facts and tokens are unaffected. | The network announces a module with `proposeModule`, and anyone installs it with `activateModule` once the wait that `moduleDelay` set at the announcement has passed. |
| A pinned renderer's code changed | `RendererCodeChanged`; `tokenURI` reverts | The network repins, at the 7-day class, unless the pin is locked. |
