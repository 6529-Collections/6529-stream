# interfaces

This folder declares the external functions, events and errors of the 6529 Stream contracts,
and the types they exchange. The interfaces of the permanent core (`IStream`, `IEditions`,
`IModules`, `IDirectory`, `IWorkFacts` and the module interfaces they call) are in
[`core/`](core/). The [specification](../../docs/spec/README.md) says what each function does,
by area, and the [architecture page](../../docs/architecture.md) shows how the contracts call
each other. [ADR 0001](../../docs/adr/0001-v1-scope.md) sets the scope of v1. Integrators find
the ABIs, the ERC-165 interface IDs and the EIP-712 domains in
[ABIs and interface IDs](../../docs/integrators/abis-and-interface-ids.md).

## Files

| Path | What it holds |
| --- | --- |
| `I*.sol` | The interfaces of the other contracts: 26 files. |
| [`core/`](core/) | The interfaces of the permanent core, and `CoreTypes.sol` with the `Outcome` enum, its structs and the `Slots` and `Core` constants. |
| [`types/`](types/) | Shared structs, enums, and libraries of constants and internal functions: 11 files. |
| [`../economics/interfaces/`](../economics/interfaces/) | The economics module's own interfaces: 9 files. |

Four files declare a second interface beside the one they are named for:
`ICurationVerifier.sol` (`ICurationSignerVerifier`), `IArtistRegistry.sol`
(`IConsolidationSource`), `IWorkDelivery.sol` (`IDeliveryHost`) and `core/IModules.sol`
(`IModuleSlots`).

The files in `types/` are:

- `PackageTypes`: the package item, and the structs and enums around it.
- `SaleTypes`, `EconomicsTypes`, `IdentityTypes`, `ContentTypes` and `HashRef`: the structs
  and enums of those areas, and the `SaleKind` library.
- `StatementKinds`: the well-known statement kind labels.
- `Limits`: bounds on the user-supplied arrays and blobs the interfaces accept. The
  content-store bounds are in `IContentStore`, and the payee bound is `Splits.MAX_PAYEES`.
- `Typehashes`: the EIP-712 domain names and typehashes of the package registry, the curation
  verifier and the accounts module.
- `StreamHashing`: item hashes, package leaves, media-list hashes and license keys.
- `StepLadder`: the edition auction's price ladder.

## Developer notes

- [`InterfacesCompile.t.sol`](../../test/interfaces/InterfacesCompile.t.sol) pins the ERC-165
  interface ID of 25 interfaces. An ID covers the functions an interface declares itself, not
  the ones it inherits. Adding, removing or changing an external function of one of them
  changes its ID. Update the pin, every implementation and caller, and the integrator docs in
  the same pull request. The other interfaces have no pinned ID.
- `tools/check_docs_facts.py` compares the IDs in the integrator docs with the pinned values.
  With `--artifacts out` it also compares them with the IDs computed from the compiled
  selectors.
- [`StreamHashing.t.sol`](../../test/interfaces/StreamHashing.t.sol) and
  [`Typehashes.t.sol`](../../test/interfaces/Typehashes.t.sol) check `StreamHashing` and
  `Typehashes` against fixed values (rule `CUR-20` in
  [Curation](../../docs/spec/curation.md#rules-and-invariants)). Every off-chain tool must
  produce the same bytes, so a change to either library breaks the tools that sign or verify.
- The mapping of each governed selector to a role is
  [`config/genesis.core.example.json`](../../config/genesis.core.example.json), which the
  [role and permission matrix](../../docs/audit/roles.md) renders. A role named in the NatSpec
  of an interface is a hint and binds nothing.
- [Events and indexing](../../docs/integrators/events-and-indexing.md) lists the event
  signatures and their topic0 values. `tools/check_docs_facts.py` checks each topic0 against
  the signature the page gives, and with `--artifacts out` against the compiled ABIs. When you
  rename an event in an interface, rename it on that page in the same pull request.
- Interfaces and types count toward the line budget
  ([audit scope](../../docs/audit/scope.md#interfaces-and-shared-types)).
- `forge test --match-path 'test/interfaces/**'` runs four test files of the suite that
  [Testing](../../docs/testing/README.md) describes: `InterfacesCompile.t.sol` with the
  interface ID pins, and the tests of `StreamHashing`, `Typehashes` and `StepLadder`.
