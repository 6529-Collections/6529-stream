# Scope

An audit of 6529 Stream v1 covers every Solidity file under `src/`, and the use those files
make of the OpenZeppelin code they inherit. No audit has taken place
([project status](../../README.md#status)).

## Build settings and totals

| Item | Value |
| --- | --- |
| Language and compiler | Solidity 0.8.37, EVM `prague`, optimizer on (200 runs), `via_ir` off ([`foundry.toml`](../../foundry.toml)) |
| Dependencies | OpenZeppelin Contracts 5.7.0 and forge-std 1.17.0, as git submodules in `lib/` |
| Source lines | 14,268 non-blank, non-comment lines in 122 files under `src/` (budget: 17,000) |
| Deployed contracts | Every contract `script/DeployCore.sol` deploys: the permanent core, the sale contracts, the modules, the governance pair and the two Independent Stream deployers. The [runbook](../../script/README.md#how-a-deployment-is-built) gives the deploy order |
| Linked libraries | None: every library function is `internal` |
| Proxies and `delegatecall` | No file in `src/` declares a proxy or a `delegatecall`. `StreamAccessManager` inherits one `delegatecall` from OpenZeppelin `Multicall`, inside `AccessManager` ([ADR 0002](../adr/0002-access-manager-hardening.md)) |
| Contract size | Every contract is within EIP-170 and EIP-3860. A contract under `src/core/` keeps at least 3,000 bytes of EIP-170 margin ([`tools/size-margins.json`](../../tools/size-margins.json)), and every other contract at least 512 (`MIN_RUNTIME_MARGIN` in [`tools/check_budgets.py`](../../tools/check_budgets.py)) |

## Contracts in scope

nSLOC counts the non-blank lines left after removing comments, as
[`tools/check_budgets.py`](../../tools/check_budgets.py) does for the line budget. Sizes are
from `forge build --sizes` on the `default` profile. The margin is what remains under EIP-170.

### The permanent core

No deployed contract in this table is a proxy, so its code never changes. The network replaces
only modules and sale contracts, which the next two tables list
([ADR 0010](../adr/0010-plain-permanent-core.md)). The network's contracts are deployed once.
Each artist deploys a copy of the two Independent Stream templates. The table holds every
contract in the glossary's list of [permanent contracts](../glossary.md#permanent-contract),
with the abstract contracts they are built on.

| Contract | Source | nSLOC | Runtime (bytes) | Initcode (bytes) | EIP-170 margin |
| --- | --- | ---: | ---: | ---: | ---: |
| `Stream6529` (on `StreamBase`) | [`src/core/Stream6529.sol`](../../src/core/Stream6529.sol) | 46 | 15,069 | 16,920 | 9,507 |
| `StreamEditions6529` (on `EditionsBase`) | [`src/core/StreamEditions6529.sol`](../../src/core/StreamEditions6529.sol) | 44 | 13,838 | 15,570 | 10,738 |
| `StreamWorkFacts6529` | [`src/core/StreamWorkFacts6529.sol`](../../src/core/StreamWorkFacts6529.sol) | 164 | 9,551 | 9,756 | 15,025 |
| `StreamDirectory6529` | [`src/core/StreamDirectory6529.sol`](../../src/core/StreamDirectory6529.sol) | 47 | 3,405 | 4,137 | 21,171 |
| `StreamBase` (abstract) | [`src/core/StreamBase.sol`](../../src/core/StreamBase.sol) | 223 |  |  |  |
| `EditionsBase` (abstract) | [`src/core/EditionsBase.sol`](../../src/core/EditionsBase.sol) | 166 |  |  |  |
| `Modules`, `ModuleSlots` (abstract) | [`src/core/Modules.sol`](../../src/core/Modules.sol) | 94 |  |  |  |
| `IndependentStream6529` (each artist deploys a full copy) | [`src/independent/IndependentStream6529.sol`](../../src/independent/IndependentStream6529.sol) | 132 | 14,488 | 16,228 | 10,088 |
| `IndependentStreamEditions6529` (the pair's ERC-1155) | [`src/independent/IndependentStreamEditions6529.sol`](../../src/independent/IndependentStreamEditions6529.sol) | 51 | 11,414 | 12,608 | 13,162 |
| `IndependentStreamMembership` (abstract, both templates) | [`src/independent/IndependentStreamMembership.sol`](../../src/independent/IndependentStreamMembership.sol) | 47 |  |  |  |
| `SplitLedger` (deployed under the name `SplitFactory`) | [`src/economics/SplitLedger.sol`](../../src/economics/SplitLedger.sol) | 363 | 11,686 | 12,691 | 12,890 |
| `SplitVault` (the 66-byte split vault, held in the source as raw bytecode constants) | [`src/economics/SplitVault.sol`](../../src/economics/SplitVault.sol) | 8 |  |  |  |
| `RevenueEscrow` | [`src/economics/RevenueEscrow.sol`](../../src/economics/RevenueEscrow.sol) | 199 | 7,723 | 8,189 | 16,853 |
| `GovernedVault` (deployed twice: `FeeRecipientVault`, `MuseumVault`) | [`src/economics/GovernedVault.sol`](../../src/economics/GovernedVault.sol) | 114 | 5,237 | 5,785 | 19,339 |
| `ContentStore` | [`src/content/ContentStore.sol`](../../src/content/ContentStore.sol) | 455 | 12,017 | 12,045 | 12,559 |

### Sale contracts (minters)

| Contract | Source | nSLOC | Runtime (bytes) | Initcode (bytes) | EIP-170 margin |
| --- | --- | ---: | ---: | ---: | ---: |
| `EnglishAuction` | [`src/sales/EnglishAuction.sol`](../../src/sales/EnglishAuction.sol) | 621 | 22,488 | 24,768 | 2,088 |
| `UniformEditionAuction` | [`src/sales/UniformEditionAuction.sol`](../../src/sales/UniformEditionAuction.sol) | 927 | 23,571 | 28,046 | 1,005 |
| `UniformEditionAuctionLens` | [`src/sales/UniformEditionAuctionLens.sol`](../../src/sales/UniformEditionAuctionLens.sol) | 960 | 22,646 | 23,104 | 1,930 |
| `IndependentEditionAuction` | [`src/independent/IndependentEditionAuction.sol`](../../src/independent/IndependentEditionAuction.sol) | 86 | 23,973 | 27,925 | 603 |
| `IndependentEditionAuctionLens` | [`src/independent/IndependentEditionAuctionLens.sol`](../../src/independent/IndependentEditionAuctionLens.sol) | 123 | 24,030 | 24,347 | 546 |
| `SaleStarter` (stateless helper for the keeper) | [`src/sales/SaleStarter.sol`](../../src/sales/SaleStarter.sol) | 35 | 5,954 | 5,982 | 18,622 |

### Modules

A name in capitals after a contract is the [module slot](../glossary.md#module-slot) the
contract is installed in.

| Contract | Source | nSLOC | Runtime (bytes) | Initcode (bytes) | EIP-170 margin |
| --- | --- | ---: | ---: | ---: | ---: |
| `PackageRegistry` (the mint policy) | [`src/curation/PackageRegistry.sol`](../../src/curation/PackageRegistry.sol) | 565 | 20,653 | 22,364 | 3,923 |
| `Eip712CurationVerifier` | [`src/curation/Eip712CurationVerifier.sol`](../../src/curation/Eip712CurationVerifier.sol) | 117 | 5,835 | 6,526 | 18,741 |
| `StreamTerms` (TERMS) | [`src/terms/StreamTerms.sol`](../../src/terms/StreamTerms.sol) | 191 | 8,235 | 9,027 | 16,341 |
| `WorkRules` (RECORDS) | [`src/records/WorkRules.sol`](../../src/records/WorkRules.sol) | 392 | 16,080 | 17,024 | 8,496 |
| `WorkDelivery` | [`src/stream/WorkDelivery.sol`](../../src/stream/WorkDelivery.sol) | 253 | 10,172 | 10,541 | 14,404 |
| `Renderer` (RENDERER) | [`src/content/Renderer.sol`](../../src/content/Renderer.sol) | 724 | 24,059 | 24,374 | 517 |
| `Accounts` (ACCOUNTS) | [`src/identity/Accounts.sol`](../../src/identity/Accounts.sol) | 679 | 19,836 | 22,110 | 4,740 |
| `ConsolidationAdapter` | [`src/identity/ConsolidationAdapter.sol`](../../src/identity/ConsolidationAdapter.sol) | 52 | 1,335 | 1,646 | 23,241 |
| `IndependentStreamRegistry` (INDEPENDENT_STREAM) | [`src/independent/IndependentStreamRegistry.sol`](../../src/independent/IndependentStreamRegistry.sol) | 516 | 24,012 | 24,836 | 564 |
| `IndependentStreamDeployer` (one per template, ownerless) | [`src/independent/IndependentStreamDeployer.sol`](../../src/independent/IndependentStreamDeployer.sol) | 49 | 1,425 | 2,398 | 23,151 |
| `StatementLog` | [`src/records/StatementLog.sol`](../../src/records/StatementLog.sol) | 310 | 11,167 | 12,428 | 13,409 |
| `VrfEntropyModule` (optional) | [`src/entropy/VrfEntropyModule.sol`](../../src/entropy/VrfEntropyModule.sol) | 367 | 12,639 | 14,585 | 11,937 |
| `EconomicsResolver` | [`src/economics/EconomicsResolver.sol`](../../src/economics/EconomicsResolver.sol) | 197 | 8,352 | 11,452 | 16,224 |
| `AssetAllowlist` | [`src/economics/AssetAllowlist.sol`](../../src/economics/AssetAllowlist.sol) | 70 | 2,493 | 3,049 | 22,083 |
| `ClaimRouter` | [`src/economics/ClaimRouter.sol`](../../src/economics/ClaimRouter.sol) | 148 | 4,102 | 4,421 | 20,474 |
| `DependencyRegistry` | [`src/content/DependencyRegistry.sol`](../../src/content/DependencyRegistry.sol) | 66 | 2,988 | 3,433 | 21,588 |

### Governance

| Contract | Source | nSLOC | Runtime (bytes) | Initcode (bytes) | EIP-170 margin |
| --- | --- | ---: | ---: | ---: | ---: |
| `StreamAccessManager` | [`src/governance/StreamAccessManager.sol`](../../src/governance/StreamAccessManager.sol) | 100 | 12,506 | 14,049 | 12,070 |
| `GovernanceConfigurator` | [`src/governance/GovernanceConfigurator.sol`](../../src/governance/GovernanceConfigurator.sol) | 43 | 9,972 | 24,323 | 14,604 |

`StreamAccessManager` extends OpenZeppelin's `AccessManager`, whose code is part of what it
deploys. `GovernanceConfigurator`'s initcode includes the manager it deploys.

### Internal libraries

Each library is compiled into the contracts that import it. None is deployed or linked.

| Library | Source | nSLOC | Used by |
| --- | --- | ---: | --- |
| `AgedCredits` | [`src/libraries/AgedCredits.sol`](../../src/libraries/AgedCredits.sol) | 32 | `EnglishAuction`, `UniformEditionAuction` (the one credit rule of both auctions) |
| `JsonScan` | [`src/content/JsonScan.sol`](../../src/content/JsonScan.sol) | 444 | `Renderer` |
| `GovernanceConfig` | [`src/governance/GovernanceConfig.sol`](../../src/governance/GovernanceConfig.sol) | 220 | `GovernanceConfigurator` |
| `Utf8` | [`src/libraries/Utf8.sol`](../../src/libraries/Utf8.sol) | 152 | `Renderer`, `StatementLog` |
| `UniformClearing` | [`src/sales/UniformClearing.sol`](../../src/sales/UniformClearing.sol) | 149 | The edition auctions and their lenses |
| `TokenTransfer` | [`src/economics/TokenTransfer.sol`](../../src/economics/TokenTransfer.sol) | 100 | `GovernedVault`, `RevenueEscrow`, `RevenuePayment`, `SplitLedger`, `UniformEditionAuction` |
| `JsonEscape` | [`src/libraries/JsonEscape.sol`](../../src/libraries/JsonEscape.sol) | 129 | `Renderer` |
| `BoundedCall` | [`src/libraries/BoundedCall.sol`](../../src/libraries/BoundedCall.sol) | 202 | `ContentStore`, `Renderer`, `Eip712CurationVerifier`, `PackageRegistry`, `ClaimRouter`, `GovernedVault`, `RevenueEscrow`, `RevenuePayment`, `SplitLedger`, `TokenTransfer`, `VrfEntropyModule`, `GovernanceConfig`, `Accounts`, `ConsolidationAdapter`, `Dependency`, `ProtocolContracts`, `SignatureVerifier`, `StatementLog`, `EnglishAuction`, `UniformEditionAuctionLens` |
| `HtmlScript` | [`src/content/HtmlScript.sol`](../../src/content/HtmlScript.sol) | 84 | `Renderer` |
| `DataUri` | [`src/content/DataUri.sol`](../../src/content/DataUri.sol) | 82 | `Renderer` |
| `Base64Validator` | [`src/content/Base64Validator.sol`](../../src/content/Base64Validator.sol) | 78 | `ContentStore` |
| `SSTORE2` | [`src/libraries/SSTORE2.sol`](../../src/libraries/SSTORE2.sol) | 88 | `ContentStore`, `Renderer`, `IndependentStreamDeployer` |
| `Roles` | [`src/governance/Roles.sol`](../../src/governance/Roles.sol) | 53 | `Eip712CurationVerifier`, `GovernanceConfig`, `GovernanceConfigurator`, `StreamAccessManager` |
| `SignatureVerifier` | [`src/libraries/SignatureVerifier.sol`](../../src/libraries/SignatureVerifier.sol) | 49 | `Eip712CurationVerifier`, `PackageRegistry`, `SplitLedger`, `Accounts`, `IndependentStreamRegistry`, `StatementLog`, `WorkRules` |
| `Splits` | [`src/economics/Splits.sol`](../../src/economics/Splits.sol) | 54 | `PackageRegistry`, `ClaimRouter`, `EconomicsResolver`, `SplitLedger`, `IndependentEditionAuctionLens`, `IndependentStreamRegistry`, `SaleStarter`, `UniformEditionAuction`, `UniformEditionAuctionLens`, `StreamTerms` |
| `RevenuePayment` | [`src/economics/RevenuePayment.sol`](../../src/economics/RevenuePayment.sol) | 23 | The sale contracts |
| `Dependency` | [`src/libraries/Dependency.sol`](../../src/libraries/Dependency.sol) | 32 | `DependencyRegistry`, `PackageRegistry`, `ClaimRouter`, `EconomicsResolver`, `RevenueEscrow`, `SplitLedger`, `VrfEntropyModule`, `Accounts`, `ConsolidationAdapter`, `StatementLog`, `EnglishAuction`, `UniformEditionAuction` |
| `SpdxId` | [`src/stream/SpdxId.sol`](../../src/stream/SpdxId.sol) | 26 | `PackageRegistry`, `IndependentStreamRegistry`, `StreamWorkFacts6529` |
| `ProtocolContracts` | [`src/libraries/ProtocolContracts.sol`](../../src/libraries/ProtocolContracts.sol) | 26 | `Accounts`, `EconomicsResolver` |
| `BoundedParameter` | [`src/governance/BoundedParameter.sol`](../../src/governance/BoundedParameter.sol) | 22 | `VrfEntropyModule` |
| `DelegatedEOA` | [`src/libraries/DelegatedEOA.sol`](../../src/libraries/DelegatedEOA.sol) | 21 | `Dependency`, `SignatureVerifier` |
| `EditionRules` | [`src/editions/EditionRules.sol`](../../src/editions/EditionRules.sol) | 8 | `PackageRegistry` |
| `Installable` | [`src/core/Installable.sol`](../../src/core/Installable.sol) | 7 | `Stream6529`, `StreamEditions6529`, `StreamWorkFacts6529`, `IndependentStream6529` |

### Interfaces and shared types

[`src/interfaces/`](../../src/interfaces/), with its `core/` and `types/` folders, and
[`src/economics/interfaces/`](../../src/economics/interfaces/) hold 2,400 nSLOC. The Chainlink
interfaces are in `src/entropy/`. The frozen interfaces of the permanent core are in
`src/interfaces/core/`. Every interface and type file counts toward the line budget and is in
scope: an error in a
typehash or a bound is an error in every contract that uses it.

## Inherited OpenZeppelin code

These OpenZeppelin 5.7.0 contracts are compiled into in-scope contracts. Their upstream audits
are outside this scope, but their use (overrides, hooks, assumptions) is in scope.

| OpenZeppelin contract | Inherited by |
| --- | --- |
| `AccessManager` (with `Multicall`) | `StreamAccessManager` |
| `AccessManaged` | Every governed contract |
| `ERC721` | `Stream6529`, `IndependentStream6529` (through `StreamBase`) |
| `ERC1155` | `StreamEditions6529`, `IndependentStreamEditions6529` (through `EditionsBase`) |
| `EIP712` | `PackageRegistry`, `Eip712CurationVerifier`, `Accounts`, `StatementLog`, `WorkRules`, `SplitLedger` |
| `ReentrancyGuardTransient` | `EnglishAuction`, `RevenueEscrow`, `UniformEditionAuction` (the split ledger keeps a transient lock of its own for each split vault) |
| `ERC165`, `ERC165Checker`, `MerkleProof`, `ECDSA`, `Math`, `SafeCast`, `Base64`, `Strings`, `Create2` | Utilities across modules |

## Out of scope

- `lib/`: OpenZeppelin Contracts and forge-std themselves.
- `test/`: tests, mocks and harnesses. None is deployed. They are the evidence for the
  in-scope code, so a reviewer reads them beside it.
- `script/`: the deploy library and the deploy and read-back scripts. None is deployed. A
  review of the deployment path includes two of them.
  [`DeployGuards.sol`](../../script/DeployGuards.sol) reverts a deployment unless four
  conditions hold:

  1. the network address is a bare canonical Safe;
  2. the genesis file sets no brake;
  3. the role holders the genesis file names hold operational roles only;
  4. the governance policy of the genesis file is the committed one.

  [Trust assumptions](trust-assumptions.md#the-network-safe-and-the-brake) defines the network
  and the brake.
  [`VerifyCore.sol`](../../script/VerifyCore.sol) reads the deployment back.
  [SECURITY.md](../../SECURITY.md) accepts vulnerability reports against the scripts.
- `tools/`, `keeper/`, `examples/`: off-chain Python, the reference keeper and integrator
  examples.
- External contracts: the 6529 delegation contract, the Chainlink VRF coordinator and
  wrapper, and Safe wallets. The protocol's assumptions about each are in
  [Trust assumptions](trust-assumptions.md).
- Off-chain systems: 6529 waves and TDH votes, the curation signer's tooling, the storage
  health monitor, 6529.io and keepers. Their obligations are listed as trust assumptions.

## How the figures are measured

```bash
forge build --sizes                                        # runtime and initcode sizes
python tools/check_budgets.py --profile default            # total lines, libraries, delegatecall, sizes
python tools/check_docs_facts.py --artifacts out --update  # rewrite the nSLOC and size figures
```

CI checks the nSLOC and bytecode figures against the code with
[`tools/check_docs_facts.py`](../../tools/check_docs_facts.py). After a source change, you run
the third command to rewrite them.

Per-file nSLOC uses `strip_solidity` and `count_code_lines` from `tools/check_budgets.py`.
Sizes are the lengths of the compiled `bytecode` and `deployedBytecode`. CI fails a change that
does any of these:

- takes a contract over the EIP-170 runtime limit of 24,576 bytes or the EIP-3860 initcode
  limit of 49,152 bytes;
- leaves a contract under `src/core/` with less than 3,000 bytes of margin, unless
  [`tools/size-margins.json`](../../tools/size-margins.json) exempts it;
- leaves any other contract declared in `src/` with less than 512 bytes, unless that file
  exempts it;
- takes an exempt contract below the margin that the file records for it.

The file exempts no contract today.
