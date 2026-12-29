# Per-work primary network share

Creators can sign a larger primary network share for one work and its editions. Curated Stream starts at 25% network and Independent Stream at 10%; either can reach 100%. The contract and SDK changes are implemented and tested locally. The updated modules are not deployed.

## Signed terms

An explicit per-work primary network share uses `PackageItem.sale.params` with `abi.encode(bytes32(keccak256("6529STREAM_PRIMARY_TERMS_V1")), uint32 primaryNetworkShare, bytes adapterParams)`. The tag is the first 32-byte word. A reader recognizes the envelope only when that word exactly matches the tag. When it does not match, the entire value remains opaque legacy adapter data and follows the existing adapter validation path, including nonempty values.

`primaryNetworkShare` is an integer number of parts out of 100,000; one unit is 0.001 percentage point. Display the network percentage as `S / 1000` and the creator complement as `100 − (S / 1000)`, where `S` is the exact decoded integer. Curated Stream and its editions use 25,000 through 100,000. Independent Stream and its editions use 10,000 through 100,000. The chosen value applies to the primary 1/1 and edition sales; an explicit value stays fixed through Independent Stream restarts. Legacy Independent Stream items continue to use the listing share and its existing lower-only behavior through restart.

The envelope is inside the existing `PackageItem`. Its item hash and package root therefore commit the share with the adapter parameters, and existing approval and move signatures bind those exact bytes. A material share change creates a new item hash and package root. Main Stage must require a fresh signature and vote for that changed commitment. Freeze the item, item hash and package root before voting, and show the exact decoded network integer and creator complement in the voter preview. Do not round the display value and rebuild the signed parameters from it.

For Independent Stream, the creator's consent must bind the same item and selected share. The listing consent and per-item consent remain distinct concepts; integration must display and collect the consent required for the chosen flow.

## Settlement display

The primary share applies only to the amount paid at settlement. If `P` is the paid amount and `S` the network share, the creator-side proceeds are `floor(P × (100000 − S) / 100000)` and the network receives the remainder. Existing collaborator payee shares divide the creator-side proceeds using cumulative floor accounting. Rounding dust stays in the split vault and is never assigned as a remainder to the last payee. At 100,000, the network receives all paid primary proceeds and creator-side primary proceeds are zero. An unpaid sale creates no proceeds for either side.

Secondary-sale royalties remain governed by their existing receiver, rate and split; the primary share does not change them.

## SDK and Main Stage coordination

Main Stage's current chain note requires the package root in the signed submission and a preview of the creator split before the vote. The confirmed SDK helpers are `encodePrimaryTerms`, `decodePrimaryTerms`, `buildCreatorItem` and `previewPrimaryProceeds`. Use `buildCreatorItem` to construct the item, `encodePrimaryTerms` for the tagged parameters, and `decodePrimaryTerms` to show the exact signed network integer, its `S / 1000` percentage, and the creator complement before voting and signature. Use `previewPrimaryProceeds` only after a sale has paid, to calculate and display the split from the realized receipt.

A migration deploys updated replaceable mint policies, auction adapters and lenses, and `SaleStarter`, as one coordinated module set. Existing deployed sales and modules keep their original behavior. Permanent token contracts, `PackageItem` ABI, item-hash algorithm, EIP-712 domains and typehashes stay unchanged. Historical signatures remain verifiable under their original verifier and domain; they are not automatically portable to a newly deployed registry. Before switching Main Stage or SDK to the tagged envelope, confirm both product ranges, Independent consent binding, preview decoding and all auction restart paths against the implemented module set.

## Evidence status

Local validation on 29 December 2026 used Solidity 0.8.37, Foundry 1.7.1, the Prague EVM, optimizer 200 and no IR. The non-fork contract suite passed 3,622 tests with one existing fixture-writing skip. All 71 stateful invariants passed: 67 at 256 runs and depth 128, and four existing Medusa smoke tests at 64 runs and depth 64. The signed-share integration cases cover both products, both auction types, restarts, paid and unpaid sales, collaborator rounding and unchanged royalties.

The existing gas and bytecode budgets passed without raising a ceiling. Measured gas is in [ADR 0004](../adr/0004-gas-budgets-under-glamsterdam.md#the-table); bytecode sizes are in [Audit scope](../audit/scope.md). The SDK suite passed 362 tests with one existing skip, along with type checking, lint, build and generated-reference checks.

The Main Stage UI was not changed. Its pre-vote display and consent wiring, module deployment, and live integration remain pending. The SDK deployment addresses and historical ABIs still target Sepolia r13. No contract merge or live transaction is part of this local change.

Solidity comments changed in `src/content/Renderer.sol`, `src/curation/PackageRegistry.sol`, `src/independent/IndependentStreamRegistry.sol`, `src/independent/IndependentEditionAuctionLens.sol`, `src/interfaces/IEnglishAuction.sol`, `src/interfaces/IUniformEditionAuction.sol`, `src/libraries/PrimarySaleTerms.sol`, `src/sales/EnglishAuction.sol`, `src/sales/SaleStarter.sol` and `src/sales/UniformEditionAuctionLens.sol`.
