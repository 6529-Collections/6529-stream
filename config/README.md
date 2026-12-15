# config

This folder holds the deployment configuration of the 6529 Stream `StreamAccessManager`
([src/governance](../src/governance/README.md)): the genesis policy, and the public inputs
that each Sepolia instance was deployed with.

## The genesis policy

[`genesis.core.example.json`](genesis.core.example.json) is the genesis configuration of the
plain core ([ADR 0010](../docs/adr/0010-plain-permanent-core.md)).
`python config/make_core_genesis.py` writes it, and `--check` fails if the committed file is
stale.

**Every address in the file is a placeholder.** `0x…a0xx` stands for a contract and `0x…b0xx`
for a holder. A deployment copies the file and replaces the network and the holders. The deploy
library ([`script/DeployCore.sol`](../script/README.md)) substitutes the deployed contracts by
name.

The file is the policy. A deployment's copy may differ from it only in its network, its
holders, its description and its address fields. Two checks hold a copy to that:

- `python tools/check_genesis.py --config <copy>` compares the copy with the file;
- off anvil, the deploy script refuses a copy whose governed targets or wiring differ from what
  the file produces (`DeployGuards.checkPolicy`).

To change a role, a delay class or a wiring call, change the file by PR.

Genesis modules and minters are constructor arguments of `Stream6529`, `StreamEditions6529` and
`StreamDirectory6529`, so wiring binds none of them. Every function that changes a waiting
period, a module or a minter maps to NETWORK with no role delay, and so do the two timed moves,
`rescue` and `rebind`. The wait that applies is the contract's own setting, which the network
changes at once.

## Keys of the file

| Key | Contents |
| --- | --- |
| `network` | The single authority: one address, a 2-of-n Safe today |
| `roles` | Every role in `Roles.sol`, with its ID, execution class and delay, grant delay, and `network` (true for the roles only the network holds) |
| `holders` | Operational keys only: three pausers, two curation signers, and one key each for storage, platform and curator |
| `peers` | Ungoverned addresses that wiring passes as arguments, including the manager (the epoch-0 manifest's subject) |
| `manager` | The manager's own functions beyond its OpenZeppelin base: `transferNetwork` and `setBrake` (ADMIN), the open `acceptNetwork` and `brakeOnce` |
| `contracts` | The governed targets: per contract its artifact and its governed selectors, each with its role, delay class and delay; `genesisOnly` one-shot binds (wired, never mapped) |
| `wiring` | The genesis calls `configure` makes before it maps any selector |
| `settings` | The launch values of the four waiting periods, which `VerifyCore` reads back |
| `initialInstalls` | Which initial settings are constructor arguments and which are wiring |
| `unusedRoles` | Roles with no selector |

**`network`.** Every network role answers for this address alone. The configurator proposes
it, and it calls `acceptNetwork()`. Off anvil, the deploy script requires a deployed canonical
Safe 1.3.0 or 1.4.1 with a threshold of at least 2, plain-key owners, no module and no guard.

**`holders`.** Off anvil, the deploy script refuses:

- a placeholder address or a system address;
- a holder of a network role;
- a holder that is a contract of the deployment;
- fewer than two curation signers.

**`wiring`.** The genesis calls are:

- the package registry's `bindStream` and its entropy module;
- the edition auction's `setTarget(StreamEditions6529)`;
- the ETH opening bid of 0.05 ETH (`setOpeningBid`);
- the Independent Stream module's two adapters, two templates and entropy module;
- the epoch-0 governance manifest.

`configure` leaves out a call on a contract the deployment lacks, such as the entropy module
on a deployment without VRF.

**`settings`.**

| Setting | Launch value | On |
| --- | --- | --- |
| `moduleDelay` | 604,800 s (7 days) | `Stream6529`, `StreamEditions6529` and `StreamDirectory6529` |
| `rescueDelay` | 1,209,600 s (14 days) | `Stream6529` |
| `rebindDelay` | 1,209,600 s (14 days) | `StreamEditions6529` |
| `unclaimedPeriod` | 15,552,000 s (180 days) | `StreamDirectory6529` |

## The Sepolia instances' inputs

`sepolia-r1/` to `sepolia-r13/` hold each Sepolia instance's public inputs, kept as deployed.
Every folder has `genesis.json` and `manifest-epoch0.json`. `deploy.env` is there from r4 on,
and `accounts.json` from r5 on. The folders of r1 to r9 are dated before the rename of
28 November 2026 and use the protocol's earlier name, "6529 Works".

| Instance | Deployed | Source | What it is |
| --- | --- | --- | --- |
| r1 to r5 | 2026-10-11 to 2026-11-22 | The code before the contracts were renamed | Kept exactly as deployed, with the contract names of that time ([old name to new name](../deployments/11155111/README.md)) |
| r6 | 2026-11-23 | `main` at `2aac8579` | The first instance of the plain core. It uses the contract names of 2026-11-22 |
| r7 | 2026-11-23 | `main` at `5de6abaa`, with r6's `src/` and deploy scripts | A second instance, with the same Safe and holders, whose governance stays as installed |
| r8 | 2026-11-23 | `main` at `961bc956` | Adds that commit's module fixes. The same Safe and holders, its governance also kept as installed ([runbook](../script/README.md#sepolia)) |
| r9 | 2026-11-28 | `main` at `355a7a71` | The same Safe, holders and policy, with an open gate |
| r10 | 2026-11-28, after r9 | `main` at `c6d49658` | The first instance under the name 6529 Stream. The same Safe, holders, policy and settings, with its own open gate |
| r11 | 2026-12-06 | `main` at `aa6fa59b` | The same Safe, holders and policy, with its own open gate. Its `deploy.env` sets no `AUCTION_DURATION`, so the 1/1 auction runs the launch default of 24 hours. r10 set it to 1 hour |
| r12 | 2026-12-10 | `main` at `75eb6977` | It repeats r11 on the newer code: the same Safe, holders, policy and launch defaults, with its own open gate |
| r13 | 2026-12-15 | `main` at `83b9ac91` | The current instance. It repeats r12 on the newer code: the same Safe, holders and policy, with its own open gate. The launch defaults now give the edition auctions a breadth margin of zero |

[The open gate](../script/sepolia/open-gate.md) is a test-only contract. On r9 to r13, the
network granted the instance's gate its two roles after deployment, and the genesis file does
not name it.

`local/` is git-ignored. It holds the local walkthrough's genesis file, which
`script/local/make_genesis.py` writes.

## Checks

- **[`tools/check_genesis.py`](../tools/check_genesis.py)** runs in CI. It compares every
  selector with `forge inspect <path:Contract> methodIdentifiers`. It also requires every
  `restricted` function of every concrete contract under `src/` to be mapped or genesis-only,
  so that none falls back to ADMIN unnoticed. With `--config` it checks a deployment's copy
  against the policy.
- **[`tools/gen_role_matrix.py`](../tools/gen_role_matrix.py)** renders the policy as the
  [role and permission matrix](../docs/audit/roles.md). CI runs it with `--check`.
- **`test/deploy/DeployCore.t.sol`** deploys the whole stack, installs the policy with its
  wiring, accepts the network and reads everything back.
