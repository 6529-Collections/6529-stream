# stream

`WorkDelivery` records where copies of a work's media are served from, for every token the
RECORDS module `WorkRules` serves. `SpdxId` is the license-ID rule that `PackageRegistry`,
`IndependentStreamRegistry` and `StreamWorkFacts6529` apply. The token contracts are in
[`src/core`](../core/README.md) and `WorkRules` is in [`src/records`](../records/README.md).
The rules are the `WS-*` rows of [Works and storage](../../docs/spec/works-and-storage.md).

## Files

| File | What it is |
| --- | --- |
| `WorkDelivery.sol` | The first delivery contract of `WorkRules`. It implements [`IWorkDelivery`](../interfaces/IWorkDelivery.sol). |
| `SpdxId.sol` | Internal library: an SPDX license ID is 1 to 64 bytes of `[A-Za-z0-9.+-]`. |

`WorkDelivery` keeps a list of locators for each media file of a work. A locator is an
`ar://` or `ipfs://` content address. The list is append-only: a locator is never edited or
removed. The storage operator can mark one dead, and `preferredLocator` never returns a dead
locator.

The contract's code has no call that changes a fact of a work. It calls `StreamWorkFacts6529`
only to read `factsOf`, and its only calls to `WorkRules` are `refreshMetadata` and
`refreshAllMetadata`. For an artist's call it also reads the accounts module, which it finds
through the directory. The network replaces the contract as a whole with
`WorkRules.setDelivery` (`WS-39`). Only the `SUCCESSOR_SETTER` role can call that function,
with a delay of 7 days.

`SpdxId` has three callers. `PackageRegistry` and `IndependentStreamRegistry` check an item's
license with it. `StreamWorkFacts6529`, the permanent record contract, applies it when a
license is replaced, when it is locked, and when a work is finalized.

## Entry points

| Caller | Calls | Rules |
| --- | --- | --- |
| Any wallet of the lead artist's account | `addLocator` before finalize | `WS-18`, `WS-19` |
| `PLATFORM` | `addLocator` at any time | `WS-18`, `WS-19` |
| `STORAGE_OPERATOR` | `setPreferredKind`, `setCollectionPreferredKind`, `setFilePreference`, `markLocatorDead` | `WS-20` to `WS-22` |
| Anyone | The views, `locators` and `preferredLocator` among them | `WS-21` |

Before finalize the artist and the platform each add up to 8 locators per file. After finalize
only the platform adds, up to 16 per file in all. The [role matrix](../../docs/audit/roles.md)
gives each selector's role and delay.

## Developer notes

- `WorkDelivery` stores no copy of a fact, so it cannot serve a stale one. A call that needs
  the record's state or media reads them from `IWorkFacts.factsOf`, and a call that needs the
  artist or the collection reads it from the token.
- Every write asks `WorkRules` to emit ERC-4906 through the token. `addLocator`,
  `setFilePreference` and `markLocatorDead` call `refreshMetadata` for the one token ID.
  `setPreferredKind` and `setCollectionPreferredKind` call `refreshAllMetadata` for the token
  contract.
- `addLocator` accepts only a canonical URI with nothing after it: `ar://` and a 43-character
  Arweave transaction ID, or `ipfs://` and a base32 CIDv1 of 59 characters that starts
  `bafkrei` or `bafybei`. That CID is a raw leaf or a dag-pb root with a 32-byte sha2-256
  multihash. The contract checks the shape of the ID and does not check that the content
  exists. The renderer checks the preferred
  locator again before it prints the URI.
- A successor has its own storage, so it starts with no locators unless its own code copies
  the predecessor's. `setDelivery` is compare-and-set (`WS-39`). The file IDs of a work's media stay in
  `StreamWorkFacts6529`.
- `forge test --match-path 'test/stream/**'` runs five test files. They cover the locator
  grammar, the quotas, the preference setters and dead marks, a fuzz of `preferredLocator`
  against a model, and the license-ID rule in memory and in calldata.
  `test/symbolic/SpdxIdSymbolic.t.sol` holds Halmos proofs of the license-ID rule.
