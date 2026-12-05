# Content store uploader tooling

These commands prepare the transactions that put a work's bytes into the
[content store](../../src/content/README.md), and verify or rebuild a stored file
from the chain. An artist, a collector or the network runs them. They implement
the upload flow of
[ADR 0001 section 8](../../docs/adr/0001-v1-scope.md#8-works-content-and-storage).
They have to agree with `ContentStore` byte for byte, because a different chunk
hash or file ID names a different file.

The tooling needs Python 3.12 and uses the standard library only. It signs and
sends nothing, and it never handles a private key: you send the transactions it
emits with your own signer. It is pre-audit software, like the contracts.

```bash
python -m tools.content plan art.png --mime image/png --encoding base64
python -m tools.content calls art.png.content.json --store 0xSTORE --schedule glamsterdam
python -m tools.content verify  --rpc "$ETH_RPC_URL" --store 0xSTORE 0xFILEID
python -m tools.content rebuild --rpc "$ETH_RPC_URL" --store 0xSTORE 0xFILEID -o art.png
python -m tools.content cid art.png                     # the ipfs:// locator (offline)
```

Run the commands from the repository root. They exit with `0` on success, `1`
when the file did not verify or is incomplete, and `2` on bad input or an
unreachable endpoint.

Use `--schedule glamsterdam` for Sepolia, which has priced state creation under
Glamsterdam since 6 October 2026. Gas limits computed for Prague run out of gas
there ([Gas](#gas-schedules-the-cap-and-quotes)).

## Commands

### `plan FILE --mime TYPE --encoding identity|gzip|base64|gzipbase64`

Produces the exact stream the store holds, cuts it into chunks, and writes a
JSON manifest.

1. Applies the encoding (gzip with the [fixed profile](#gzip-profile), base64
   with the RFC 4648 section 4 alphabet, `=` padding and no line breaks).
2. Decodes the stored stream and encodes the result again. For media, the two
   streams must be identical, or `plan` makes no plan. With `--already-encoded`,
   a difference is recorded as `"reproducible": false`.
3. Cuts the stream into chunks of exactly `CHUNK_SIZE` (24,575) bytes, the last
   one shorter, and rejects a stream that is empty or needs more than
   `MAX_CHUNKS` (4,096) chunks. The input file size is checked first, so an
   oversize file is refused before it is read.
4. Hashes each chunk (`keccak256`), computes the SHA-256 of the **decoded**
   media, and computes the file ID exactly as `ContentStore.manifestId` does.
5. Validates the MIME type with the contract's rule (lowercase `type/subtype`
   from `[a-z0-9+._-]`, one slash, at most 64 bytes).
6. For `base64` and `gzipbase64`, checks the stored text against the
   [attestation rule](#base64-attestation) and refuses a stream that
   `attestBase64` would revert on, before any transaction pays for it.

`plan` writes the manifest to `<FILE>.content.json`, or to the path `-o` names.
It also writes the exact stored bytes beside the manifest, under the manifest's
name with `.json` replaced by `.stored` (`art.png.content.stored`). It skips
that copy when the stream is the input file itself and the file is in the
manifest's directory.

**For a gzip or base64 encoding, publish that `.stored` stream to Arweave or
IPFS as a locator next to the decoded media.** The file ID commits to those
exact bytes. Gzip output depends on the compressor, so nobody can promise to
reproduce the stream later
([Works and storage](../../docs/spec/works-and-storage.md#concepts)).

`plan` also prints a [cost quote](#cost-quotes) for putting the file on chain
under each gas schedule, as total gas and as ETH at `--gwei` per gas
(default 1). The quote covers the registration, one write per distinct chunk,
and the attest calls of a base64 file. It is what a collector pays to make a
work on-chain complete. With `--part-size BYTES`, `plan` also quotes writing
each chunk as parts of that size joined by `linkChunk`, so you can compare
whole chunks with parts under both schedules.

`--already-encoded` takes a stream you already have, for example one fetched
from Arweave, in place of media. The stream must decode cleanly. The media
SHA-256 comes from the decoded bytes. The manifest records whether this tool's
encoder produces the same stream: `"reproducible": false` marks a valid gzip
stream that another compressor made.

### `calls MANIFEST --store ADDRESS`

Emits the ordered transactions and sends none. Two of the names it gives them,
`writeListChunk` and `writePart`, are not functions of the store: both label
ordinary `writeChunk` calls.

1. The registration, first by default. `--register last` puts it after the
   chunks. For a manifest of up to 16 chunks it is one `registerManifest`. For
   a larger one, `calls` writes the chunk-hash list as list chunks
   (`writeListChunk`, 767 hashes each) and registers the same file ID with one
   small `registerManifestList`. `--manifest one|list` forces either form. One
   call stores a slot per hash, so it grows with the file: for 512 chunks the
   model gives 12.1M gas under Prague, 72% of the transaction cap, against 4.2M
   as a list.
2. The chunks: one `writeChunk` per distinct chunk. A file that repeats a
   chunk needs it stored once. With `--part-size BYTES`, `calls` writes each
   chunk longer than BYTES as parts of that size (`writePart`) and one
   `linkChunk`, which stores the same chunk with the same hash. BYTES is 8,192
   to 24,575, and 8,192 when `--part-size` has no value. A full chunk is then
   at most 3 parts, the most the default renderer reads in one chunk. That cap
   is one of those that keep `tokenURI` within the 8M gas of `RND-26`.
   Parts keep every transaction small if code deposits are ever repriced or
   capped per transaction. With 8,192-byte parts they cost about 6% more gas
   under Prague and about 3% more under Glamsterdam.
3. The attestation, for a `Base64` or `GzipBase64` file: `ceil(chunks / N)`
   calls to `attestBase64(fileId, N)`, where `--attest-chunks N` defaults
   to 48. They come last, after the manifest is registered and every chunk is
   stored, because [attestation](#base64-attestation) reads the chunks.
   `--no-attest` leaves them out.

`calls` writes three things:

- the ABI-encoded calldata of each transaction, in
  `<manifest>.calls/NNN-<name>.calldata`;
- `calls.json`, for programs. For each transaction it holds the gas estimate
  with its regular and state parts, and the recommended gas limit with where it
  came from. For the whole set it holds the schedule, the cost quotes and any
  warnings;
- `send.sh`, a script of `cast send` lines, which `calls` also prints to
  stdout. `--json` prints `calls.json` in its place.

Gas options (see [Gas](#gas-schedules-the-cap-and-quotes)):

- `--schedule prague|glamsterdam` prices every transaction and sets its gas
  limit. `prague` is the default. Use `glamsterdam` on a chain that runs it, such
  as Sepolia. With `--only-missing` or `--gas-limits rpc`, `calls` asks the endpoint for its
  chain ID and refuses `prague` on Sepolia.
- `--gas-limits rpc` (needs `--rpc`) takes each gas limit from the node's
  `eth_estimateGas` plus 10 percent, in place of the model's. A call the node
  cannot estimate keeps the model's limit, with a warning. Two kinds of call
  cannot be estimated: an attest call reverts until every chunk it reads is
  stored, and a node with the default 50M RPC gas cap refuses a larger call. The quotes
  always come from the model.
- `--block-gas GAS` is the target chain's block gas limit. The default is
  60,000,000. Sepolia's blocks were 200M on 11 October 2026. Under `glamsterdam` no gas limit
  is set above it, and a transaction that would not fit a block is flagged.
- `--gwei PRICE` is the gas price for the cost quote (default 1).

Before emitting anything, `calls` checks the stored stream against the manifest
again: the length, every chunk hash, and the SHA-256 of the decoded media. It
refuses a manifest whose `fileId` is not the hash of its own fields.

`--only-missing --rpc URL` asks the chain and drops what it already has:

- a registered manifest;
- any chunk the store already holds. Once the manifest is registered, `calls`
  finds these, whole or linked, with `firstMissing` over ranges of 256 chunks.
  Before that it finds only the chunks stored whole, by their pointers;
- any part or list chunk already written;
- the attest calls, if `isBase64Attested` is already true.

That is how you resume a stopped upload, and how a collector finishes an upload
the artist started. The cost quote is then what finishing costs. Pass the same
`--part-size` and `--manifest` as the first run. Against a store that has no
`attestBase64`, `calls` warns and emits no attest calls.

Run `send.sh` yourself, with your own signer:

```bash
export ETH_RPC_URL=...                 # your endpoint
export SIGNER="--account my-keystore"  # or --ledger, --trezor, ...
bash art.png.content.calls/send.sh
```

`SIGNER` holds your `cast` signer flags. Never put a raw private key in it or in
shell history. Each line reads its calldata from a file, because a full chunk is
about 49,000 hex characters. **On Windows, run `send.sh` from WSL, Linux or
macOS:** a native Windows process takes a command line of at most about 32,000
characters. You
can also feed the calldata files, which `calls.json` lists, to any other
sender, such as ethers, viem or a Safe transaction builder.

### `verify --rpc URL --store ADDRESS FILEID`

`verify` only reads: it sends `eth_call` and `eth_getCode` and nothing else. It
takes neither the RPC endpoint's nor the contract's word for a hash, and
recomputes each one from the bytes it reads:

- checks there is a contract at the address and that its `CHUNK_SIZE` and
  `MAX_CHUNKS` are the ones this tool hashes with;
- reads `fileInfo` and every `chunkHash`, recomputes the file ID from them
  and compares it with the one you asked for;
- asks `missingChunks` and reports which chunks are missing, then reads each
  present chunk with `readChunk` and re-hashes it;
- once complete, checks the length, decodes the stored bytes and compares the
  SHA-256 with the declared one, and reports whether this tool's encoder
  reproduces the stored stream (informational);
- for a `Base64` or `GzipBase64` file, reports whether it is base64-attested
  (`isBase64Attested`) and how many `attestBase64` calls it still needs, and
  checks the stored text against the attestation rule. A complete, correct file
  that is not attested yet still verifies, because its bytes are right, but
  renderers do not inline it. `--require-attested` makes that case exit 1. A
  store that says a file is attested while its text fails the rule is the wrong
  store, or the RPC endpoint is answering falsely, and `verify` reports it as a
  problem.

`--json` prints the report as JSON. The output never contains the RPC URL, which
usually carries an API key: errors name only its scheme, host and port. `--rpc`
defaults to `$ETH_RPC_URL`.

### `rebuild --rpc URL --store ADDRESS FILEID -o OUT`

Runs the same verification and writes the decoded media only if every check
passed. The write is atomic, and never replaces an existing file without
`--force`. `--stored` writes the stored (encoded) stream in place of the media:
that stream is what you publish again to Arweave or IPFS.

### `cid FILE`

Prints the IPFS CID of the file's exact bytes under the fixed profile of
[ADR 0001 section 8](../../docs/adr/0001-v1-scope.md#8-works-content-and-storage), and the
`ipfs://` locator `WorkDelivery.addLocator` accepts for it. The command works offline: it reads
only the file, one chunk at a time, so a file of any size works.

The profile is CIDv1, sha2-256, raw leaves, a fixed 262,144-byte chunker and the balanced
UnixFS layout with at most 174 links per node, in lowercase base32. A file of at most one chunk
is a single raw block (`bafkrei...`, the SHA-256 of the file); a larger file's root is a dag-pb
node (`bafybei...`). It is what kubo prints with its default import settings for

```bash
ipfs add --only-hash --quieter --cid-version=1 --raw-leaves --chunker=size-262144 FILE
```

Pin with the same settings. Each of these gives another CID for the same bytes:

- another chunker, layout (`--trickle`), CID version or hash, or `--inline`;
- a kubo configured with another `Import.UnixFSFileMaxLinks` or `Import.UnixFSChunker`, for
  example the `unixfs-v1-2025` profile's 1 MiB chunks.

Never use the output of `ipfs add -w` (`--wrap-with-directory`). Its last line is the CID of
the wrapping directory, and `WorkDelivery` refuses a path under it (`ipfs://<dir>/art.png`) as
a locator. The command repeats these warnings on stderr, and `-q` silences them. For a gzip or
base64 encoding the locator names the stored stream, so run `cid` on `plan`'s `.stored` file.

`--json` prints the CID, the locator, the size, the number of chunks, the root's kind and depth,
the kubo command, and `locatorAccepted`: whether the locator passes the tool's copy of the
`WorkDelivery` rule.

`test_cid.py` checks the command against:

- the published CIDs of an empty file and of `hello world`;
- the root blocks of [IPIP-0499](https://specs.ipfs.tech/ipips/ipip-0499/)'s own test fixtures
  (`golden/ipip-0499-blocks.json`). Each is authenticated by its CID and encoded again byte for
  byte. Among them are kubo's 174-link node and its rebalanced two-level root;
- an independent statement of the balanced layout at small sizes;
- Python's base32;
- kubo itself, whenever `ipfs` is on the `PATH`.

`golden/cid-vectors.json` and the generated `test/content/tooling/CidGoldenData.sol` carry the
golden CIDs into Foundry. There `CidGolden.t.sol` adds each as a locator on a deployed
`WorkDelivery` and derives the raw ones again from their SHA-256.

## How it maps to the contract

| Rule | Contract | Here |
| --- | --- | --- |
| Chunk size | `CHUNK_SIZE = SSTORE2.MAX_CHUNK_LENGTH = 24_575` | `plan.CHUNK_SIZE` |
| Chunk count | 1 to `MAX_CHUNKS = 4096` | `plan.check_stored_length` |
| Parts of a linked chunk | 1 to `MAX_PARTS = 256`, any sizes | `plan.split_parts` |
| Parts the renderer reads | at most 3 a chunk (`Renderer.MAX_PARTS_PER_CHUNK`, `RND-26`), so a part is 8,192 to 24,575 bytes; `--part-size` alone means 8,192 | `plan.check_part_size`, `RENDERED_MAX_PARTS`, `DEFAULT_PART_SIZE` |
| Hashes per list chunk | 767 (`CHUNK_SIZE // 32`) | `plan.list_chunks` |
| Layout | every chunk but the last is full | `plan.split_chunks` |
| Chunk hash | `keccak256(chunk)` | `keccak.keccak256` (pure Python, not `hashlib.sha3_256`) |
| File ID | `keccak256(abi.encode(bytes32[] chunkHashes, uint256 length, uint8 encoding, string mimeType, bytes32 sha256Hash))` | `plan.manifest_id` |
| `length` | the **stored** length | same |
| `sha256Hash` | SHA-256 of the **decoded** media | `plan.plan_from_media` |
| MIME type | `_requireMime` | `plan.validate_mime` |
| Calldata | `writeChunk(bytes)`, `registerManifest(...)` | `abi.encode_write_chunk`, `abi.encode_register_manifest` |

The file ID is not a content-uniqueness key: it also binds the MIME type and the
encoding. Uniqueness checks belong on `mediaSha256`, which is the same for every
encoding of the same media.

## Gzip profile

The profile is fixed, so this tool reproduces a stream from its media:

- header `1f 8b 08 00 00000000 02 ff`: deflate, no flags (no file name, no extra
  field, no comment), **MTIME 0**, XFL 2, OS 255 (unknown), written by hand
  because zlib's own wrapper writes a platform-dependent OS byte;
- raw deflate from **zlib at level 9**, memLevel 8, window 15, default strategy;
- trailer: CRC-32 and size modulo 2^32.

Decoding is strict: exactly one gzip member, correct CRC and size, no trailing
bytes, output of at most 512 MiB, canonical base64 only. You can still store a
gzip stream another compressor made (`plan --already-encoded`). This tool
cannot reproduce it from the media.

The deflate bytes depend on the zlib implementation: forks such as zlib-ng
produce other bytes than stock zlib for these settings. So `plan` checks reproduction again on the
machine it runs on, the manifest records the zlib version, and you must keep
and publish the encoded stream itself.

## Base64 attestation

A renderer copies the stored text of a `Base64` or `GzipBase64` file verbatim
into token JSON and `data:` URIs. The store never looks at bytes while chunks
are uploaded, so such a file is known to be base64 only after
`ContentStore.attestBase64(fileId, count)` has validated it. Anyone can call it.
Each call validates up to `count` chunks, a number the caller chooses, and you
repeat it until it returns true. The store keeps no way to undo an attestation,
and the renderer checks `isBase64Attested(fileId)`.

`base64_attestation_problem` in [`encoding.py`](encoding.py) mirrors the rule:

- the length is a multiple of 4;
- every byte is in `[A-Za-z0-9+/]`;
- `=` appears only as the last one or two bytes of the whole text. Padding can
  straddle the last chunk boundary.

The rule does not check canonical trailing bits. Anything else makes the call
revert with `ContentBase64Invalid(fileId, chunk)` or
`ContentBase64LengthInvalid`: the URL-safe `-` and `_`, whitespace, a quote, a
backslash, a byte of `0x80` or more, or `=` in the middle.

- Before they emit anything, `plan --already-encoded` and `calls` run the
  rule on the stored text. They refuse a stream that fails on chain, and name
  the chunk the contract reports. Text this tool encodes itself always passes.
- `calls` appends the attest calls, `ceil(chunks / 48)` of them by default:
  1 for up to 48 chunks (about 1.18 MB), 2 for 49 to 96, and 86 for the
  4,096-chunk maximum. Each is the same 68 bytes of calldata,
  `attestBase64(fileId, 48)`, and each carries its own gas estimate.
- `verify` reports whether the file is attested.

The attest calls come last because each call reads the chunks it validates. A
call that reaches the file's last two chunks also reads the end of the file to
find the padding. It cannot succeed before the manifest is registered and the
last one or two chunks are stored. A call that stops before the last two chunks does not
need the end of the file. The tool still sends every attest call last, so that
every upload has one order. A call on a file that is already attested
changes nothing and returns true.

Whoever calls `attestBase64` pays for it. Measured with Foundry under Prague
rules, it costs about 175,000 gas per chunk. A full call of 48 distinct chunks
is then about 8.5M gas, about half the EIP-7825 cap of 16,777,216 gas on a
transaction. A 512-chunk file costs about 90M gas, and a 4,096-chunk file
about 720M.
Attestation only reads chunks, so Glamsterdam adds only the new slot that
records it: about 89,000 gas once per file.

## Manifest JSON

`schema` is `6529-stream/content-plan/v1`. The manifest is deterministic: it has no
timestamps, and its keys come in a fixed order.

```json
{
  "schema": "6529-stream/content-plan/v1",
  "fileId": "0x...",
  "mimeType": "image/png",
  "encoding": "base64",
  "encodingId": 2,
  "mediaSha256": "0x...",
  "mediaLength": 268,
  "storedLength": 360,
  "storedSha256": "0x...",
  "chunkSize": 24575,
  "chunkCount": 1,
  "chunkHashes": ["0x..."],
  "reproducible": true,
  "storedFile": "art.png.content.stored",
  "source": "art.png"
}
```

Gzip encodings add an `encoder` block with the profile and the zlib version.
`calls` re-derives the file ID from the fields and rejects a manifest where it
differs, so it refuses a manifest edited without its `fileId`. It also checks
the stored stream against the manifest's length, chunk hashes and SHA-256. A
manifest edited together with its `fileId` names a different file. `storedFile` must
be a plain file name beside the manifest: a manifest from someone else cannot
point the tool at an arbitrary local file.

## Gas: schedules, the cap and quotes

`calls` prices every transaction with an offline model (`gas.py`) under one of
two schedules, and `plan` and `calls` quote both. Foundry 1.7.1 has no
Amsterdam EVM, so every `forge` gas figure in this repository is a Prague
figure; the Glamsterdam constants come from Sepolia receipts.

### Prague (the default)

[EIP-7825](https://eips.ethereum.org/EIPS/eip-7825) caps every transaction at
16,777,216 gas. The model is execution plus 21,000 plus calldata, or the EIP-7623
floor if higher. `calls` refuses to emit any transaction above the cap, warns
above three quarters of it, and sets `--gas-limit` to the estimate plus 10
percent, never above the cap.

| Transaction | Model (execution) | Measured on `ContentStore` | As a transaction |
| --- | --- | --- | --- |
| `writeChunk`, new 24,575-byte chunk | 5,107,875 | 5,020,261 | about 5.5M (33% of the cap) |
| `registerManifest`, 512 chunks, `text/html` | 11,777,200 | 11,638,687 | about 12.1M (72%) |
| `writeChunk`, 8,192-byte part | 1,749,360 | 1,710,142 | about 1.9M (11%) |
| `linkChunk`, 3 parts, 24,575 bytes | 153,575 | 114,196 to 130,196 | about 0.18M (1%) |
| `registerManifestList`, 4,096 chunks in 6 list chunks, 64-byte MIME | 2,808,200 | 2,414,947 | about 2.8M (17%) |
| `attestBase64`, the worst call (48 cold chunks, then the last chunk for the padding) | 8,790,000 | about 8,500,000 | about 8.8M (53%) |

The model prices `writeChunk` as a new chunk, the worst case. A chunk the store
already holds costs about 16,000. It prices `attestBase64` at 150,000 plus
180,000 per chunk validated. The worst call checks 48 chunks and then reads the
file's last chunk for the padding, which a call does only when it reaches the
file's last two chunks. That call measured about 8.50M against the model's
8.79M.

The model constants (`gas.py`) are upper bounds fitted to measurements, and two
Foundry tests assert that measured gas never exceeds the model:

- `UploaderGolden.t.sol` fuzzes `writeChunk` and `registerManifest` on a
  deployed `ContentStore`.
- `UploaderAttest.t.sol` measures `attestBase64` for 1, 11 and 48 chunks, and
  for both calls of a 49-chunk file. The first of those is the worst call: it
  checks 48 chunks, which reaches the second-to-last chunk, so it also reads
  the last chunk for the padding.

A whole 12.58 MB file of 512 chunks is 514 transactions and about 2.83 billion
gas, about 2.8 ETH at 1 gwei: 512 chunks, one list chunk and the registration. If you batch chunks, for example with Multicall3, three full
chunks in one transaction come to 97% to 99% of the cap, with no room for
repricing. Two per transaction (about 49 KB) come to about 66%.

### Glamsterdam

Glamsterdam reprices state creation. Sepolia has run it since 6 October 2026,
and the constants below were measured there on 11 and 12 October 2026
([`flows.md`](../../deployments/11155111/flows.md)). Mainnet can set
other parameters, so measure again before you rely on them there.

| State created | Prague | Sepolia (Glamsterdam) |
| --- | ---: | ---: |
| A byte of contract code (a chunk's bytes) | 200 | about 1,530 |
| A stored byte, with its calldata | about 218 | about 1,548 |
| A storage slot written from zero | 22,100 | about 111,000 |
| A contract creation, empty | about 53,000 | about 210,000 |

The model is the Prague model plus a state surcharge per new contract, per byte
of new code and per new slot. The surcharges are the measured increases over
Prague. `writeChunk` receipts for 191 to 24,572 bytes rise by 247,459 plus
1,330.2 per byte over their Prague replays, within 20 gas. Each chunk hash a
manifest stores costs 88,400 to 89,300 more. The model uses 1,331 per code byte,
89,400 per new slot and 157,000 per new contract. Its totals are at or above
every receipt:

| Transaction | Model | Sepolia |
| --- | ---: | ---: |
| `writeChunk`, 24,572 bytes | 38,474,847 | 38,364,370 |
| `writeChunk`, the 7,048-byte CC0 text | 11,277,679 | 11,238,006 |
| `writeChunk`, a full 24,575-byte chunk | 38,479,491 | about 38.4M |
| `registerManifest`, 1 chunk | 596,576 | 577,375 |
| `registerManifest`, 43 chunks (1 MiB) | 5,330,480 | 5,265,859 (estimate) |
| `registerManifest`, 256 chunks | 29,337,752 | 28,784,463 (simulated) |
| `registerManifest`, 512 chunks | 58,191,604 | about 57.6M |

`test_glamsterdam.py` holds these receipts and fails if the model drops below
any of them, or rises above a `registerManifest` receipt by more than 2 to 4
percent, depending on the case.

On Sepolia, EIP-7825's 16,777,216 cap bounds only a transaction's regular gas: Sepolia accepts transactions above
the cap when the excess is state-creation gas. A full chunk costs about 38.4M
and a 512-chunk manifest about 57.6M. So under `glamsterdam` the model splits
each estimate in two:

- Regular gas is bounded by the Prague estimate, which still counts state
  creation at its Prague price. Sepolia shows it to be an upper bound: reads
  and other execution cost there what they cost on Prague, or slightly less.
  This is an observation of Sepolia. It is not derived from the final EIP
  text, and mainnet has yet to confirm it. `calls` refuses a transaction whose regular gas is
  above the cap and warns above three quarters of it. A full chunk is about
  5.5M regular, and a 512-chunk manifest in one call about 12.1M.
- State gas is the surcharge, which the cap does not count.

The gas limit is the whole estimate plus 10 percent, and the cap does not
clamp it: a full chunk gets 42,328,000. The limit stays at or below the assumed
block gas limit (`--block-gas`, default 60M), except for a transaction too
large to fit a block at all.

Batch only while the regular gas still fits.
`gas.chunks_per_transaction` adds a chunk to a transaction only while the
batch's regular gas stays within three quarters of the cap. Under Glamsterdam the batch must
also stay within 50M and the block gas limit. That allows one full chunk per
transaction under Glamsterdam, since two come to about 77M. `calls` always emits
one chunk per transaction, and prints the batching limit for anyone who batches
them with another tool.

`calls` warns when a transaction needs more than 50,000,000 gas,
and when it needs more than the block gas assumption.

- The public Sepolia RPC caps estimates and
  simulations at 50M gas, and so do geth and reth by default (`--rpc.gascap`).
  Under Glamsterdam a one-call registration above about 439 chunks
  (about 10.8 MB) costs more than that, so such a node cannot estimate it; the
  default registration from list chunks never does. Use the offline model's
  limit (the default, and the fallback of `--gas-limits rpc`) or a self-hosted
  node with a raised cap.
- A transaction has to fit in one block. Sepolia's blocks were
  200M on 11 October 2026; the default assumption is 60M.

`MAX_CHUNKS` is 4,096 (about 100.66 MB). By default the tool sends a one-call
registration only for manifests of up to 16 chunks. That call costs about 22,800 gas per hash under Prague and about 111,000
under Glamsterdam. Above 16 chunks the tool writes the hash list as list chunks
and registers with one `registerManifestList`. The model's figures:

| Registration | Prague | Glamsterdam |
| --- | ---: | ---: |
| One list chunk (at most 767 hashes) | about 5.5M | about 38M |
| `registerManifestList` at 4,096 chunks | about 2.8M | about 3.9M |
| 512 chunks, as a list: two transactions | about 4.2M | about 26.7M |
| 512 chunks, in one call | 12.1M | 58.2M |
| 4,096 chunks, as a list: seven transactions | about 32M | about 209M |

Each of the seven transactions for 4,096 chunks keeps the gas the cap counts
within three quarters of the cap, and stays under the estimate limit of a
50M-capped node. The tool
writes chunks and parts one per transaction, so no transaction needs more than
one chunk's code.
[ADR 0004](../../docs/adr/0004-gas-budgets-under-glamsterdam.md) records the
repository's gas budgets under Glamsterdam.

### Cost quotes

`plan` and `calls` print the total gas of their transactions under each
schedule, and its price at `--gwei` per gas (default 1). `calls.json` carries
the same `quotes`. The figures are the offline model's upper bounds; at another
gas price, scale linearly. A file's cost on chain is its upload, its manifest and its attestation, at a
gas price that includes the base fee:

| File | Prague | at 1 gwei | Glamsterdam | at 1 gwei |
| --- | ---: | ---: | ---: | ---: |
| 256 KiB stored as `Base64` (11 chunks) | 61M | 0.061 ETH | 415M | 0.41 ETH |
| 1 MiB stored as `Base64` (43 chunks) | 244M | 0.24 ETH | 1,653M | 1.65 ETH |
| 12.58 MB (512 chunks, no attestation) | 2,831M | 2.83 ETH | 19,728M | 19.7 ETH |

Storage costs about 7 times as much under Glamsterdam: about 1.65 ETH per stored
MiB at 1 gwei, against about 0.24 ETH under Prague.

## Cross-language agreement

This package implements Keccak-256, the ABI encoding, the file ID formula and
the chunk layout a second time, in Python. The tests therefore check each of
them against the contract:

- Golden vectors in [`golden/vectors.json`](golden/vectors.json) hold, for
  each file, its file ID, chunk hashes, SHA-256 and `registerManifest`
  calldata. The files are one small sample per encoding
  ([`golden/samples`](golden/samples), with the stored gzip streams), the
  layout edges (24,575 bytes, 24,576 and 49,150) and multi-chunk files for
  every encoding. Large media is generated by
  `keccak256(abi.encode(seed, offset))`, the same generator as
  `ContentBase._data` in the Foundry tests.
- Attestation cases in [`golden_attest.py`](golden_attest.py) list base64
  texts the store must accept and refuse, with the error and chunk each one
  gives. They cover valid padding, every kind of bad byte, the bytes next to
  the alphabet's ranges, padding that straddles chunks, a bad byte in the
  second and third chunk, and wrong lengths. Two bitmaps say which of the 256
  byte values are accepted first and last.
- [`UploaderGolden.t.sol`](../../test/content/tooling/UploaderGolden.t.sol)
  loads the same vectors through the generated `UploaderGoldenData.sol`. On a
  deployed `ContentStore` it asserts identical file IDs, chunk hashes and media
  SHA-256, and byte-equal `abi.encodeCall` output for both functions. It also
  asserts that the Python-built calldata registers and uploads files that read
  back complete, and that the gas model holds. Solidity cannot gzip, so the
  test checks large gzip vectors from their hashes and file ID only, and the
  small ones from their committed stored bytes.
- [`UploaderAttest.t.sol`](../../test/content/tooling/UploaderAttest.t.sol) runs
  every golden attestation case under both base64 encodings. The store attests
  the text or reverts with the error and chunk Python predicted. For every byte
  value, first and last, the store's verdict equals the Python bitmap.
- The `test_*.py` files here assert the same vectors,
  `cast`-derived keccak and ABI values, RFC 4648 and strict-decoder cases, and
  the command line flows against a fake store.
- `test_anvil.py` sends the emitted calldata, with the recommended
  gas limits, to the compiled contract on a local Anvil node. It verifies and
  rebuilds the files, runs the attest calls (including a file that needs two)
  and checks `isBase64Attested`. It also confirms that the contract refuses the
  texts the tool refuses, with the error and chunk predicted.
- Renderer oracles in [`oracles.py`](oracles.py) are differential vectors
  for the renderer's text checks, decided outside Solidity:
  - CPython's strict `json` for `JsonScan`;
  - CPython's strict UTF-8 decoder for `Utf8`;
  - a mirror of `HtmlScript.neutralize`. A transcription of the WHATWG
    tokenizer's script-data states shows that each of its outputs closes at the
    renderer's own `</script>`;
  - the trait-name rule.

  `oracles.py` writes them from a fixed seed to
  [`test/fixtures/oracles/`](../../test/fixtures/oracles).
  [`RendererOracles.t.sol`](../../test/content/renderer/RendererOracles.t.sol)
  reads them at test time, because compiled into Solidity they take minutes to
  build. `python -m tools.content.oracles --write` regenerates them, and
  `test_oracles.py` fails if they are stale.

Regenerate after changing the vectors or the gas model, and commit the result:

```bash
python -m tools.content golden --write   # vectors.json, the stored gzip streams, UploaderGoldenData.sol
forge fmt test/content/tooling
python -m tools.content golden --check   # fails if anything committed is stale
```

New vectors go in `SPECS` in [`golden.py`](golden.py). If your machine's gzip no
longer reproduces a committed stream (`GzipReproductionTest`), keep the
committed stream, because the file ID commits to it.

## Tests

```bash
python -m unittest discover -s tools/content -t . -p "test_*.py"
```

`test_anvil.py` needs `anvil` on the `PATH` and `forge build` output, and is
skipped without them. CI sets `CONTENT_E2E_REQUIRE=1`, so a missing
prerequisite fails there. CI runs these tests in the Build and checks job, one
of the parts behind the required Contracts check.

## Performance and limits

- Hashing is slow, because keccak is pure Python. With CPython 3.12.10 on a
  cloud x86-64 server, on 5 December 2026, `plan` took 13 seconds for a
  512-chunk file (12.58 MB), about 25 ms per chunk, and `calls` took 15
  seconds. The 4,096-chunk maximum (100.66 MB) has eight times as many chunks.
- `verify` and `rebuild` make about two RPC calls per chunk; the whole file
  and its decoded form are held in memory (at most 100.66 MB stored).
- The tooling does not build Multicall3 batches, though it prints the batching
  limit. It does not publish to Arweave
  or IPFS. For gas estimates against live chain state, use `--gas-limits rpc`.
