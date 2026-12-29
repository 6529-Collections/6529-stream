# Per-work primary network share

Status: accepted. Implemented and tested locally on 29 December 2026; not deployed.

## Context

Primary proceeds currently use a resolver share for curated Stream and a listing share for Independent Stream, while an item's signed package terms do not name a per-work network share. The product needs a creator-selected primary network share that keeps the existing defaults and can be raised for one work, including its edition sales.

The signed item hash and package root are the boundary for curation approval, party acceptance and the lead creator's move. A new term must therefore be part of the same signed item commitment. Historical package items, signatures, typehashes, domains and deployed interfaces must continue to verify under their existing rules.

## Decision

A primary network share is an integer number of parts out of 100,000; 25,000 represents 25%, and 10,000 represents 10%. Curated Stream and its editions require a value from 25,000 through 100,000. Independent Stream and its editions require a value from 10,000 through 100,000. A creator can choose a larger network share for an individual work; the maximum gives the network all primary proceeds from a paid sale.

Encode new primary terms in `PackageItem.sale.params` as `abi.encode(bytes32(keccak256("6529STREAM_PRIMARY_TERMS_V1")), uint32 primaryNetworkShare, bytes adapterParams)`. The envelope is recognized only when the first 32 bytes equal `bytes32(keccak256("6529STREAM_PRIMARY_TERMS_V1"))`. When that exact tag is absent, `sale.params` remains opaque adapter data under legacy behavior, including nonempty values; the adapter validates those bytes as before. After the tag, the envelope carries `uint32 primaryNetworkShare` and `bytes adapterParams`.

The envelope is within `PackageItem`, so the existing item hash, package root, party acceptances, curation approval and lead creator move bind the selected share. Independent Stream also requires the creator's consent to bind the same item and share. This does not change the `PackageItem` ABI, item hashing algorithm, EIP-712 domain or existing typehashes.

At settlement, only proceeds actually paid for the primary sale are divided. For paid amount `P` and network share `S`, creator-side proceeds are `floor(P × (100000 − S) / 100000)` and the network receives the remainder. The creator-side amount is distributed by the item's existing collaborator payee shares using cumulative floor accounting. Rounding dust stays in the split vault and is never assigned as a remainder to the last payee. The same terms govern the 1/1 and its edition sales. A sale with no paid proceeds creates no proceeds for either side.

Secondary-sale royalties remain governed by their existing royalty receiver and rate. This decision does not change royalty amounts, royalty splits or royalty collection.

## Migration

The change ships through updated replaceable mint policies, auction adapters and lenses, plus an updated `SaleStarter`, as one coordinated module set. Existing deployed modules and sale contracts keep their current behavior; they do not reinterpret existing `sale.params`. Existing package signatures retain their original verifier, domain, typehash and item-hash rules. New modules recognize only the exact version tag and preserve untagged parameter bytes for their existing adapter validation.

## Consequences

Legacy items without the exact envelope tag keep their current economic behavior under their existing verifier. Historical signatures remain verifiable under their original verifier and domain; they are not automatically portable to a newly deployed registry. New items carry a versioned, signed primary share without adding a field to the permanent token interfaces. The updated mint policies, auctions, lenses and `SaleStarter` must recognize the exact envelope tag, preserve the original envelope in `MintTerms.params`, and decode the same share. An updated English auction remembers an explicit choice for every restart; legacy restarts continue to follow the lowerable listing share. Previews and SDK tooling must show the decoded share before approval or signature.

## Local validation

The local unit, fuzz, integration and stateful tests pass on the implemented source. Gas and bytecode stay within the existing budgets. The [integrator handoff](../integrators/primary-network-share.md#evidence-status) records the run conditions and remaining Main Stage and deployment work. Tests cover exact-tag recognition, opaque legacy adapter parameters, malformed tagged envelopes, range checks for both products, all network proceeds at 100,000, collaborator rounding, paid and unpaid 1/1 sales, both edition auctions, explicit-share restart persistence, legacy restart behavior, and Independent consent binding.
