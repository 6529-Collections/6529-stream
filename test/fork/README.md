# fork

The fork suites run the plain-core stack against the external contracts it depends on: Safe
v1.4.1 wallets, the 6529 delegation contract and the Chainlink VRF v2.5 coordinator. They run
on a local fork of Ethereum mainnet or Sepolia. A fork is a local copy of the chain, so a test
creates Safes, registers delegations, creates a VRF subscription and deploys the whole system
without sending a transaction.

You opt in with an RPC URL. Without one, every suite skips in `setUp`, so `forge test` and the
pull-request checks never touch the network. The nightly workflow's fork job sets all three
URLs.

| Variable | What it enables |
| --- | --- |
| `FORK_MAINNET_RPC` | The Safe suites and the delegation suite on mainnet. |
| `FORK_SEPOLIA_RPC` | The delegation suite on Sepolia, the VRF suite and the deploy simulation. |
| `FORK_SEPOLIA_LOGS_RPC` | The read-back log suite. It needs an archive Sepolia endpoint, such as `https://sepolia.gateway.tenderly.co`. |
| `FORK_MAINNET_RPC_BLOCK`, `FORK_SEPOLIA_RPC_BLOCK` | Optional: the block to fork at. The default is eight blocks behind the head. |

```bash
export FORK_MAINNET_RPC=https://ethereum-rpc.publicnode.com
export FORK_SEPOLIA_RPC=https://ethereum-sepolia-rpc.publicnode.com
forge test --match-path "test/fork/*" -vv
```

In PowerShell, set `$env:FORK_SEPOLIA_RPC = "https://ethereum-sepolia-rpc.publicnode.com"`, and
`FORK_MAINNET_RPC` the same way. Never commit an RPC URL.

- Every node behind a load-balanced public endpoint already serves the block eight behind the
  head, which is the default. The head itself has sometimes not reached the node that answers
  the next read.
- To pin a block, any RPC without archive state works, but it serves only recent blocks.
  publicnode is one: on the first run, pin a block within about 128 blocks of the head.
  Foundry's RPC cache serves later runs.
