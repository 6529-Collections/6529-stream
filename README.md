# 6529 Stream

[![CI](https://github.com/6529-Collections/6529-stream/actions/workflows/ci.yml/badge.svg)](https://github.com/6529-Collections/6529-stream/actions/workflows/ci.yml)

6529 Stream is the 6529 network's protocol for 1/1s (ERC-721) and 1/x editions (ERC-1155) on
Ethereum, and the family of contracts that runs it. It has four kinds of token contract:

| Contract | Standard | What it holds |
| --- | --- | --- |
| 6529 Stream | One shared ERC-721 | Curated 1/1s |
| 6529 Stream Editions | One shared ERC-1155 | Editions, each anchored by a Stream work, its master |
| 6529 Independent Stream | An artist's own ERC-721 | That artist's 1/1s |
| 6529 Independent Stream Editions | An artist's own ERC-1155 | That artist's editions |

Together with The Memes (1/x, ERC-1155), 6529 Gradient (1/1, a completed collection) and
NextGen (1/1/x, generative), they make up the complete set of 6529 NFT contracts.

## Why it exists

The Memes mint 156 cards a year. That is too few to record everything a network of this size
needs: artistic, scientific, governance and fundraising work. 6529 Stream opens the network's
contracts to far more of it. The TDH rule below is a low bar. It is there to keep out what is
plainly harmful, not to pick winners. It lets a part of the network collect and fund work that
would not win a Meme card vote.

## How it is used

Stream is built to be used inside the 6529 network and outside it. The shares and the royalty
rate below are the settings at launch.

| | 6529 Stream and Editions | 6529 Independent Stream | Self-deployed |
| --- | --- | --- | --- |
| Where | Inside the network | Inside the network | Outside the network |
| Contracts | The two shared contracts | An artist's own pair, deployed from the network's approved code and listed in the network's directory | A separate copy of the whole system, which anyone can deploy under the Apache 2.0 license |
| Approval | The network approves each work: a Main Stage submission that meets the TDH rule below. Every party named in the work signs | None to join: any artist deploys and lists a pair. The artist approves each work, and each collaborator consents. The network can delist a contract or an artist, which stops new works only | None |
| Primary sale | 75% to the work's payees, 25% to the network | 90% to the work's payees, 10% to the network. The share is fixed at listing and only ever lowered | Set by whoever deploys it. Nothing goes to the 6529 network |
| Royalty | 6.529%, split 75/25 | Set by the artist for each work, split 90/10 | Set by whoever deploys it |
| Earns TDH | Yes, as set out below | No | No |

**The TDH rule.** A Main Stage submission that is not picked as a Meme card can still become
eligible for 6529 Stream. Its vote must hold at least 10% of the median winning Main Stage
vote of the last 30 days, for 24 hours, and never less than 3,000,000 TDH. The network can
change these values by TDH vote. This is a network rule and no contract enforces it: on-chain,
a curation signer attests each approval ([curation](docs/spec/curation.md)).

**TDH earned.** Each week, 20% of the TDH rate of that week's Meme cards goes to the 6529
Stream, 6529 Stream Editions and NextGen tokens minted that week, as one pool. A token's part
is the ETH the network received from its sale, divided by the ETH the network received from
all of that week's sales in the pool. This too is a network rule, and no contract in this
repository computes TDH.

In every case the token code is the same, and nobody can move, freeze or burn a token a
collector holds.

## What is new here

Many NFT contracts depend on an owner key, an upgradeable proxy or a metadata server that their
deployer controls. These contracts are built so that what a collector and an artist rely on is
kept by code that nobody can change, the network included. They are not audited yet
([status](#status)). Each row says what the code is built to do and where to check it.

| | What the contracts do | Where to check |
| --- | --- | --- |
| Permanent, with no proxy | The contracts that hold tokens, records and money are deployed once and have no upgrade path. Rules that can change live in replaceable modules, and the permanent code limits what a module can do | [ADR 0010](docs/adr/0010-plain-permanent-core.md), [architecture](docs/architecture.md) |
| The token is the collector's | Once a collector holds a token, nobody can move, freeze or burn it: not the network, and not a module. A transfer depends on no module | [`src/core/`](src/core/README.md) |
| Nobody is named without consent | Every party named in a work signs before the work can mint | [Curation](docs/spec/curation.md) |
| Minted into its sale | A work is minted straight into its auction, so its first sale and that sale's split cannot be skipped. Anyone can start an approved sale and anyone can settle it: no operator key keeps sales moving | [Stream and auctions](docs/spec/stream-and-auctions.md) |
| Shares that cannot be redirected | Proceeds and royalties go to a split vault whose payee list never changes. A release pays each payee its share, and a payment that its recipient refuses waits in an escrow for its owner | [Economics and payouts](docs/spec/economics-and-payouts.md) |
| Editions at one price | An edition sells beside its 1/1 in a uniform-price auction. Every winner pays the same clearing price, and the supply is sealed at the count sold | [Editions and sales](docs/spec/editions-and-sales.md) |
| Files that last | Files are addressed by hash and stored on Arweave and IPFS, and anyone can put them on-chain. `tokenURI` is built on-chain from the work's recorded facts | [Works and storage](docs/spec/works-and-storage.md), [rendering](docs/spec/rendering-and-tokenuri.md) |
| A record that becomes final | Finalizing freezes the description and pins the renderer that draws it. A CC0 license can never be taken back | [Works and storage](docs/spec/works-and-storage.md) |
| The same code for an artist's own contracts | An Independent Stream pair is a full copy of the shared token code, with no proxy, deployed by a contract nobody owns. The network can delist it and can never touch a token a collector holds | [Independent Stream](docs/spec/independent-stream.md) |
| Open about its limits | The roles and their delays, the known limitations and the list of what is not tested are published. The current Sepolia instance is read back against its configuration and verified on Sourcify | [Auditor pack](docs/audit/README.md), [known limitations](docs/audit/known-limitations.md), [what is not tested](docs/testing/README.md#what-is-not-tested) |

## How it works

An artist's own pair is built from the same code as the shared pair. Sales are in ETH. A 1/1
sells in an English auction and an edition in a uniform-price auction. Anyone may start an
approved work's sale, and anyone may settle it. Proceeds collect in a split vault whose payee
list never changes, and a release pays a payee's share out of it. Anyone may release a fixed
payee's share to that payee's account. An artist's share is released only by the artist's
current payout address, or by anyone who submits a release that address signed. A share left
unclaimed can go to the network after a wait the network sets, 180 days at launch.

The **permanent** contracts are deployed once and never replaced. They hold who owns which
token and the collection's address, the facts of each finished work, money already owed, and
the network's settings for its waiting periods. The rules of a sale, the fee shares, identity
and who may edit a record live in **replaceable modules**. The permanent contracts enforce the
limits on what a module may do, and how modules are added and removed. The network is one
address, a 2-of-n Safe today. It adds a module after a waiting period and removes one at once. The waiting
period is the network's own setting, 7 days at launch.

## Status

| Item | State |
| --- | --- |
| Maturity | **Pre-audit.** AI agents have reviewed the code and no external auditor has. Do not use this code to hold value. |
| Release | [`v1.0.0-rc.3`](docs/releases/v1.0.0-rc.3.md), 23 November 2026. Its contracts and its deploy and verify scripts are the code deployed as Sepolia instance r8 (`961bc956`). |
| Mainnet | Not deployed. |
| Testnet | Six [Sepolia instances](#sepolia-instances) of the [plain permanent core](docs/adr/0010-plain-permanent-core.md), with throwaway signers. The current one, r11, is open to any wallet. |
| Tests | The [validation record](docs/testing/validation-2026-11-28-freeze-candidate.md) reports one run of every test layer. [What is not tested](docs/testing/README.md#what-is-not-tested) lists the gaps. |
| Known limits | [Known limitations](docs/audit/known-limitations.md) |

The two earlier release candidates, `v1.0.0-rc.1` and `v1.0.0-rc.2`, hold the code from before
the plain permanent core.

The protocol was named "6529 Works" until 28 November 2026. Records made before the rename keep
the earlier name: the deployment records, the validation records, the release notes, the
earlier changelog entries and the architecture decision records (ADRs). The Sepolia
deployments made before the rename, r1 to r9, keep it in their contracts.

## Quickstart

You need [Foundry](https://book.getfoundry.sh/) v1.7.1 and Python 3.10 or later. CI runs the
Python tools on 3.12.13, and no other version is tested. The tools use the standard library
only.

```bash
git clone --recurse-submodules https://github.com/6529-Collections/6529-stream.git
cd 6529-stream
forge build
forge test --no-match-test "^invariant"
```

The second `forge` command runs every unit, fuzz, integration, replay and example test and
names each one that fails. It skips the stateful invariant campaigns. The
[quickstart](docs/quickstart.md) has you run the CI checks and then a script that sells two
works on a local node.

## Sepolia instances

Each instance is a separate deployment of the whole system, from `main` at the commit shown.

| Instance | Deployed | Commit | What it is |
| --- | --- | --- | --- |
| [r11](deployments/11155111/README.md#sepolia-r11-6-december-2026-current-instance-with-an-open-gate) | 2026-12-06 | `aa6fa59b` | The current instance, with an open gate. It uses every launch default, so a 1/1 auction runs 24 hours |
| [r10](deployments/11155111/README.md#sepolia-r10-28-november-2026-earlier-instance-with-an-open-gate) | 2026-11-28 | `c6d49658` | The first instance under the name 6529 Stream, with an open gate. Its 1/1 auction runs 1 hour |
| [r9](deployments/11155111/README.md#sepolia-r9-28-november-2026-earlier-instance-with-an-open-gate) | 2026-11-28 | `355a7a71` | Deployed earlier that day under the earlier name, with an open gate |
| [r8](deployments/11155111/README.md#sepolia-r8-23-november-2026-earlier-instance) | 2026-11-23 | `961bc956` | The code of `v1.0.0-rc.3`, with that commit's module fixes. Its governance is as the genesis configuration installed it |
| [r7](deployments/11155111/README.md#sepolia-r7-23-november-2026-clean-reference-instance) | 2026-11-23 | `5de6abaa` | The reference instance without those fixes. Its governance is also as the genesis configuration installed it |
| [r6](deployments/11155111/README.md#sepolia-r6-23-november-2026-module-swap-test-instance) | 2026-11-23 | `2aac8579` | Kept for a module-swap test, with a renderer announced for the `RENDERER` slot of `Stream6529` |

The [open gate](script/sepolia/open-gate.md) is a test-only contract that removes the curation
step, so any wallet can use r11, r10 and r9. The gate refuses every chain but Sepolia and a local
development chain, and must never be deployed on mainnet. The five Sepolia deployments before
r6 ran the code from before the plain permanent core.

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

The four permanent contracts in `src/core/` are `Stream6529`, `StreamEditions6529`,
`StreamWorkFacts6529` and `StreamDirectory6529`. The other permanent contracts are
`SplitLedger` and its split vaults, `RevenueEscrow` and the two governed vaults in
`src/economics/`, `ContentStore` in `src/content/`, and each artist's Independent Stream tokens,
whose code is in `src/independent/`. The [glossary](docs/glossary.md#permanent-contract) has the
full list.

## Security

Report a vulnerability through
[GitHub private vulnerability reporting](https://github.com/6529-Collections/6529-stream/security/advisories/new),
never in a public issue, and never include keys or secrets. [SECURITY.md](SECURITY.md) has the
policy and the scope.

## License

The code is licensed under the Apache License, Version 2.0 ([LICENSE](LICENSE),
[NOTICE](NOTICE)). The libraries under `lib/` keep their own licenses. Works minted on
6529 Stream and 6529 Stream Editions default to CC0, as the decision record on the v1 scope
sets out under [works, content and storage](docs/adr/0001-v1-scope.md#8-works-content-and-storage).
