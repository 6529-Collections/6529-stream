# The open gate on Sepolia

[`SepoliaOpenGate`](SepoliaOpenGate.sol) lets any wallet run the curated path of a Sepolia test
instance of 6529 Stream with no curation step. On an instance without a gate, two steps of that path need
a role: a curation signer approves each package of works, and the platform key creates
collections. With the gate, any wallet does both, **on a test instance only**. It is a contract
under `script/sepolia/`. No contract under `src/` uses it, so the gate changes none of the
permanent or replaceable contracts that `main` builds.

> **A Sepolia test convenience. Never deploy it on mainnet.** With the gate open, nothing is
> curated: every package anyone submits is approved. The contract refuses to deploy or answer on
> any chain but Sepolia (11155111) and a local development chain (31337). The code has not been
> audited.



The gate's ABI is exported with the protocol's, as
[`abi/SepoliaOpenGate.json`](../../abi/SepoliaOpenGate.json). The
[ABI manifest](../../abi/manifest.json) marks the entry `"testOnly": true`.

## The gate on r13

r13 is the current instance. It uses every launch default, so its 1/1 English auction runs
24 hours. The scripts in this folder work with r13, and the contract names, signing domains
and ABIs used here are r13's.

| | |
| --- | --- |
| The gate | [`0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A`](https://sepolia.etherscan.io/address/0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A), created on 15 December 2026 in block 12,339,823; its source is verified on [Sourcify](https://repo.sourcify.dev/11155111/0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A) |
| State | **Open**: it has held `CURATION_SIGNER` since block 12,339,824 and `PLATFORM` since block 12,339,825 |
| r13's addresses | [`core-1797299760.json`](../../deployments/11155111/core-1797299760.json); the [Sepolia README](../../deployments/11155111/README.md#sepolia-r13-15-december-2026-current-instance-with-an-open-gate) describes the deployment |
| What ran through it | [flows-r13.md](../../deployments/11155111/flows-r13.md) |

To close the gate on r13, the network Safe revokes the two roles (two Safe transactions, two
owner signatures each, effective at once):

```powershell
./script/sepolia/flows.ps1 -SignerModule <path> -State <state.json> -Record deployments/11155111/core-1797299760.json -Step gateRevoke
```

`-Step gateState` then prints `curationSigner false` and `platform false`. Packages registered
before the revocation stay approved. The network stops those too with
`PackageRegistry.killSignerApprovals(0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A)`.
`-Step gateGrant` opens the gate again.

## The gate on r12

r12 was deployed on 10 December 2026 and was the current instance until r13. It runs the code
of `v1.0.0-rc.4` and has r13's contract names and signing-domain names. Three entries of its
ABIs differ from r13's ([What differs from r8](#what-differs-from-r8)), so run the scripts of
that tag against it. r12's gate is a separate contract at another address, and it stays
open.

| | |
| --- | --- |
| The gate | [`0x247c07467B9bcEC064b7cC9E0836381DC96DCE02`](https://sepolia.etherscan.io/address/0x247c07467B9bcEC064b7cC9E0836381DC96DCE02), created on 10 December 2026 in block 12,310,702; its source is verified on [Sourcify](https://repo.sourcify.dev/11155111/0x247c07467B9bcEC064b7cC9E0836381DC96DCE02) |
| State | **Open**: it has held `CURATION_SIGNER` since block 12,310,703 and `PLATFORM` since block 12,310,704 |
| r12's addresses | [`core-1796927916.json`](../../deployments/11155111/core-1796927916.json); the [Sepolia README](../../deployments/11155111/README.md#sepolia-r12-10-december-2026-earlier-instance-with-an-open-gate) describes the deployment |
| What ran through it | [flows-r12.md](../../deployments/11155111/flows-r12.md) |

Closing r12's gate takes the same `gateRevoke` step with r12's record,
`deployments/11155111/core-1796927916.json`.

## The gate on r11

r11 was deployed on 6 December 2026 and was the current instance until r12. It has r12's
contract names, signing-domain names, launch defaults and ABIs but for two custom errors, so
the scripts of `v1.0.0-rc.4` work with it too. r11's gate is a separate contract at another
address, and it stays open.

| | |
| --- | --- |
| The gate | [`0x6AF9db18fbcA636e4b88C2Dc62a4C6010F962435`](https://sepolia.etherscan.io/address/0x6AF9db18fbcA636e4b88C2Dc62a4C6010F962435), created on 6 December 2026 in block 12,282,132; its source is verified on [Sourcify](https://repo.sourcify.dev/11155111/0x6AF9db18fbcA636e4b88C2Dc62a4C6010F962435) |
| State | **Open**: it has held `CURATION_SIGNER` since block 12,282,133 and `PLATFORM` since block 12,282,134 |
| r11's addresses | [`core-1796556948.json`](../../deployments/11155111/core-1796556948.json); the [Sepolia README](../../deployments/11155111/README.md#sepolia-r11-6-december-2026-earlier-instance-with-an-open-gate) describes the deployment |
| What ran through it | [flows-r11.md](../../deployments/11155111/flows-r11.md) |

Closing r11's gate takes the same `gateRevoke` step with r11's record,
`deployments/11155111/core-1796556948.json`.

## The gate on r10

r10 was deployed on 28 November 2026 and is the first instance under the name 6529 Stream. It
has the contract names and signing-domain names of r12, so the scripts of `v1.0.0-rc.4` work
with it too. Its 1/1 English auction runs 1 hour. r10's gate is a separate contract at
another address, and it stays open.

| | |
| --- | --- |
| The gate | [`0xD40A02677136bd5F147775FC2C143d90c42A424F`](https://sepolia.etherscan.io/address/0xD40A02677136bd5F147775FC2C143d90c42A424F), created on 28 November 2026 in block 12,230,316; its source is verified on [Sourcify](https://repo.sourcify.dev/11155111/0xD40A02677136bd5F147775FC2C143d90c42A424F) |
| State | **Open**: it has held `CURATION_SIGNER` since block 12,230,317 and `PLATFORM` since block 12,230,318 |
| r10's addresses | [`core-1795871904.json`](../../deployments/11155111/core-1795871904.json); the [Sepolia README](../../deployments/11155111/README.md#sepolia-r10-28-november-2026-earlier-instance-with-an-open-gate) describes the deployment |
| What ran through it | [flows-r10.md](../../deployments/11155111/flows-r10.md) |

Closing r10's gate takes the same `gateRevoke` step with r10's record,
`deployments/11155111/core-1795871904.json`.

## The gate on r9

r9 is the first instance with a gate. It was deployed on 28 November 2026 from the code as it
was before the protocol was renamed from "6529 Works" to "6529 Stream", so its contracts keep
the earlier name:

- Every signing domain. The package registry's is `6529 Works Package Registry` on r9 and
  `6529 Stream Package Registry` on r10 to r13.
- The hash domains and salts, which keep the `6529WORKS_` and `6529-works/` spellings.
- The configurator's getter, which is `worksManager()` on r9 and `streamManager()` on r10 to
  r13.

The scripts in this folder read the current names and r13's ABIs, so they work with r13 and
do not work with r9. r9's gate is a separate contract at another address, and it stays open.

| | |
| --- | --- |
| The gate | [`0x843d8DCdD279215225f39AFCA33a5Fd4E84370Ac`](https://sepolia.etherscan.io/address/0x843d8DCdD279215225f39AFCA33a5Fd4E84370Ac), created on 28 November 2026 in block 12,227,880; its source is verified on [Sourcify](https://repo.sourcify.dev/11155111/0x843d8DCdD279215225f39AFCA33a5Fd4E84370Ac) |
| State | **Open**: it has held `CURATION_SIGNER` since block 12,227,881 and `PLATFORM` since block 12,227,882 |
| r9's addresses | [`core-1795840548.json`](../../deployments/11155111/core-1795840548.json); the [Sepolia README](../../deployments/11155111/README.md#sepolia-r9-28-november-2026-earlier-instance-with-an-open-gate) describes the deployment |
| What ran through it | [flows-r9.md](../../deployments/11155111/flows-r9.md) |

Closing r9's gate takes the same two revocations by the network Safe, on r9's manager. The
`gateRevoke` step of the current scripts reads the renamed getter, so it does not plan them for
r9. Run the step from a checkout that predates the rename, or send the two `revokeRole` calls
through the Safe by hand.

## What the gate is

| It holds | So that | How |
| --- | --- | --- |
| `CURATION_SIGNER` (role 4) | anyone can register a package | The gate's `isValidSignature` approves any package root |
| `PLATFORM` (role 8) | anyone can create a collection | `createCollection` forwards to `Stream6529.createCollection` |

The curation verifier accepts a contract as a signer through ERC-1271. The gate's
`isValidSignature` says yes to one kind of digest only: the verifier's approval of a package
root, with the gate's own evidence hash for that root, at the gate's current signer epoch. It
answers no to an acceptance, a move and every other digest, so the gate cannot sign for an
artist. The artist of a work is still the wallet that signs its acceptance and its move.

The gate's one state-changing call is `createCollection`. It has no owner, no setter, no
`receive` and no `fallback`, and it holds no funds. Its tests are in
[`SepoliaOpenGate.t.sol`](../../test/sepolia/SepoliaOpenGate.t.sol).

Collections have no owner in 6529 Stream. Any package item can name any collection, so on an
open instance anyone can add a work to a collection someone else created.

`PLATFORM` also maps to `WorkDelivery.addLocator` and `StatementLog.appendPlatform`. The gate
has no code that calls them.

## Open and close the gate

All steps go through [`flows.ps1`](flows.ps1); [`OpenGate.s.sol`](OpenGate.s.sol) plans them.
Run them after the deployment, the Safe's `acceptNetwork` and the read-back, which is
`VerifyCore.s.sol` ([runbook](../README.md#sepolia)).

| Step | What it does | Who signs |
| --- | --- | --- |
| `-Step gateState` | Prints the gate's address, whether it exists and which roles it holds | Nobody |
| `-Step gateDeploy` | Creates the gate through the canonical CREATE2 factory. The address depends only on the gate's code and the instance's `CurationVerifier` and `Stream6529`, so it is known before the gate exists | The keeper key (any account can) |
| `-Step gateGrant` | The network Safe calls `grantRole(4, gate, 0)` and `grantRole(8, gate, 0)` on the manager: two Safe transactions | Two Safe owners |
| `-Step gateRevoke` | The Safe revokes both roles, which closes the gate | Two Safe owners |
| `-Step gateCollection -From <role> -Name <name>` | Creates a collection through the gate | The account that `-From` names |
| `-Step gatePackage` | The `package` step with the gate's approval: no curation signer, no curator statement | The keeper key and the artist |

The network grants the roles after deployment, because the genesis file cannot. The gate's
constructor takes the instance's verifier and Stream, which exist only after the deployment. A deployment's genesis file is also allowed to differ from the committed
policy only in its network and its holders: three pausers, two curation signers and one key
each for the rest. The network is the admin of both roles with no delay, so each grant is one
Safe transaction that takes effect at once.

To close the gate, revoke the roles. The revocation takes effect at once, like the grant.
`PackageRegistry.killSignerApprovals(gate)` also takes effect at once, and it stops the
packages the gate approved before. `CurationVerifier.disableSigner(gate)` also takes effect at
once, but it stops only the gate's package approvals. It does not stop `createCollection`: the
gate forwards that call while it holds `PLATFORM`, so revoke `PLATFORM` to close that path.
`enableSigner`, which restores the approvals, is a 7-day action.

`VerifyCore.s.sol` compares the manager's role logs with the genesis file, so at the chain's
head it reports the gate's two grants as differences. Run the read-back in this order:

1. Before `gateGrant`, run it at the head, then complete the record with
   `make_record.py --confirmed`.
2. After `gateGrant`, run it with `ALLOW_GOVERNANCE_CHANGES=1`, which prints the two differences
   and goes on, or with `--fork-block-number` at a block before the grants.

## The curated flow through the gate

Addresses come from the instance's deployment record, a JSON object of `<name>: <address>`
pairs. For r13 it is [`core-1797299760.json`](../../deployments/11155111/core-1797299760.json). ABIs are in
[`abi/`](../../abi/). `gateState` prints the gate's address; on r13 it is
`0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A`. On another instance it differs, because it
depends on the gate's code and on that instance's `CurationVerifier` and `Stream6529`.

Every step is an ordinary transaction or an EIP-712 signature (`eth_signTypedData_v4`) by the
connected wallet, called `W` here. Steps 1 and 4 go through the gate, and step 3 uses its two
pure helpers. Every other step is the same as on an instance without a gate.

On r13, as on r12, r11 and r10, the artist created a collection through the gate. The keeper
key registered a package of ten items with the gate's attestation, the artist accepted it and
`SaleStarter.start` started the sales ([flows-r13.md](../../deployments/11155111/flows-r13.md),
[flows-r12.md](../../deployments/11155111/flows-r12.md)).

### 1. A collection (optional)

Use an existing collection ID (1 to `Stream6529.collectionCount()`), or create one:

```solidity
SepoliaOpenGate.createCollection(string name, bytes32 metadataHash) returns (uint256 collectionId)
```

- `name`: the collection's name. `metadataHash`: any hash of a metadata document (not read on chain).
- Events: `Stream6529.CollectionCreated(collectionId, name, metadataHash)` and the gate's
  `CollectionOpened(collectionId, creator, name, metadataHash)`.

### 2. The files (`ContentStore`, open to anyone on every instance)

A work needs a primary media file and a descriptive record (JSON). For each file:

```solidity
ContentStore.writeChunk(bytes data) returns (bytes32 hash, address pointer)   // each chunk, at most CHUNK_SIZE() bytes
ContentStore.registerManifest(bytes32[] chunkHashes, uint256 length, uint8 encoding,
                              string mimeType, bytes32 sha256Hash) returns (bytes32 fileId)
ContentStore.manifestId(...same arguments...) returns (bytes32 fileId)        // pure: the ID before sending
```

- `chunkHashes`: `keccak256` of each stored chunk, in order. `length`: the stored length in bytes.
- `encoding`: 0 for the bytes as they are (1 gzip, 2 base64, 3 gzip then base64).
- `mimeType`: for example `image/png`, `application/json`. `sha256Hash`: SHA-256 of the decoded bytes.
- Write the record's chunks, because the renderer reads the record for `tokenURI`. The media can
  be registered without its chunks (`registerManifest` without `writeChunk`). The file is then
  served off chain.
- Event: `ManifestRegistered(fileId, …)`. A file registered already keeps its ID; skip it.
- **Every work needs its own media bytes**, because Stream mints a content hash once.

### 3. The item and its package root

Build the `PackageItem` ([`PackageTypes.sol`](../../src/interfaces/types/PackageTypes.sol)). For
a work by one artist:

| Field | Value |
| --- | --- |
| `kind` | 0 for an original, 1 for an edition master |
| `collectionId` | The collection |
| `contentHash` | SHA-256 of the primary media |
| `mediaHash` | `gate.mediaHashOf(media)`, where `media` is `[(fileId, sha256, role)]`, the primary file first with role 0 |
| `recordFileId` | The record's file ID |
| `parties` | `[(W, 0)]`: the wallet, as the lead artist |
| `payees` | `[(uint160(W), address(0), 100000)]`: everything to the artist's account |
| `license` | `("CC0-1.0", StreamWorkFacts6529.cc0TextFileId())` |
| `seedPolicy`, `seed` | 0 and `bytes32(0)` |
| `sale` | `(keccak256("ENGLISH_AUCTION"), address(0), "0x")` |
| `edition` | Original: `(0, address(0), bytes32(0), "0x")`. Master: `(maxCount, address(0), keccak256("UNIFORM_AUCTION"), "0x")`, `maxCount` 0 for no cap |

```solidity
SepoliaOpenGate.oneItemPackage(PackageItem item) returns (bytes32 itemHash, bytes32 packageRoot)   // pure
```

A package of one item has an empty proof, and its root is its leaf. For several items the root
is a Merkle root of sorted-pair keccak256 hashes over the leaves `keccak256(itemHash)`.
[`StreamHashing.sol`](../../src/interfaces/types/StreamHashing.sol) computes the leaf and
verifies a proof against a root. It does not build a tree: build it off chain, for example with
the OpenZeppelin merkle-tree library's `StandardMerkleTree`, in the layout that file's header
comment gives.

### 4. Register the package

```solidity
SepoliaOpenGate.attestationOf(bytes32 packageRoot) returns (bytes32 evidenceHash, bytes attestation)   // view
PackageRegistry.registerPackage(bytes32 packageRoot, bytes32 evidenceHash, bytes attestation)
```

- Pass the two values `attestationOf` returns, unchanged. Any account can send the transaction.
- Event: `PackageRegistered(packageRoot, evidenceHash, verifier, signer)`, with `signer` the gate.
- A root registers once. If `PackageRegistry.packageOf(root)` answers status 1 (approved), skip
  the step.
- A revert with `PackageExists` shows only that the root was registered before. Read
  `packageOf(root)` and continue only on status 1. Status 2 (revoked) includes a root whose
  signer's approvals `killSignerApprovals` killed after it was registered. Such a root cannot be
  registered again, so the package needs a new root.

### 5. The artist accepts the package (a signature, then a transaction anyone sends)

Typed data, domain `{ name: "6529 Stream Package Registry", version: "1", chainId: 11155111,
verifyingContract: PackageRegistry }`:

```
PackageAcceptance(bytes32 packageRoot,address account,bytes32 profileId,bytes32 profileDocHash,uint64 deadline)
```

```solidity
PackageRegistry.acceptPackage(bytes32 packageRoot,
    (address account, bytes32 profileId, bytes32 profileDocHash, uint64 deadline) acceptance,
    bytes proof) returns (uint256 artistId)
```

- `account`: `W`. `deadline`: a Unix time after which the signature is void.
- `profileId`, `profileDocHash`: on a wallet's first acceptance, any two values; they become the
  account's profile fields, and every later acceptance must repeat them
  (`Accounts.artist(artistId)` reads them back).
- `proof`: the wallet's 20 bytes followed by the 65-byte signature.
- The first acceptance creates the wallet's account; its artist ID is `uint160(W)`.
- Event: `PackageAccepted(packageRoot, artistId, account)`. The step is done already when
  `PackageRegistry.acceptedAs(root, W)` is nonzero.
- `PackageRegistry.acceptanceDigest(root, acceptance)` answers the digest, so you can check
  your encoding against it.

### 6. The artist signs the move, and the 1/1 starts

Typed data, same domain:

```
MoveToStream(bytes32 packageRoot,bytes32 itemHash,uint256 nonce,uint64 deadline)
```

- `nonce`: the artist's next unused move nonce, counted from 0
  (`PackageRegistry.isMoveNonceUsed(artistId, nonce)`).
- The request is `abi.encode` of one `StreamMintRequest` tuple:
  `(packageRoot, item, proof, (nonce, deadline, signature))`, where `proof` is `[]` and
  `signature` is the wallet's 20 bytes followed by the signature.

Then one of:

```solidity
// (a) one transaction: the auction, the payout vaults and the work's record. No bid.
SaleStarter.start(address auction, address stream, bytes request,
                  (bytes32 fileId, bytes32 sha256, uint8 role)[] media) returns (uint256 saleId)

// (b) the start with a first bid by the sender (at least the opening bid, 0.05 ETH)
EnglishAuction.startWithBid(address stream, bytes request, address recipient) payable returns (uint256 saleId)
StreamWorkFacts6529.open(address stream, uint256 tokenId, PackageItem item, MediaFile[] media)   // afterwards, by anyone
```

- `auction`: `EnglishAuction`. `stream`: `Stream6529`. `recipient`: `address(0)` for the sender.
- Any account can send either. The signed move authorizes the start, and it is used once.
- Events: `EnglishAuction.SaleStarted(saleId, token, tokenId, saleKind, currency, price, startTime, endTime)`,
  `Stream6529.WorkMinted(tokenId, collectionId, artistId, minter, serial, facts)`,
  `StreamWorkFacts6529.RecordOpened(token, tokenId, item, media)`, and with (b)
  `EnglishAuction.BidPlaced`.
- `saleId` is `EnglishAuction.saleIdOf(stream, tokenId)`. The auction runs 86,400 seconds
  (24 hours) on r11 to r13, and 3,600 seconds on r10. A bid in the last 15 minutes moves the
  end to 15 minutes after that bid.

### 7. The edition sale (edition masters only), right after the start

```solidity
UniformEditionAuction.open(address editions, uint256 masterTokenId, bytes data) returns (uint256 saleId)
```

- `editions`: `StreamEditions6529`. `data`: `abi.encode(item, packageRoot, proof)`. Anyone sends it.
- Events: `UniformEditionAuction.AuctionOpened(saleId, token, id, master, maxCount, terms, closeAt)`
  and `StreamEditions6529.EditionCreated`. The edition's ID is the master's token ID.
- It closes 15 minutes after the 1/1 ends (`endTimes(saleId)`).

### 8. Bids (any wallet)

```solidity
EnglishAuction.minimumBid(uint256 saleId) returns (uint256)
EnglishAuction.bid(uint256 saleId, address recipient) payable                    // BidPlaced; the outbid bidder: Credited
EnglishAuction.claim(address to) returns (uint256 amount)                        // an outbid bidder pulls its ETH; Claimed

UniformEditionAuction.stepPrice(uint256 saleId, uint256 step) returns (uint256)  // steps 0 to 335, 0.0001 ETH at step 0
UniformEditionAuction.bid(uint256 saleId, uint256 step, uint256 quantity) payable returns (uint256 bidId)
```

An edition bid pays exactly `stepPrice * quantity`. Its `BidPlaced` event carries the `bidId`.

### 9. After the end (anyone settles)

```solidity
EnglishAuction.settle(uint256 saleId)                                   // SaleSettled; Stream6529.PrimarySale
UniformEditionAuction.settle(uint256 saleId, uint256[] order) returns (bool settled)
UniformEditionAuction.claimBid(uint256 saleId, uint256 bidId, address to) returns (uint256 unitsWon, uint256 refund)
UniformEditionAuction.claimBidFor(uint256 saleId, uint256 bidId)        // by anyone; the refund is credited
UniformEditionAuction.claim(address currency, address to)               // pulls a credited refund; currency address(0)
SplitFactory.release((uint256 artistId, address account, uint32 share)[] payees, bytes32 salt, address asset, uint256 index)
```

- The edition's `order` is `settlementOrder(saleId)` before the first settle call and
  `settlementOrderFor(saleId, sender)` after it; repeat until `settle` answers true.
  Events: `AuctionCleared`, `AuctionSettled`, `BidClaimed`.
- `release` pays the artist from the work's seller vault. The artist's wallet sends it with the
  item's `payees`, salt `bytes32(0)`, asset `address(0)` and the payee's index.
- [Buying, bidding, settling](../../docs/integrators/buying-bidding-settling.md) documents these
  calls, and [Events and indexing](../../docs/integrators/events-and-indexing.md) their events.

### The Independent path

The gate does not touch the Independent path. An artist deploys its own contract from the
approved template, lists it and approves each work itself, as the
[Independent Stream specification](../../docs/spec/independent-stream.md) sets out. The
`independent*` steps of `flows.ps1` run that path.

## What differs from r8

r8 is the instance deployed before r9, on 23 November 2026. It has no gate.

| | r8 | r9 to r13 with the gate open |
| --- | --- | --- |
| Addresses | [`core-1795440624.json`](../../deployments/11155111/core-1795440624.json) | r9: [`core-1795840548.json`](../../deployments/11155111/core-1795840548.json)<br>r10: [`core-1795871904.json`](../../deployments/11155111/core-1795871904.json)<br>r11: [`core-1796556948.json`](../../deployments/11155111/core-1796556948.json)<br>r12: [`core-1796927916.json`](../../deployments/11155111/core-1796927916.json)<br>r13: [`core-1797299760.json`](../../deployments/11155111/core-1797299760.json) |
| Code | `main` at `961bc956` | r9: `main` at `355a7a71`<br>r10: `main` at `c6d49658`<br>r11: `main` at `aa6fa59b`<br>r12: `main` at `75eb6977`<br>r13: `main` at `83b9ac91` |
| Registering a package (step 4) | The attestation is a curation signer's signature, made by the operator | The attestation comes from `gate.attestationOf(root)`, with no signature |
| The curator's statement | Appended by the curator key after registration (not required by any contract) | Left out |
| A collection (step 1) | Created by the platform key | `gate.createCollection`, by anyone |
| Everything else | | The same calls |

Apart from the gate's own functions, every function named in the steps has the same signature
on r8 to r13. At `355a7a71`
`Accounts`, `EnglishAuction` and `PackageRegistry` gained functions, so use that commit's ABIs
for r9. r10 makes the same calls under the name 6529 Stream, so every signing domain differs
from r9's. r11, r12 and r13 make them under the same name as r10. No signed type changed
between r12 and r13.

The ABIs in [`abi/`](../../abi/) are r13's. For r10, r11 and r12 use those of the
`v1.0.0-rc.4` tag, which are r12's. Those of r10 and r11 are the same except for two custom
errors r12 adds: `IndependentStreamModuleMissing` in `StreamTerms` and `NotRecordsModule` in
`WorkRules`. Three entries changed between r12 and r13:

- `editionOf` of the editions contracts returns one more member, `royaltyRateLocked`;
- `IndependentStreamRegistry.itemOf` returns one more member, `approver`;
- the `ItemApproval` event has one more indexed parameter, `wallet`, so its topic changed.

Everything else r13 adds is a new function, event or error. The editions contracts gain
`lockRoyaltyRate` and `RoyaltyRateLocked`, `StreamTerms` gains `lockEditionRoyaltyRate`,
`StreamDirectory6529` gains `MIN_UNCLAIMED_PERIOD` and `IndependentStream6529` gains
`pendingModuleAnnouncer`. The new errors are `UnclaimedPeriodTooShort`,
`CollectionNameTooLong`, `AnnouncerNotArtist`, `NoEdition` and `RoyaltyRateNotLocked`.

Each instance's curation signers and platform key keep their roles on r9 to r13, so the
operator's own flows run as on r8.

## Gas

The first column was measured on 28 November 2026 on a local anvil fork of Sepolia, before the
broadcasts. Anvil applies Prague gas costs (`evm_version = "prague"` in `foundry.toml`). The
rows with no Sepolia figure come from the fork run before r9's broadcast, and the others from
the run before r10's.

The second and third columns are the receipts on r10 and r11, for the steps that ran there
([flows-r10.md](../../deployments/11155111/flows-r10.md),
[flows-r11.md](../../deployments/11155111/flows-r11.md)). Sepolia runs the Glamsterdam fork,
which reprices state creation, so each of those steps cost between 2.5 and 6.9 times its first
figure.

Three fork figures differ from the Prague replay of the same r10 transaction in flows-r10.md: a
role grant (110,887 against 116,205), `acceptPackage` (229,900 against 229,912) and
`SaleStarter.start` (751,300 against 751,313). The other six agree, except that the
`registerManifest` of one of the ten records replayed at 147,958 against 147,970.

| Step | Local fork | r10 (Sepolia) | r11 (Sepolia) |
| --- | ---: | ---: | ---: |
| Deploy the gate | 842,766 | 5,782,064 | 5,782,064 |
| Each role grant (the Safe's `execTransaction`) | 110,887 | 294,245 | 294,245 |
| `gate.createCollection` | 135,150 | 481,930 | 481,930 |
| A record: `writeChunk` and `registerManifest` (for one of r10's ten records, `registerManifest` used 581,858) | 120,842 and 147,970 | 621,958 and 581,870 | 621,958 and 581,870 |
| A media file registered only | 145,436 | 579,336 | 579,336 |
| `registerPackage` with the gate's attestation | 112,693 | 284,033 | 284,033 |
| `acceptPackage` (the first: it creates the account) | 229,900 | 841,752 | 841,732 |
| `SaleStarter.start` (the instance's first sale) | 751,300 | 2,763,049 | 2,763,059 |
| `startWithBid`, then `StreamWorkFacts6529.open` | 386,373 and 206,212 | | |
| `UniformEditionAuction.open` | 400,591 | | |
| A 1/1 bid; an edition bid | 74,182; 86,127 | | |
| 1/1 `settle`; edition `settle` (two bids) | 137,186; 149,727 | | |
| `claimBid`; `claim` of an outbid 1/1 bid | 74,168; 31,996 | | |
| `release` to the artist | 101,658 | | |
