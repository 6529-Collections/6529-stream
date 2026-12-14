# Disputes and statements

`StatementLog` is one append-only, signed log in which artists, owners, curators and the platform
publish [statements](../glossary.md#statement) about a [subject](../glossary.md#subject). A
dispute is decided off chain by a [TDH](../glossary.md#tdh) vote and recorded in the log as a
[dispute outcome](../glossary.md#dispute-outcome). During a 6529 Stream auction an upheld dispute
ends in the network's `cancel`, which credits the high bid to its bidder and burns the work.
The network can then release the content to the rightful artist ([curation](curation.md)). After
a sale a dispute produces only a statement, shown in the metadata of the work and of its edition.
Contested identity replacements cite the same outcomes. The log and the auction are **replaceable
modules**.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`StatementLog`](../../src/records/StatementLog.sol) ([`IStatementLog`](../../src/interfaces/IStatementLog.sol)) | module | Append paths per role, EIP-712 relay and nonces, the per-subject hash chain, the latest dispute outcome per subject. Holds no value; no pause, edit or delete path. |
| [`HashRef`](../../src/interfaces/types/HashRef.sol), [`StatementKinds`](../../src/interfaces/types/StatementKinds.sol) | types | The content hash type; the well-known kind labels. |
| `Accounts` ([`IArtistRoleResolver`](../../src/interfaces/IArtistRoleResolver.sol)) | module (the `ACCOUNTS` slot of `StreamDirectory6529`) | The artist resolver (`isArtist`) for ARTIST statements; `resolveContested`, which cites an outcome. |
| [`EnglishAuction`](../../src/sales/EnglishAuction.sol) | module (Stream minter) | The dispute pause, `withdrawBid` while paused, `resume`, the self-ending pause, and `cancel`, which must cite a recorded outcome. |
| [`Stream6529`](../../src/core/Stream6529.sol) | permanent | `burn`, only by a sale contract that is or was a minter, while it holds the token and before the token's sale outcome is recorded. |
| [`Renderer`](../../src/content/Renderer.sol) | module | The `Dispute statement` trait of a work and its edition. |

## Concepts

Disputes are filed in a 6529 disputes wave and decided by TDH vote, off chain
([ADR 0001 §12](../adr/0001-v1-scope.md#12-disputes)). The network executes the result.

### Subjects and kinds

A subject is `(token, id)`, keyed `subjectKey(token, id) = keccak256(abi.encode(token, id))`;
each has its own hash chain. The log accepts any `token`, so readers key on the official
addresses.

| Subject | `token` | `id` |
| --- | --- | --- |
| A minted 6529 Stream work | the Stream address | the token ID |
| An approved item before its mint | `address(0)` | `uint256(itemHash)` |
| A 6529 Stream Editions edition | the Editions address | the edition ID (never a dispute outcome: those go on the master) |
| An artist | the accounts module's address | the artist ID |
| The governance chain | the AccessManager address | `0` (the one subject `appendGovernanceManifest` accepts) |

A kind is any non-zero `bytes32`; three are reserved (DSP-4). A reader takes a statement's `kind`
together with its `role`: an `ARTIST_STATEMENT`, for example, is the artist's own statement only
under the role ARTIST.

### Statement kind registry

`StatementLog` enforces the writer of a kind marked "Log". Readers count a kind marked
"Convention" only under the writer shown
([declarations and conventions](declarations-and-conventions.md)). A new kind needs no deployment.
A statement's `schema` value is `keccak256` of the document schema's `$id` (DCL-1). The `$id` is
the `urn:6529-stream:schema:<name>:v1` string in the linked schema file. The log checks only that
`schema` is non-zero (DSP-2), so readers compare the value themselves.

| Kind | `keccak256` of the label | Writer | Enforced by | Document schema (`schema` field) |
| --- | --- | --- | --- | --- |
| `ARTIST_STATEMENT` | `0x5a1580558647bddf43fff3420098de4267da7d1c4ac1e439b13c47bf6b0e09dc` | Any role | Neither | None defined |
| `INTERVIEW` | `0x827b89dd9d548b6bd3e4a96d838c595e26f74c7ba14a3bdcd3313513fcb06408` | Any role | Neither | None defined |
| `EXHIBITION` | `0xd0de5de578371073cdab4ef396f1cde367249833524bbc411074e93617fde767` | Any role | Neither | None defined |
| `CONSERVATION_NOTE` | `0xc0988b7b7e47b20329cd8d95db28dcab9904d0224d1b1f0d4c94bc745db42f54` | Any role | Neither | None defined |
| `STORAGE_COPY` | `0x2bf2b36080bc02996a250bc51a5b82a3ad56e65ec68e9d2e3d02208af2027de1` | Any role | Neither | None defined |
| `FIXITY_CHECK` | `0xa6734f8e667c484f4fef5fa3896406f134daaacfac9f176e4b9fa285a79def89` | Any role | Neither | None defined |
| `ACCESSION` | `0x4dc3a5e33f97bcd06f2d025349086438272d94a398185aca416ae539e36521fb` | Any role | Neither | None defined |
| `DISPUTE_OUTCOME` | `0xd529e5493d4add16d19648888c9742a7c31945a9916c9323f13bc977ebd3526b` | PLATFORM | Log (DSP-4, DSP-11) | None defined |
| `CURATION_EVIDENCE` | `0x10d8533be598105124a4fa93ecc6c1d4ed7e4d89809f2b02043c2b39f503a604` | CURATOR | Log (DSP-4) | None defined; its `conservationFloor` member holds [`floor-result.v1`](schemas/floor-result.v1.schema.json) objects (DCL-33) |
| `GOVERNANCE_MANIFEST` | `0xda3e4cfef33ef5fdea6a80cfd6c21354d7614a38addf188d0edad56c431651fc` | `appendGovernanceManifest` only | Log (DSP-4, DSP-5) | None defined |
| `CONTENT_CHANGE_PROPOSAL` | `0x839c052e9a5afc8f0beebb6265e5e0e47a21abf374d6747f389fe5dadc871554` | ARTIST, about a 6529 Stream token | Convention (DCL-10) | [`content-change-proposal.v1`](schemas/content-change-proposal.v1.schema.json): `0xb2a2e88bfada6ae8974b9f35816255e1480959f08d71b37f3a13db1ef2fba491` |
| `CONTENT_CHANGE_ACCEPTANCE` | `0x9d9eeba312ac7b3dc65b165a03f3b1eaf64f62cfd0ef22119dad7fdd6bc17f11` | OWNER, about the same token | Convention (DCL-11) | [`content-change-acceptance.v1`](schemas/content-change-acceptance.v1.schema.json): `0xb757ab89886e48547e8048d0286789c887fe710d7a6851060b6c777c98091106` |
| `CATALOGUE_ENTRY` | `0xaacce03f8117fda5561145df82472ae33d3859d463cf544fdb49c147f4c86dff` | ARTIST, about a 6529 Stream token | Convention (DCL-16) | [`catalogue-entry.v1`](schemas/catalogue-entry.v1.schema.json): `0xa7d3e881fcb8512c47f27a63e0fd114a0ea043b2d36f8a9bc02729aa114aaac4` |
| `CITATION` | `0xe6c8d7dd9d949fc9fbac776ad88a44d7eba3ab1f7f24cdd6232df6c94c9f86fe` | ARTIST, about the citing 6529 Stream token | Convention (DCL-18) | [`citation.v1`](schemas/citation.v1.schema.json): `0x3f07be05ced1fba449fb5a48dcee9bba5501e52948992dd053f1628a65c98e0a` |
| `CUSTODY_ATTESTATION` | `0x86aca35bbe17a3ae9d833091d08756c7bfdcafa66f069af4d27b38534b5a5462` | OWNER, ARTIST or PLATFORM, carrying a custodian's signature | Convention (DCL-20) | [`custody-attestation.v1`](schemas/custody-attestation.v1.schema.json): `0x2051088726c1ca8cb095b48e01510bf567fdc3457658f851420c8b820e98cbb9` |

### Who may write

| Role | Entry points | Who qualifies |
| --- | --- | --- |
| ARTIST | `append(Role.ARTIST, s)`, `appendSigned` | `isArtist(token, id, signer)` on the installed resolver (code hash checked at every use): any wallet of the lead artist's account for a Stream work, or for an edition through its master. A zero resolver disables ARTIST statements. |
| OWNER | `append(Role.OWNER, s)`, `appendSigned` | ERC-721 `ownerOf(id) == signer`. When `ownerOf` does not answer exactly one 32-byte word, ERC-1155 `balanceOf(signer, id) > 0`. |
| CURATOR | `appendCurator(s)`, `appendSigned` | A holder of the role mapped to `appendCurator` (`CURATOR`, no delay). |
| PLATFORM | `appendPlatform(s)`, `appendSigned` | A holder of the role mapped to `appendPlatform` (`PLATFORM`, no delay). |
| PLATFORM, signed by the AccessManager | `appendGovernanceManifest(s)` | A scheduled operation (`SUCCESSOR_SETTER`, 7 days); subject `(authority(), 0)` only. The first manifest is a genesis wiring call with no delay. The delay is the AccessManager's, set in its role map; the log does not enforce it. |

Every path but `appendGovernanceManifest` refuses the AccessManager as signer. No governance role
has a direct path to an ARTIST or OWNER entry: those two roles never consult the AccessManager
(DSP-6). An ARTIST entry is as strong as the resolver that vouched for it and whatever governs that
resolver's answers. The code-hash pin fixes the resolver's bytecode and does not fix its behavior.
The network can replace the resolver with `setArtistResolver` (DSP-8). Each ARTIST entry records its
resolver, so a reader can discard the entries of a resolver it does not trust. An OWNER entry is as
trustworthy as the token contract that answers `ownerOf` or `balanceOf`.

<!-- writing: allow gas-figure: EIP-150 is a standard and 1/8 a ratio, not measured gas -->
The log compiles in no gas number (DSP-26). Its reads of a token (the ERC-165 probes, `ownerOf`,
`balanceOf` and `itemHashOf`) and its ERC-1271 check each forward all the gas EIP-150 allows. When
one of them fails and at most 1/8 of the gas the log held before the call is left, the log reverts
with `BoundedCallShortfall(target)`. A callee that runs out of gas up to eight call frames below the
log therefore never yields "no outcome", an unchecked dispute subject, "not the owner" or "invalid
signature", whatever gas the transaction carries. The rule does not cover a callee that catches its
own out-of-gas and then returns successfully: that callee has answered. A refusal that itself
consumes more than about 7/8 of the gas forwarded reads as a shortfall, and the sender resends with
more gas. The resolver's `isArtist` and the AccessManager's `canCallWithDelay` are plain calls,
outside this rule. Inside `Accounts.isArtist`, a token read that fails, for lack of gas included,
answers false, and the append reverts with `NotAuthorized`.

### Dispute outcome

A `DISPUTE_OUTCOME` statement records the result of a TDH vote; its document states the result.
On an auction the network executes the result with `cancel`, which must cite the recorded outcome.
A correction is a new entry citing the earlier entry's hash in `supersedes`. The log does not
check that citation; readers verify it against the chain rebuilt from events.

- `disputeOutcomeOf(token, id)`: the subject's own latest outcome and its index in the chain, with
  no fallback. The auction's `cancel` reads it.
- `latestDisputeOutcome(token, id)`: the subject's own latest outcome; if none, for a token that
  declares `IStream` by ERC-165, the latest outcome about the item it was minted from
  (`itemHashOf`). Read by the renderer for the `Dispute statement` trait.

A token with an outcome of its own reads that outcome, burned or not: the item fallback runs only
when the token has none. In the fallback, a token that does not declare `IStream` reads zero,
whatever its `itemHashOf` answers. For a token that declares it, a failed item read reverts with
`BoundedCallFailed`, with one exception: when `itemHashOf` reverts with OpenZeppelin's
`ERC721NonexistentToken`, as it does for a burned or unminted token, the read returns zero. A read
that runs short of gas reverts with `BoundedCallShortfall` (DSP-26).

On the copies of an edition the `Dispute statement` trait shows the master's outcome, and a burn
of the master fixes it. The master keeps the outcome it had, if any, and the log refuses a new
`DISPUTE_OUTCOME` about a burned token or about an ERC-1155 edition (DSP-11). A correction is still
a new entry that cites the earlier one in `supersedes`; the trait keeps the earlier entry, and
readers resolve the correction off-chain
([LIM-CNT-12](../audit/known-limitations.md#content-records-and-rendering)).

## Flows

### Upheld dispute during an auction

The pause lasts at most `MAX_PAUSE` (3 days, compiled in the auction).

1. A pauser key calls `pause(saleId, disputeRef)` on a live auction. A sale is paused at most
   once; `restart`, which only an Independent Stream work's sale has, allows one more pause. While
   paused, nobody bids or settles. The high bidder can call `withdrawBid`: the bid becomes a
   credit, and the sale has no bid. The withdrawn amount is no reserve: after the pause, the
   first bid must reach only the opening bid, and a bid it outbid is not restored.
2. PLATFORM records a `DISPUTE_OUTCOME` about the token.
3. The network calls `cancel(saleId, outcomeRef)` within the pause, citing that outcome: the high
   bid is credited and the token burned.
4. The network calls `PackageRegistry.releaseContent` for the rightful artist, who can then start
   a work with the same content.

### Rejected dispute, or no decision

The network calls `resume(saleId)`, or the pause lapses by itself after 3 days. The auction runs
on for at least the longer of the governed duration and its anti-snipe window, or its remaining
time if longer.

### After a sale

Once a work has a sale outcome recorded, a dispute moves nothing and burns nothing: `burn` and
`rescue` both need a token with no outcome. The outcome of the dispute shows in metadata. The
owner's own ERC-721 transfers are unaffected.

`settle` records a sale's outcome and moves the work in the same transaction: a sold work to the
buyer's recipient, an unsold 6529 Stream work to the museum. After that the sale contract moves a
work in two cases, and neither depends on a dispute. `claimDelivery` hands a sold work that awaits
delivery to the buyer's recipient. A rescued work that came back to the auction goes on to the
museum: `settle` sends it when it closes the work's sale, and `sendRescuedToMuseum` sends one that
arrived after the sale closed.

An Independent Stream work whose sale settled with no bid is a separate case: it has no outcome
recorded and stays in the auction. Its sale can be restarted, and the restarted sale can be paused
and cancelled like a first one, so an upheld dispute then burns the work.

<a id="relayed-artist-statement"></a>

### Relayed statements

A statement of any role can be signed off chain and relayed by anyone (`appendSigned`), with a
deadline and a nonce of the signer. The signer can revoke an unused nonce (`revokeNonce`).

The signature is EIP-712 typed data. Its domain has the name `"6529 Stream Statement Log"`, the
version `"1"`, the chain ID and the log's address. Its type string is one line:

```text
Authorization(uint8 role,address signer,uint256 nonce,uint64 deadline,Statement statement)HashRef(uint16 algorithm,bytes32 digest)Statement(address token,uint256 id,bytes32 kind,bytes32 schema,HashRef content,string uri,bytes32 fileId,bytes32 supersedes)
```

Every entry, relayed or not, extends its subject's hash chain, with `statementHash` the EIP-712
struct hash of the statement:

```text
entryHash = keccak256(abi.encode(
    keccak256("6529.stream.StatementLog.entry.v1"), chainId, log, subjectKey, index,
    role, signer, resolver, recordedAt, statementHash))
head'     = keccak256(abi.encode(keccak256("6529.stream.StatementLog.head.v1"), head, entryHash))
```

### Identity contest

A contested replacement in the accounts module runs only if the network upholds it with
`resolveContested(artistId, true, outcomeRef)`, citing the artist's latest outcome recorded after
the contest began ([identity](identity-and-recovery.md)).

### Callers and delays

| Action | Caller | Role delay at genesis |
| --- | --- | --- |
| `pause(saleId, disputeRef)` | `PAUSER` | none |
| `resume`, `cancel` | the network | none |
| `appendPlatform` (the outcome) | `PLATFORM` | none |
| `releaseContent`, `resolveContested` | the network (`PARAMETER_SETTER`) | 24 hours |

## Rules and invariants

| ID | Rule | Enforced in | Tested by |
| --- | --- | --- | --- |
| DSP-1 | The log is append-only: no entry is edited or deleted, and each subject's count and head match the events emitted for it. | `StatementLog._write` (the only write path) | `invariant_CountAndHeadMatchEmittedEvents`; `test_Supersession_IsANewEntryAndNothingIsOverwritten`, `test_HashChainRebuiltFromEventsEqualsStoredHeads`; `check_head_followsTheFormula` |
| DSP-2 | Every entry has a subject other than `(0, 0)`, a non-zero kind and schema, a `HashRef` with a non-zero digest and a non-zero, uninterpreted algorithm ID, and one locator: a file ID, or a UTF-8 URI of at most 8,192 bytes. | `StatementLog._validate` | `test_Validation_RejectsMalformedStatements`, `test_Validation_Locators`, `test_Validation_UriMustBeUtf8`, `test_Validation_AcceptsEveryRecognisedAlgorithm`, `test_Validation_AcceptsUnknownAlgorithmIds`, `testFuzz_Validation_RecordsAnyNonZeroAlgorithmUninterpreted` |
| DSP-3 | `append` serves only ARTIST and OWNER. CURATOR and PLATFORM write through their restricted functions, or by relay only when the signer holds the role with zero execution delay; a delayed holder cannot write at once or by relay. | `StatementLog.append`, `_isAuthorized` | `test_Append_RefusesCuratorPlatformAndNoneRoles`, `test_CuratorAndPlatform_RejectStrangersAndTheOtherRole`, `test_Curator_DelayedRoleCannotWriteDirectlyOrByRelay`, `test_Relay_CuratorSignerWithoutTheRoleIsRejected`; `check_append_servesOnlyArtistAndOwner` |
| DSP-4 | `DISPUTE_OUTCOME` is written only as PLATFORM (`appendPlatform`, or `appendSigned` signed by a PLATFORM holder), `CURATION_EVIDENCE` only as CURATOR, `GOVERNANCE_MANIFEST` only by `appendGovernanceManifest`. | `StatementLog._validate`, `_append`, `appendGovernanceManifest` | `test_ReservedKinds_DisputeOutcomeIsPlatformOnly`, `test_ReservedKinds_CurationEvidenceIsCuratorOnly`, `test_ReservedKinds_AlsoHoldForRelayedStatements`, `test_GovernanceManifest_EveryOtherPathRejectsTheKind`; `invariant_RolesAreSpokenOnlyByTheirHoldersAndReservedKindsStayReserved`; `check_outcomeKinds_onlyFromTheirRole` |
| DSP-5 | No entry names the AccessManager as signer, except a governance manifest with subject `(authority(), 0)`. | `StatementLog._append` (`AuthorityCannotSign`), `appendGovernanceManifest` | `test_Manager_CannotBeTheRecordedSignerOnAnyPath`, `test_GovernanceManifest_MustBeAboutTheManagerWithTheGovernanceKind`, `test_GovernanceManifest_ManagerStillCannotSignOnOtherPaths`; `test_Curator_ScheduledExecutionCannotBeAttributedToTheManager`; `check_noEntryNamesTheManager` |
| DSP-6 | No governance role has a direct path to an ARTIST or OWNER entry, by its own call or by relay. Governance can still replace the resolver that vouches for artists (DSP-8). | `StatementLog._isAuthorized` (ARTIST and OWNER never consult the AccessManager) | `test_Admin_CannotWriteArtistOrOwner`, `test_Admin_HoldingEveryGovernedRoleStillCannotWriteArtistOrOwner`, `test_Admin_RelayedArtistOrOwnerSignatureIsRejected`, `test_Curator_CannotWriteArtistOrOwner` |
| DSP-7 | An ARTIST entry needs the installed resolver, with its pinned code hash, to vouch for the signer, and records that resolver in its hash and event; other roles record zero. | `StatementLog._isAuthorized`, `_write` | `test_Artist_AResolverWhoseCodeChangedIsRefused`, `test_Artist_DisabledWhenResolverUnset`; `test_ResolverIsPartOfTheEntryHash`, `test_OwnerAndPlatformEntriesCarryNoResolver`; `invariant_ArtistEntriesBindTheActiveResolver` |
| DSP-8 | `setArtistResolver` is restricted and compare-and-set, and installs only a contract with code, no EIP-7702 delegation, ERC-165 support and the reviewed code hash; zero disables ARTIST statements. | `StatementLog.setArtistResolver`, `_installResolver` | `test_SetArtistResolver_IsRestricted`, `test_SetArtistResolver_SwapsAndEmits`, `test_SetArtistResolver_StaleExpectedValueReverts`, `test_SetArtistResolver_RejectsUnsuitableResolvers`, `test_SetArtistResolver_ZeroDisablesArtistStatements` |
| DSP-9 | A relayed entry needs an unexpired deadline (inclusive), an unused nonce of the signer, a valid signature over the full authorization under this log and chain, and the signer's role; a nonce is spent once, a failed append spends none. | `StatementLog.appendSigned`, `_spendNonce`, `revokeNonce` | `test_Relay_ReplayIsRejected`, `test_Relay_DeadlineIsInclusive`, `test_Relay_RevokeBeforeUse`, `test_Relay_WrongChainIsRejected`, `test_Relay_WrongContractIsRejected`, `test_Relay_AnyTamperedFieldIsRejected`, `test_Relay_FailedAppendDoesNotSpendTheNonce`; `invariant_SpentNoncesStaySpent`; `check_relay_deadlineNonceAndSigner` |
| DSP-10 | Type hashes, the domain, the entry hash and the head follow the formulas under [Relayed statements](#relayed-statements). | `StatementLog._statementHash`, `_authorizationHash`, `_write` | [`StatementLogGolden.t.sol`](../../test/records/StatementLogGolden.t.sol) `test_Golden_TypeHashesAndDomainTags`, `test_Golden_DigestMatchesForgeTypedDataEncoder`, `test_Golden_EntryHashAndHead`; `check_head_followsTheFormula` |
| DSP-11 | A `DISPUTE_OUTCOME` about a contract that declares ERC-721 by ERC-165 needs `ownerOf(id)` to return a non-zero owner. One about a contract that declares ERC-1155 reverts with `UnknownDisputeSubject`. A contract that declares neither is not checked. | `StatementLog._checkDisputeSubject` | `test_DisputeOutcome_SubjectRules` |
| DSP-12 | `latestDisputeOutcome` returns the subject's own latest outcome. With none, and only for a token that declares `IStream`, it returns its item's: zero for a burned or unminted token, a revert on another failed item read. `disputeOutcomeOf` has no fallback. | `StatementLog.latestDisputeOutcome`, `disputeOutcomeOf` | `test_LatestDisputeOutcome_TracksOnlyDisputeEntries`, `test_DisputeOutcomeOf_IsTheOwnLatestOutcomeAndItsPosition`, `test_LatestDisputeOutcome_AStreamWhoseCoreReadFailsReverts`, `test_LatestDisputeOutcome_ANonStreamTokenStillReadsZero`, `test_LatestDisputeOutcome_AnUndeclaredTokensAnswerNamesNoItem`; `invariant_LatestDisputeOutcomeMatchesEvents` |
| DSP-13 | Only a pauser key pauses, only a live auction, and only once per sale; a `restart` allows one more pause. | `EnglishAuction.pause` | `test_Pause_OncePerSale`, `test_Pause_OnlyALiveSale`, `test_Governance_OnlyTheNetwork`, `test_Resume_TheNetworkResumesAtOnce` |
| DSP-14 | A pause is live through `pausedAt + 3 days` inclusive and then ends by itself (`MAX_PAUSE`, compiled). | `EnglishAuction._state`, `_require`, `_endPause` | `test_Pause_EndsByItselfAfterMaxPause`, `test_Dispute_APauseLapsesAfterThreeDays`, `test_Resume_LandsInTheFirstAndTheLastSecondOfTheLivePause` |
| DSP-15 | While paused, nobody bids or settles, and only the high bidder can withdraw. A withdrawal leaves the sale with no bid and no reserve: after the pause, the first bid must reach only the opening bid. | `EnglishAuction._bid`, `settle`, `withdrawBid`, `_minimumBid`, `_refundHighBid` | `test_Paused_RefusesBidsAndSettlement`, `test_WithdrawBid_OnlyTheHighBidderWhilePaused`, `test_WithdrawBid_LeavesNoReserveForTheResumedSale`, `test_WithdrawBid_LeavesNoReserveWhenThePauseRunsOut`, `test_Dispute_WithdrawWhilePausedThenResumeAfterARejectedDispute` |
| DSP-16 | `resume` and `cancel` are the network's, with no wait of their own: either can land at any moment of the live pause. | `EnglishAuction.resume`, `cancel` | `test_Resume_LandsInTheFirstAndTheLastSecondOfTheLivePause`, `test_Cancel_LandsInTheFirstAndTheLastSecondOfTheLivePause`, `test_Resume_TheNetworkResumesAtOnce`, `test_Cancel_TheNetworkCancelsAtOnce`, `test_Governance_OnlyTheNetwork` |
| DSP-17 | A resumed or lapsed auction runs for at least the longer of the governed duration and its anti-snipe window, or its remaining time if longer. | `EnglishAuction._resumedEnd` | `test_Resume_GivesBackAtLeastTheDuration`, `test_Resume_KeepsTheRemainingTimeWhenItIsLongerThanTheDuration`, `test_Pause_ALapsedPauseKeepsTheRemainingTimeOrTheDuration` |
| DSP-18 | `cancel` cites the token's own latest outcome, recorded after the pause; an earlier outcome, a superseded one or an item outcome cannot cancel. | `EnglishAuction.pause` (`outcomeFrom`), `cancel` | `test_Cancel_NeedsTheTokensOwnOutcomeRecordedAfterThePause`, `test_Dispute_CancelNeedsAnOutcomeRecordedAfterThePause`, `test_Cancel_AnItemOutcomeCannotCancel`, `test_Cancel_ASupersededOutcomeCannotCancel` |
| DSP-19 | `cancel` runs only while the pause is live, credits the high bid and burns the token. | `EnglishAuction.cancel`, `Stream6529.burn` | `test_Cancel_BurnsAndCreditsAfterARecordedOutcome`, `test_Cancel_RefusedOnceThePauseRanOut`, `test_Dispute_UpheldCancelBurnsReleasesAndTheRightfulArtistMints` |
| DSP-20 | Only a sale contract that is or was a minter burns a token, while holding it and before any sale outcome is recorded. | `Stream6529.burn` | `test_Burn_OnlyInSaleCustodyBeforeAnOutcome`, `test_Burn_ByARemovedMinter`, `test_Burn_OnlyTheMinterHoldingTheWork` |
| DSP-21 | `releaseContent` is the network's, needs the token `tokenOfContent` names to be burned and a registered beneficiary, reserves the content for the beneficiary's items and bars the burned item. | `PackageRegistry.releaseContent` | `test_releaseContent_onlyTheNetwork`, `test_releaseContent_refusesAnythingButABurnedTokensOwnContent`, `test_releaseContent_recordsTheReleaseAndBarsTheItem`, `test_releasedContent_mintsOnlyForTheBeneficiary` |
| DSP-22 | Once a work has a sale outcome recorded, a dispute moves and burns nothing: `burn` and `rescue` need a token with no outcome. An Independent Stream work settled with no bid has none, and its restarted sale can be cancelled. | `Stream6529.burn` (`NotInPrimarySale`) | `test_Burn_OnlyInSaleCustodyBeforeAnOutcome`, `test_Rescue_AfterFourteenDaysOnlyTheNetworkOnlyUnsold`, `test_Museum_RescueRefusals`, `test_Dispute_AfterASaleIsAStatementOnly` |
| DSP-23 | Through pauses, withdrawals, resumptions and cancels, the auction's balance covers its standing bids plus its credits, exceeding them only by ETH forced into it, and every token is held where its sale says. | `EnglishAuction` | `invariant_BalanceIsStandingBidsPlusCredits`, `test_Dispute_BalanceCoversBidsAndCreditsAndCustodyIsExactAtEveryStep`, `test_Cancel_ThenNothingSettles` |
| DSP-24 | Metadata shows the display rule's answer for a work, and the master's for an edition, and fails closed when the log cannot be read. | `Renderer._chainTraits` | [`Renderer.t.sol`](../../test/content/renderer/Renderer.t.sol) `test_Dispute_ShownWhenTheLogHasAnOutcome`, `test_Dispute_ReadsTheMastersSubjectForAnEdition`, `test_Dispute_ABrokenLogFailsClosed` |
| DSP-25 | A contest resolves only with the artist's latest outcome, recorded after the contest began. | `Accounts.resolveContested` | `test_Contest_UpheldByAVoteRecordedAfterIt`, `test_Contest_VoidedByAVote` |
| DSP-26 | The log compiles in no gas number. Its ERC-165 probes, `ownerOf`, `balanceOf`, `itemHashOf` and ERC-1271 check forward all the gas EIP-150 allows, and one that runs short reverts with `BoundedCallShortfall(target)`. | `StatementLog.latestDisputeOutcome`, `_checkDisputeSubject`, `_owns`, the forward-all functions of `BoundedCall`, `SignatureVerifier.isValidERC1271` | [`StatementLogGasRule.t.sol`](../../test/records/StatementLogGasRule.t.sol) `test_GasRule_LatestDisputeOutcome_ItemOutcomeAtEveryCostNeverZeroWhenShort`, `test_GasRule_LatestDisputeOutcome_UnknownWorkAtEveryCost`, `test_GasRule_DisputeSubject_NonexistentTokenRefusedAtEveryCostNeverAccepted`, `test_GasRule_Owner_Erc721OwnerAuthorisedAtEveryCostNeverRefusedWhenShort`, `test_GasRule_Owner_Erc1155HolderAuthorisedAtEveryCostNeverRefusedWhenShort`, `test_GasRule_Relay_Erc1271SignerAcceptedAtEveryCostNeverInvalidWhenShort`; `test_Owner_HostileTokensRevertWithTheShortfallError` |

## Events

Signatures and topic0 are on the [events page](../integrators/events-and-indexing.md), under
[StatementLog](../integrators/events-and-indexing.md#statementlog) and
[EnglishAuction](../integrators/events-and-indexing.md#englishauction). A dispute outcome emits
no ERC-4906 event: an indexer refreshes metadata on `StatementAppended` with
`kind == DISPUTE_OUTCOME` about the work, its item or its master.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| The cancel lands after the pause lapsed. | `InvalidAuctionState`; the auction continues and can sell. | The after-sale path. |
| The cited outcome predates the pause, is about the item, or is no longer the latest. | `OutcomeNotRecorded(saleId, outcomeRef)`. | Record an outcome about the token and cancel again, within the pause. |
| A second dispute on the same sale, with no restart between. | `PauseExhausted(saleId)`. | The after-sale path. |
| A release names an artist with no identity. | `UnknownArtist(beneficiary)`. | Wait for the artist's first package acceptance. |
| A wrong statement is appended. | It stays: no function edits or deletes an entry. | A correction whose `supersedes` cites it; the network revokes a misused `CURATOR` or `PLATFORM` key at once. |
| The resolver's code changes after install. | ARTIST appends revert (`DependencyCodeChanged`). | `setArtistResolver` to a reviewed resolver (7 days). |
| The lead artist's account is frozen or being replaced. | ARTIST appends revert. | Wait for the freeze or replacement to end. |
| The log's own token read or ERC-1271 check runs short of gas. | `BoundedCallShortfall(target)`; nothing is written. | Resend with more gas. |

## Parameters and limits

| Parameter | Value | Source |
| --- | --- | --- |
| Dispute pause | at most 3 days, once per sale (once more after a `restart`) | `EnglishAuction.MAX_PAUSE` |
| URI length | 8,192 bytes | `StatementLog.MAX_URI_BYTES` |
| Relay nonces | one bitmap per signer, 256 per word | `StatementLog` |
| EIP-712 domain | `"6529 Stream Statement Log"`, version `"1"` | `StatementLog` constructor |

## References

- Code: [`StatementLog.sol`](../../src/records/StatementLog.sol),
  [`src/records/README.md`](../../src/records/README.md),
  [`EnglishAuction.sol`](../../src/sales/EnglishAuction.sol),
  [`PackageRegistry.sol`](../../src/curation/PackageRegistry.sol),
  [`Accounts.sol`](../../src/identity/Accounts.sol),
  [`Renderer.sol`](../../src/content/Renderer.sol).
- ADRs: [ADR 0001 §12](../adr/0001-v1-scope.md#12-disputes), [ADR
  0003](../adr/0003-build-time-decisions.md#disputes-and-statements-amends-adr-0001-12).
- Tests: [`test/records/`](../../test/records/), [`test/sales/`](../../test/sales/); how to run
  them: [testing](../testing/README.md).
- Related: [declarations and conventions](declarations-and-conventions.md), [stream and
  auctions](stream-and-auctions.md), [curation](curation.md), [identity and
  recovery](identity-and-recovery.md), [rendering](rendering-and-tokenuri.md).
