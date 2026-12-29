# Curation

Curation decides which works can mint on 6529 Stream. A work reaches 6529 Stream through a Main Stage submission and no other route ([ADR 0001's amendment of 1 November 2026](../adr/0001-v1-scope.md#amendments)). The submission carries the work's [package](../glossary.md#package), a Merkle root of items, before the vote, so voters approve exactly what would mint. The routing rule that makes a submission eligible for 6529 Stream is a network rule decided by [TDH](../glossary.md#tdh) vote. No contract enforces it.

On chain, a [curation signer](../glossary.md#curation-signer) attests the approval and anyone registers the [package root](../glossary.md#package-root). Every party named by an item accepts the root ([acceptance](../glossary.md#acceptance)), and the lead creator signs a revocable [move](../glossary.md#move). At the auction start the sale contract asks the mint policy (`authorize`), which checks all of this and answers the mint facts and the sale terms. The mint policy is a **replaceable module**: `PackageRegistry` today, installed in the sale contract (`EnglishAuction.setStreamPolicy`), with `Eip712CurationVerifier` behind it.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`PackageRegistry`](../../src/curation/PackageRegistry.sol) ([`IPackageRegistry`](../../src/interfaces/IPackageRegistry.sol), [`IMintPolicy`](../../src/interfaces/core/IMintPolicy.sol)) | module | Holds approved roots, party acceptances and move nonces. Checks the item rules and the VRF delivery, and answers the terms of each new work. Releases content after an upheld dispute. Swaps the verifier. |
| [`Eip712CurationVerifier`](../../src/curation/Eip712CurationVerifier.sol) ([`ICurationVerifier`](../../src/interfaces/ICurationVerifier.sol)) | module | Accepts a `PackageApproval` signed by an active curation signer at its current signer epoch. The network disables and enables each signer separately (`disableSigner`, `enableSigner`). |
| [`StreamHashing`](../../src/interfaces/types/StreamHashing.sol), [`Typehashes`](../../src/interfaces/types/Typehashes.sol) | library | The [item hash](../glossary.md#item-hash), Merkle leaf and media hash, and the EIP-712 typehashes of the package registry, the curation verifier and the accounts module. |
| [`EditionRules`](../../src/editions/EditionRules.sol) | library | Valid edition terms, applied when an `EDITION_MASTER` item is authorized. |
| [`PackageTypes`](../../src/interfaces/types/PackageTypes.sol) | types | `PackageItem`, `Party`, `License`, `SaleTerms`, `EditionTerms`, `PartyAcceptance`, `MoveAuthorization`, `StreamMintRequest`. |

## Concepts

- A root names no chain or contract, so it is the same on every chain.
- The contracts do not read the vote. They trust the curation signer's attestation of it for as long as the v1 verifier is installed. A verifier that reads the vote from the 6529 chain is the intended replacement, and this repository holds none.
- An item mints once, because Stream refuses a second live token with the same content hash ([AUC-44](stream-and-auctions.md#rules-and-invariants)). A burned work's content mints again only after the network released it (`releaseContent`), and only for an item led by the creator the release names. The burned item itself never mints again: the release bars it (`isBarred`).
- a creator or collaborator is a consolidated account. Any wallet of the account accepts, signs the move and revokes a move nonce. The accounts module checks the wallet (`requireSigned`, `isWallet`), except for a move signed by the account's active authority (`activeAuthorityOf`), whose signature the registry checks itself. An account with no creator ID yet signs its first acceptance itself. While the account is frozen or a replacement of its root is pending, none of these verify (CUR-19). An acceptance the account recorded before does not count in that time: no item that names it as a party starts. The record stays and counts again afterwards. No function withdraws a recorded acceptance.
- Every work takes the economics in force at its start (`IEconomicsResolver.newWorkTerms`): the seller (the split wallet of the item's payees), the network's fee recipient and share, the royalty receiver and the rate. No party signs the rate.

### The package item

### Per-work primary network share

When a new item specifies an explicit primary network share, `sale.params` carries the tagged envelope defined by [ADR 0011](../adr/0011-per-work-primary-network-share.md): `abi.encode(bytes32(keccak256("6529STREAM_PRIMARY_TERMS_V1")), uint32 primaryNetworkShare, bytes adapterParams)`. The item hash and package root therefore bind the share together with the adapter parameters. Without the exact first-word tag, parameters remain legacy adapter data and keep existing validation; old signatures remain verifiable. Curated items use a share from 25,000 through 100,000. Independent items use a share from 10,000 through 100,000. The creator's Independent consent must bind the same item and share. Previews must display the decoded primary share before approval or signature.


Every field of `PackageItem` enters the item hash, so voters approve and parties sign exactly these values.

| Field | Meaning | Checked |
| --- | --- | --- |
| `kind` | `ORIGINAL` or `EDITION_MASTER` (a 1/1 that anchors one edition). | An original has empty edition terms; a master's pass `EditionRules.isValid`. |
| `collectionId` | A 6529 Stream collection. | Stream `mint`: the collection exists. |
| `contentHash` | SHA-256 of the primary media; the uniqueness key. | Nonzero; no live token holds it. `StreamWorkFacts6529.open`: equals the primary file's SHA-256. |
| `mediaHash` | Hash over every media file (file ID, SHA-256, role), primary first. | `StreamWorkFacts6529.open`. |
| `recordFileId` | Content-store file of the JSON record; replaceable until finalize. | At `setRecord` and `finalize`. |
| `parties` | 1 to 16 `(account, role)` entries, lead `ARTIST` first. | CUR-6. |
| `payees` | The payee list of the creator portion. | CUR-8. |
| `license` | SPDX ID and the content-store file of the full text. | `SpdxId`; CC0 names the deployment's CC0 text. |
| `seedPolicy`, `seed` | `NONE`, `ARTIST` (nonzero seed) or `VRF` ([entropy](entropy.md)). | CUR-9; `VRF` needs a delivered seed. |
| `sale` | `SaleTerms`: how the work is first sold. | A nonzero sale kind; the currency is `CURRENCY_ETH` or `CURRENCY_DEFAULT`. |
| `edition` | `EditionTerms` of a master's edition. | `EditionRules.isValid`. |

Payee order is strictly increasing `(artistId, account)`. The lead creator is paid only through its account (a creator-resolved payee), never as a fixed payee, so a freeze holds its payout.

### EIP-712 messages

Each signing contract uses the domain `(name, "1", chainid, itself)`.

| Message | Domain | Signed by | Replay protection |
| --- | --- | --- | --- |
| `PackageApproval(bytes32 packageRoot,bytes32 evidenceHash,uint256 signerEpoch)` | `6529 Stream Curation Verifier` | a curation signer | a root registers once; the signer epoch |
| `PackageAcceptance(bytes32 packageRoot,address account,bytes32 profileId,bytes32 profileDocHash,uint64 deadline)` | `6529 Stream Package Registry` | the account, or any wallet of it once it has a creator ID | once per `(root, account)`; a deadline |
| `MoveToStream(bytes32 packageRoot,bytes32 itemHash,uint256 nonce,uint64 deadline)` | `6529 Stream Package Registry` | any wallet of the lead creator's account | a per-creator nonce; a deadline |

The verifier accepts only canonical `abi.encode(address signer, bytes signature)` attestations and returns false on anything else. Signatures go through [`SignatureVerifier`](../../src/libraries/SignatureVerifier.sol) (low-s ECDSA, ERC-2098, ERC-1271, EIP-7702).

`signerEpoch(signer)` changes when the signer's role is revoked and granted again, and on every disable and enable of the signer. An approval made before any of these never registers a root again. A root already registered stays live until the network revokes it or kills its signer's approvals (CUR-16, CUR-23), or until a policy this one replaced reports it as revoked (CUR-25). A change of the signer's execution delay keeps the epoch: the signer is inactive while the delay is nonzero, and its earlier approvals count again once the delay is back to zero.

Move nonces are a bitmap for each creator, 255 nonces to a word. Any unused nonce is valid. A creator's first 255 nonces share a storage word that the acceptance creating the creator's identity already wrote. A tool that uses each creator's nonces in order from 0 therefore updates that word for the creator's first 255 starts.

<a id="trust-obligations-of-the-curation-signer"></a>

### What the curation signer's tooling checks

The signer's tooling checks four things before it attests, because the package registry checks none of them at registration or at `authorize`:

- every declared SHA-256 against the decoded bytes, including the content hash;
- a simulation of `StreamWorkFacts6529.open` for every item, because `authorize` cannot run the media checks of `open`: the request carries only the media commitment. An item whose media commitments are wrong mints through a direct `EnglishAuction.start`, and its record never opens. A start through `SaleStarter`, which opens the record in the same transaction, reverts whole;
- strict Base64, as `ContentStore.attestBase64` checks it;
- the conservation floor, when the wave's policy runs it ([DCL-5](declarations-and-conventions.md#the-conservation-floor)). The signer publishes each item's result as `floor-result.v1` in the curation evidence (DCL-33).

Before the media of a VRF work is revised, the network revokes the old root: a new content hash draws a new seed.

## Flows

1. A curation signer signs `PackageApproval`; anyone calls `registerPackage(root, evidenceHash, attestation)`. A `CURATOR` holder publishes the matching `CURATION_EVIDENCE` statement.
2. Each party signs a `PackageAcceptance`, and anyone relays it to `acceptPackage`. The first acceptance by an account with no identity creates the creator's identity in the accounts module.
3. The lead creator signs `MoveToStream`. A sale contract that is an active minter of Stream calls `authorize(stream, abi.encode(StreamMintRequest))`. The policy checks the root, the proof, the item rules, the acceptances, the move (spending its nonce), the content rules and a VRF seed, then answers the mint facts and terms. The sale contract mints.
4. The network revokes a root (`revokePackage`), disables a signer in the verifier (`disableSigner`), and stops every root registered so far on a signer's approval (`killSignerApprovals`). None of the three changes a minted work.
5. After an upheld dispute, once the sale contract has burned the token ([disputes](disputes-and-statements.md)), the network calls `releaseContent(stream, tokenId, contentHash, beneficiary)`. The call reserves the content for items led by the beneficiary and bars the burned item. A later release of the same burned token replaces the beneficiary.

| Action | Caller | Role delay at genesis |
| --- | --- | --- |
| `registerPackage`, `acceptPackage` | anyone | none |
| `revokeMove` | a wallet of the creator's account | none |
| `revokePackage`, `killSignerApprovals`, `disableSigner` | the network | none |
| `releaseContent` | the network (`PARAMETER_SETTER`) | 24 hours |
| `enableSigner`, `setVerifier`, `setEntropyModule` | the network (`SUCCESSOR_SETTER`) | 7 days |

The delays are those of [`config/genesis.core.example.json`](../../config/genesis.core.example.json). The generated [role matrix](../audit/roles.md) lists every governed function.

### Replacing the mint policy

A `PackageRegistry` deployed with a `previous` policy asks that policy, through `isRevoked`, whether it revoked a root (CUR-25). `isRevoked` is true for a root that was revoked, revoked in advance, registered on the approval of a signer whose approvals were killed since, or revoked in a policy further back. The new policy never registers such a root and never treats it as live, whenever the revocation was made. It lets a root through only when the replaced policy answers exactly one zero word for it, so a replaced policy that gives no such answer leaves every root refused (CUR-26). A root that was never revoked registers again in the new policy with the attestation it has, as long as the verifier still accepts that attestation. An approval counts for one verifier and one signer epoch.

### Preview before signing

`preview(token, request)` is the check to run on an item before anyone signs (CUR-27). It runs the item checks of `authorize` and returns the same errors. It runs none of the other checks: an approved root, a proof, the acceptances, the move, a delivered seed, and the content rules. The content rules (`ContentUsed` for content a live token already holds, `ContentReserved` for content reserved after a burn) depend on what was minted, which the item does not say.

A party that has not accepted the root counts as the creator it would be accepted as: its creator ID, or its address as a number while it has none. `preview` therefore answers before the lead's first acceptance. When the lead has an identity, the creator it answers is the lead's active authority now, which after a recovery differs from the lead's listed address. While the lead has none, the creator is the lead's own address.

## Rules and invariants

| ID | Rule | Enforced in | Tested by |
| --- | --- | --- | --- |
| CUR-1 | Only an item of an `APPROVED` root, placed by a proof of at most 32 nodes, can be authorized. | `PackageRegistry.authorize` | `test_revokePackage_blocksUnconsumedItems`, `test_consume_revertsItemNotInPackage`, `test_consume_proofLengthCap`, `testFuzz_merkle_proofs` |
| CUR-2 | A root registers at most once; a revoked root, including one revoked in advance, never registers. A root stopped by `killSignerApprovals` does not register again either (LIM-GV-38). | `PackageRegistry.registerPackage`, `revokePackage` | `test_registerPackage_onceOnly`, `test_registerPackage_aRootOfAKilledSignerDoesNotRegisterAgain`, `test_revokePackage_inAdvance`, `test_revokePackage_revertsOnlyWhenRevoked` |
| CUR-3 | Registration needs the current verifier with its pinned code hash, the verifier's approval, and a nonzero evidence hash. Anyone can submit. | `PackageRegistry.registerPackage` | `test_registerPackage_permissionless`, `test_registerPackage_revertsNotApproved`, `test_registerPackage_revertsZeroEvidence`, `test_registerPackage_refusesAVerifierWhoseCodeChanged` |
| CUR-4 | An approval counts only from a signer that holds `CURATION_SIGNER` with no execution delay, is not disabled, and signed over its current epoch, in this verifier's domain on this chain. | `Eip712CurationVerifier.isApproved`, `isSignerActive`, `signerEpoch` | `test_isApproved_onlyAtTheCurrentEpoch`, `test_isApproved_reEnablingDoesNotReviveOlderApprovals`, `test_isApproved_regrantingDoesNotReviveOlderApprovals`, `test_isApproved_anApprovalSignedWhileDisabledCannotNameTheNextEpoch`, `test_isApproved_signerWithExecutionDelayDoesNotCount`, `test_isApproved_rejectsWrongChain`, `testFuzz_isApproved_onlyActiveSignersCount` |
| CUR-5 | The verifier accepts only the canonical attestation encoding and never reverts on a malformed one. | `Eip712CurationVerifier._decode` | `test_isApproved_rejectsNonCanonicalEncodings`, `test_isApproved_malformedAttestationsReturnFalse`, `testFuzz_isApproved_neverRevertsOnGarbage` |
| CUR-6 | An authorized item has 1 to 16 parties, the first an `ARTIST`. Every party accepted the root, and the parties are distinct creators. | `PackageRegistry._checkParties` | `test_consume_revertsMissingCollaboratorAcceptance`, `test_invalidItem_parties`, `test_invalidItem_sameArtistUnderTwoAccounts`, `test_invalidItem_tooManyParties` |
| CUR-7 | An acceptance is unexpired and signed by the account (no identity yet) or any wallet of its account. The first for a `(root, account)` must match the identity's profile, or it creates the identity. A repeat is a no-op. | `PackageRegistry.acceptPackage` | `test_acceptPackage_createsIdentity`, `test_acceptPackage_replayIsNoop`, `test_acceptPackage_afterRecoverySignedByNewAuthority`, `test_acceptPackage_revertsProfileMismatch`, `test_acceptPackage_relayOrderPicksProfile`, `test_acceptPackage_revertsExpired` |
| CUR-8 | The payee list is canonical, nonempty, no longer than the party list, pays only parties, never names the lead creator's account as a fixed payee, and sums to 100,000. | `PackageRegistry._checkParties` | `test_invalidItem_payees`, `test_invalidItem_duplicatePayee`, `test_validItem_partyPaidBothWays`, `test_invalidItem_leadPaidAsAFixedPayee` |
| CUR-9 | An authorized item has a nonzero content hash and a seed that is nonzero under `ARTIST`, zero otherwise. Its edition terms are empty if `ORIGINAL` and pass `EditionRules.isValid` if `EDITION_MASTER`. An unknown kind, seed policy or party role is refused. | `PackageRegistry._checkItem`, `_checkTerms`, `_checkParties` | `test_invalidItem_seedPolicy`, `test_invalidItem_valuesTodaysEnumsDoNotName`, `test_invalidItem_zeroContentHash`, `test_invalidItem_originalWithEditionTerms`, `test_invalidItem_masterEditionTerms`, `test_invalidItem_masterEditionTermsSharedRule` |
| CUR-10 | A move is signed by a wallet of the lead's account over this registry's `MoveToStream` digest for this item, unexpired, on an unused nonce; the nonce is spent whatever the signature encoding. | `PackageRegistry._useMove`, `_spendMoveNonce` | `test_move_revertsExpired`, `test_move_revertsWrongSigner`, `test_move_revertsWrongChain`, `test_move_bindsItem`, `test_move_signedByCurrentAuthorityAfterRecovery`, `test_move_nonceSpentWhateverTheSignatureForm`, `test_Move_AnyWalletOfTheLeadAccount` |
| CUR-11 | Only a wallet of the creator's account revokes its unused move nonces; a used or revoked nonce reverts. A revocation changes no other nonce of any creator. It also sets bit 255 of the word, which is no nonce. | `PackageRegistry.revokeMove` | `test_revokeMove_beforeUse`, `test_revokeMove_onlyCurrentAuthority`, `test_revokeMove_revertsWhenUsedOrRevoked`, `testFuzz_revokeMove_bitmapIsolation` |
| CUR-12 | An item mints at most once, through any root; Stream holds at most one live token per content hash. | `PackageRegistry.authorize`, `Stream6529.mint` | `test_consume_revertsDoubleConsume`, `test_consume_itemIsSingleUseAcrossPackages`, `invariant_itemConsumedAtMostOnce` |
| CUR-13 | Retired. The registry records no edition claims. The ID is not reused. | none | none |
| CUR-14 | A release is the network's, needs the token `tokenOfContent` names to be burned and a registered beneficiary, reserves the content for items led by that creator, and bars the burned item. | `PackageRegistry.releaseContent` | `test_releaseContent_onlyTheNetwork`, `test_releaseContent_refusesAnythingButABurnedTokensOwnContent`, `test_releaseContent_recordsTheReleaseAndBarsTheItem`, `test_releasedContent_mintsOnlyForTheBeneficiary`, `test_Dispute_ReleasedContentIsReservedForTheNamedArtist` |
| CUR-15 | Only an active minter of the bound Stream (`IModules(token).isMinter`) calls `authorize`. | `PackageRegistry.authorize` | `test_unboundRegistryRefusesEveryone` |
| CUR-16 | Revocation is the network's (no delay), final and per root. | `PackageRegistry.revokePackage`; genesis role map | `test_revokePackage_onlyNetwork`, `test_revokePackage_isPerRoot` |
| CUR-17 | Disabling a signer is the network's (no delay), possible in advance, and stops only future registrations; re-enabling is `SUCCESSOR_SETTER` (7 days). | `Eip712CurationVerifier.disableSigner`, `enableSigner` | `test_disableSigner_immediateAndOneWay`, `test_disableSigner_inAdvance`, `test_disableSigner_survivesRoleRegrant`, `test_enableSigner_sevenDayClass`, `test_registerPackage_revertsAfterSignerDisabled`, `test_disabledSigner_registeredRootsStayUsable` |
| CUR-18 | A verifier swap is compare-and-set, pins the code hash, never installs the current or a retired verifier, and leaves registered approvals intact. | `PackageRegistry.setVerifier` | `test_setVerifier`, `test_setVerifier_compareAndSet`, `test_setVerifier_refusesARetiredVerifier`, `test_setVerifier_keepsRegisteredApprovals`, `test_setVerifier_onlySuccessorSetter` |
| CUR-19 | While the account is frozen or its root is being replaced, its acceptances and moves do not verify and it cannot revoke moves. Its recorded acceptance does not count: `authorize` refuses an item naming it after the lead (`PartyNotAccepted`). | `PackageRegistry.acceptPackage`, `_useMove`, `revokeMove` (through the accounts module), `_checkParties`, `_requireActive` | `test_Move_RefusedWhileTheAccountIsFrozen`, `test_Acceptance_DoesNotCountWhileThePartysAccountIsFrozen`, `test_Acceptance_OfAnyLaterPartyDoesNotCountWhileItIsFrozen`, `test_Preview_AnswersWhileAPartysAccountIsFrozen`, `test_Accounts_ALaterPartyIsAskedOfTheNewModule`, `test_Identity_AFrozenPartysRecordedAcceptanceDoesNotCount`, `test_Identity_APartyBeingReplacedHoldsTheStartUntilTheChangeIsMade` |
| CUR-20 | Item hashes, leaves, media hashes and typehashes match independently computed golden vectors and do not depend on the chain. | `StreamHashing`, `Typehashes` | `test_itemHash_golden`, `test_mediaHash_golden`, `testFuzz_itemHash_independentOfChain`, `test_threeItemPackage_proofs`, `test_domainConstants`, `test_signedPayloadTypehashes`, `test_golden_typehashes`, `test_golden_digests`, `testFuzz_consume_itemHashMatchesStreamHashing` |
| CUR-21 | Governed functions are non-payable. | `PackageRegistry`, `Eip712CurationVerifier` | `test_governedFunctionsAreNonPayable` |
| CUR-22 | A transaction that calls the worst case of `authorize` and nothing else costs under 1,048,576 gas, one sixteenth of Fusaka's per-transaction cap of 16,777,216 gas (EIP-7825). The case and the measurement are under [Parameters and limits](#parameters-and-limits). | `PackageRegistry.authorize` | `test_txCap_consumeWorstCase` |
| CUR-23 | `killSignerApprovals` (the network, no delay) stops every package registered before the call on that signer's approval. Their unminted items do not mint, open an edition sale or accept parties. Other signers' packages, later packages and minted works are untouched. | `PackageRegistry.killSignerApprovals`, `_isLiveRoot` | `test_KillSignerApprovals_StopsPackagesRegisteredBefore`, `test_KillSignerApprovals_LeavesMintedItems` |
| CUR-24 | `isApprovedItem(root, itemHash, proof)` is true only for a live package (approved, not revoked, signer not killed since, not reported as revoked by a replaced policy) that contains the item under a proof of at most 32 nodes. | `PackageRegistry.isApprovedItem` | `test_IsApprovedItem`, `test_successor_aLaterRevocationInThePredecessorStopsARootRegisteredHere` |
| CUR-25 | A policy deployed with `previous` never registers, and never treats as live, a root the replaced policy reports as revoked (`isRevoked`), whenever the revocation was made. The new policy's revocations do not reach the replaced policy. | `PackageRegistry.registerPackage`, `_isLiveRoot`, `isRevoked`, `packageOf` | `test_successor_refusesARootRevokedInThePredecessor`, `test_successor_refusesARootRevokedInAdvanceInThePredecessor`, `test_successor_refusesTheRootsOfAKilledSigner`, `test_successor_aLaterRevocationInThePredecessorStopsARootRegisteredHere`, `test_successor_registersARootThePredecessorNeverRevoked`, `test_successor_itsOwnRevocationsDoNotReachThePredecessor`, `test_successor_aThirdPolicyRefusesWhatEitherBeforeItRevoked`, `test_successor_theFirstPolicyReplacesNone`, `test_MintPolicySuccessor_*`, `test_ModuleSwap_TheMintPolicyComesOnlyFromTheNewRegistry` |
| CUR-26 | The replaced policy must declare `IRevokedRoots`. Only its answer of one zero word lets a root through. A revert, no data, the wrong size or another word refuses the root asked about. A read that runs short of gas reverts. | `PackageRegistry` constructor, `_revokedBefore` | `test_successor_thePredecessorMustDeclareRevokedRoots`, `test_successor_aPredecessorThatDoesNotAnswerNoRefusesEveryRoot`, `test_GasRule_AReadOfTheReplacedPolicyNeverAnswersForGas` |
| CUR-27 | `preview(token, request)` runs every item check of `authorize` (CUR-8, CUR-9, and the distinct parties and roles of CUR-6) with the same errors, runs none of the other checks, answers before the lead's first acceptance, and consumes nothing. | `PackageRegistry.preview`, `_checkParties` | `test_preview_beforeAnyAcceptance`, `test_preview_resolvesAKnownPartysArtistId`, `test_invalidItem_payees`, `test_invalidItem_leadPaidAsAFixedPayee`, `test_invalidItem_parties`, `test_preview_quotesWithoutConsuming` |
| CUR-28 | A tagged primary network share is part of the item hash, so changing it requires fresh item approval and collaborator consent; the lead move and package root bind the same item bytes. | `PackageRegistry.preview`, `StreamHashing.itemHash` | `test_alteringSignedShareNeedsFreshApprovalAndConsent`, `test_signedFullNetworkShareKeepsContractRoyaltyShare`, `test_signedFullNetworkShareLeavesRoyaltyTermsUnchanged`, `test_explicitShareBelowCuratedMinimumIsRefused`, `test_signedPrimaryShareRequiresRecipientEvenWhenRoyaltyShareIsZero` |

CUR-19. `authorize` asks the accounts module about every party after the lead (`activeAuthorityOf`). A party whose account is frozen, or whose root is being replaced, stops the start with `PartyNotAccepted`, whatever it accepted before. The lead is not asked this way: its move does not verify. The record of the acceptance stays, and the item starts once the freeze or the replacement is over. `preview` does not ask.

## Events

Signatures and topic0 are under [PackageRegistry](../integrators/events-and-indexing.md#packageregistry). A move nonce spent by `authorize` emits nothing of its own, and a repeat acceptance emits no `PackageAccepted`: read `isMoveNonceUsed` and `acceptedAs`.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| A curation signer key is compromised. | It can attest new roots. | `disableSigner` and `killSignerApprovals` together; grant the role to a fresh key. Works of a stopped root that are still wanted are approved again as a different root (LIM-GV-38). |
| A root with a bad item is approved. | Its items can start. | Revoke that root and every other root listing the item; works already started go to the dispute path. |
| The verifier's code no longer has the pinned hash. | `registerPackage` reverts; registered roots keep working. | `setVerifier` to a reviewed verifier (7 days). |
| a creator pre-signed acceptances of several roots with different profile fields. | The first relayed sets the new identity's profile. A first acceptance of another root with other fields reverts (`ProfileMismatch`). | The creator re-signs with the recorded profile. |
| An unwanted move signature exists. | Anyone holding it can start the work before its deadline. | `revokeMove`, or let the deadline pass. |
| A party's account is frozen, or its root is being replaced. | No item that names the party starts, whatever the party accepted before (CUR-19). | The item starts once the freeze ends or is lifted, or once the replacement is made, withdrawn or lapsed. |
| An item's media commitments do not match the content store. | A start through `SaleStarter` reverts. A direct `EnglishAuction.start` mints the work, and its record never opens. | None on chain; the signer's `StreamWorkFacts6529.open` simulation is the control. |
| A copier's work is minted from another creator's content. | During the auction an upheld dispute burns it; after the sale, a statement only. | `releaseContent` reserves the content for the rightful creator. |
| A release names a creator with no identity. | `releaseContent` reverts with `UnknownArtist`. | The rightful creator registers first, by a first acceptance. |
| The mint policy is replaced. | The new policy decides future mints. It refuses every root the replaced policy revoked (CUR-25); approvals, acceptances, moves, releases and barred items are its own. | Roots still wanted are registered again with the attestations they have, parties accept and sign again, and the network makes again the releases it needs ([Replacing a module](../operations/replacing-modules.md#mint-policy-packageregistry); LIM-GV-32). |

## Parameters and limits

| Parameter | Value | Source |
| --- | --- | --- |
| Parties (and payees) per item | 1 to 16 | `Limits.MAX_PARTIES` |
| Merkle proof nodes | at most 32 | `Limits.MAX_PROOF_DEPTH` |
| Share denominator | 100,000 | `Splits.DENOMINATOR` |
| Move nonces per bitmap word | 255 | `PackageRegistry.NONCES_PER_WORD` |
| EIP-712 domain version | `"1"` | `Typehashes.DOMAIN_VERSION` |

The worst case of `authorize` that CUR-22 bounds is an item with 16 parties, 16 creator-resolved payees and a 32-node proof, whose lead's authority is an ERC-1271 wallet. The test calls `authorize` alone, as an active minter, against stub economics. It measures execution on Foundry's `prague` EVM, which does not enforce the cap, and adds the intrinsic and calldata gas. It does not measure a whole auction start.

## References

- Code: [`src/curation/README.md`](../../src/curation/README.md).
- ADRs: [ADR 0001 §3](../adr/0001-v1-scope.md#3-curation-and-approved-packages), [ADR 0003](../adr/0003-build-time-decisions.md#package-format-and-curation-amends-adr-0001-3), [ADR 0010](../adr/0010-plain-permanent-core.md).
- Tests: [`test/curation/`](../../test/curation/); how to run them: [testing](../testing/README.md).
- Related: [stream and auctions](stream-and-auctions.md), [editions and sales](editions-and-sales.md), [identity and recovery](identity-and-recovery.md), [disputes and statements](disputes-and-statements.md), [entropy](entropy.md).
