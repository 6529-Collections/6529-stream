# Per-work primary network share

Creators can sign a larger primary network share for one work and its editions. Curated Stream starts at 25% network and Independent Stream at 10%; either can reach 100%. The contract source is pinned to [`0532918`](https://github.com/6529-Collections/6529-stream/tree/053291842d7eacdb6e29c484f36c1e36f476d21a), and SDK support is published at [`394cc1919df6398559f59788ee75e210f8d98ee8`](https://github.com/6529-Collections/6529-stream-sdk/commit/394cc1919df6398559f59788ee75e210f8d98ee8). Its replaceable modules and open test gate were deployed to the isolated opt-in [Sepolia r14 instance](../../deployments/11155111/flows-r14.md); r13 remains the default and its defaults are unchanged. The gate approves any test package and does not establish that Main Stage voting or consent integration works.

## Signed terms

An explicit per-work primary network share uses `PackageItem.sale.params` with `abi.encode(bytes32(keccak256("6529STREAM_PRIMARY_TERMS_V1")), uint32 primaryNetworkShare, bytes adapterParams)`. The tag is the first 32-byte word. A reader recognizes the envelope only when that word exactly matches the tag. When it does not match, the entire value remains opaque legacy adapter data and follows the existing adapter validation path, including nonempty values.

`primaryNetworkShare` is an integer number of parts out of 100,000; one unit is 0.001 percentage point. Display the network percentage as `S / 1000` and the creator complement as `100 − (S / 1000)`, where `S` is the exact decoded integer. Curated Stream and its editions use 25,000 through 100,000. Independent Stream and its editions use 10,000 through 100,000. The chosen value applies to the primary 1/1 and edition sales; an explicit value stays fixed through Independent Stream restarts. Legacy Independent Stream items continue to use the listing share and its existing lower-only behavior through restart.

The envelope is inside the existing `PackageItem`. Its item hash and package root therefore commit the share with the adapter parameters, and existing approval and move signatures bind those exact bytes. A material share change creates a new item hash and package root. Main Stage must require a fresh signature and vote for that changed commitment. Freeze the item, item hash and package root before voting, and show the exact decoded network integer and creator complement in the voter preview. Do not round the display value and rebuild the signed parameters from it.

For Independent Stream, the creator's consent must bind the same item and selected share. The listing consent and per-item consent remain distinct concepts; integration must display and collect the consent required for the chosen flow.

## Settlement display

The primary share applies only to the amount paid at settlement. If `P` is the paid amount and `S` the network share, the creator-side proceeds are `floor(P × (100000 − S) / 100000)` and the network receives the remainder. Existing collaborator payee shares divide the creator-side proceeds using cumulative floor accounting. Rounding dust stays in the split vault and is never assigned as a remainder to the last payee. At 100,000, the network receives all paid primary proceeds and creator-side primary proceeds are zero. An unpaid sale creates no proceeds for either side.

Secondary-sale royalties remain governed by their existing receiver, rate and split; the primary share does not change them.

## SDK and Main Stage coordination

Main Stage's current chain note requires the package root in the signed submission and a preview of the creator split before the vote. The confirmed SDK helpers are `encodePrimaryTerms`, `decodePrimaryTerms`, `buildCreatorItem` and `previewPrimaryProceeds`. Use `buildCreatorItem` to construct the item, `encodePrimaryTerms` for the tagged parameters, and `decodePrimaryTerms` to show the exact signed network integer, its `S / 1000` percentage, and the creator complement before voting and signature. The SDK opt-in guard `assertPrimaryTermsSupported` covers the eight item-bearing writes and rejects unsupported instances before wallet or RPC access; SDK r14 support remains opt-in, and r13 remains the default. Use `previewPrimaryProceeds` only after a sale has paid, to calculate and display the split from the realized receipt.

The live rehearsal used an ordered-pair/carry Merkle layout, while the SDK canonical `packageTree` sorts leaves and builds a complete tree. Both roots and proofs verified, but the roots differ; this is a layout interoperability detail, not a contract bug. Main Stage must build, sign and preview the same SDK-canonical root and preserve already-approved roots and proofs instead of recomputing them with another layout.

A migration deploys updated replaceable mint policies, auction adapters and lenses, and SaleStarter, as one coordinated module set. Existing deployed sales and modules keep their original behavior. Permanent token contracts, `PackageItem` ABI, item-hash algorithm, EIP-712 domains and typehashes stay unchanged. Historical signatures remain verifiable under their original verifier and domain; they are not automatically portable to a newly deployed registry. Before switching Main Stage or SDK to the tagged envelope, confirm both product ranges, Independent consent binding, preview decoding and all auction restart paths against the implemented module set.

## Evidence status

The published SDK commit [`394cc1919df6398559f59788ee75e210f8d98ee8`](https://github.com/6529-Collections/6529-stream-sdk/commit/394cc1919df6398559f59788ee75e210f8d98ee8) passed 364 tests with one existing skip. The root verifier confirmed nine negative cases: three curated invalid-root refusals, three corrected curated historical calls changing only the signed share, and three Independent refusals changing only the signed share. The live payout fixture uses a single seller payee; collaborator proportions have local test coverage but are not represented in this fixture.

Paid and withdrawal verification passed with 16 sale outcomes and 56 snapshot matches. Total paid was `0.401600000000000024` ETH, with `0.195780000000000008` ETH in creator proceeds and `0.205820000000000016` ETH to the network; the 100% network-share cases paid creators zero primary proceeds and secondary royalties were unchanged. Detailed items, outcome, withdrawal and preflight evidence is in the [r14 deployment handoff](../../deployments/11155111/flows-r14.md).

Main Stage pre-vote display, voting and consent integration were not validated by this r14 rehearsal and must be checked against the r14 addresses. The open test gate accepts any test package and does not prove Main Stage voting; the new VRF consumer is not registered. r13 remains the default, contract changes have not been merged, and no mainnet deployment has occurred.
