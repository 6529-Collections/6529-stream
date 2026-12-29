# 6529 Stream

[![CI](https://github.com/6529-Collections/6529-stream/actions/workflows/ci.yml/badge.svg)](https://github.com/6529-Collections/6529-stream/actions/workflows/ci.yml)

6529 Stream is the 6529 network's protocol for 1/1s (ERC-721) and 1/x editions (ERC-1155) on Ethereum, and the family of contracts that runs it. It has four kinds of token contract:

| Contract | Standard | What it holds |
| --- | --- | --- |
| 6529 Stream | One shared ERC-721 | Curated 1/1s |
| 6529 Stream Editions | One shared ERC-1155 | Editions, each anchored by a Stream work, its master |
| 6529 Independent Stream | a creator's own ERC-721 | That creator's 1/1s |
| 6529 Independent Stream Editions | a creator's own ERC-1155 | That creator's editions |

**Unreleased source note.** The signed per-work primary share and Creator metadata labels require updated replaceable modules; published `v1.0.0-rc.5` and Sepolia r13 retain historical behavior, and r13 does not accept the tagged SDK envelope. See [Primary network share](docs/integrators/primary-network-share.md) for the interface and migration boundary.


Together with The Memes (1/x, ERC-1155), 6529 Gradient (1/1, a completed collection) and NextGen (1/1/x, generative), they make up the complete set of 6529 NFT contracts.

## Why it exists

The Memes mint 156 cards a year. That is too few to record everything a network of this size needs: creative, scientific, governance and fundraising work. 6529 Stream opens the network's contracts to far more of it. The TDH rule below is a low bar. It is there to keep out what is plainly harmful, not to pick winners. It lets a part of the network collect and fund work that would not win a Meme card vote.

## How it is used

Stream is built to be used inside the 6529 network and outside it. The shares and the royalty rate below are the settings at launch.

| | 6529 Stream and Editions | 6529 Independent Stream | Self-deployed |
| --- | --- | --- | --- |
| Where | Inside the network | Inside the network | Outside the network |
| Contracts | The two shared contracts | a creator's own pair, deployed from the network's approved code and listed in the network's directory | A separate copy of the whole system, which anyone can deploy under the Apache 2.0 license |
| Approval | The network approves each work: a Main Stage submission that meets the TDH rule below. Every party named in the work signs | None to join: any creator deploys and lists a pair. The creator approves each work, and each collaborator consents. The network can delist a contract or a creator, which stops new work and ends running sales and nothing else | None |
| Primary sale | 75% to the work's payees, 25% to the network at launch; explicit work share: 25% to 100% to the network | 90% to the work's payees, 10% to the network at listing; explicit work share: 10% to 100% to the network | Set by whoever deploys it. Nothing goes to the 6529 network |
| Secondary royalty | 6.529%, split 75/25 | Set by the creator for each work, split under its existing terms | Set by whoever deploys it |
| Earns TDH | Yes, as set out below | No | No |

**The TDH rule.** A Main Stage submission that is not picked as a Meme card can still become eligible for 6529 Stream. Its vote must hold at least 10% of the median winning Main Stage vote of the last 30 days, for 24 hours, and never less than 3,000,000 TDH. The network can change these values by TDH vote. This is a network rule and no contract enforces it: on-chain, a curation signer attests each approval ([curation](docs/spec/curation.md)).

**TDH earned.** Each week, 20% of the TDH rate of that week's Meme cards goes to the 6529 Stream, 6529 Stream Editions and NextGen tokens minted that week, as one pool. A token's part is the ETH the network received from its sale, divided by the ETH the network received from all of that week's sales in the pool. This too is a network rule, and no contract in this repository computes TDH.

In every case the token code is the same, and nobody can move, freeze or burn a token a collector holds.

## What the contracts do

A typical ERC-721 or ERC-1155 contract records who owns a token and points at a metadata URL. It leaves the rest to an owner key, a server and a marketplace: the sale, the split of the money, the files, the license and who the creator is. These contracts do that work on-chain.

| | A typical ERC-721 or ERC-1155 contract | 6529 Stream |
| --- | --- | --- |
| Minting | The owner or a signer mints | A 6529 Stream work mints only with the network's approval, every named party's signature and the lead creator's signed move. It is minted straight into its auction |
| First sale | A fixed-price mint, or a marketplace's auction that an operator runs | An English auction that anyone can start and settle. No payee and no recipient can block settlement |
| Editions | A preset supply at a preset price | A uniform-price auction beside the 1/1. The bids set the price and the number of copies, and the supply is sealed at the count sold |
| Proceeds | Sent to the owner, or to a splitter the owner controls | A split vault whose payees and shares nobody can change, run by a ledger with no owner |
| Royalties | One receiver, which the owner can change at any time | ERC-2981 answered from the token's own storage. The receiver is a split vault, so each payment divides on-chain. A rate change needs every party's signature |
| Metadata | A base URI for a server or an IPFS folder, which the owner can change | `tokenURI` is built on-chain from a validated record. The media list is fixed at mint, and the record freezes when the work is finalized |
| Media | Wherever the owner hosts it | Files are named by hash. Their off-chain locations are Arweave or IPFS addresses, not server URLs. Anyone can pay to put a work fully on-chain after mint |
| License | A line on a website | A field of the work that names its text by file hash. The text must be fully on-chain before the work is finalized. A CC0 work can never leave CC0 |
| Museum record | A name, an image and a few traits | The record has a museum label's fields. A statement log takes exhibitions, conservation notes, fixity checks and accession records. Schemas cover a catalogue raisonné, citations, custody of a physical twin and a conservation floor |
| The creator | One address | An account with a fixed ID. Its consolidated wallets act for it, and a lost key has a recovery path |
| When something fails | A refusing contract can block a sale, and a missing server blanks a token | A refused payment becomes a credit and a refused delivery waits for a claim. A call that runs short of gas reverts and is not taken for a refusal |
| A held token | Sometimes a pause or an operator filter | Transfers call no module. Once a token's first sale has an outcome, no role can move, freeze or burn it |
| Upgrades | A proxy that an admin can upgrade, or fixed code that cannot adapt | Token code with no proxy. Rules that change sit in module slots. A new module is announced on-chain and waits before anyone installs it |
| Admin | One owner key that does everything at once | One network address. Each of its powers has a delay class: none, 24 hours, 3 days or 7 days. A successor takes over only by accepting |

[Features](docs/features.md) lists everything the contracts do, area by area, and ends with the limits to know first. The code is not audited yet ([status](#status)).

## How it works

A creator's own pair is built from the same code as the shared pair. Sales are in ETH. A 1/1 sells in an English auction and an edition in a uniform-price auction. Anyone may start an approved work's sale, and anyone may settle it. Proceeds collect in a split vault whose payee list never changes, and a release pays a payee's share out of it. Anyone may release a fixed payee's share to that payee's account. A creator's share is released only by the creator's current payout address, or by anyone who submits a release that address signed. A share left unclaimed can go to the network after a wait the network sets, 180 days at launch.

The **permanent** contracts are deployed once and never replaced. They hold who owns which token and the collection's address, the facts of each finished work, money already owed, and the network's settings for its waiting periods. The rules of a sale, the fee shares, identity and who may edit a record live in **replaceable modules**. The permanent contracts enforce the limits on what a module may do, and how modules are added and removed. The network is one address, a 2-of-n Safe today. It adds a module after a waiting period and removes one at once. The waiting period is the network's own setting, 7 days at launch.

## Status

| Item | State |
| --- | --- |
| Maturity | **Pre-audit.** AI agents have reviewed the code and no external auditor has. Do not use this code to hold value. |
| Release | [`v1.0.0-rc.5`](docs/releases/v1.0.0-rc.5.md), 15 December 2026. Its contracts and its deploy and verify scripts are the code deployed as Sepolia instance r13 (`83b9ac91`). |
| Mainnet | Not deployed. |
| Testnet | Eight [Sepolia instances](#sepolia-instances) of the [plain permanent core](docs/adr/0010-plain-permanent-core.md), with throwaway signers. The current one, r13, is open to any wallet. |
| Tests | The [validation record](docs/testing/validation-2026-11-28-freeze-candidate.md) reports one run of every test layer. [What is not tested](docs/testing/README.md#what-is-not-tested) lists the gaps. |
| Known limits | [Known limitations](docs/audit/known-limitations.md) |

`v1.0.0-rc.4` is the code of Sepolia r12. `v1.0.0-rc.3` holds the plain permanent core under the protocol's earlier name. The two release candidates before it, `v1.0.0-rc.1` and `v1.0.0-rc.2`, hold the code from before the plain permanent core.

The protocol was named "6529 Works" until 28 November 2026. Records made before the rename keep the earlier name: the deployment records, the validation records, the release notes, the earlier changelog entries and the architecture decision records (ADRs). The Sepolia deployments made before the rename, r1 to r9, keep it in their contracts.

## Quickstart

You need [Foundry](https://book.getfoundry.sh/) v1.7.1 and Python 3.10 or later. CI runs the Python tools on 3.12.13, and no other version is tested. The tools use the standard library only.

```bash
git clone --recurse-submodules https://github.com/6529-Collections/6529-stream.git
cd 6529-stream
forge build
forge test --no-match-test "^invariant"
```

The second `forge` command runs every unit, fuzz, integration, replay and example test and names each one that fails. It skips the stateful invariant campaigns. The [quickstart](docs/quickstart.md) has you run the CI checks and then a script that sells two works on a local node.

## Sepolia instances

Each instance is a separate deployment of the whole system, from `main` at the commit shown.

| Instance | Deployed | Commit | What it is |
| --- | --- | --- | --- |
| [r13](deployments/11155111/README.md#sepolia-r13-15-december-2026-current-instance-with-an-open-gate) | 2026-12-15 | `83b9ac91` | The current instance and the code of `v1.0.0-rc.5`, with an open gate. It uses every launch default, so a 1/1 auction runs 24 hours and an edition auction has no breadth margin |
| [r12](deployments/11155111/README.md#sepolia-r12-10-december-2026-earlier-instance-with-an-open-gate) | 2026-12-10 | `75eb6977` | The code of `v1.0.0-rc.4`, with an open gate. Its edition auctions have a breadth margin of 10% |
| [r11](deployments/11155111/README.md#sepolia-r11-6-december-2026-earlier-instance-with-an-open-gate) | 2026-12-06 | `aa6fa59b` | The same design at an earlier commit, with an open gate and the same launch defaults |
| [r10](deployments/11155111/README.md#sepolia-r10-28-november-2026-earlier-instance-with-an-open-gate) | 2026-11-28 | `c6d49658` | The first instance under the name 6529 Stream, with an open gate. Its 1/1 auction runs 1 hour |
| [r9](deployments/11155111/README.md#sepolia-r9-28-november-2026-earlier-instance-with-an-open-gate) | 2026-11-28 | `355a7a71` | Deployed earlier that day under the earlier name, with an open gate |
| [r8](deployments/11155111/README.md#sepolia-r8-23-november-2026-earlier-instance) | 2026-11-23 | `961bc956` | The code of `v1.0.0-rc.3`, with that commit's module fixes. Its governance is as the genesis configuration installed it |
| [r7](deployments/11155111/README.md#sepolia-r7-23-november-2026-clean-reference-instance) | 2026-11-23 | `5de6abaa` | The reference instance without those fixes. Its governance is also as the genesis configuration installed it |
| [r6](deployments/11155111/README.md#sepolia-r6-23-november-2026-module-swap-test-instance) | 2026-11-23 | `2aac8579` | Kept for a module-swap test, with a renderer announced for the `RENDERER` slot of `Stream6529` |

The [open gate](script/sepolia/open-gate.md) is a test-only contract that removes the curation step, so any wallet can use r9 to r13. The gate refuses every chain but Sepolia and a local development chain, and must never be deployed on mainnet. The five Sepolia deployments before r6 ran the code from before the plain permanent core.

## Documentation

| You want to | Start with |
| --- | --- |
| Understand the system | [Overview](docs/overview.md), then [architecture](docs/architecture.md) and the [specification](docs/spec/README.md) |
| Integrate a marketplace, wallet or indexer | The [integrator guide](docs/integrators/README.md), [`abi/`](abi/), [`examples/`](examples/README.md) and the reference [`keeper/`](keeper/README.md) |
| Review or audit | The [auditor pack](docs/audit/README.md) |
| Deploy | The [deploy runbook](script/README.md) and the [genesis configuration](config/README.md) |
| Contribute | [CONTRIBUTING.md](CONTRIBUTING.md); automated agents read [AGENTS.md](AGENTS.md) |
| Know why a decision was made | The [ADRs](docs/adr/README.md), starting with the one on [a plain permanent core](docs/adr/0010-plain-permanent-core.md) |
| Look up a term | The [glossary](docs/glossary.md) |

## Repository layout

```
src/core/    the two tokens, the work record, the directory, and Modules
src/         the modules, the permanent money and content contracts, shared libraries
test/        unit, fuzz, invariant, integration, fork, symbolic and log-replay tests
script/      the deploy library, deploy and verify scripts, Sepolia tools
config/      the genesis policy and the Sepolia instances' inputs
deployments/ deployment records and measured flows, per chain
tools/       standard-library Python: CI gates and generators
docs/        overview, specification, auditor pack, integrator guide, glossary, ADRs
lib/         OpenZeppelin Contracts 5.7.0 and forge-std 1.17.0
```

The four permanent contracts in `src/core/` are `Stream6529`, `StreamEditions6529`, `StreamWorkFacts6529` and `StreamDirectory6529`. The other permanent contracts are `SplitLedger` and its split vaults, `RevenueEscrow` and the two governed vaults in `src/economics/`, `ContentStore` in `src/content/`, and each creator's Independent Stream tokens, whose code is in `src/independent/`. The [glossary](docs/glossary.md#permanent-contract) has the full list.

## Security

Report a vulnerability through [GitHub private vulnerability reporting](https://github.com/6529-Collections/6529-stream/security/advisories/new), never in a public issue, and never include keys or secrets. [SECURITY.md](SECURITY.md) has the policy and the scope.

## License

The code is licensed under the Apache License, Version 2.0 ([LICENSE](LICENSE), [NOTICE](NOTICE)). The libraries under `lib/` keep their own licenses. Works minted on 6529 Stream and 6529 Stream Editions default to CC0, as the decision record on the v1 scope sets out under [works, content and storage](docs/adr/0001-v1-scope.md#8-works-content-and-storage).