- The read-back log suite reads the logs of the genesis of
  [Sepolia r8](../../deployments/11155111/README.md#sepolia-r8-23-november-2026-earlier-instance),
  a deployment of 23 November 2026. An endpoint that has dropped those logs answers an empty
  list, with no error, so the suite has a variable of its own.
- A public endpoint sometimes rate-limits. When a test fails with an RPC error, run it again
  before you look for another cause.

The seven files hold eight test contracts, because the delegation suite runs once on mainnet
and once on Sepolia. On 28 November 2026 the eight passed in 12 seconds against public
endpoints, after compilation
([validation record](../../docs/testing/validation-2026-11-28-freeze-candidate.md)).

## What runs

Four suites deploy the system as the integration suites do: `SafeNetwork`, `SafeAccounts`,
`DelegationFork` and `VrfFork`. Their base, `CoreForkBase` in
[`StreamForkBase.sol`](StreamForkBase.sol), extends `IntegrationBase`, which extends
[`CoreIntegrationBase`](../integration/CoreIntegrationBase.sol). `CoreIntegrationBase` calls
`DeployCore.deploy`, installs the committed genesis policy and reads everything back with
`VerifyCore`. `CoreForkBase` selects the fork and swaps the delegation mock for the chain's
own contract. A suite puts the external accounts it
needs in place before the deployment. The other three suites deploy differently:
`SafeCoreNetwork` uses the permanent contracts with stand-in modules, the deploy simulation
runs the deploy script, and the read-back log suite reads a deployment already on Sepolia.

| File | External dependency |
| --- | --- |
| [`SafeNetwork.t.sol`](SafeNetwork.t.sol), on [`SafeForkBase.sol`](SafeForkBase.sol) | Safe v1.4.1 singleton, proxy factory, `MultiSendCallOnly` and `CompatibilityFallbackHandler` at their canonical addresses, each pinned by code hash |
| [`SafeAccounts.t.sol`](SafeAccounts.t.sol) | The same Safe contracts |
| [`SafeCoreNetwork.t.sol`](SafeCoreNetwork.t.sol) | Safe v1.4.1 singleton, proxy factory and fallback handler |
| [`DelegationFork.t.sol`](DelegationFork.t.sol) | The 6529 delegation contract: mainnet `0x2202CB9c00487e7e8EF21e6d8E914B32e709f43d`, Sepolia `0x8f86c644f845A077999939C69Bc787662377d915` |
| [`VrfFork.t.sol`](VrfFork.t.sol) | The Chainlink VRF v2.5 coordinator on Sepolia, `0x9DdfaCa8183c41ad55329BdeeD9F6A8d53168B1B` |
| [`ReadbackLogsFork.t.sol`](ReadbackLogsFork.t.sol) | An archive Sepolia endpoint's `eth_getLogs`, through `script/VerifyCore.s.sol` |
| [`DeploySimulationFork.t.sol`](DeploySimulationFork.t.sol) | Everything `script/DeployCore.s.sol` touches on Sepolia |

### `SafeNetwork.t.sol`: a Safe as the network

The network is a 2-of-3 Safe that governs the deployed stack by Safe transactions:

- It proposes a module, and anyone activates it once `moduleDelay()` has passed.
- It removes the English auction as a minter at once. Once `rescueDelay()` has passed, it
  rescues the unsold work the auction held.
- It changes three settings in one MultiSend batch. A batch with one failing call changes
  nothing.
- It schedules and executes a 3-day setter through the manager.
- It hands the network to a second Safe, which accepts by a Safe transaction.

Two planted faults are refused: a transaction with one signature of three, which the Safe
reverts with "GS020", and an owner key that calls the core directly.

The suite also checks the Safe code the deploy guards pin. The proxy the 1.4.1 factory creates
has the pinned runtime code hash. Both Safe 1.3.0 factories answer the pinned 1.3.0 proxy
code, and a 1.3.0 Safe passes the guards. A Safe's transaction hash equals the EIP-712 digest
computed from its fields, which is how the Sepolia flow driver computes it.

### `SafeAccounts.t.sol`: Safes as an artist, a bidder and two vault owners

- A Safe signs ERC-1271 proofs as an artist's account: the package acceptance, which creates
  the account, the move that starts the work, and consent to a royalty-rate change. The
  network Safe executes that change through the manager. A proof below the threshold, or one
  signed by keys that are not owners, is refused.
- The artist Safe releases its share by a Safe transaction, and nobody else can. It also
  releases by a signed release that anyone relays. That signature stops verifying after an
  owner swap.
- A Safe bids, is credited when outbid, claims the credit, wins, and receives the 721 within
  the auction's delivery gas.
- The fee vault and the museum vault forward ETH and an unbid work to their Safes.

### `SafeCoreNetwork.t.sol`: the waiting periods under a Safe

The suite runs `CoreNetworkFlows` with a 2-of-3 Safe as the network. Those flows use the
permanent contracts with stand-in modules, from `test/deploy/CoreDeployFixture.sol`. The
module, minter, rescue, rebind and unclaimed-period waits are read from the contracts. The
same flows run without a fork in `test/governance/CoreNetwork.t.sol`.

### `DelegationFork.t.sol`: the delegation contract

The suite reads the delegation contract through the deployed `ConsolidationAdapter` and
`Accounts`, on mainnet and on Sepolia:

- The contract's code hash is the pinned one.
- A two-way consolidation for all collections counts as soon as both registrations exist,
  with no minimum age.
- A one-way registration, one for a specific collection and an expired one do not count.
- Revocation ends a consolidation.
- The read stops after `MAX_REGISTRATIONS_READ` registrations in each direction.
- The integration mock answers as the chain's contract does for the same history.
- A consolidated wallet signs the artist's move and moves the account's root to itself.

### `VrfFork.t.sol`: the VRF coordinator

- The coordinator's code hash is the one pinned for
  [Sepolia r3](../../deployments/11155111/README.md#sepolia-r3-15-october-2026-superseded-by-r4),
  a deployment of 15 October 2026.
- The suite creates a subscription funded in ETH, with the deployed entropy module as its only
  consumer.
- `requestSeed` reaches the coordinator, which logs the request with the Sepolia key hash, the
  confirmations and the callback gas.
- The test simulates the fulfillment, because the coordinator's own fulfillment needs the
  oracle's VRF proof. The simulated fulfillment fits the callback gas and lets the VRF work start. The work
  carries and renders its seed.
- Nobody but the coordinator fulfills.

### `ReadbackLogsFork.t.sol`: the read-back's log requests

The read-back asks for logs in requests of `LOG_BLOCK_RANGE` blocks. The suite reads the logs
of the Sepolia r8 manager and configurator over the blocks of that deployment's genesis, at
5,000, 13, 7 and 2 blocks per request. Each time it finds one `GovernanceConfigured` log and
the eight genesis holders. So no log is lost or repeated where one request ends and the next
begins.

### `DeploySimulationFork.t.sol`: the deploy script

The suite runs the deploy script under a fresh namespace with the public inputs of
[Sepolia r5](../../deployments/11155111/README.md#sepolia-r5-22-november-2026-current), a
deployment of 22 November 2026:

- r5's live network Safe and its holder keys, on the committed policy;
- its fee recipient, marketplace owner and museum;
- its VRF key hash and its epoch-0 manifest;
- a new VRF subscription.

It checks four things:

1. Every guard that applies off anvil passes against the live accounts: the RPC's chain ID,
   the network as a bare canonical Safe, the holders, the committed policy, and that no holder
   is a deployment contract. The read-back passes too.
2. The holder guards refuse the committed example off anvil.
3. The subscription guard passes once the entropy module is its subscription's only consumer.
4. The whole governance configuration reads back once r5's Safe accepts.

## How the network is accepted

In the Safe suites the integration base accepts the network at genesis: it calls
`acceptNetwork` from the Safe's address. The handover test shows an acceptance by a Safe transaction. In the
deploy simulation the acceptance is a prank of r5's Safe, because the test does not hold that
Safe's keys.
