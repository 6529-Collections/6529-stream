# Rendering and tokenURI

A renderer builds a token's metadata when `Stream6529.tokenURI` or `StreamEditions6529.uri` asks
for it. The renderer reads the work through plain views and returns a
[`data:` URI](../integrators/reading-a-work.md). Until a work is finalized
its renderer is the token's replaceable RENDERER module, and finalize pins that renderer for the
work in `StreamWorkFacts6529`.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| [`Renderer`](../../src/content/Renderer.sol) ([`IRenderer`](../../src/interfaces/IRenderer.sol)) | module (RENDERER), pinned at finalize | Builds `tokenURI` and `fullTokenURI` for works and editions. Stateless; reads only. |
| [`JsonScan`](../../src/content/JsonScan.sol), [`DataUri`](../../src/content/DataUri.sol), [`HtmlScript`](../../src/content/HtmlScript.sol), [`JsonEscape`](../../src/libraries/JsonEscape.sol), [`Utf8`](../../src/libraries/Utf8.sol), [`BoundedCall`](../../src/libraries/BoundedCall.sol) | libraries | Strict JSON scanning, escaping, script neutralizing, UTF-8 checks, bounded reads. |
| `Stream6529`, `StreamEditions6529` | permanent | Choose the renderer and forward `tokenURI` / `uri`; emit ERC-4906. |
| `StreamWorkFacts6529` | permanent | The record, media, license and the pinned renderer. |

## Renderer selection

- A **finalized** work is drawn by the renderer pinned in `StreamWorkFacts6529`
  (`IWorkFacts.rendererOf`). If its code is no longer the code that was pinned, the call reverts.
- An **unfinalized** work is drawn by the token's RENDERER module. If no module is installed, or
  it reverts or runs out of gas, `tokenURI` reverts.
- `tokenURI` never falls back to another renderer.
- An edition is drawn by its master's renderer (`IEditions.stream()` is the master's token
  contract; the work ID is the edition ID).
- The network announces a new RENDERER module, and anyone installs it once `moduleDelay`
  (7 days at launch) has passed. The network removes a module at once. The network can repin a
  finalized work through the RECORDS module, at the 7-day class, until the artist locks the pin.

## Inside the renderer

The renderer stores nothing about a work. It reads through plain views:

- `IStream.workOf` and `collectionOf`, for the work's facts, its seed and its collection;
- `IWorkFacts.factsOf(token, id)`, once, for the record, media, license and on-chain flag;
- the content store, for bytes;
- the statement log, for a dispute outcome;
- `ILocators.preferredLocator(token, id, fileId)` on the delivery contract that the token's
  RECORDS module names (`IWorkRules.delivery`), for the preferred locator.

The renderer checks every locator answer before it prints one. It prints the URI only if the
answer is the canonical encoding of a kind other than `NONE` and `ONCHAIN`, with a URI of 1 to
`Limits.MAX_URI_BYTES` bytes. Every byte of the URI is printable ASCII (`0x21` to `0x7e`) other
than `"` and `\`. The renderer never prints an `ONCHAIN` answer, whether or not the work is
on-chain complete, because an on-chain complete work is served from the content store. A missing
RECORDS module or delivery contract, a revert, and any other answer each count as "no locator".

Three other reads fail without a revert. The renderer asks the token by ERC-165 whether it is an
ERC-1155 token, and if that read fails it treats the token as a Stream token. A collection name that cannot be read, is over 128 bytes
(`MAX_NAME_BYTES`) or is not UTF-8 is no name, and the work still renders. A record file the
store does not answer for counts as incomplete. Every other read that fails reverts the whole
call, and any read that runs short of gas reverts with `BoundedCallShortfall`.

## Rules and invariants

### Output format

The output is `data:application/json;utf8,` followed by one JSON object. The renderer writes its
own members with no white space between them. It copies the inside of the record's `attributes`
array as the record wrote it, with any spaces, tabs and line breaks between its tokens. So the
output is compact and on one line only when that text is. The JSON is
written as text and is not base64-encoded: inline media is already base64 text, and encoding it
again would cost gas and add a third to its size. The renderer percent-escapes every `%` and `#`
in the JSON, the two bytes a `data:` URI that is not base64 cannot carry. A `#` in a value is
`%23` in the returned string: the core-only name is returned as
`<collection name> %23<serial>`. Members appear in the table's order, and an optional
member is left out when it has no value.

