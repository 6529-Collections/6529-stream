# 6529 Stream

[![CI](https://github.com/6529-Collections/6529-stream/actions/workflows/ci.yml/badge.svg)](https://github.com/6529-Collections/6529-stream/actions/workflows/ci.yml)

6529 Stream is the 6529 network's art protocol on Ethereum and the family of contracts that
runs it. It has four token contracts:

| Contract | Standard | What it holds |
| --- | --- | --- |
| 6529 Stream | One shared ERC-721 | Curated 1/1 artworks |
| 6529 Stream Editions | One shared ERC-1155 | Editions, each anchored by a Stream work |
| 6529 Independent Stream and 6529 Independent Stream Editions | An artist's own ERC-721 and ERC-1155 | That artist's 1/1s and editions, built from the same code |

Sales are in ETH. A 1/1 sells in an English auction and an edition in a uniform-price auction,
and anyone may start a sale and settle it. Money moves by pull: proceeds collect in a split
vault whose payee list never changes, and each payee's share is released from it. A share left
unclaimed can go to the network after a wait the network sets, 180 days at launch.

A small set of **permanent** contracts is deployed once and never replaced. They hold who owns
which token and the collection's address, the facts of each finished work, money already owed,
and the network's settings for its waiting periods. Every rule lives in a **replaceable
module**. The network is one address, today a Safe that needs at least two of its owners to
sign. It adds a module after a waiting period and removes one at once. The waiting period is
the network's own setting, 7 days at launch. The [three-page overview](docs/overview.md)
explains the design, and the decision record
[ADR 0010, a plain permanent core](docs/adr/0010-plain-permanent-core.md), gives its reasons.

> **Status:** pre-audit, on Sepolia only. Do not use this code to custody value.

## Status

| | |
| --- | --- |
| Maturity | **Pre-audit.** AI agents have reviewed the code. No external audit has taken place. |
| Release | [`v1.0.0-rc.3`](docs/releases/v1.0.0-rc.3.md), 23 November 2026. Its contracts and its deploy and verify scripts are the code that Sepolia instance r8 runs (`961bc956`). |
| Mainnet | Not deployed. |
| Testnet | Five [Sepolia instances](#sepolia-instances), with throwaway signers. The current one, r10, is open to any wallet. |
| Tests | The [validation record](docs/testing/validation-2026-11-28-freeze-candidate.md) reports one run of every test layer. [What is not tested](docs/testing/README.md#what-is-not-tested) lists the gaps. |
| Known limits | [Known limitations](docs/audit/known-limitations.md) |

The two earlier release candidates, `v1.0.0-rc.1` and `v1.0.0-rc.2`, hold the code from before
the plain permanent core.

The protocol was named "6529 Works" until 28 November 2026. Records dated before that day keep
the earlier name: the deployment records, the validation records, the release notes, the
earlier changelog entries and the ADRs. The Sepolia instances deployed before that day keep it
in their contracts.

## Quickstart

You need [Foundry](https://book.getfoundry.sh/) v1.7.1 and Python 3.12 or later. The Python
tools use the standard library only.

```bash
git clone --recurse-submodules https://github.com/6529-Collections/6529-stream.git
cd 6529-stream
forge build
forge test --no-match-test "^invariant"
```

The second `forge` command runs every test except the stateful invariant campaigns. The
[quickstart](docs/quickstart.md) explains each step, runs the CI checks and sells one work on a
local node.

## Sepolia instances

Each instance is a separate deployment of the whole system, from `main` at the commit shown.

| Instance | Deployed | Commit | What it is |
| --- | --- | --- | --- |
| [r10](deployments/11155111/README.md#sepolia-r10-28-november-2026-current-instance-with-an-open-gate) | 2026-11-28 | `c6d49658` | The current instance, the first under the name 6529 Stream, with an open gate |
| [r9](deployments/11155111/README.md#sepolia-r9-28-november-2026-earlier-instance-with-an-open-gate) | 2026-11-28 | `355a7a71` | Deployed earlier that day under the earlier name, with an open gate |
| [r8](deployments/11155111/README.md#sepolia-r8-23-november-2026-earlier-instance) | 2026-11-23 | `961bc956` | The code of `v1.0.0-rc.3`, with that commit's module fixes. Its governance is as the genesis configuration installed it |
| [r7](deployments/11155111/README.md#sepolia-r7-23-november-2026-clean-reference-instance) | 2026-11-23 | `5de6abaa` | The reference instance without those fixes. Its governance is also as the genesis configuration installed it |
| [r6](deployments/11155111/README.md#sepolia-r6-23-november-2026-module-swap-test-instance) | 2026-11-23 | `2aac8579` | Kept with a renderer proposal pending, for a module-swap test |

The [open gate](script/sepolia/open-gate.md) is a test-only contract that removes the curation
step, so any wallet can use r10 and r9. It is never deployed on mainnet. The five Sepolia
deployments before r6 ran the code from before the plain permanent core.

## Where to go next

| You want to | Start with |
| --- | --- |
| Understand the system | [Overview](docs/overview.md), then [architecture](docs/architecture.md) and the [specification](docs/spec/README.md) |
| Integrate a marketplace, wallet or indexer | The [integrator guide](docs/integrators/README.md), [`abi/`](abi/), [`examples/`](examples/README.md) and the reference [`keeper/`](keeper/README.md) |
| Review or audit | The [auditor pack](docs/audit/README.md) |
| Deploy | The [deploy runbook](script/README.md) and the [genesis configuration](config/README.md) |
| Contribute | [CONTRIBUTING.md](CONTRIBUTING.md); automated agents read [AGENTS.md](AGENTS.md) |
| Know why a decision was made | The [architecture decision records](docs/adr/README.md) (ADRs) |
| Look up a term | The [glossary](docs/glossary.md) |

## Repository layout

```
src/core/    the four permanent token and record contracts, and Modules
src/         the modules, the permanent money and content contracts, shared libraries
test/        unit, fuzz, invariant, integration, fork, symbolic and log-replay tests
script/      the deploy library, deploy and verify scripts, Sepolia tools
config/      the genesis policy and the Sepolia instances' copies
deployments/ deployment records and measured flows, per chain
tools/       standard-library Python: CI gates and generators
docs/        overview, specification, auditor pack, integrator guide, glossary, ADRs
lib/         OpenZeppelin Contracts 5.7.0 and forge-std 1.17.0
```

The four contracts in `src/core/` are `Stream6529`, `StreamEditions6529`, `StreamWorkFacts6529`
and `StreamDirectory6529`. The other permanent contracts are `SplitLedger` and its vaults and
`RevenueEscrow` in `src/economics/`, and `ContentStore` in `src/content/`.

## Security

Report a vulnerability through
[GitHub private vulnerability reporting](https://github.com/6529-Collections/6529-stream/security/advisories/new),
never in a public issue, and never include keys or secrets. [SECURITY.md](SECURITY.md) has the
policy and the scope.

## License

The code is licensed under the Apache License, Version 2.0 ([LICENSE](LICENSE),
[NOTICE](NOTICE)). The libraries under `lib/` keep their own licenses. Artworks minted on
6529 Stream and 6529 Stream Editions default to CC0, as the decision record on the v1 scope
sets out under [works, content and storage](docs/adr/0001-v1-scope.md#8-works-content-and-storage).
