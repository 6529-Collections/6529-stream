# Auditor pack

6529 Stream has had no external audit. So far only AI agents have reviewed the code
([project status](../../README.md#status)).

## The pack

| Page | Read it for |
| --- | --- |
| [The overview](../overview.md) | The system: the permanent core, its promise, the modules and a sale |
| [Scope](scope.md) | Every contract in `src/` with its size, and what is out of scope |
| [Trust assumptions](trust-assumptions.md) | What the network, each key and each dependency can do, to whom and how fast |
| [Role and permission matrix](roles.md) | Every restricted selector with its role and delay, generated from the genesis configuration |
| [Invariants](invariants.md) | The stateful invariants and key properties, linked to their tests |
| [Known limitations](known-limitations.md) | Limits already accepted, so they are not re-reported |

To build and run the tests, follow the [quickstart](../quickstart.md) and
[Testing](../testing/README.md).

## Where to start

The permanent contracts can never be fixed after launch. They are:

- `Stream6529`, `StreamEditions6529`, `StreamWorkFacts6529` and `StreamDirectory6529` in
  [`src/core/`](../../src/core/), with the abstract contracts they are built on;
- `SplitLedger` and the split vaults it deploys;
- `RevenueEscrow`;
- the two governed vaults, which are `GovernedVault` deployed as `FeeRecipientVault` and as
  `MuseumVault`;
- `ContentStore`;
- each Independent Stream token: the `IndependentStream6529` and
  `IndependentStreamEditions6529` pair that each artist deploys.

The [glossary](../glossary.md#permanent-contract) owns this list, and
[Scope](scope.md#the-permanent-core) gives the source and size of each contract.

The most useful review tries to break one sentence of the promise in
[ADR 0010](../adr/0010-plain-permanent-core.md#what-permanent-promises):

1. Once a collector holds a token, nobody can move, freeze or burn it: not the network and not
   a module. A transfer depends on no module and on no other contract of the protocol. The one
   call a transfer makes outside the token is the standard acceptance check of a receiver that
   has code, which `safeTransferFrom` and every ERC-1155 transfer make.
2. Who made a work and the item it was minted from never change. Its media files never change,
   its description never changes once finalized, and a CC0 license can never be taken back.
3. Permanent code pays out money already in a split vault or the escrow. An artist's share goes
   to the address the accounts module names for the artist at that time.

[Trust assumptions](trust-assumptions.md#what-the-network-can-do) gives the limits of each
sentence: `rescue` of a token a removed sale contract still holds unsold, and unclaimed money
after the unclaimed period.

Then review the modules against the seam: for each module, ask what is the worst it can do to an
existing token, fact or balance if it is hostile.

The start path of `EnglishAuction` has a gas budget
([AUC-32](../spec/stream-and-auctions.md#rules-and-invariants)). Every steady-state start, with
or without a bid, costs at most 370,000 Prague gas and writes at most 8 new storage slots. A
start with a bid of a VRF work also writes the seed: at most 400,000 Prague gas and 9 new slots.
These are test budgets, asserted in the gas report (`test/integration/GasReport.t.sol`). No
contract enforces them.

## Existing evidence

- The test suites are in [`test/`](../../test/), with a [map](../../test/README.md).
  The [validation record](../testing/validation-2026-11-28-freeze-candidate.md) gives the counts
  of one full pass. [Testing](../testing/README.md) gives the commands, the floors and the gaps.
- Slither runs in CI. Every High or Medium finding has a reviewed row in
  the [triage record](../security/slither-triage.md).
- On Sepolia, rounds r6 to r13 run the plain core. Earlier rehearsals ran the code as it was
  before the plain core ([flows](../../deployments/11155111/flows.md)).

| Round | Built from | Instance | Deployment record | Flows |
| --- | --- | --- | --- | --- |
| r6 | `main` at `2aac8579` | Module-swap test instance | [record](../../deployments/11155111/README.md#sepolia-r6-23-november-2026-module-swap-test-instance) | [flows](../../deployments/11155111/flows-r6.md) |
| r7 | `main` at `5de6abaa` | Clean reference instance | [record](../../deployments/11155111/README.md#sepolia-r7-23-november-2026-clean-reference-instance) | [flows](../../deployments/11155111/flows-r7.md) |
| r8 | `main` at `961bc956` | Earlier instance | [record](../../deployments/11155111/README.md#sepolia-r8-23-november-2026-earlier-instance) | [flows](../../deployments/11155111/flows-r8.md) |
| r9 | `main` at `355a7a71` | Earlier instance, opened to any wallet by a gate | [record](../../deployments/11155111/README.md#sepolia-r9-28-november-2026-earlier-instance-with-an-open-gate) | [flows](../../deployments/11155111/flows-r9.md) |
| r10 | `main` at `c6d49658` | Earlier instance, the first under the name 6529 Stream, opened by the same kind of gate. Its 1/1 auction runs 1 hour | [record](../../deployments/11155111/README.md#sepolia-r10-28-november-2026-earlier-instance-with-an-open-gate) | [flows](../../deployments/11155111/flows-r10.md) |
| r11 | `main` at `aa6fa59b` | Earlier instance, opened by the same kind of gate. It uses every launch default, so its 1/1 auction runs 24 hours | [record](../../deployments/11155111/README.md#sepolia-r11-6-december-2026-earlier-instance-with-an-open-gate) | [flows](../../deployments/11155111/flows-r11.md) |
| r12 | `main` at `75eb6977` | Earlier instance, opened by the same kind of gate. It repeats r11 on the newer code, with that commit's launch defaults | [record](../../deployments/11155111/README.md#sepolia-r12-10-december-2026-earlier-instance-with-an-open-gate) | [flows](../../deployments/11155111/flows-r12.md) |
| r13 | `main` at `83b9ac91` | Current instance, opened by the same kind of gate. It repeats r12 on the newer code, with every launch default | [record](../../deployments/11155111/README.md#sepolia-r13-15-december-2026-current-instance-with-an-open-gate) | [flows](../../deployments/11155111/flows-r13.md) |

The gate that opens r9 to r13 is test-only and is never part of a mainnet deployment. The flows
are rehearsals with throwaway keys. The records of r6 to r9 use the protocol's earlier name,
"6529 Works", and so do the signing domains of those instances. The protocol was renamed on
28 November 2026.

## Reporting

Report findings privately through
[GitHub private vulnerability reporting](https://github.com/6529-Collections/6529-stream/security/advisories/new)
([SECURITY.md](../../SECURITY.md)).
