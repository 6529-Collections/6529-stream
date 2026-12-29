# ABIs and interface IDs

You call, decode and verify the contracts with four kinds of value: the exported ABIs, the ERC-165 interface IDs, the EIP-712 domains and type strings, and the protocol hashes you recompute off-chain. Every value here describes the code on `main`.

> Pre-audit. See the [project status](../../README.md#status).

## Where ABIs come from

[`abi/`](../../abi/) holds the ABIs of the code on `main`. [`tools/export_abis.py`](../../tools/export_abis.py) exports them from the build, and its `--check` fails when the committed files differ from the build. A deployed instance runs the commit its record names ([Addresses](addresses.md)), so build that commit to get its ABIs.

`abi/manifest.json` lists each file with its kind, source path and hash, and each interface with its interface ID. One entry is not part of the protocol: `SepoliaOpenGate`, a Sepolia test contract that is never deployed on mainnet. It carries `"testOnly": true`, so filter on that field when you iterate `contracts`.

```bash
forge build && python tools/export_abis.py          # rewrite abi/
python tools/export_abis.py --check                 # report a difference
jq '.contracts[] | select(.kind=="interface") | {name, interfaceId}' abi/manifest.json
```

The token contracts declare every view themselves, with no lens, extension or fallback. The two edition auctions forward their views to a stateless lens with a read-only `staticcall`. For those two, call the deployed address with `abi/full/<Name>.json`, which merges the contract's ABI with the views, events and errors the lens serves. [`examples/`](../../examples/README.md) holds runnable examples.

## ERC-165 interface IDs

An interface ID is the XOR of the selectors the interface itself declares. Inherited functions do not count.

A contract marked "no" implements the interface and does not answer `supportsInterface` for its ID. Detect it by its address in the deployment record or by the module slot that names it.

### Frozen interfaces and token standards

The interfaces in [`src/interfaces/core/`](../../src/interfaces/core) are frozen.

| Interface | ID | Implemented by | Answers `supportsInterface` |
| --- | --- | --- | --- |
| [`IStream`](../../src/interfaces/core/IStream.sol) | `0xe38078e5` | Stream, each Independent Stream 1/1 token | yes |
| [`IEditions`](../../src/interfaces/core/IEditions.sol) | `0x9d3473c7` | Editions, each Independent Stream Editions token | yes |
| [`IModuleSlots`](../../src/interfaces/core/IModules.sol) | `0x672a5431` | Stream, Editions, Directory, each Independent Stream 1/1 token | yes |
| [`IModules`](../../src/interfaces/core/IModules.sol) | `0x733435b6` | Stream, Editions | yes |
| [`IDirectory`](../../src/interfaces/core/IDirectory.sol) | `0xe8ee5a5e` | Directory | yes |
| [`IWorkFacts`](../../src/interfaces/core/IWorkFacts.sol) | `0xf9ce2773` | WorkFacts | no |
| [`IWorkRules`](../../src/interfaces/core/IWorkRules.sol) | `0x745fb7f4` | WorkRules (RECORDS) | no |
| [`ITerms`](../../src/interfaces/core/ITerms.sol) | `0xc55d9d87` | StreamTerms (TERMS) | no |
| [`IMintPolicy`](../../src/interfaces/core/IMintPolicy.sol) | `0x207cd15b` | PackageRegistry, IndependentStreamRegistry | yes |
| [`IAccounts`](../../src/interfaces/core/IAccounts.sol) | `0xc27b4543` | Accounts | yes |
| [`IIndependentStreamGate`](../../src/interfaces/core/IIndependentStreamGate.sol) | `0x63de0fba` | IndependentStreamRegistry | yes |
| [`ILocators`](../../src/interfaces/core/ILocators.sol) | `0x4e8975bf` | WorkDelivery | yes |
| ERC-721 | `0x80ac58cd` | Stream, each Independent Stream 1/1 token | yes |
| ERC-1155 | `0xd9b67a26` | Editions, each Independent Stream Editions token | yes |
| ERC-2981 | `0x2a55205a` | all four token contracts | yes |
| ERC-4906 | `0x49064906` | all four token contracts | yes |

### Module interfaces

`test_interfaceIds` in `test/interfaces/InterfacesCompile.t.sol` pins 25 IDs: all 22 module interfaces, and `IStream`, `IEditions` and `IAccounts` among the frozen ones. That test does not pin the other nine frozen IDs. `abi/manifest.json` holds the ID of every exported interface. The edition auctions forward `supportsInterface` to their lens, which answers for both of their interfaces.

| Interface | ID | Implemented by | Answers `supportsInterface` |
| --- | --- | --- | --- |
| [`IPackageRegistry`](../../src/interfaces/IPackageRegistry.sol) | `0xfecfa933` | PackageRegistry | yes |
| [`IItemApprovals`](../../src/interfaces/IItemApprovals.sol) | `0x881b19aa` | PackageRegistry | yes |
| [`IRevokedRoots`](../../src/interfaces/IRevokedRoots.sol) | `0x4294857f` | PackageRegistry | yes |
| [`ICurationVerifier`](../../src/interfaces/ICurationVerifier.sol) | `0x492733ca` | Eip712CurationVerifier | yes |
| [`ICurationSignerVerifier`](../../src/interfaces/ICurationVerifier.sol) | `0x9f12d97a` | Eip712CurationVerifier | yes |
| [`IEnglishAuction`](../../src/interfaces/IEnglishAuction.sol) | `0x54df3713` | EnglishAuction | yes |
| [`IEnglishAuctionClock`](../../src/interfaces/IEnglishAuctionClock.sol) | `0x968c7b07` | EnglishAuction (read by the edition auction) | no |
| [`IEnglishAuctionRefusal`](../../src/interfaces/IEnglishAuctionRefusal.sol) | `0x625761b5` | EnglishAuction | no |
| [`IUniformEditionAuction`](../../src/interfaces/IUniformEditionAuction.sol) | `0x327daaaf` | UniformEditionAuction, IndependentEditionAuction | yes, through the lens |
| [`ISaleAdapter`](../../src/interfaces/ISaleAdapter.sol) | `0xd15ddb3f` | UniformEditionAuction, IndependentEditionAuction | yes, through the lens |
| [`IArtistRegistry`](../../src/interfaces/IArtistRegistry.sol) | `0x1bec3945` | Accounts | yes |
| [`IArtistRoleResolver`](../../src/interfaces/IArtistRoleResolver.sol) | `0x3074ca00` | Accounts | yes |
| [`IConsolidationSource`](../../src/interfaces/IArtistRegistry.sol) | `0x42129132` | ConsolidationAdapter | yes |
| [`IArtistPayoutResolver`](../../src/economics/interfaces/IArtistPayoutResolver.sol) | `0x9b2c1793` | Directory, Accounts | yes |
| [`IIndependentStreamRegistry`](../../src/interfaces/IIndependentStreamRegistry.sol) | `0x74a7e21a` | IndependentStreamRegistry | yes |
| [`IWorkPowers`](../../src/interfaces/IWorkPowers.sol) | `0xf2f560e3` | WorkRules | no |
| [`IStatementLog`](../../src/interfaces/IStatementLog.sol) | `0xbb5574c7` | StatementLog | no |
| [`IEntropyModule`](../../src/interfaces/IEntropyModule.sol) | `0x549d75c9` | VrfEntropyModule | yes |
| [`IRenderer`](../../src/interfaces/IRenderer.sol) | `0xa772216d` | Renderer | yes |
| [`IContentStore`](../../src/interfaces/IContentStore.sol) | `0xe5a30736` | ContentStore | no |
| [`IDependencyRegistry`](../../src/interfaces/IDependencyRegistry.sol) | `0xe5338d57` | DependencyRegistry | no |
| [`IEconomicsResolver`](../../src/interfaces/IEconomicsResolver.sol) | `0xf67d097b` | EconomicsResolver | yes |

## EIP-712 domains

Every signing contract uses OpenZeppelin `EIP712` with the four-field domain `EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)` (typehash `0x8b73c3c69bb8fe3d512ecc4cf759cc79239f7b179b0ffacaa9a75d522b39400f`), so a signature is valid for one contract on one chain. Each contract reports its domain through EIP-5267 `eip712Domain()`.

| Contract | `name` | `version` | Defined in |
| --- | --- | --- | --- |
| PackageRegistry | `6529 Stream Package Registry` | `1` | `Typehashes.PACKAGE_REGISTRY_NAME`, `DOMAIN_VERSION` |
| Eip712CurationVerifier | `6529 Stream Curation Verifier` | `1` | `Typehashes.CURATION_VERIFIER_NAME` |
| WorkRules (RECORDS module) | `6529 Stream Rules` | `1` | `WorkRules.NAME` |
| Accounts (accounts module) | `6529 Stream Artist Registry` | `1` | `Typehashes.ARTIST_REGISTRY_NAME` |
| StatementLog | `6529 Stream Statement Log` | `1` | the constructor of [`StatementLog.sol`](../../src/records/StatementLog.sol) |
| SplitLedger (the release verifier) | `6529 Stream Release Verifier` | `1` | the constructor of [`SplitLedger.sol`](../../src/economics/SplitLedger.sol) |

The `Typehashes` constants are in [`src/interfaces/types/Typehashes.sol`](../../src/interfaces/types/Typehashes.sol).

## Typehashes and type strings

### Signed payloads

`test_signedPayloadTypehashes` in [`test/interfaces/Typehashes.t.sol`](../../test/interfaces/Typehashes.t.sol) pins the typehashes of the `Typehashes` constants. The three `WorkRules` values are public constants of the RECORDS module, pinned by `test_Typehashes_Golden` in [`WorkRulesPorted.t.sol`](../../test/records/WorkRulesPorted.t.sol). Each binds the token contract as well as the token ID.

| Constant | Type string | Typehash | Domain and signer |
| --- | --- | --- | --- |
| `Typehashes.MOVE_TO_STREAM` | `MoveToStream(bytes32 packageRoot,bytes32 itemHash,uint256 nonce,uint64 deadline)` | `0xe193fedc71b458003faf3a90795989683ea6a572f7cae0f6729d1219894814f8` | Package registry; any wallet of the lead creator's account |
| `Typehashes.PACKAGE_ACCEPTANCE` | `PackageAcceptance(bytes32 packageRoot,address account,bytes32 profileId,bytes32 profileDocHash,uint64 deadline)` | `0x557d83fa1b5c5123a734c14182eab668ea8678f09c42986018a05d2be5aa362f` | Package registry; any wallet of the party's account |
| `Typehashes.PACKAGE_APPROVAL` | `PackageApproval(bytes32 packageRoot,bytes32 evidenceHash,uint256 signerEpoch)` | `0xbf131d47e2ddcf4bd120061a8a3c2841ef379caa26b7eec0881120e1d8a43cdd` | Curation verifier; a curation signer, at its current `signerEpoch` |
| `WorkRules.RELICENSE_TYPEHASH` | `Relicense(address token,uint256 tokenId,bytes32 licenseKey,bytes32 textFileId,bytes32 stateHash,uint64 deadline)` | `0x931a811e6b684375c33ff9dd19f465f9b0029f067114a85c36e70a2515a9214a` | RECORDS module; every party of the item, in order, all with the same `deadline` |
| `WorkRules.ROYALTY_RATE_TYPEHASH` | `RoyaltyRateChange(address token,uint256 tokenId,uint24 rate,bytes32 stateHash,uint64 deadline)` | `0xce5d0f43a86dedd7a3ef97fdc2aa082a7da4503c38bcc5d69a37918796836df2` | RECORDS module; every party of the item, in order, all with the same `deadline` |
| `WorkRules.RENOUNCE_POWERS_TYPEHASH` | `RenouncePowers(address token,uint256 tokenId,uint16 powers,bytes32 stateHash,uint64 deadline)` | `0x51c2848ada45e48191946c63376efc2c3cbcc5c0465555da04b4041af793cb8c` | RECORDS module; any wallet of the lead creator's account. Renouncing `ROYALTY_RATE` or `RELICENSE` also needs the network's call |
| `Typehashes.IDENTITY_CHANGE` | `IdentityChange(uint256 artistId,address root,address payout,bytes32 profileId,bytes32 profileDocHash,uint256 nonce,uint64 deadline)` | `0x861dd247b7856a4fbd738106b59a20eabf86c787bcc7c5c77f8bf506b24e4495` | Accounts module; any wallet of the account (the account's own change) |
| `Typehashes.REPLACEMENT_ACCEPTANCE` | `ReplacementAcceptance(uint256 artistId,address root,address payout,bytes32 profileId,bytes32 profileDocHash,bytes32 evidenceHash,uint64 deadline)` | `0xa0e556173f6123b1243ffd400cc5066b72e9f63a185f7c223a7a9761be52aeff` | Accounts module; the new root of a network replacement (a raw signature, used once) |
| `Typehashes.ACCOUNT_CONSENT` | `Consent(address subject,bytes32 what)` | `0x698c989ad77f65b3786711063b64ef5589a2f9efc6261c97a73e4eee803af539` | Accounts module; any wallet of the account, for the contract `subject` only (`requireConsent`; an Independent Stream collaborator's consent to an item) |
| `Typehashes.ARTIST_REGISTRATION` | `ArtistRegistration(address account,bytes32 profileId,bytes32 profileDocHash,uint64 deadline)` | `0x251edc52a2bb08ba54c8c256d514ddd287d55597cda1692026fb5fcbf0f8a8d9` | Accounts module; the new account itself (a raw signature, `registerIndependent`) |
| `StatementLog` `HASHREF_TYPEHASH` | `HashRef(uint16 algorithm,bytes32 digest)` | `0x121a61476ab0828add4a5b9b9f2bb805adcfa15d81ff19494f98b0fd3e0bd6ed` | (a member type) |
| `StatementLog` `STATEMENT_TYPEHASH` | `Statement(address token,uint256 id,bytes32 kind,bytes32 schema,HashRef content,string uri,bytes32 fileId,bytes32 supersedes)HashRef(uint16 algorithm,bytes32 digest)` | `0xc5917de59a1e9cd194c71a1bfa5d2b7a821403b15a6c26ba9ed4aaa207f324f6` | (a member type, and the statement's identity in the entry hash) |
| `StatementLog` `AUTHORIZATION_TYPEHASH` | `Authorization(uint8 role,address signer,uint256 nonce,uint64 deadline,Statement statement)HashRef(uint16 algorithm,bytes32 digest)Statement(address token,uint256 id,bytes32 kind,bytes32 schema,HashRef content,string uri,bytes32 fileId,bytes32 supersedes)` | `0x31b41af4c88eb6a6042a07475f214b72f1819151382b4f7c6600f092bf061f89` | Statement log; the relayed signer |
| `SplitLedger.RELEASE_TYPEHASH` | `ReleaseAuthorization(address wallet,address asset,uint256 payee,address account,address recipient,uint256 amount,uint256 nonce,uint256 deadline)` | `0xf64c722b2f9f611784cae451d729d2046031dd1ccede35af5642984d5c6f2925` | Split ledger; the payee's payout address |

`test_Golden_TypeHashesAndDomainTags` in [`StatementLogGolden.t.sol`](../../test/records/StatementLogGolden.t.sol) pins the three statement-log values. `test_GoldenTypehashDomainAndDigest` in [`ReleaseVerifier.t.sol`](../../test/economics/ReleaseVerifier.t.sol), which tests the split ledger's verifier, checks the release typehash against its type string. No test pins its hex value: the value in the table is the keccak-256 of that type string.

### How each struct hash is built

Each digest is `keccak256("\x19\x01" ‖ domainSeparator ‖ structHash)`, with every field ABI-encoded as a 32-byte word:

| Payload | `structHash` | Digest helper |
| --- | --- | --- |
| MoveToStream | `keccak256(abi.encode(MOVE_TO_STREAM, packageRoot, itemHash, nonce, deadline))` | `PackageRegistry.moveDigest` |
| PackageAcceptance | `keccak256(abi.encode(PACKAGE_ACCEPTANCE, packageRoot, account, profileId, profileDocHash, deadline))` | `PackageRegistry.acceptanceDigest` |
| PackageApproval | `keccak256(abi.encode(PACKAGE_APPROVAL, packageRoot, evidenceHash, signerEpoch))` | `Eip712CurationVerifier.approvalDigest` |
| Relicense | `keccak256(abi.encode(RELICENSE_TYPEHASH, token, tokenId, licenseKey, textFileId, stateHash, deadline))`, `licenseKey` of the new license | none; use the RECORDS module's domain (`WorkRules.domainSeparator`) |
| RoyaltyRateChange | `keccak256(abi.encode(ROYALTY_RATE_TYPEHASH, token, tokenId, rate, stateHash, deadline))`, `rate` a `uint24` | none; use the RECORDS module's domain |
| RenouncePowers | `keccak256(abi.encode(RENOUNCE_POWERS_TYPEHASH, token, tokenId, powers, stateHash, deadline))`, `powers` a `uint16` mask of `WorkPowers` bits | none; use the RECORDS module's domain |
| IdentityChange | `keccak256(abi.encode(IDENTITY_CHANGE, artistId, root, payout, profileId, profileDocHash, nonce, deadline))` | `Accounts.changeDigest` |
| ReplacementAcceptance | `keccak256(abi.encode(REPLACEMENT_ACCEPTANCE, artistId, root, payout, profileId, profileDocHash, evidenceHash, deadline))` | `Accounts.replacementDigest` |
| Consent | `keccak256(abi.encode(ACCOUNT_CONSENT, subject, what))` | `Accounts.consentDigest` |
| Authorization (statement relay) | `keccak256(abi.encode(AUTHORIZATION_TYPEHASH, uint8(role), signer, nonce, deadline, statementHash))`, with `statementHash` [below](#statement-entry-hash-and-chain-head) | `StatementLog.authorizationDigest` |
| ReleaseAuthorization | `keccak256(abi.encode(RELEASE_TYPEHASH, wallet, asset, payee, account, recipient, amount, nonce, deadline))` | `SplitLedger.releaseDigest` |

`stateHash` is the work's current [state hash](#work-state-hash), so a relicense, rate change or renunciation signature applies only to the state its signers saw. Every party signs the same Relicense or RoyaltyRateChange digest, and so the same `deadline` value, with any wallet of its account. The proofs go in party order ([WS-13, WS-14](../spec/works-and-storage.md#rules-and-invariants)).

### Proof format

Wherever an account signs, the call takes a proof `abi.encodePacked(wallet, signature)`. That covers a move, a package acceptance, an account's own identity change, a listing consent, a collaborator consent and a work-records consent.

- `wallet` is the signing wallet: the root or any wallet consolidated with it.
- `signature` is its signature over the digest. `SignatureVerifier` checks it as ECDSA, ERC-1271 or EIP-7702.

The accounts module's `requireSigned` checks both the signature and that the wallet acts for the account. `registerIndependent` and a replacement's acceptance take the new address's raw signature instead of a proof.

A listing consent has no typehash of its own. It is a `Consent` whose `subject` is the Independent Stream registry and whose `what` is `IndependentStreamRegistry.listingSubject(token, form, partner, feeShare, deadline)`.

## Protocol hashes recomputed off-chain

A hash here binds a chain ID or a contract address only where its formula shows one. A package therefore has the same item hashes and root on every chain ([CUR-20](../spec/curation.md#rules-and-invariants)).

### Item hash, leaf and package root

[`StreamHashing.sol`](../../src/interfaces/types/StreamHashing.sol) defines the domain label, the item hash and the leaf.

```text
PACKAGE_ITEM_DOMAIN = keccak256("6529STREAM_PACKAGE_ITEM_V1")
                    = 0xbad64228621f2ffd03043f0e56944aa0d1e4b318953be6f4dcc731cf95621afa
itemHash = keccak256(abi.encode(PACKAGE_ITEM_DOMAIN, item))
leaf     = keccak256(bytes.concat(itemHash))          // keccak256 of the 32-byte item hash
root     = OpenZeppelin MerkleProof root over the leaves (sorted-pair keccak256)
```

`item` is a `PackageItem` ([`PackageTypes.sol`](../../src/interfaces/types/PackageTypes.sol)). With an off-chain ABI encoder, encode the two values `["bytes32", <tuple>]` with the tuple

```text
(uint8,uint256,bytes32,bytes32,bytes32,(address,uint8)[],(uint256,address,uint32)[],(string,bytes32),uint8,bytes32,(bytes32,address,bytes),(uint32,address,bytes32,bytes))
```

in field order: `kind`, `collectionId`, `contentHash`, `mediaHash`, `recordFileId`, `parties` `(account, role)`, `payees` `(artistId, account, share)`, `license` `(spdxId, textFileId)`, `seedPolicy`, `seed`, `sale` `(saleKind, currency, params)` and `edition` `(maxCount, currency, saleKind, params)`. The tuple is dynamic, so the encoding is the domain word, an offset word and then the tuple.

Build the tree as OpenZeppelin's `StandardMerkleTree`, with leaf encoding `["bytes32", <PackageItem tuple>]` and leaf values `[PACKAGE_ITEM_DOMAIN, item]`. Its leaf is `keccak256(keccak256(abi.encode(values)))`, and the double hash keeps a 64-byte inner node from passing as a leaf. The contracts verify a proof with `MerkleProof.verify` (sorted-pair keccak256) and never rebuild the tree, so they accept any tree of sorted-pair hashes. Use `StandardMerkleTree` all the same: two tools derive the same root from the same items only when they lay the tree out the same way. A one-item package's root is its leaf, and a proof is at most 32 nodes (`Limits.MAX_PROOF_DEPTH`).

### Media hash, content hash and license key

```text
MEDIA_DOMAIN = keccak256("6529STREAM_MEDIA_V1")
             = 0x58e2231a354d9da0c403292de25922cbbed932f4f67326f7ca7781bfdca6d1bc
mediaHash    = keccak256(abi.encode(MEDIA_DOMAIN, media))   // media: (bytes32 fileId, bytes32 sha256Hash, uint8 role)[]
licenseKey   = keccak256(lowercaseAscii(spdxId))            // only A-Z are lowered
CC0_LICENSE_KEY = keccak256("cc0-1.0")
                = 0xc524702ec980d5da7df189fec7f0c9b69529a70700cfd88d07f8cc34d042ad71
```

The media list is in approved order, primary first. `role` is 0 PRIMARY, 1 PREVIEW or 2 AUXILIARY. No contract computes the **content hash**: it is the declared SHA-256 of the fully decoded primary media, `media[0].sha256Hash`.

### Independent Stream collaborator consent

A collaborator of an Independent Stream work signs a `Consent` whose `subject` is the token contract (`Accounts.consentDigest(token, what)`). `Core.independentConsent` in [`CoreTypes.sol`](../../src/interfaces/core/CoreTypes.sol) defines its `what`.

```text
INDEPENDENT_CONSENT_DOMAIN = keccak256("6529STREAM_INDEPENDENT_CONSENT_V1")
                           = 0x22fa010d48b30efa0ad886886afa983972547c8d73a243ed9c0bb0fe4c451283
what = keccak256(abi.encode(INDEPENDENT_CONSENT_DOMAIN, itemHash, royaltyRate))
       // types: (bytes32, bytes32, uint24)
```

### File ID and chunk hash

[`IContentStore.sol`](../../src/interfaces/IContentStore.sol) gives the formula at `manifestId`.

```text
chunkHash_i = keccak256(chunk_i)       // every chunk is CHUNK_SIZE = 24,575 bytes, except the last
fileId      = keccak256(abi.encode(chunkHashes, length, uint8(encoding), mimeType, sha256Hash))
              // types: (bytes32[], uint256, uint8, string, bytes32)
```

- `length` is the stored length.
- `encoding` is 0 Identity, 1 Gzip, 2 Base64 or 3 GzipBase64.
- `mimeType` is the lowercase `type/subtype` of the decoded media.
- `sha256Hash` is the SHA-256 of the fully decoded media.

A file ID names one encoded stream. The same media stored with another encoding or MIME type has another file ID. The Python uploader ([`tools/content/`](../../tools/content/README.md)) computes the chunk hashes and the file ID.

### Statement entry hash and chain head

[`StatementLog.sol`](../../src/records/StatementLog.sol) builds these hashes.

```text
subjectKey    = keccak256(abi.encode(token, id))
contentHash   = keccak256(abi.encode(HASHREF_TYPEHASH, content.algorithm, content.digest))
statementHash = keccak256(abi.encode(STATEMENT_TYPEHASH, token, id, kind, schema,
                    contentHash, keccak256(bytes(uri)), fileId, supersedes))
ENTRY_DOMAIN  = keccak256("6529.stream.StatementLog.entry.v1")
              = 0xfddcca3af1871d17152d9b629befa9ed1bb4665307aa40067dfb7ca22a9162ad
entryHash     = keccak256(abi.encode(ENTRY_DOMAIN, block.chainid, address(log), subjectKey,
                    index, uint8(role), signer, resolver, recordedAt, statementHash))
                // types: (bytes32, uint256, address, bytes32, uint64, uint8, address, address, uint64, bytes32)
HEAD_DOMAIN   = keccak256("6529.stream.StatementLog.head.v1")
              = 0xf9109f5270df85264f0100c43832b567360b634453306359bf9e77515e27600a
head_0        = 0x0000000000000000000000000000000000000000000000000000000000000000
head_(n+1)    = keccak256(abi.encode(HEAD_DOMAIN, head_n, entryHash_n))
```

`statementHash` is EIP-712 `hashStruct(Statement)`. The contract builds the entry hash from two `abi.encode` calls joined with `bytes.concat`, which equals one `abi.encode` of all ten static values ([DSP-10](../spec/disputes-and-statements.md#rules-and-invariants)). The `StatementAppended` event carries every input, so an indexer can [rebuild each chain from logs](events-and-indexing.md#rebuilding-state-from-logs).

### Work state hash

`IWorkRules.workStateHash` on the RECORDS module returns it. The formula is that of the module on `main`, which binds its own address and the token contract. A replacement module can use another formula.

```text
STATE_DOMAIN = keccak256("6529STREAM_WORK_STATE_V2")
             = 0x51c30b8fb4ab75bdae19b26c93688c7a38b549bb8bd708b9d51025f0a91064f9
stateHash = keccak256(abi.encode(STATE_DOMAIN, module, token, tokenId, version, recordFileId,
                licenseKey, textFileId, royaltyRate, renderer))
            // types: (bytes32, address, address, uint256, uint32, bytes32, bytes32, bytes32, uint24, address)
```

`licenseKey` is the key of the stored license ID. For a record that is not open, `workStateHash` reverts with `RecordNotOpen`. `renderer` is the pinned renderer once finalized, else the token's current RENDERER module, so a new module changes every unfinalized work's state hash ([WS-10](../spec/works-and-storage.md#rules-and-invariants)). The renounced-powers mask is not an input; a renunciation moves the state hash through the version it bumps.

### Other derived values

| Value | Formula | Source |
| --- | --- | --- |
| creator ID | `artistIdOf(account)` when nonzero, else `uint256(uint160(account))` | [`IArtistRegistry.sol`](../../src/interfaces/IArtistRegistry.sol) |
| Auction sale ID | `uint256(keccak256(abi.encode(token, tokenId)))` | `EnglishAuction.saleIdOf` |
| Split wallet address | `CREATE2(ledger, keccak256(abi.encode(configHash, salt)), walletInitCodeHash)` with `configHash = keccak256(abi.encode(payees))`, `payees` a `(uint256 artistId, address account, uint32 share)[]` in canonical order; `walletInitCodeHash = keccak256(SplitVault.INIT_CODE)`, free of compiler metadata | [`ISplitFactory.sol`](../../src/economics/interfaces/ISplitFactory.sol), [`SplitVault.sol`](../../src/economics/SplitVault.sol); read `walletInitCodeHash()` from the ledger |
| Seller wallet | The salt-zero wallet for the item's payees | `IEconomicsResolver.newWorkTerms` |
| Royalty receiver | The seller when the fee share is zero; otherwise the salt-zero wallet for the two fixed payees `(0, seller, 100,000 - feeShare)` and `(0, feeRecipient, feeShare)`, sorted ascending by address | `Splits.royaltyPayees` in [`Splits.sol`](../../src/economics/Splits.sol) |
| Sale kind | `keccak256("ENGLISH_AUCTION")` `0x42bdbbaa…`, `keccak256("UNIFORM_AUCTION")` `0x81234ccc…`; reserved: `keccak256("FIXED_PRICE")` `0xce977739…`, `keccak256("DUTCH")` `0x57099dca…` | [`SaleTypes.sol`](../../src/interfaces/types/SaleTypes.sol) |
| Product ID | `keccak256("PRODUCT_STREAM")` `0x8d6f9a23…`, `keccak256("PRODUCT_EDITIONS")` `0xdda24e9b…`, `keccak256("PRODUCT_INDEPENDENT")` `0xceae10ee…` | [`EconomicsTypes.sol`](../../src/interfaces/types/EconomicsTypes.sol) |
| Reserved statement kinds | `keccak256("DISPUTE_OUTCOME")` `0xd529e549…`, `keccak256("CURATION_EVIDENCE")` `0x10d8533b…`, `keccak256("GOVERNANCE_MANIFEST")` `0xda3e4cfe…` | [`StatementKinds.sol`](../../src/interfaces/types/StatementKinds.sol) |
| Currency | ETH is `address(0)` (sales are ETH only) | [`EconomicsTypes.sol`](../../src/interfaces/types/EconomicsTypes.sol) |
| Curation signer epoch | `grants << 176 \| since << 128 \| salt << 64 \| changes`; read `signerEpoch(signer)` | `Eip712CurationVerifier.signerEpoch` |
| AccessManager operation ID | `keccak256(abi.encode(caller, target, data))` | OpenZeppelin `AccessManager.hashOperation` |

## Golden tests

The golden-vector tests in `test/interfaces/`, `test/records/StatementLogGolden.t.sol`, `test/economics/ReleaseVerifier.t.sol` and `test/content/tooling/UploaderGolden.t.sol` pin the type strings, the domain labels and the hashes, except the hex value of the release typehash.
