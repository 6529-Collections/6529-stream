# content

The contracts in this folder store files on chain and build token metadata from them. `ContentStore` keeps a file as
content-addressed chunks in contract code, and anyone can write to it. `DependencyRegistry` is
the governed list of pinned script libraries. `Renderer` builds `tokenURI` for 6529 Stream
works and for their editions in 6529 Stream Editions.

The storage rules are `WS-24` to `WS-35` and `WS-50` to `WS-54` in
[Works and storage](../../docs/spec/works-and-storage.md). The metadata format, the choice of
media, the record checks and the gas budget are the `RND-*` rules in
[Rendering and tokenURI](../../docs/spec/rendering-and-tokenuri.md). The
[uploader](../../tools/content/README.md) is the off-chain tool that plans an upload, writes
its calls and verifies a file, with gas quotes under Prague and Glamsterdam pricing.

The storage and permanence decisions behind this folder are in
[ADR 0001, section 8](../../docs/adr/0001-v1-scope.md#8-works-content-and-storage) and
[section 10, permanence](../../docs/adr/0001-v1-scope.md#10-permanence), as amended by
[ADR 0003, token model and storage](../../docs/adr/0003-build-time-decisions.md#token-model-and-storage-amends-adr-0001-4-and-8).
[ADR 0004](../../docs/adr/0004-gas-budgets-under-glamsterdam.md) gives the gas budgets under
Glamsterdam.

## Files

| File | What it is |
| --- | --- |
| `ContentStore.sol` | The store. It implements [`IContentStore`](../interfaces/IContentStore.sol) and [`IChunkStore`](../interfaces/IChunkStore.sol), the interface with the one function an on-chain store offers so that its copy of a file can be checked chunk by chunk. |
| `Base64Validator.sol` | Internal library: the strict RFC 4648 alphabet check behind `attestBase64`, 32 bytes per step. |
| `DependencyRegistry.sol` | Maps a `(name, version)` to a complete file in the store. It implements [`IDependencyRegistry`](../interfaces/IDependencyRegistry.sol). |
| `Renderer.sol` | `tokenURI` and `fullTokenURI`. It implements [`IRenderer`](../interfaces/IRenderer.sol). |
| `JsonScan.sol` | Internal library: a strict RFC 8259 scanner that validates a record and reports where each value sits. |
| `DataUri.sol`, `HtmlScript.sol` | Internal libraries: percent-escaping of `%` and `#`, and neutralizing `</script` and `<!--` in a wrapped script. |

`ContentStore` has no owner, no governed function and no payable function. A chunk is written
whole, or linked from parts that are themselves stored chunks. A manifest is registered in one
call, or from list chunks. The store reads a chunk or a byte range and checks every chunk it
reads against its keccak256 hash.

A registered `(name, version)` maps to the same file from then on: no function rewrites or
removes an entry (`WS-34`). `deprecate` sets a one-way flag and deletes nothing (`WS-35`).

`Renderer` has no storage and no setter. Its content store, statement log and inline
threshold are immutable constructor arguments. `JsonScan` never
decodes a value and never reverts.

## Entry points

| Caller | Calls | Rules |
| --- | --- | --- |
| Anyone | `writeChunk`, `linkChunk`, `registerManifest`, `registerManifestList`, `attestBase64`, `attestComplete` | `WS-24` to `WS-27`, `WS-29`, `WS-31`, `WS-50`, `WS-51` |
| Anyone; on-chain, `StreamWorkFacts6529`, `WorkRules`, `IndependentStreamRegistry`, `DependencyRegistry` and the renderer | `fileInfo`, `sha256Of`, `isComplete`, `completeThrough`, `firstMissing`, `missingChunks`, `readChunk`, `chunkData`, `read`, `isBase64Attested`, `maxParts` | `WS-28`, `WS-30`, `WS-52`, `WS-53` |
| The `PARAMETER_SETTER` role, 24 hours | `DependencyRegistry.register` | `WS-34` |
| The `NETWORK` role, no delay | `DependencyRegistry.deprecate` | `WS-35` |
| `Stream6529.tokenURI` and `StreamEditions6529.uri`, through `rendererOf`; anyone by `eth_call` | `Renderer.tokenURI(token, id)`, `fullTokenURI(token, id)` | `RND-1` to `RND-27`, `RND-29` |

`writeChunk` and `registerManifest` work in either order. `linkChunk` needs its parts written
first, and `registerManifestList` needs its list chunks written first. `attestBase64` and
`attestComplete` need a registered manifest, and each call reverts with `ContentChunkMissing`
when it reaches a chunk that is not stored.

The spec describes the upload under
[Upload and register a file](../../docs/spec/works-and-storage.md#upload-and-register-a-file)
and the renderer's reads under
[Inside the renderer](../../docs/spec/rendering-and-tokenuri.md#inside-the-renderer).
Integrators start at [Reading a work](../../docs/integrators/reading-a-work.md).

## Developer notes

### The store

- The file ID is the keccak256 of the whole manifest: the chunk hashes, the length, the
  encoding, the MIME type and the declared digest, and the digest kind when it is not 0
  (`WS-54`). It contains no chain ID and no contract address. A change to its formula changes the ID of every file. A change to `CHUNK_SIZE` or to the
  layout rule changes the ID of every file whose chunks it splits differently. Either breaks
  the uploader's golden vectors (`WS-33`) and every package item whose `MediaFile.fileId` or
  `recordFileId` names such a file.
- A file's `entries` are its chunk hashes when `hashesPerList` is 0, and otherwise the
  pointers of its list chunks. A link is one `(length, parts)` word and one pointer per part.
- `chunkPointer` is zero for a chunk that is held only as a link. Read such a chunk with
  `chunkData` or `readChunk` (`WS-50`).
- `completeThrough` is a file's attested prefix of present chunks. Only `attestComplete`
  writes it, and `isComplete` walks only the chunks past it.
- `SSTORE2.write` returns the address the chain deployed a chunk at, and the store keeps that
  pointer. No read or write recomputes a CREATE2 address. The store looks a chunk up in
  `chunkPointer` before it writes, because a second CREATE2 of the same bytes would fail.
- A read copies every chunk it touches in full and hashes it, and memory gas grows
  quadratically with the size of the range. From a contract, read chunk by chunk or in small
  ranges.

### The renderer

- Every external read uses `BoundedCall.tryReadAll`, which forwards all the gas EIP-150 allows
  and caps the return size. The renderer compiles in no gas figure, because a finalized work
  pins its renderer and the artist can renounce the repin.
- The renderer reads a work through plain views only: `IStream.workOf` and `collectionOf`,
  `IEditions.stream()` for an edition, whose ID is its master's token ID, and
  `IWorkFacts.factsOf` once. A failed read reverts the call, with four exceptions. A token
  that does not answer the ERC-165 check for ERC-1155 is read as a Stream token. A collection
  name that cannot be read is shown as no name. A record file the store does not answer for
  gives `record_status` `incomplete`. A locator that cannot be read is shown as no locator.
- The renderer asks the token's RECORDS module for its delivery contract, and that contract
  for `ILocators.preferredLocator`. It prints a URI only if the answer is a canonical encoding
  of a kind other than `NONE` and `ONCHAIN`, with 1 to `Limits.MAX_URI_BYTES` (2,048) bytes of
  printable ASCII other than space, `"` and `\`. Any other answer, a revert included, is "no
  locator". A read that runs short of gas still reverts with `BoundedCallShortfall`
  (`test_NotEnoughGasRevertsInsteadOfMisreporting` in `RendererHostile.t.sol`).
- `tokenURI` costs at most 8M gas under Prague pricing with every cap at once (`RND-26`). The
  caps are chosen together, so raising one can take `tokenURI` over the budget. Rerun
  [`RendererGas.t.sol`](../../test/content/renderer/RendererGas.t.sol) and
  `test/integration/TokenUriBudget.t.sol` after you raise a record cap or the preview bound
  (`PREVIEW_LIMIT`, `Limits.MAX_PREVIEW_BYTES`), or change `JsonScan`, `JsonEscape`, `Utf8`,
  `HtmlScript` or the read path.
- `tokenURI` reads no file that has a chunk linked from more than 3 parts
  (`MAX_PARTS_PER_CHUNK`, `LIM-CNT-22` in
  [known limitations](../../docs/audit/known-limitations.md#content-records-and-rendering)).
- `window.stream` is a public API. A finalized work pins its renderer, so the fields of
  version 1 keep their meaning. A change needs a new `v` and a new renderer.
- The [audit scope](../../docs/audit/scope.md#modules) lists `Renderer` at 24,059 bytes of
  runtime code, 517 bytes under the EIP-170 limit. A new feature belongs in a later renderer,
  which works pin one by one.
- For a record that is not open, not complete or not acceptable, `tokenURI` gives core-only
  metadata with a `record_status` field and does not revert (`RND-9`). `fullTokenURI` reverts
  for such a work. Once a record is open, both functions revert if the media list does not start with a primary
  file (`RND-16`).

### Tests

- `test/content/` holds the tests of the store and the dependency registry. `renderer/` under
  it holds the renderer's tests, and `tooling/` the uploader's golden and CID vectors
  (`forge test --match-path 'test/content/**'`).
- Halmos proofs of `Base64Validator`, `DataUri` and `HtmlScript` are in `test/symbolic/`
  ([Testing](../../docs/testing/README.md)).
- [`test/integration/`](../../test/integration/) holds `ContentToTokenURI.t.sol` and
  `TokenUriBudget.t.sol`, which build `tokenURI` through the token, `StreamWorkFacts6529`, the
  content store and the renderer together. `SyncOnChainResumePorted.t.sol` completes a work of
  5 media files of 1,024 chunks each through `attestComplete`.
- [Sepolia content receipts](../../deployments/11155111/flows.md#1-content) give the gas of
  each store operation on Sepolia and under Prague pricing, for three one-chunk files of
  attested `Base64` media.

## Known gaps in v1

- The renderer has no gzip page. `Gzip` and `GzipBase64` media are served by locator only
  (`LIM-CNT-7` in
  [known limitations](../../docs/audit/known-limitations.md#content-records-and-rendering)).
- The renderer does not bundle dependencies. A script whose record declares `dependencies` is
  served by locator (`LIM-CNT-8`).
- `tokenURI` wraps a script of at most 8 KiB and 1,024 `<`, and inlines `Identity` media up to
  an eighth of the inline threshold, 32 KiB by default. Larger files are served by locator
  (`LIM-CNT-9`).
