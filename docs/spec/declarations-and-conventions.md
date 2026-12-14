# Declarations and conventions

Tooling, front ends, venues and indexers follow a set of conventions built on the deployed
contracts. **No contract enforces a convention**: the contracts enforce only the contract rules a
convention cites, and they accept a document that breaks a convention. Readers apply the `DCL`
rules themselves (LIM-CNT-13). The conventions are:

- a declarations document each work can carry;
- a conservation floor the curation signer checks;
- statement kinds for proposed content changes, catalogue entries, citations and custody
  attestations;
- an off-chain control proof;
- a fact sheet for each work.

> The contracts have not been audited ([project status](../../README.md#status)).

The work powers are read through `IWorkPowers`, which the `RECORDS` module `WorkRules` implements
([ADR 0006](../adr/0006-work-powers-and-conventions.md)). The conventions differ from ADR 0006 in
two ways: they have no grade, and the fact sheet stands in place of the promise card.

## Contracts

| Contract | What the conventions use |
| --- | --- |
| [`StatementLog`](../../src/records/StatementLog.sol) | Every convention statement (`append`, `appendSigned`, `appendPlatform`); `chainOf`, `latestDisputeOutcome`, `artistResolver` |
| [`StatementKinds`](../../src/interfaces/types/StatementKinds.sol) | The convention kind labels ([registry](disputes-and-statements.md#statement-kind-registry)) |
| [`StreamWorkFacts6529`](../../src/core/StreamWorkFacts6529.sol) | `factsOf` (media, record, license, finalized, on-chain complete, pinned renderer, locks); `RecordOpened` |
| [`WorkRules`](../../src/records/WorkRules.sol), [`WorkDelivery`](../../src/stream/WorkDelivery.sol) | `renouncedPowers` (`IWorkPowers`, DCL-8); the delivery module's locators for each file |
| [`ContentStore`](../../src/content/ContentStore.sol) | `fileInfo`, `read`, `isComplete`, `sha256Of` |
| [`DependencyRegistry`](../../src/content/DependencyRegistry.sol) | `resolve` (a declared dependency's file, and whether it is deprecated) |
| [`Stream6529`](../../src/core/Stream6529.sol) | `ownerOf`, `workOf`, `rendererOf`, `tokenOfContent`; `WorkMinted` (content hash, package root) and `PrimarySale` (price) |
| `Accounts` ([`IArtistRegistry`](../../src/interfaces/IArtistRegistry.sol)), [`ConsolidationAdapter`](../../src/identity/ConsolidationAdapter.sol) | The profile document hash, the account's root, pending changes, the consolidation source |
| [`EnglishAuction`](../../src/sales/EnglishAuction.sol), [`UniformEditionAuction`](../../src/sales/UniformEditionAuction.sol) | `pendingDelivery`; `saleIdOf`, `clearing` (primary prices) |

The JSON Schemas (Draft 2020-12) are in [`schemas/`](schemas/), with an example of each document in
[`schemas/examples/`](schemas/examples/). [`tools/conventions/`](../../tools/conventions/README.md)
implements the rules in Python (standard library only) for front ends, venues and the signer to
copy or test against. Where the tools and the `DCL` rules differ, the rules are the authority.

## Contract behavior the conventions rely on

- A kind is any nonzero `bytes32`; only `DISPUTE_OUTCOME`, `CURATION_EVIDENCE` and
  `GOVERNANCE_MANIFEST` are reserved (DSP-4). Readers enforce each convention kind's writer.
- ARTIST is any wallet of the lead artist's account (ID-11). The resolver answers for a token
  that answers `IStream.workOf`, which covers 6529 Stream and Independent Stream tokens, and for an
  edition through its master. No ARTIST statement can be about an item before mint or about the
  artist subject.
- OWNER is the ERC-721 owner, else any ERC-1155 holder, read when the entry is appended.
- A statement carries a hash and one locator (a URI of at most 8,192 bytes, or a content-store
  file ID). The log never reads the document.
- The renderer uses only the PRIMARY file, the first PREVIEW image and the license text; no other
  AUXILIARY file reaches `tokenURI`.
- The item's media hash commits the media list (a file ID, a SHA-256 and a role for each entry),
  and the signer attests it. `StreamWorkFacts6529.open` opens only that list, and nothing changes
  it afterwards. No contract recomputes a declared SHA-256, so the signer checks it.

## Document format

**DCL-1.** Every convention document is UTF-8 JSON in RFC 8785 canonical form with a `v` member.
A statement document also has a `subject` naming the statement's chain ID, token and token ID. A
document is at most 65,536 bytes, and a `uint256` member is a decimal string of at most
2<sup>256</sup> − 1. The statement that carries a document sets four fields:

- `kind` is the label hash;
- `schema` is `keccak256` of the schema's `$id` (`urn:6529-stream:schema:<name>:v1`);
- `content` is the SHA-256 (algorithm 2) of the document;
- the locator is an `ar://` or `ipfs://` address, or a complete content-store file.

**DCL-2.** A reader counts a convention statement only after five checks:

1. it rebuilds the subject's chain from `StatementAppended` and proves it against `chainOf`;
2. it keys the subject on the official address;
3. it checks the kind's role, and for ARTIST that the resolver is one the deployment installed;
4. it fetches the document and checks its hash, canonical form, schema and `subject`;
5. it follows `supersedes` only within the same subject, kind and role.

## The declarations document

**DCL-3.** A work's declarations document is the one AUXILIARY media file with MIME type
`application/vnd.6529-stream.declarations+json`, stored `Identity` in one chunk (at most 24,575
bytes), following [`declarations.v1`](schemas/declarations.v1.schema.json) with `contentHash`
equal to the work's. A work with two such files has `ambiguous` declarations. The media hash
fixes the file from approval. Its sections are all optional: `conservation` (DCL-4, DCL-5),
`custodians` and `citations` (DCL-6, DCL-18, DCL-21, DCL-22), `timeCapsule` (DCL-7) and
`livingWork` (DCL-9). There is an example for a
[still image](schemas/examples/declarations.json), a
[generative work](schemas/examples/declarations-generative.json) and a
[time capsule](schemas/examples/declarations-time-capsule.json).

### The conservation floor

**DCL-4.** The floor is the minimum set of preservation facts a work states. The artist can waive
each one with a reason. The floor check refuses a waiver unless the wave's policy lists that fact
as waivable.

| Fact | Content | Applies to |
| --- | --- | --- |
| `storage` | For every media file but the declarations: file ID, SHA-256, and at least two storage receipts of distinct network or provider, each saying whether it holds the `stored` stream or the `decoded` media | every work |
| `format` | MIME type; width and height for images and video; duration for time-based media | every work |
| `license` | License identifier and SHA-256 of its full text | every work |
| `generative` | Renderer address and code hash, dependencies (name, version, file ID), seed policy, runtime | a work whose primary file is a script type, whose record lists dependencies, or whose seed policy is not `NONE` |
| `display` | Display instructions (required unless waived); optionally aspect ratio, background, looping, sound and interaction | every work |

**DCL-5.** Approval rules are wave policy, and no contract holds them
([ADR 0001 §3](../adr/0001-v1-scope.md#3-curation-and-approved-packages)). When a wave runs the
check, the signer's tooling does the following before it attests:

1. It refuses two declarations files. When there is none, it refuses the item if the policy sets
   `requiresDeclarations`.
2. It requires the file to be `Identity`, at most 24,575 bytes, complete, canonical and
   schema-valid, to hash to its media entry's SHA-256, and to name the content hash.
3. It refuses a missing fact that applies to the work, and a waiver the policy does not list as
   waivable. It checks each unwaived fact:
   - `storage`: that the fact names exactly the media files other than the declarations, each
     with at least two receipts of distinct network or provider. It checks a `stored` copy by its
     bytes against the committed chunk hashes, and a `decoded` copy by its SHA-256. Each file's
     declared SHA-256 must be tied to its chunks at least once;
   - `format`: the MIME types against `fileInfo`, the width and height of an image or a video
     against the dimensions measured by decoding the file, and that time-based media gives a
     duration;
   - `license`: the license key and the text hash;
   - `generative`: the renderer and its code hash, the seed policy, and each dependency, resolved
     by its `bytes32` label through `DependencyRegistry.resolve` and compared in the record's
     order. It refuses a dependency that does not resolve, that resolves to another file or that
     is deprecated. A work counts as generative by its script MIME type, non-empty record
     dependencies or its seed policy (DCL-4);
   - `display`: that the instructions are present.
4. It refuses a time capsule that is outside policy or whose ciphertext is not an AUXILIARY media
   file.
5. It requires custodians that are distinct by address and object, with no zero address, and
   well-formed citations (DCL-18).

`check_floor` in [`tools/conventions/`](../../tools/conventions/README.md) implements these steps
as a function that makes no network or chain call.

**DCL-33.** When it runs the check, the signer publishes the result of each item that passes as a
[`floor-result.v1`](schemas/floor-result.v1.schema.json) object in the `conservationFloor` member
of its `CURATION_EVIDENCE` document about the package root. A fact sheet uses the result only
when the work's declarations are valid or absent, and the result is valid, names the work's item
hash and names the declarations file the sheet found. Otherwise the sheet shows every fact as
`unmet`. A sheet generator applies the same test to a result the reader recomputed. The reader
names the item when it runs the check, and the generator does not assume that the result is about
the work.

### Custodians, citations, time capsules, work powers and living works

- **DCL-6.** Birth custodians and citations are the artist's approved claims.
- **DCL-7.** Nothing on chain decrypts a time capsule or checks its date. Its ciphertext is an
  AUXILIARY media file. A time capsule is outside the v1 curation policy: the floor check refuses
  one unless the wave's policy sets `allowsTimeCapsule`.
- **DCL-8.** The work powers, in bit order, are `ROYALTY_RATE` (bit 0, stops
  `WorkRules.setRoyaltyRate`), `RELICENSE` (bit 1, stops `WorkRules.relicense`) and
  `RENDERER_REPIN` (bit 2, stops `WorkRules.repinRenderer`; renounceable only once the work is
  finalized).
  `IWorkPowers.renouncedPowers(token, tokenId)` reports which are renounced. When the `RECORDS`
  module does not report the powers, a reader shows them as not available.
- **DCL-9.** A living work's change emits no ERC-4906 event. Readers re-render at
  `suggestedRefreshSeconds` or date their cached image.

## Proposed content change (1/1 only)

The artist of a 1/1 can offer new content for it, and the owner can accept it. An accepted change
alters only what a reader displays. It does not alter the token's media, content hash or
`tokenURI`.

- **DCL-10.** A `CONTENT_CHANGE_PROPOSAL` counts only as ARTIST about a 6529 Stream token
  ([schema](schemas/content-change-proposal.v1.schema.json)); a later proposal with
  `withdrawn: true` withdraws it.
- **DCL-11.** A `CONTENT_CHANGE_ACCEPTANCE` counts only as OWNER about the same token, naming an
  earlier valid, unwithdrawn, unexpired proposal by entry hash
  ([schema](schemas/content-change-acceptance.v1.schema.json)); `decision: "restore"` returns to
  the approved content.
- **DCL-12.** The latest valid acceptance decides the display, and withdrawing the accepted
  proposal undoes it. A reader checks the SHA-256 of the fetched bytes and keeps the approved
  content one action away.
- **DCL-13.** An acceptance survives a transfer, labeled by who accepted it.
- **DCL-14.** A burned token has no display; a dispute outcome is always shown.
- **DCL-15.** Editions never take a content change (every holder passes the OWNER check); a
  proposal whose bytes were minted as another work (`Stream6529.tokenOfContent`) is flagged.

## Catalogue and citations

- **DCL-16.** A `CATALOGUE_ENTRY` counts only as ARTIST about a 6529 Stream token. The latest
  entry for a work wins. Two works of one artist that share a `catalogueNumber` are both flagged.
- **DCL-17.** The artist-wide catalogue ([`catalogue.v1`](schemas/catalogue.v1.schema.json)) is
  named by hash from the artist's profile document, which changes only through a staged identity
  change.
- **DCL-18.** A `CITATION` counts only as ARTIST about the citing work, when well formed
  (schema-valid, nonzero chain ID, not the work itself), and is the citing artist's claim.

## Custody attestations for a physical twin

**DCL-19.** A custodian signs EIP-712 typed data, domain `{name: "6529 Stream Custody Attestation",
version: "1", chainId}` with no verifying contract:

```text
CustodyAttestation(address token,uint256 tokenId,bytes32 objectId,uint8 status,uint64 asOf,address successor,bytes32 evidenceHash)
```

`status` is 1 HELD, 2 RELEASED (to `successor`), 3 MISSING or 4 DESTROYED. The type hash is
`0x3dc91787a59cbc3117d2a54785ad6b184b56a9699733e6713675770b4787fe15`. Public Anvil test account 0
signed the [example](schemas/examples/custody-attestation.json), whose digest is
`0x6baa5fab8796d1ba91748da78a4a9f20a2a4118c3b1914c7483f703a0b20ee13`.

- **DCL-20.** An attestation counts only when OWNER, ARTIST or PLATFORM posts it and the
  custodian's signature is valid (verified as `SignatureVerifier` does). It counts only for the
  work it names.
- **DCL-21.** The attestation with the latest `asOf` counts, and on a tie the later entry. A
  reader discards an attestation whose `asOf` is more than one hour after its entry's time. An
  attestation older than the custodian's `maxAttestationAgeDays` (365 days for an unnamed
  custodian) is stale. A named custodian with no attestation reads `NONE`.
- **DCL-22.** Only a named custodian, or the successor in a recognized custodian's latest RELEASED
  attestation, is recognized.

## Control proof

A venue checks that the person in front of it controls the wallet that holds a work, by an
off-chain challenge and response. Nothing is written on chain.

**DCL-23.** A control proof is EIP-712 typed data, domain
`{name: "6529 Stream Control Proof", version: "1", chainId}`:

```text
ControlProof(string venue,bytes32 nonce,uint64 issuedAt,uint64 expiresAt,uint256 chainId,address token,uint256 tokenId,address holder,address signer)
```

The type hash is `0x551abbed9e673b4462640aaa67f046692206a5f53883fb9c6187674681c102eb`. Public
Anvil test account 0 signed the [example](schemas/examples/control-proof.json), whose digest is
`0x30131e8926649b07f8edabe55dcc60473c397a998eee6a47a9fdd16c6317b7a7`.

- **DCL-24.** The verifier issues a fresh nonce valid for at most 10 minutes. On the response it
  takes these steps in order:
  1. it claims the stored challenge by nonce atomically, which spends the nonce;
  2. it requires the response to equal the challenge;
  3. it checks the time window, with a tolerance of 60 seconds of skew;
  4. it builds the digest with its own chain ID and verifies the signature;
  5. it reads ownership at a recent block: `ownerOf`, or `balanceOf` for an edition. While a sold
     1/1 awaits delivery, `EnglishAuction.pendingDelivery` names the recipient.
- **DCL-25.** A hot signer proves a cold holder only through the accounts module's consolidation
  source (`isConsolidated`: a live two-way consolidation, no minimum age).

<a id="fact-sheet"></a>

## Fact sheet

A fact sheet states what is recorded about one work and who can change what. A generator builds
it off chain from reads at one block, and it carries no warnings or scores
([`fact-sheet.v1`](schemas/fact-sheet.v1.schema.json), [example](schemas/examples/fact-sheet.json)).

- **DCL-26.** Every read is made at one block. The content hash and the package root come from
  `WorkMinted`, because no view returns them. The sheet states both in `work`. The root is zero
  for a work whose mint policy names no package, as on an Independent Stream token.
- **DCL-27.** Roles and delays come from the generated [role matrix](../audit/roles.md) and the
  deployment's events, never from a specification page. The generator drops a row that no longer
  applies:
  - a before-finalize row once the record is finalized, and an after-finalize row until then;
  - the record row once the record is finalized;
  - the license row under CC0;
  - the burn-and-release row once a sale outcome is recorded.

  It keeps the rows of a renounced power and marks them `until: "renounced"`.
- **DCL-28.** The sheet distinguishes these states:
  - the record: not open, open or finalized;
  - on-chain complete;
  - disputed, for the token or its item;
  - the sale outcome: NONE, SOLD, UNSOLD or RESCUED;
  - each power;
  - the declarations: absent, valid, invalid, ambiguous or unreadable;
  - each floor fact;
  - display changed;
  - custody: recognized, fresh or stale.

## Primary price history

**DCL-32.** A 1/1's primary price is only in the event log: `Stream6529.PrimarySale` and
`EnglishAuction.SaleSettled` ([AUC-8](stream-and-auctions.md#rules-and-invariants)). An edition's
primary price is `UniformEditionAuction.clearing(saleIdOf(editions, editionId))`, and
`AuctionCleared` logs it. An edition's ID is its master's token ID. Secondary sales are not
recorded.

## Rules and invariants

Every `DCL` rule is applied off chain, and none is a contract invariant, so the table names the
contract rules each one rests on in place of contract tests. The reference tools are tested by the
`test_*.py` files beside them in [`tools/conventions/`](../../tools/conventions/README.md).

| ID | Rule | Applied by | Supported on chain by |
| --- | --- | --- | --- |
| DCL-1 | Every convention document is canonical JSON with `v`, at most 65,536 bytes. A statement document also has `subject`. `schema` is the hash of the `$id` and `content` is SHA-256. A `uint256` string is at most 2<sup>256</sup> − 1. | Writers' tooling; readers | DSP-2 |
| DCL-2 | A convention statement counts only after chain proof, official subject, the kind's role, a resolver the deployment installed, hash, canonical form, schema and subject checks, and supersession within subject, kind and role. | Readers | DSP-1, DSP-7, DSP-10 |
| DCL-3 | The declarations document is the one AUXILIARY file of its MIME type, `Identity`, one chunk, matching the content hash, and complete in the content store when the signer attests; fixed from approval. | Signer's tooling; readers | WS-2, WS-6, WS-25 |
| DCL-4 | The floor's facts. The artist can waive each with a reason where the wave's policy lists it as waivable. Each storage receipt declares the form of the bytes it holds, and a stored copy reproduces the committed chunks. | Artists' tooling | none |
| DCL-5 | When a wave runs the check, the signer checks the floor before attesting, by the steps under [The conservation floor](#the-conservation-floor). It checks stored copies by their bytes and ties each file's declared SHA-256 to its chunks at least once (WS-30). | Curation signer | The evidence hash the package registry stores ([curation](curation.md#concepts)); DSP-4 |
| DCL-6 | Birth custodians and citations are the artist's approved claims. | Readers | WS-6 |
| DCL-7 | Nothing on chain enforces a time capsule. Its ciphertext is an AUXILIARY media file, and it is outside the v1 curation policy: the floor check refuses one unless the wave's policy sets `allowsTimeCapsule`. | Curation signer; readers | WS-6 |
| DCL-8 | The work powers are `ROYALTY_RATE`, `RELICENSE` and `RENDERER_REPIN`, in bit order; which are renounced comes from `IWorkPowers.renouncedPowers`. | Readers | WS-37, WS-38 |
| DCL-9 | A living work's change emits no refresh event; readers re-render or date their cache. | Readers | none |
| DCL-10 | A proposal counts only as ARTIST about a 6529 Stream token. | Readers | ID-11, DSP-7 |
| DCL-11 | An acceptance counts only as OWNER about the same token, citing an earlier valid proposal. | Readers | DSP-6 |
| DCL-12 | The latest valid acceptance decides the display; withdrawal undoes it; an acceptance does not change `tokenURI`. | Readers | WS-6 |
| DCL-13 | An acceptance survives a transfer, labeled by who accepted it. | Readers | none |
| DCL-14 | Burns and dispute outcomes prevail over the display. | Readers | DSP-12 |
| DCL-15 | Editions never take a content change; proposed bytes minted as another work are flagged. | Readers | DSP-11 subject rules; `tokenOfContent` |
| DCL-16 | A catalogue entry counts only as ARTIST; the latest per work wins; duplicate numbers within one artist's works are flagged. | Readers | ID-11 |
| DCL-17 | The artist-wide catalogue is named from the profile document. | Artists; readers | ID-5, ID-6, ID-11 |
| DCL-18 | A citation counts only as ARTIST about the citing work, only when well formed (schema-valid, nonzero chain ID, not the work itself), and is shown as the citing artist's claim. | Readers | ID-11 |
| DCL-19 | Custody attestations are the typed data above. | Custodians' tooling | none |
| DCL-20 | A custody attestation counts as posted by OWNER, ARTIST or PLATFORM, only with a valid custodian signature, and only for the work it names. | Readers | DSP-3, DSP-6 |
| DCL-21 | The latest `asOf` counts, and the later entry on a tie. A future-dated attestation is discarded, and one older than the allowed age is stale. A named custodian with no attestation is `NONE`. | Readers | none |
| DCL-22 | Only a named custodian, or the successor in a recognized custodian's latest attestation when it is RELEASED, is recognized. | Readers | WS-6 |
| DCL-23 | Control proofs are the typed data above, in the domain of the token's chain. | Venues; wallets | none |
| DCL-24 | The verifier first claims the issued challenge atomically, spending the nonce; the response must equal it; the verifier builds the digest with its own chain ID and checks the time window, the signature and ownership at a recent block. | Venues | none |
| DCL-25 | A hot signer proves a cold holder only through the accounts module's consolidation source (`isConsolidated`: a live two-way consolidation, no minimum age). | Venues | ID-2, ID-4 |
| DCL-26 | A fact sheet reads everything at one block; the content hash and the package root come from `WorkMinted`, and the sheet states both. | Sheet generators | none |
| DCL-27 | Roles and delays on a fact sheet come from the role matrix and the deployment's events. The generator drops rows by five conditions and marks the rows of a renounced power. | Sheet generators | GV-2, GV-15 |
| DCL-28 | The fact sheet distinguishes the states listed, including a record not yet open. | Sheet generators | none |
| DCL-32 | Primary prices come from the reads and events listed. | Readers | AUC-8, EA-11 |
| DCL-33 | When it runs the check, the signer publishes each item's floor result as `floor-result.v1` in the curation evidence; a fact sheet uses it only when it matches the work and its declarations, and otherwise shows every fact `unmet`. | Curation signer; sheet generators | DSP-4 |

## Parameters and limits

| Parameter | Value | Rule |
| --- | --- | --- |
| Declarations MIME type and size | `application/vnd.6529-stream.declarations+json`; `Identity`, at most 24,575 bytes | DCL-3 |
| Other convention documents | at most 65,536 bytes | DCL-1 |
| Storage receipts per file | at least 2, of distinct network or provider | DCL-4, DCL-5 |
| Script MIME types (a generative work) | `text/html`, `text/javascript`, `application/javascript`, `text/ecmascript`, `application/ecmascript`, `image/svg+xml` | DCL-4, DCL-5 |
| Work powers | `ROYALTY_RATE` (1), `RELICENSE` (2), `RENDERER_REPIN` (4) | DCL-8; [`IWorkPowers.sol`](../../src/interfaces/IWorkPowers.sol) |
| Custody age, future skew | 365 days for an unnamed custodian; 1 hour | DCL-21 |
| Control proof validity | at most 10 minutes; 60 seconds of skew | DCL-24 |

## References

- Schemas and examples: [`schemas/`](schemas/); reference tools:
  [`tools/conventions/`](../../tools/conventions/README.md).
- ADRs: [ADR 0001 §3](../adr/0001-v1-scope.md#3-curation-and-approved-packages),
  [§12](../adr/0001-v1-scope.md#12-disputes), [ADR
  0006](../adr/0006-work-powers-and-conventions.md).
- Related: [disputes and statements](disputes-and-statements.md), [works and
  storage](works-and-storage.md), [curation](curation.md), [identity and
  recovery](identity-and-recovery.md), [reading a work](../integrators/reading-a-work.md).
