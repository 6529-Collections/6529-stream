# Reading a work

A 6529 Stream work or a 6529 Stream Editions edition answers `tokenURI` or `uri` with its whole metadata as on-chain JSON. A marketplace, wallet, indexer or front end fetches that JSON, decodes it, finds the media, and refreshes it [when the token signals a change](#when-to-refresh).

> Pre-audit. See the [project status](../../README.md#status).

An ID such as RND-9 names a rule of the specification and links to the page that states it. The RND rules are in [Rendering and tokenURI](../spec/rendering-and-tokenuri.md). In the commands, `$STREAM` and `$EDITIONS` are the addresses of `Stream6529` and `StreamEditions6529` ([Addresses](addresses.md)), and `$RPC_URL` is your node's endpoint.

## The call for each job

| You want | Call | Contract |
| --- | --- | --- |
| A work's metadata | `tokenURI(tokenId)` | 6529 Stream (`Stream6529`, ERC-721) |
| An edition's metadata | `uri(id)` | 6529 Stream Editions (`StreamEditions6529`, ERC-1155) |
| The metadata with the primary media inlined (up to 1 MiB) | `fullTokenURI(tokenContract, id)` | the renderer that `Stream6529.rendererOf(id)` names |
| A work's facts (creator, collection, serial, kind, seed, outcome, royalty) | `workOf(tokenId)` | 6529 Stream |
| A work's record, media, license, finalize state and pinned renderer | `factsOf(stream, tokenId)` | WorkFacts (`StreamWorkFacts6529`) |
| Which renderer serves a token | `rendererOf(tokenId)` | 6529 Stream |
| Royalties | `royaltyInfo(id, salePrice)` | 6529 Stream or 6529 Stream Editions (ERC-2981) |
| The dispute status | `latestDisputeOutcome(stream, tokenId)` | StatementLog |
| An edition | `editionOf(editionId)`; the master is the same ID on `StreamEditions6529.stream()` | 6529 Stream Editions |
| When to refresh | `MetadataUpdate`, `BatchMetadataUpdate` (ERC-4906) | both tokens |
| The primary sale | `workOf(tokenId).outcome`; the price is in the `PrimarySale` log | 6529 Stream |

## Fetching the metadata

### 6529 Stream: `tokenURI`

```sh
cast call "$STREAM" "tokenURI(uint256)(string)" 12 --rpc-url "$RPC_URL"
```

```ts
// viem
const uri = await client.readContract({
  address: STREAM,
  abi: streamAbi,
  functionName: "tokenURI",
  args: [12n],
});
```

A burned or unminted token reverts with OpenZeppelin's `ERC721NonexistentToken(tokenId)`. Token IDs are one global sequence from 1, and a burn leaves a gap.

### 6529 Stream Editions: `uri`

```sh
cast call "$EDITIONS" "uri(uint256)(string)" 42 --rpc-url "$RPC_URL"
```

- The edition ID is the master's Stream token ID, so edition 42 is the edition of Stream work 42.
- `uri(id)` returns that ID's metadata already resolved. It is not an ERC-1155 `{id}` template. Editions emits no ERC-1155 `URI` event and signals a change with ERC-4906.
- An ID with no edition reverts with `UnknownEdition(id)`.

### The full inline version: `fullTokenURI`

`tokenURI` inlines a primary file only up to the renderer's `inlineThreshold()`. The v1 renderer is deployed with `DEFAULT_INLINE_THRESHOLD`: 256 KiB of attested base64 text, or 32 KiB of raw bytes. For more, call `fullTokenURI`. Stream and Editions do not have that function, so call it on the token's renderer:

```sh
RENDERER=$(cast call "$STREAM" "rendererOf(uint256)(address)" 12 --rpc-url "$RPC_URL")
cast call "$RENDERER" "fullTokenURI(address,uint256)(string)" "$STREAM" 12 --rpc-url "$RPC_URL"
# an edition: ask Stream for the renderer of the edition ID, and pass the Editions address as the token
EDITION_RENDERER=$(cast call "$STREAM" "rendererOf(uint256)(address)" 42 --rpc-url "$RPC_URL")
cast call "$EDITION_RENDERER" "fullTokenURI(address,uint256)(string)" "$EDITIONS" 42 --rpc-url "$RPC_URL"
```

- It inlines a primary file of up to 1 MiB of attested base64 text, or 128 KiB of raw bytes.
- It never falls back to a locator ([RND-21][rnd]). It reverts with `RendererNotInlineable(token, id)` when the record is not open, incomplete or invalid. It reverts the same way when the primary file is not on-chain complete, is too large, is base64 that is not attested, or is stored with gzip. Catch the revert and use `tokenURI`.
- `tokenURI` and `uri` cost at most 8M Prague gas ([RND-26][rnd]). That bound does not cover `fullTokenURI`: inlining 1 MiB of base64 costs about 30M gas, which `test_FullForm_1MiB` in `RendererGas.t.sol` measures with Foundry ([fullTokenURI](../spec/rendering-and-tokenuri.md#fulltokenuri)). Use `eth_call` against a node whose call gas cap allows that. The default cap of geth and reth is 50M gas ([the uploader's README](../../tools/content/README.md#glamsterdam)).

### Supply enough gas

The renderer has no gas figure compiled in. Every read forwards all the gas it can, with a cap only on the size of the answer ([RND-6][rnd]). A finalized work pins its renderer, and a locked pin never changes. With no gas figure in the renderer, a later repricing of the EVM changes what `tokenURI` costs. Supply the new cost and the call returns the same metadata.

When a read fails and at most 1/8 of the gas it held is left, the whole call reverts with `BoundedCallShortfall(target)`. Your call supplied too little gas, or `target` burns all the gas it is given.

The Sepolia runs of 11 October 2026 give measured figures, on two instances of an earlier design ([flows.md](../../deployments/11155111/flows.md), section 4). There a `tokenURI` that inlined 1,024 to 24,572 bytes of base64 used 0.31M to 0.39M gas. The worst case the protocol allows uses 7,695,805 gas of the 8M bound. That is the worst figure of the budget proof in `test/integration/TokenUriBudget.t.sol`, measured with Foundry under Prague rules. The [decision record on gas budgets under Glamsterdam](../adr/0004-gas-budgets-under-glamsterdam.md) records it.

- Leave `gas` unset in `eth_call` (nodes then use their call gas cap), or set at least 10,000,000 for `tokenURI` and `uri`, and 40,000,000 for `fullTokenURI`.
- On a `BoundedCallShortfall` revert, retry with more gas. A read that runs short of gas reverts, and never returns partial or empty metadata ([RND-7][rnd]).
- `eth_estimateGas` returns more than the call uses. In the same Sepolia runs it returned about 1.0M for an inlined `tokenURI` that used about 0.3M.

## Decoding the URI

The result is a `data:` URI that holds the JSON itself:

```text
data:application/json;utf8,{"name":"Study %234","description":"Ink on paper, scanned at 600 dpi.","image":"data:image/png;base64,iVBORw0KGgo...
```

- The prefix is always `data:application/json;utf8,`.
- The body is JSON in UTF-8, **not base64**. The renderer puts no white space between its tokens, except inside the record's `attributes`, which it copies as the record wrote them.
- Exactly two characters are percent-escaped: `%` as `%25` and `#` as `%23`. A bare `#` would end a `data:` URI, and a stray `%` would break it. Nothing else is escaped, so quotes, braces, spaces and non-ASCII text appear as they are.

Decode in one pass, so `%2523` (a literal `%23` in the text) comes back as `%23`:

```ts
const PREFIX = "data:application/json;utf8,";

export function parseWorkUri(uri: string): Record<string, unknown> {
  if (!uri.startsWith(PREFIX)) throw new Error("not 6529 Stream metadata");
  const body = uri.slice(PREFIX.length).replace(/%2[35]/g, (m) => (m === "%23" ? "#" : "%"));
  return JSON.parse(body);
}
```

```python
import json
import re

PREFIX = "data:application/json;utf8,"

def parse_work_uri(uri: str) -> dict:
    if not uri.startswith(PREFIX):
        raise ValueError("not 6529 Stream metadata")
    body = re.sub(r"%2[35]", lambda m: "#" if m.group() == "%23" else "%", uri[len(PREFIX):])
    return json.loads(body)
```

Do not replace `%25` and `%23` in two passes in that order: `%2523` would decode to `#`. A standard full percent-decoder (`decodeURIComponent`, `urllib.parse.unquote`) also works, because no other `%` occurs.

## What the JSON looks like

The record input keeps the historical `artists` key; the renderer exposes those names with the creator-facing `Creator` trait.

The real output has its members in the order these examples show, with no white space between them. It is one line unless the record's own `attributes` text holds a line break, which the renderer copies as the record wrote it. The works in the examples are made up. The examples are pretty-printed, and `…` cuts a long value.

### A work with its record and inline media

Work 12 is serial 3 of the collection "Spring". Its primary file is a PNG stored as base64 text, attested and on-chain complete, under the inline threshold. Its record file (written in RFC 8785 canonical form, as the tooling does) is:

```json
{"artists":["Ada Lovelace"],"attributes":[{"trait_type":"Palette","value":"Warm"},{"display_type":"number","max_value":9,"trait_type":"Layers","value":4}],"description":"Ink on paper, scanned at 600 dpi.","dimensions":"30 x 40 cm","medium":"Ink","name":"Study #4","year":2026}
```

`tokenURI(12)`, decoded:

```json
{
  "name": "Study #4",
  "description": "Ink on paper, scanned at 600 dpi.",
  "image": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAA…",
  "content_type": "image/png",
  "content_hash": "0xc42cf928fa9d745ca5b19d93138c84a071d89a6b5a300cfbe61cdbc0195e8782",
  "license": "CC0-1.0",
  "license_url": "https://spdx.org/licenses/CC0-1.0.html",
  "license_text_file": "0x16f36978ff2763eee543b9e8af4dc7c1ab5ed2966aff3485474569012cfdd22b",
  "attributes": [
    {"trait_type": "Creator", "value": "Ada Lovelace"},
    {"trait_type": "Year", "value": 2026},
    {"trait_type": "Medium", "value": "Ink"},
    {"trait_type": "Dimensions", "value": "30 x 40 cm"},
    {"trait_type": "Collection", "value": "Spring"},
    {"trait_type": "Serial", "value": 3},
    {"trait_type": "Palette", "value": "Warm"},
    {"display_type": "number", "max_value": 9, "trait_type": "Layers", "value": 4}
  ]
}
```

- `name` and `description` come from the record. `name` keeps its `#`, which was `%23` in the URI.
- The first six attributes are the renderer's own. The last two are the record's, copied as the record wrote them, member order included ([RND-14][rnd]).
- `license_text_file` is the content-store file of the CC0 legal code the deployment pinned. The file ID depends only on the bytes, so it is the same on every deployment that uploads the committed text (`cc0TextFileId` in each deployment record).

### A work whose record is not available yet

Work 40 is serial 12 of "Spring", a VRF-seeded work whose record nobody has opened yet:

```json
{
  "name": "Spring #12",
  "description": "The work record is not available.",
  "record_status": "not_open",
  "attributes": [
    {"trait_type": "Creator ID", "value": "0x5b38da6a701c568545dcfcb03fcb875f56beddc4"},
    {"trait_type": "Collection", "value": "Spring"},
    {"trait_type": "Serial", "value": 12},
    {"trait_type": "Seed", "value": "0x1a17a88be4fc267d71fcd3d6004cbe8e15256602f4f76fe1a744ba68bbedf795"}
  ]
}
```

- `record_status` marks core-only metadata ([RND-9][rnd]). It is `not_open` when nobody has called `StreamWorkFacts6529.open`, `incomplete` when the record file is not fully uploaded, and `invalid` when the record breaks a rule. This form carries no media, license or `content_hash`.
- The name is the collection and the serial, not the token ID.
- `Creator ID` is the lead creator ID as lowercase hex, with leading zero bytes dropped. It is the address the creator first registered with, as a number. Treat it as an ID and never pay it as a wallet.
- `Seed` appears from mint for every seeded work, because the token stores the seed at mint.
- Anyone can call `StreamWorkFacts6529.open`. `SaleStarter` calls it in the transaction that starts the sale, so a work whose sale `SaleStarter` starts stops being `not_open` in that transaction. A sale started directly on the auction can leave the record to a later call.

### An edition

Edition 42 is the edition of Stream work 42 (serial 7 of "Spring"). The master's primary file is a video over the threshold with an Arweave copy, and the master lists a small PNG preview:

```json
{
  "name": "Tide",
  "description": "A looping study of the tide line.",
  "image": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAA…",
  "animation_url": "ar://5mCceXH9Ohrp0JeAVmMWJklL1b8IZJc-iXJ52fH8Z_k",
  "media_url": "ar://5mCceXH9Ohrp0JeAVmMWJklL1b8IZJc-iXJ52fH8Z_k",
  "content_type": "video/mp4",
  "content_hash": "0x9f2c…",
  "license": "CC0-1.0",
  "license_url": "https://spdx.org/licenses/CC0-1.0.html",
  "license_text_file": "0x16f36978ff2763eee543b9e8af4dc7c1ab5ed2966aff3485474569012cfdd22b",
  "attributes": [
    {"trait_type": "Creator", "value": "Bo"},
    {"trait_type": "Year", "value": 2026},
    {"trait_type": "Medium", "value": "Video"},
    {"trait_type": "Collection", "value": "Spring"},
    {"trait_type": "Serial", "value": 7},
    {"trait_type": "Edition of", "value": 42}
  ]
}
```

- An edition shows its master's record, media and license. The only addition is `Edition of`, the master's token ID.
- Every copy of an edition has the same metadata. There are no numbered copies.
- Before the master's record opens, the edition is core-only too, with `Edition of`.

### A generative script

The renderer serves a JavaScript primary (`text/javascript` or `application/javascript`) in `animation_url` as an HTML page, `data:text/html;base64,…`, when all of these hold:

- the work is on-chain complete;
- the script is stored as raw bytes and is at most 8,192 bytes of valid UTF-8;
- the script holds at most 1,024 `<` characters;
- the record declares no `dependencies`.

It serves any other script by locator. `content_type` stays the script's own MIME type, and `content_hash` is the hash of the script itself. The page runs this in a script of its own, before the creator's script:

```js
window.stream={v:1,tokenId:42,seed:"0x…"};
```

`seed` is `0x` and 64 hex digits, or `null` for an unseeded work. The object is an interface creators' scripts rely on: version 1 never changes meaning, and a change would need a new `v`. Show the page in a sandboxed iframe, as you would any HTML artwork.

## Field reference

"Full" is the form with the record; "core-only" is the form with `record_status`.

| Field | Full | Core-only | Meaning |
| --- | --- | --- | --- |
| `name` | always | always | The record's title; core-only: `<collection> #<serial>` |
| `description` | always | always | The record's description (`""` if it has none); core-only: `The work record is not available.` |
| `image` | optional | never | A still image. For an image primary: the primary if it is inlined, else the preview if the work has one, else the primary's locator. For any other primary: the preview, if the work has one |
| `animation_url` | optional | never | The primary when it is not an image (HTML, video, audio, a script page) |
| `media_url` | optional | never | The primary's preferred off-chain copy, when the primary is not inlined and has one |
| `content_type` | always | never | The primary file's MIME type |
| `content_hash` | always | never | SHA-256 of the decoded primary media, `0x` and 64 hex digits |
| `license` | always | never | SPDX identifier in its original case (`CC0-1.0`), or a `LicenseRef-…` |
| `license_url` | optional | never | `https://spdx.org/licenses/<id>.html` for an SPDX identifier; for a `LicenseRef-` license, an `ar://` or `ipfs://` copy of its text, when there is one |
| `license_text_file` | optional | never | Content-store file ID of the full license text |
| `record_status` | never | always | `not_open`, `incomplete` or `invalid` |
| `attributes` | always | always | The renderer's traits, then the record's own |

### Traits the renderer writes

These come first in `attributes`, in this order. Only the renderer writes these names. It refuses a record that uses one of them, in any case or spacing ([RND-13][rnd]).

| Trait | When | Value |
| --- | --- | --- |
| `Creator ID` | core-only | string, the lead creator ID in hex |
| `Creator` | full, once per creator in the record | string |
| `Year` | full, when the record has a year | number |
| `Medium` | full, when non-empty | string |
| `Dimensions` | full, when non-empty | string |
| `Collection` | always for a Stream work or edition | string |
| `Serial` | always for a Stream work or edition | number, the serial within the collection |
| `Edition of` | editions | number, the master's token ID |
| `Seed` | seeded works, from mint | string, `0x` and 64 hex digits |
| `Dispute statement` | when a dispute outcome is recorded | string, the statement's entry hash |

### The record's own attributes

After the renderer's traits come the record's `attributes`, copied as the creator wrote them: at most 32, each with a string `trait_type` and a string or number `value`, and optionally `display_type` and `max_value` ([RND-12][rnd]). They are the creator's statements. Show them as the work's traits, and do not treat one as a fact the chain checked.

Record text (names, descriptions, creators, attribute values) can hold any UTF-8, including `<` and markup. Escape it before you put it in HTML.

## Media: inline or by locator

### Inline media

An inline value is a `data:<mime>;base64,…` URI you can use directly.

The renderer inlines the primary only when all three of these hold ([RND-17][rnd], [RND-18][rnd]):

- the work is on-chain complete: every media file is stored in the content store and `markOnChainComplete` was called;
- the file is complete in the store, and its cost-weighted size is at most the threshold: a base64 character counts once and a raw byte eight times;
- the file is stored as attested base64 text or as raw bytes.

The base64 payload of an inlined primary decodes to bytes whose SHA-256 is `content_hash` when the declared digest is true. No contract recomputes that digest ([LIM-CNT-3](../audit/known-limitations.md#content-records-and-rendering)), so compute the SHA-256 of the decoded bytes and compare it. A script page is the exception, because it wraps the script.

The renderer inlines a preview image as soon as the preview file itself is stored and, if it is base64 text, attested. The work need not be on-chain complete. The preview's cost-weighted size must be at most 16,384 (`Limits.MAX_PREVIEW_BYTES`): 16,384 attested base64 characters, or 2,048 raw bytes, which weigh eight each. A larger preview is served by locator.

### Locators

When the primary is not inlined, `media_url` is its preferred copy, and `image` or `animation_url` points at the same copy (or at the preview, for an image work).

The copy comes from the delivery module the token's RECORDS module names, `WorkDelivery`, which is replaceable. The renderer passes on the module's answer only when it is well-formed ([WS-40][ws]). The locator's kind is an open `uint8`, so a later delivery contract can add kinds, and the renderer passes those on unchanged. `WorkDelivery` accepts two kinds, both bare content addresses ([WS-18][ws]):

- `ar://` and a 43-character Arweave transaction ID;
- `ipfs://` and a base32 CIDv1 (`bafkrei…` or `bafybei…`, 66 characters in all).

Fetch a locator through any gateway, then check the bytes: for the primary, the SHA-256 of the decoded media must equal `content_hash`. A copy of a compressed or base64-encoded file holds the encoded stream, which you decode first. The uploader and verifier in [`tools/content/`](../../tools/content/README.md) compute file IDs and check bytes. A match shows that the gateway returned the bytes the package committed to. It trusts the RPC endpoint that gave you `content_hash`.

The `STORAGE_OPERATOR` role chooses which registered copy is preferred ([WS-21][ws], [WS-22][ws]) and can switch it at any time. Each switch emits an ERC-4906 event, so re-read the metadata on those events and do not store a locator for good.

### No media member

A work can have no `image`, `animation_url` or `media_url` for its primary. That happens when the primary is over the threshold and has no Arweave or IPFS copy, or when its preferred copy is the on-chain one, which has no URL. Then:

- call `fullTokenURI` (up to 1 MiB), or
- read the file from the content store by its file ID, from `StreamWorkFacts6529.factsOf(stream, tokenId).media`, chunk by chunk.

## Dispute statements

When a dispute outcome is recorded about a work, the metadata carries a `Dispute statement` trait:

```json
{"trait_type": "Dispute statement", "value": "0x7b0e…"}
```

The value is the hash of an entry in the statement log. To read the outcome that entry records:

1. Read the log's address from the renderer: `Renderer.statementLog()`.
2. Call `latestDisputeOutcome(stream, tokenId)`. It returns the same entry hash: the latest `DISPUTE_OUTCOME` about the token. If the token has none, it returns the latest about the package item the token was minted from. That subject is `(address(0), uint256(itemHash))`, with `itemHash` from `Stream6529.itemHashOf(tokenId)`.
3. Find the `StatementAppended` event whose `entryHash` matches. Filter by `subjectKey` (`keccak256(abi.encode(token, id))`, also the log's public `subjectKey(token, id)`) and by `kind` = `keccak256("DISPUTE_OUTCOME")`. The event's `statement` holds the content hash and a `uri` or a content-store `fileId` for the outcome document.

`disputeOutcomeOf(stream, tokenId)` returns the token's own latest outcome only, with no item fallback, and its position in the token's chain.

The latest outcome replaces earlier ones in this answer ([DSP-12][dsp], [RND-23][rnd]), so each outcome document restates the earlier disputes it keeps in force. For an edition, query the master: `(stream, editionId)`. The log refuses an outcome about an ERC-1155 subject, so none is ever recorded against the edition itself ([DSP-11][dsp]).

## Declarations and conventions

Beyond the metadata, a work can carry promises and records that no contract checks. They are conventions, specified with their JSON Schemas in [Declarations and conventions](../spec/declarations-and-conventions.md); show them as claims, with who made them.

- The declarations document is one AUXILIARY media file of MIME type `application/vnd.6529-stream.declarations+json`, fixed from approval ([DCL-3][dcl]). To find it, read `StreamWorkFacts6529.factsOf(stream, tokenId).media` and call `ContentStore.fileInfo(fileId)` for each AUXILIARY entry. Then read the file with `ContentStore.read`, or fetch a locator's copy and check its SHA-256 against the media entry. The document holds the conservation floor, named custodians of a physical twin, citations at birth, and a living-work note. A living work changes with no ERC-4906 event ([DCL-9][dcl]).
- Convention statements are entries in the statement log. Index `StatementAppended` for the work's subject, and read each kind only under the role the [kind registry](../spec/disputes-and-statements.md#statement-kind-registry) names:
- a content-change proposal (creator) and its acceptance (OWNER), which change what you are allowed to display but never `tokenURI` ([DCL-12][dcl]);
- catalogue entries and citations (creator);
- custody attestations, whose custodian signature you verify ([DCL-20][dcl]).

Validate every document as [DCL-2][dcl] lists before you show it. Refresh on `StatementAppended`, because these entries emit no ERC-4906 event.
- Proving control at a venue takes an off-chain EIP-712 challenge and no transaction. A gallery or app checks with it that a visitor controls the holding wallet. A cold wallet can answer through a wallet consolidated with it ([DCL-24, DCL-25][dcl]).
- Anyone can generate the fact sheet from the reads in [DCL-26][dcl], all made at one block. The sheet says what is recorded about the work, and who can change what after what delay ([DCL-27][dcl]). [`tools/conventions/`](../../tools/conventions/README.md) holds a reference implementation.

## Other reads

| Read | Contract | Returns | Notes |
| --- | --- | --- | --- |
| `royaltyInfo(tokenId, salePrice)` | Stream, Editions | receiver, amount | ERC-2981. It reads the token's own storage and asks no other contract. The rate is out of 100,000. |
| `workOf(tokenId)` | Stream | `Work`: item hash, creator ID, collection, serial, kind, seed policy, outcome, royalty receiver, rate, lock, seed | Kind and seed policy are open `uint8`s. |
| `itemHashOf(tokenId)` | Stream | the item hash | |
| `collectionOf(collectionId)` | Stream | name, metadata hash, works minted | |
| `tokenOfContent(contentHash)` | Stream | the token last minted from that content, or zero | The token can since have been burned. |
| `factsOf(token, tokenId)` | WorkFacts | `Facts`: record file, license text file, pinned renderer, opened, finalized, on-chain complete, locks, license ID, media | Empty until the record opens. |
| `editionOf(editionId)` | Editions | minter, maximum, minted, sealed, royalty, rate lock | |
| `preferredLocator(token, tokenId, fileId)`, `locators(...)` | the delivery module (`IWorkRules(stream.moduleOf("RECORDS")).delivery()`) | the served copy and every registered copy | Replaceable. |
| `rendererOf(tokenId)` | Stream | renderer address | The pinned renderer of a finalized work, else the RENDERER module; reverts if a pinned renderer's code changed. |
| `moduleOf(slot)`, `isMinter(account)`, `moduleDelay()`, `rescueDelay()` | Stream | the current modules, minters and settings | |
| `contractURI()`, `owner()` | Stream, Editions | ERC-7572 metadata; the marketplace owner (no on-chain powers) | |

An unlocked royalty rate changes only through the RECORDS module, which checks every party's consent and the network's call. The TERMS module then writes the new rate to the work and its edition. The network alone lowers its share of a work's royalties, and never raises it. Both tokens report ERC-4906 (`0x49064906`) and ERC-2981 through ERC-165.

## When to refresh

### Events

| Event | Contract | Refresh |
| --- | --- | --- |
| `MetadataUpdate(tokenId)` | Stream | that work |
| `BatchMetadataUpdate(1, totalMinted)` | Stream | every work (a global or collection storage preference changed) |
| `MetadataUpdate(editionId)` | Editions | that edition, if the ID has one |
| `BatchMetadataUpdate(1, totalMinted)` | Editions | every edition; `totalMinted` is Stream's count |

Stream emits `MetadataUpdate` for a work when:

- its record opens;
- it becomes on-chain complete;
- its record is replaced or finalized;
- it is relicensed or its renderer is repinned;
- a file's store is set, a locator is added or marked dead, or a file preference is set.

`StreamWorkFacts6529` emits the first two on Stream only. The RECORDS module emits the rest on Stream and, when the token has an Editions contract, on Editions with the same ID ([RND-27][rnd]). It does not check that the ID has an edition. So Editions emits nothing when its master's record opens or its master becomes on-chain complete, although both change what `uri` returns. Watch the master's `MetadataUpdate` on Stream and refresh the edition with it.

A royalty change emits no ERC-4906 event, and the royalty is not part of the JSON. Its signals are `RoyaltySet` on the token and `FeeShareLowered` on the TERMS module.

These changes reach `tokenURI` without an ERC-4906 event. For the first two, the content store does not know which works use the file.

| Change | Signal to watch | Refresh |
| --- | --- | --- |
| A record file or a preview image becomes complete in the store | `ContentStore.ManifestRegistered`, `ChunkWritten` or `ChunkLinked`, or poll `ContentStore.isComplete(fileId)` | works whose `record_status` is `incomplete` (the file ID is `StreamWorkFacts6529.factsOf(stream, tokenId).recordFileId`), or whose preview was a locator |
| A base64 file is attested | `ContentStore.Base64Attested(fileId)` | works listing that file (`StreamWorkFacts6529.factsOf`) |
| A dispute outcome is recorded | `StatementLog.StatementAppended` with kind `DISPUTE_OUTCOME` | the work in the subject, or every work minted from the item in the subject; and its edition |

A new RENDERER module also changes how every unfinalized work is drawn. `activateModule` emits `ModuleSet` on Stream with slot `"RENDERER"` and no ERC-4906 event, so refresh every work that is not finalized when you see it.

Poll only a work that is core-only or not yet on-chain complete. A dispute outcome about a work you do not poll reaches you only through `StatementAppended`.

### What never changes

- The approved package fixes the media list, `content_type` and `content_hash` from the moment the record opens ([WS-6][ws]). The content store has no function that deletes or rewrites a stored chunk.
- Once `Finalized` is emitted, the record file never changes. The renderer builds these from it: `name`, `description`, the creator, year, medium and dimensions traits, and the record's attributes.
- Finalize also pins the renderer, by its address and code hash. The pin does not cover a renderer that is a proxy or that reads mutable state: its output can change while the hash does not. Only the network repins a finalized work to another renderer (`RendererRepinned`, for example to repair a broken renderer; [WS-15][ws]), and never once the pin is locked.
- Collections cannot be renamed, and serials never change.
- A CC0 license is irrevocable ([WS-12][ws]), and a locked license never changes.

Besides the renderer pin, four things can still change after finalize:

- the media members: new copies, a new preference, on-chain completion, attestation;
- a non-CC0 license, until it is locked: a relicense needs every party plus the network ([WS-13][ws]);
- the dispute statement;
- the royalty rate and fee share, which are not part of the JSON.

### When a call reverts

Do not cache a revert as empty metadata.

| Revert | Meaning | What to do |
| --- | --- | --- |
| `ERC721NonexistentToken(tokenId)` | Burned or never minted | Drop the token. A burn is also a `Transfer` to the zero address. |
| `UnknownEdition(id)` | No edition with this ID | Check `editionOf(id).minter` is nonzero. |
| `BoundedCallShortfall(target)` | A read ran short of gas: your call supplied too little, or `target` burns everything it is given | Retry with more gas, or with `gas` unset. |
| `RendererCodeChanged(renderer)` (WorkFacts) | The pinned renderer's code is no longer the code it was pinned with; the metadata is withheld on purpose | Keep the last good metadata and retry later. A network repin restores it, with an ERC-4906 event, unless the pin is locked. |
| `RendererReadFailed(target, selector)` | A contract the renderer reads failed, answered nothing or returned too much or malformed data | Keep the last good metadata and retry later. |
| `RendererNotInlineable(token, id)` | Only from `fullTokenURI`: the work cannot be served fully inline | Use `tokenURI`. |

[rnd]: ../spec/rendering-and-tokenuri.md#rules-and-invariants [ws]: ../spec/works-and-storage.md#rules-and-invariants [dsp]: ../spec/disputes-and-statements.md#rules-and-invariants [dcl]: ../spec/declarations-and-conventions.md#rules-and-invariants
