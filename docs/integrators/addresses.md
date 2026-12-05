# Addresses

6529 Stream is deployed on Sepolia only. Each instance there has a deployment record that pins
every contract's address and code hash, and you read the addresses from that record:

```sh
jq -r '.Stream6529' deployments/11155111/core-1795871904.json
# 0x697bF4f9B1894d9769Dd5A1c160F22fcFb62A5FC
```

> Pre-audit. See the [project status](../../README.md#status).

The Sepolia instances are testnet rehearsals with throwaway signers. Do not send them value you
care about.

| Network | Chain ID | Instance | Source | Record |
| --- | ---: | --- | --- | --- |
| Ethereum mainnet | 1 | Not deployed | | |
| Sepolia | 11155111 | r10 (current instance, open gate) | `main` at `c6d49658` | [`core-1795871904.json`](../../deployments/11155111/core-1795871904.json) |
| Sepolia | 11155111 | r9 (earlier instance, open gate, earlier name) | `main` at `355a7a71` | [`core-1795840548.json`](../../deployments/11155111/core-1795840548.json) |
| Sepolia | 11155111 | r8 (earlier instance) | `main` at `961bc956` | [`core-1795440624.json`](../../deployments/11155111/core-1795440624.json) |
| Sepolia | 11155111 | r7 (reference instance) | `main` at `5de6abaa` | [`core-1795423896.json`](../../deployments/11155111/core-1795423896.json) |
| Sepolia | 11155111 | r6 (module-swap test instance) | `main` at `2aac8579` | [`core-1795412520.json`](../../deployments/11155111/core-1795412520.json) |
| Sepolia | 11155111 | r5 (superseded) | `main` at `ca02473` | [`1795338612.json`](../../deployments/11155111/1795338612.json) |

r6 to r10 run the plain core ([ADR 0010](../adr/0010-plain-permanent-core.md)), the design the
integrator pages describe. They are five separate deployments with different addresses, so use
one instance's record throughout and never mix two. They share the network Safe, the holders'
keys and the VRF subscription.

r5 runs the design before ADR 0010, and its contracts do not implement the interfaces the
integrator pages describe. Rounds r1 to r4 ran earlier designs still. Their records stay in
[`deployments/11155111/`](../../deployments/11155111), described in the
[Sepolia README](../../deployments/11155111/README.md).

## Which instance to use

- **r10** is the instance for a test page. It is the first instance of the renamed code, so its
  records and signing domains say 6529 Stream. It is **not curated**: a test-only contract,
  `SepoliaOpenGate` at `0xD40A02677136bd5F147775FC2C143d90c42A424F`, holds `CURATION_SIGNER`
  and `PLATFORM`, so any wallet can register a package and create a collection
  ([The open gate](../../script/sepolia/open-gate.md)). Any wallet can run the curated path
  there, and nothing on r10 was curated. The gate is a Sepolia test convenience and is never
  deployed on mainnet. Governance is otherwise as genesis installed it.
- **r9** is open in the same way, through its own `SepoliaOpenGate` at
  `0x843d8DCdD279215225f39AFCA33a5Fd4E84370Ac`. It was deployed before the rename of
  28 November 2026, as was every instance before it. Each of them keeps the protocol's earlier
  name, "6529 Works", in its records and in every signing domain (for example
  `6529 Works Package Registry`). r9's signing domains therefore differ from r10's, and a page
  built for one does not sign for the other.
- **r8** runs the curated path as it is governed: only its curation signers approve packages.
  Its permanent contracts are the same source as r7's. Its modules carry the fixes of
  `961bc956`: an edition sale no longer follows a 1/1 offered again, `restart` waits
  15 minutes, and `auctionClock` answers four values. Governance is as genesis installed it.
- **r7** shows the behavior before those module fixes. Governance is as genesis installed it.
- **r6** runs the same contracts as r7 and is kept for the module swap: a renderer is announced
  for `Stream6529`'s `RENDERER` slot, ready on 30 November 2026 at 06:18:12 UTC.

## Checking an instance yourself

- **Code.** [`script/VerifyCore.s.sol`](../../script/VerifyCore.s.sol) deploys the same build
  again in memory from the record's `forkBlock` and compares it with the chain. It compares
  every address and runtime code, the module slots, the minters, the settings, the stored
  configuration, the epoch-0 manifest and the governance configuration. Run it from the
  instance's source commit with the round's `deploy.env`
  ([runbook](../../script/README.md#4-after-the-broadcast)). It checks the state genesis left,
  so how you run it depends on what has changed since:

  | Instance | How to run it |
  | --- | --- |
  | r7, r8 | At the chain's head, each from its own source commit. Both are kept in the genesis state. |
  | r9, r10 | At the head with `ALLOW_GOVERNANCE_CHANGES=1`, which prints the two role grants to the gate. Each passed without it at the head before those grants. |
  | r6 | At a block before the renderer announcement, as [Reading r6 back later](../../deployments/11155111/README.md#reading-r6-back-later) shows. |

  r6, r7 and r8 passed it on 23 November 2026, and r9 and r10 on 28 November 2026. Sourcify
  holds an exact match for each instance's 35 contracts.
- **Governance.** The genesis policy each instance installed is committed under `config/`. The
  [role matrix](../audit/roles.md) is generated from `main`'s genesis policy.
- **Settings.** Read `moduleDelay()`, `rescueDelay()`, `rebindDelay()` and
  `StreamDirectory6529.unclaimedPeriod()` from the chain. The network can change them, so they
  can differ from their launch values of 7, 14, 14 and 180 days.