| Member | Full record | Core-only | Value |
| --- | --- | --- | --- |
| `name` | always | always | The record's `name`; core-only: `<collection name> #<serial>` |
| `description` | always | always | The record's `description`, or `""` when absent; core-only: `The work record is not available.` |
| `image` | optional | never | See [Media selection](#media-selection) |
| `animation_url` | optional | never | See [Media selection](#media-selection) |
| `media_url` | optional | never | The primary file's preferred locator, when the primary is not inlined |
| `record_status` | never | always | `not_open`, `incomplete` or `invalid` |
| `content_type` | always | never | The primary file's MIME type from the store |
| `content_hash` | always | never | The SHA-256 the store declares for the primary's decoded media, `0x` and 64 hex digits. The store does not recompute it on-chain |
| `license` | always | never | The license's SPDX identifier as stored, in its original case |
| `license_url` | optional | never | See [License fields](#license-fields) |
| `license_text_file` | optional | never | The license text's content-store file ID, `0x` and 64 hex digits |
| `attributes` | always | always | The renderer's traits, then (full record only) the record's own `attributes` elements |

The renderer writes these traits, in this order, each as `{"trait_type":...,"value":...}`:

| Trait | Written when | Value |
| --- | --- | --- |
| `Artist ID` | core-only metadata | The lead artist ID as `0x` and lowercase hex, in the fewest whole bytes that hold it (`Strings.toHexString(uint256)`) |
| `Artist` | full record, once per element of `artists` | The element, as the record wrote it |
| `Year` | full record with `year` | The number, as the record wrote it |
| `Medium` | full record with a non-empty `medium` | The string |
| `Dimensions` | full record with a non-empty `dimensions` | The string |
| `Collection` | the work has a collection (every Stream work does) | The collection name |
| `Serial` | the same | The serial, a number |
| `Edition of` | the token is an edition | The master's token ID, a number |
| `Seed` | `Work.seed` is nonzero | `0x` and 64 hex digits |
| `Dispute statement` | the renderer has a statement log and `latestDisputeOutcome` is nonzero | The entry hash, `0x` and 64 hex digits |

The seed is `Work.seed`, stored in the token at mint, and is shown from mint. The fallback name
`6529 Stream #<id>` exists for a token without a collection, which Stream never mints.

### Media selection

The primary file is the first entry of the work's media in `StreamWorkFacts6529`, which must have
role `PRIMARY`. The preview is the first `PREVIEW` entry, used only if its MIME type is `image/*`.

The primary is inlined when all four of these hold:

- the work is on-chain complete;
- the file is complete in the store, with no chunk read from more than 3 stored parts
  (`MAX_PARTS_PER_CHUNK`);
- its cost-weighted size is at most the limit, which is `inlineThreshold()` for `tokenURI` and
  1 MiB for `fullTokenURI`;
- the renderer can serve its stored encoding as the media itself.

| Stored encoding | Inlined as |
| --- | --- |
| `Base64`, attested | `data:<mime>;base64,` followed by the stored text, copied as it is |
| `Base64`, not attested | never; served by locator |
| `Identity` (not a script) | `data:<mime>;base64,` followed by the bytes, base64-encoded on-chain (counts eight times) |
| `Identity` script (`text/javascript` or `application/javascript`) | [an HTML page around the script](#the-page-around-a-script), as `data:text/html;base64,...`, if the script meets the four script conditions |
| `Base64` or `Gzip` script, `Gzip`, `GzipBase64` | never; served by locator |

An `Identity` script is wrapped only if it meets four conditions:

- it is at most 8,192 bytes (`SCRIPT_LIMIT`), a limit that `fullTokenURI` raises to its own size
  limit;
- it is valid UTF-8;
- it holds at most 1,024 `<` characters (`MAX_SCRIPT_LT`), a limit that `fullTokenURI` keeps;
- the record declares no `dependencies`.

A preview is inlined by the same encoding rules when it is complete in the store and no chunk of
it is read from more than 3 stored parts. Its cost-weighted size must be at most `PREVIEW_LIMIT`
(`Limits.MAX_PREVIEW_BYTES`, 16,384). An `Identity`
file weighs eight times its length, so the limit admits 2,048 `Identity` bytes or 16,384 attested
`Base64` characters. A preview does not need the work to be on-chain complete.
`StreamWorkFacts6529` holds no preview bound, so a preview of any size opens. A preview over the
limit is served by locator, which keeps `tokenURI` within its 8,000,000 gas budget.

The three media members are then:

- `media_url`: the primary's preferred locator, whenever the primary is not inlined.
- An image primary (`image/*`) is the `image`: inline if inlined; otherwise the preview if there
  is one (inline or its locator); otherwise the primary's locator.
- Any other primary is the `animation_url` (inline or its locator), and the preview, if any, is
  the `image` (inline or its locator).

A locator is the URI of the `preferredLocator` answer, once it passes the renderer's check
(RND-20). The renderer escapes it for JSON and percent-escapes its `%` and `#`. An answer of kind
NONE (no copy) or ONCHAIN (the implicit on-chain copy) leaves the member out, and the renderer
seeks no other copy.

### The page around a script

A JavaScript primary is wrapped in a fixed page:

```html
<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>html,body{margin:0;height:100%;overflow:hidden}</style></head><body><script>window.stream={v:1,tokenId:7,seed:"0x...64 hex digits"};</script><script>/* the artist's script */</script></body></html>
```

- [`window.stream`](../glossary.md#windowstream) is a public, stable interface: `v` (1), `tokenId`
  (the rendered ID; for an edition, the edition ID, which equals the master's) and `seed` (`0x`
  hex, or `null` without a seed). A change to its fields needs a new `v`, which means a new
  renderer.
- `HtmlScript.neutralize` inserts a backslash after the `<` of every `</script` (any case) and
  every `<!--` in the artist's script. `<!--` matters because it can start the HTML parser's
  "double escaped" state, after which the next `</script>` no longer closes the element.
- The rewrite leaves a script's meaning unchanged inside JavaScript strings, template literals
  and comments. It changes code elsewhere. The page uses a classic script, in which `<!--`
  starts a single-line comment, so `a<!--b` is a comment to the browser and a syntax error after
  the rewrite. `x</script/i.test(s)`, a comparison with a regular expression, becomes a
  different expression. Code that needs either sequence splits it (`"<" + "/script"`), and the
  split form passes through unchanged.
- A record declares `dependencies` when that member's JSON value is longer than two bytes:
  `[]` declares none, and `[ ]`, with a space, declares some. A script whose record declares any
  is served by locator.
- A `text/html` primary is inlined as it is, never rewritten.

### fullTokenURI

`Renderer.fullTokenURI(token, id)` is the same render with the limit raised to
`MAX_INLINE_BYTES`: 1,048,576 cost-weighted bytes, which is a `Base64` file up to 1 MiB or an
`Identity` file up to 128 KiB. It has no fallback. It reverts with `RendererNotInlineable` for a
core-only work and for a primary it cannot inline under those limits. Call it on
`Stream6529.rendererOf(id)`, with `eth_call`.

`fullTokenURI` has no gas budget. In Forge tests on the Prague EVM, a `Base64` primary of 1 MiB
costs about 30M gas. `test_FullForm_256KiB`, `test_FullForm_512KiB` and `test_FullForm_1MiB` in
[`RendererGas.t.sol`](../../test/content/renderer/RendererGas.t.sol) log the cost at each size
and assert no ceiling. `forge test --match-contract RendererGas -vv` prints the figures.

### License fields

- `license` is `IWorkFacts.factsOf(token, id).licenseId` as stored, always present in full
  metadata. The renderer substitutes no default: an empty stored identifier is written as `""`.
- `license_url` is `https://spdx.org/licenses/<id>.html`, in the identifier's own case, for a
  non-empty identifier made only of `A-Z a-z 0-9 . + -` that is not a `LicenseRef-` expression
  in any case. Otherwise it is the preferred locator of the license text file, if the work lists that
  file among its media, else left out.
- `license_text_file` is the license text file ID whenever the license has one.

### Rules

| ID | Rule | Tests |
| --- | --- | --- |
| RND-1 | A finalized work is drawn by its pinned renderer, an unfinalized one by the RENDERER module; never by any other. | `test_RendererOf_PinnedThenModuleThenNone`, `test_RendererOf_UnfinalizedServesTheModule`, `test_Record_PinnedRendererRepinBeforeLockThenFixed` |
| RND-2 | A pinned renderer whose code changed is refused; `tokenURI` and `uri` revert instead of falling back. | `test_RendererOf_RefusesAPinnedRendererWhoseCodeChanged`, `test_RendererOf_RefusesMovedCodeEitherWay`, `test_Uri_AndTokenURIRevertWhenThePinnedRendererCodeChanged` |
| RND-3 | Finalize pins the token's current RENDERER module and stores the code hash that address has at that moment. | `test_Finalize_PinsTheTokensRendererModuleOnce`, `test_Finalize_TheArtistAtAnyTimePinsTheRenderer`, `test_Finalize_RefusesADelegatedRendererModule` |
| RND-4 | A new RENDERER module is installed only after `moduleDelay`, announced by `ModuleProposed`. | `testFuzz_Activate_NeverBeforeTheWait` |
| RND-5 | The network repins a finalized work through the RECORDS module, at the 7-day class, until the pin is locked. | `test_RepinRenderer_TheNetworkAloneAfterFinalize`, `test_Repin_OnlyAfterFinalizeAndNeverOnceLocked`, `test_Renounce_TheRepinPowerByTheArtistsSignatureAloneAfterFinalize`, `test_Record_PinnedRendererRepinBeforeLockThenFixed` |
| RND-6 | Every read forwards all the gas it can, with its own return cap. A failed read reverts with `RendererReadFailed`, except the ERC-165 read of the token, the locator reads (RND-20), the collection name and the record file's store entry (RND-9). | `test_Token_ReturnDataBombsAndGasBurnersFailClosed`, `test_FailsClosed_EveryReadOfTheStreamAndRecords` |
| RND-7 | A read that runs short of gas reverts with `BoundedCallShortfall`; an answer is always the full answer. | `test_NotEnoughGasRevertsInsteadOfMisreporting` |
| RND-8 | A store chunk must have the layout length, or the call reverts. | `test_Store_ChunksOfTheWrongLengthRevert` |
| RND-9 | In `tokenURI`, a record that is not open, not complete or not acceptable gives core-only metadata with `record_status`, never a revert. `fullTokenURI` reverts for such a work (RND-21). | `test_CoreOnly_UntilTheRecordIsOpen`, `test_CoreOnly_WhenTheRecordFileIsNotCompleteYet` |
| RND-10 | A record is acceptable only if `Identity`, at most 12,288 bytes, valid UTF-8, within the escape cap, and a strict JSON object. | `test_Record_MustBeAnIdentityFileWithinTheSizeLimit`, `testFuzz_AgreesWithSerdeJson` |
| RND-11 | `name` is a non-empty string. `description`, `medium` and `dimensions`, when present, are strings. `artists` holds at most 16 non-empty strings. `year` is an integer of at most six digits. | `test_Record_WrongTypesAndMissingNameAreRejected` |
| RND-12 | `attributes` is at most 32 objects with only the four allowed keys. Each has a `trait_type` and a `value` that is a string or a number. | `test_Record_AtMostTheCapOfAttributes` |
| RND-13 | A record's `trait_type` is printable ASCII with no backslash and no two spaces in a row, and is not a name the renderer writes, in any case or spacing. | `test_TraitNames_ARecordCannotUseARendererTraitName` |
| RND-14 | The renderer's traits come first; the record's attributes follow. | `test_Record_AttributesAreCopiedAfterTheRenderersOwnTraits` |
| RND-15 | Record text is copied as validated JSON; every other string is checked as UTF-8 and escaped. | `test_InvalidUtf8_InLicenseCollectionAndLocator` |
| RND-16 | The media list must start with a primary file, or the call reverts. | `test_FailsClosed_ThePrimaryMediaFileIsRequired` |
| RND-17 | A primary is inlined only when the work is on-chain complete, the file is complete with no chunk read from more than 3 stored parts, and its weighted size is within the limit. | `test_Locator_NotOnChainCompleteIsNotInlined`, `test_Inline_TheThresholdIsInclusive` |
| RND-18 | `Base64` text is copied only once attested; gzip files are never inlined. | `test_Base64_AValidFileIsCopiedOnlyOnceAttested` |
| RND-19 | A script is wrapped only if it is stored as `Identity`, is at most 8,192 bytes in `tokenURI`, is valid UTF-8, holds at most 1,024 `<` and its record declares no `dependencies`. `</script` and `<!--` are neutralized. | `test_Script_IsWrappedInAPageThatSetsWindowStream` |
| RND-20 | The preferred locator is served only if it passes the renderer's locator check; a failing or malformed delivery answer is "no locator". | `test_Locator_AnOnChainPreferenceGivesNoUrl` |
| RND-21 | `fullTokenURI` inlines up to 1 MiB and reverts instead of falling back. | `test_Full_RevertsWhenThePrimaryCannotBeInlined` |
| RND-22 | A work's facts are read through plain views of the token (`workOf`, `collectionOf`) and `StreamWorkFacts6529.factsOf`. | `test_Edition_RendersTheMastersWorkAsAnEdition` |
| RND-23 | The dispute status is the statement log's latest outcome; a broken log reverts. | `test_Dispute_ShownWhenTheLogHasAnOutcome`, `test_Dispute_ABrokenLogFailsClosed` |
| RND-24 | `license_url` is the SPDX page only for an SPDX identifier that is not `LicenseRef-`. | `test_License_UrlIsTheSpdxPageInTheOriginalCase` |
| RND-25 | The inline threshold is between 1 and 1,048,576. | `test_Constructor_RejectsBadThresholds` |
| RND-26 | `tokenURI` and `uri` cost at most 8M Prague gas with every cap at once. | `test_Budget_*` |
| RND-27 | Every visible change to a work's record emits ERC-4906 on its token. The changes listed under [Events](#events) are not changes to the record and emit none. | `test_Open_AnyoneOpensWithTheMintedItemAndItsMedia`, `test_SetRecord_TheArtistReplacesItAndTheVersionMoves`, `test_Finalize_EmitsMetadataUpdateOnTheToken`, `test_Relicense_EmitsMetadataUpdateOnTheToken`, `test_RepinRenderer_EmitsMetadataUpdateOnTheToken`, `test_SetFileStore_EmitsMetadataUpdateOnTheToken`, `test_MarkOnChainComplete_EmitsMetadataUpdateOnceOnTheToken`, `test_AddLocator_TheArtistBeforeFinalizeThePlatformAlways`, `test_Delivery_APreferenceAndADeadLocatorEmitMetadataUpdateOnTheToken`, `test_Setters_RefreshTheTokenAndItsEditions`, `test_Refresh_NotifiesTheEditionOfAMaster`, `test_NoOps_EmitNoMetadataUpdate` |
| RND-29 | `rendererOf` answers for every work that was minted, a burned one included, by the same rule (RND-1, RND-2). It reverts for an ID that was never minted. | `test_Burn_LeavesTheRecordAndTheGap`, `test_RendererOf_RefusesAnIdNeverMinted`, `test_RendererOf_ABurnedWorkKeepsThePinTheModuleAndTheCodeCheck`, `test_Uri_StillDrawnAfterTheMasterIsBurned`, `test_BurnedMaster_CopiesOfAFinalizedWorkKeepTheirUri`, `test_BurnedMaster_CopiesOfAnUnfinalizedWorkKeepTheirUri`, `test_BurnedMaster_ARecordNeverOpenedStaysCoreOnly`, `test_BurnedMaster_CopiesOf6529StreamEditionsKeepTheirUri` |
| RND-30 | `WorkRules` repeats a token's ERC-4906 event through an editions contract only when the token's TERMS module pairs it with the token and it names the token as its `stream()`. The call reverts when the paired address does not answer `stream()`. | `test_Refresh_SkipsAnEditionsContractThatNamesAnotherToken`, `test_Refresh_RevertsWhenTheNamedEditionsAnswerNoStream`, `test_Refresh_ReachesTheEditionsContractThatNamesTheToken` |

RND-29. Burning a master does not stop `uri` of its edition. The renderer draws the edition from
the record the master keeps, with the dispute statement when the renderer reads a statement log
and that log holds one. `uri` reverts where it would for a live master: no renderer (not
finalized and no RENDERER module), a failing renderer, or a pinned renderer whose code changed.
`tokenURI` of the burned token itself reverts.

RND-30. An editions contract accepts an ERC-4906 call from the RECORDS module of its token, and
fixes that token (`stream()`) at deployment. `WorkRules` reads `stream()` before it calls, so a
record change of one token never emits through the editions contract of another. `WorkRules` does
not check that a token is 6529 Stream or a listed Independent Stream contract. For any other
contract with an open record, it calls `emitMetadataUpdate` on that contract and on an editions
contract that names it.

### Retired rule IDs

A retired ID is not reused.

| ID | Rule | Tests |
| --- | --- | --- |
| RND-28 | Retired: there is no default renderer and no fallback path (RND-1, RND-2). | |

## Events

The renderer emits nothing. These changes reach `tokenURI` with no ERC-4906 event:

- a new RENDERER module, or the removal of one, which changes every unfinalized work and emits
  only `ModuleSet` on the token;
- a new RECORDS module, or the removal of one, which changes the delivery contract the renderer
  asks and emits only `ModuleSet` on the token;
- a record or preview file completing in the store;
- a base64 attestation;
- a chunk written whole or linked again, when that brings a record or an inlined file within
  3 stored parts per chunk;
- a new dispute statement;
- a new delivery contract, which emits only `DeliverySet` on the RECORDS module.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| No RENDERER module, or it fails | `tokenURI` of every unfinalized work reverts | On `Stream6529` the network announces one; on an Independent Stream 1/1 contract a wallet of the artist's account does. Anyone installs it after `moduleDelay`. Finalize pins the installed module, and reverts with `NoRenderer` while the slot is empty. |
| A pinned renderer's code changed | `tokenURI` of that work reverts with `RendererCodeChanged` | The network repins, at the 7-day class, unless the pin is locked. |
| The record is not open, incomplete or not acceptable | Core-only metadata | Anyone opens it or uploads chunks; the artist sets a new record before finalize. |
| The primary is not inlineable | Served by locator, with a preview if the work lists a `PREVIEW` image | Upload, attest, or add a locator. |

## Limits

| Limit | Value |
| --- | --- |
| `tokenURI` gas budget | 8,000,000 Prague gas |
| Inline threshold | 262,144 cost-weighted bytes at launch (1 to 1,048,576) |
| `Identity` weight | 8 times its stored length |
| `fullTokenURI` | 1,048,576 cost-weighted bytes |
| Preview | 16,384 cost-weighted bytes |
| Record | 12,288 bytes, 32 attributes, 16 artists, 512 `%` and `#` characters (`MAX_ESCAPES`) |
| Script wrapped by `tokenURI` | 8,192 stored bytes |
| `<` characters in a wrapped script | 1,024, in `tokenURI` and in `fullTokenURI` |
| Stored parts per chunk of an inlined file or a record | 3 |
| Collection name | 128 bytes |
