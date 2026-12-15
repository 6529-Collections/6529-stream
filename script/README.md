# script

The scripts in this folder deploy [6529 Stream](../docs/overview.md) and read a deployment back
from the chain. They build its
[plain permanent core](../docs/adr/0010-plain-permanent-core.md). `DeployCore.s.sol` deploys to a local
`anvil` node or to Sepolia and refuses every other chain. 6529 Stream has not been audited and
is not deployed on mainnet.

| File | What it is |
| --- | --- |
| [`DeployCore.sol`](DeployCore.sol) | The library: predicts every address, deploys, builds the governance configuration and the genesis wiring from the genesis JSON, installs it |
| [`CoreFactory.sol`](CoreFactory.sol) | The deployer's factory: creates each contract at its predicted address, in one call that only the deployer can make |
| [`DeployCore.s.sol`](DeployCore.s.sol) | The broadcast script (anvil or Sepolia). It deploys, installs, accepts on anvil, reads back, prints every address and writes `deployments/<chain>/core-<timestamp>.json` |
| [`VerifyCore.sol`](VerifyCore.sol), [`VerifyCore.s.sol`](VerifyCore.s.sol) | The read-back, as a library and as a read-only script over a deployment record. [Step 2 after the broadcast](#4-after-the-broadcast) lists its checks. `--sig "holders()"` lists who holds each role |
| [`DeployGuards.sol`](DeployGuards.sol) | The off-anvil checks run before anything is broadcast, and again by the read-back for the network Safe and the holders |
| [`CheckReplacement.sol`](CheckReplacement.sol), [`CheckReplacement.s.sol`](CheckReplacement.s.sol) | The comparison run before a replacement accounts module or mint policy is announced, as a library and as a read-only script |
| [`ScriptIO.sol`](ScriptIO.sol) | Everything the scripts read from outside the EVM: environment, files, chain ID, the deployment parameters |
| [`local/`](local/README.md) | The local walkthrough: one command that deploys on anvil and takes a work from upload to payout |
| [`sepolia/`](sepolia/) | The tooling for a Sepolia deployment: genesis and manifest writers, deploy, record, flows, Sourcify. It also holds [the open gate](sepolia/open-gate.md), a test-only contract that opens the curated path of a Sepolia instance to any wallet |

`CheckReplacement` makes two comparisons. The candidate module must answer as the module in force
does, for a list of accounts, addresses and package roots. A candidate accounts module must also
read the directory, name the module in force as the one it replaces, and have its restricted
functions under the same roles. A candidate mint policy must name an entropy module that asks
the candidate for its approved roots, when the policy in force names an entropy module.

## How a deployment is built

The deployer first creates its `CoreFactory`, at a CREATE2 address that depends on
`DEPLOY_NAMESPACE` and the deployer. The factory then creates every contract, each in one call
that only the deployer can make. In that call a one-use proxy creates the contract. The proxy's
CREATE2 address depends only on the factory and the contract's name.

Every address is therefore known before anything is deployed. The tokens and
`StreamDirectory6529` take their genesis modules and minters as constructor arguments, and
nobody else can put code at any of the addresses. An address does not commit to code:
`VerifyCore.s.sol` compares every contract's runtime code with a fresh deployment of the same
build and reads the wiring back.

The script deploys in this order:

1. Governance.
2. `ContentStore`, and the CC0 text.
3. `StreamWorkFacts6529`, `StreamDirectory6529`, the two governed vaults, `SplitLedger`,
   `ClaimRouter`, `RevenueEscrow`, `Stream6529` and `StreamEditions6529`. The contracts up to
   here are the permanent part.
4. The replaceable modules, with `SaleStarter` last.

One `configure` call then installs every role, holder and governed selector of the genesis file
and runs the genesis wiring:

- the package registry's Stream bind and entropy module;
- the edition auction's target;
- the ETH opening bid;
- the Independent Stream module's adapters, templates and entropy module;
- the epoch-0 manifest.

After that call the configurator holds nothing.

The network is one address. For a Sepolia deployment, `DeployGuards` requires it to be a
deployed Safe with a threshold of at least 2. The Safe of the recorded Sepolia instances r5 to
r13 has a threshold of 2 of 3. The network holds every network role once it calls
`acceptNetwork()` on the manager.

[`test/deploy/DeployCore.t.sol`](../test/deploy/DeployCore.t.sol) deploys from a test with these
calls:

```solidity
DeployCore.Deployment memory d = DeployCore.deploy(p, address(this)); // p.deployer = caller of install
GovernanceConfig.Config memory cfg = DeployCore.config(d, json);
GovernanceConfig.Call[] memory calls = DeployCore.wiring(d, json, manifest);
DeployCore.install(d, cfg, manifest, calls);
vm.prank(cfg.network);
d.manager.acceptNetwork();
VerifyCore.verify(p, d, cfg, true);
```

This form of `VerifyCore.verify` reads the committed genesis file. The scripts call the other
form, which takes the genesis JSON as a fourth argument.

## Local

```bash
forge build
bash script/local/walkthrough.sh
```

The walkthrough starts anvil, deploys with anvil's public test accounts, accepts the network,
reads the deployment back and sells two works ([details](local/README.md)). To deploy only:

```bash
python script/local/make_genesis.py
GENESIS_CONFIG=config/local/genesis.core.anvil.json ACCEPT_NETWORK=1 \
  forge script script/DeployCore.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --slow \
  --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
```

## Sepolia

The operator holds every key. Nothing in the repository reads, prints or stores one. Signing
goes through a PowerShell module kept outside the repository (`-SignerModule`, exporting
`Invoke-Signed` and `Invoke-Tool`). RPC URLs with credentials stay in the operator's shell.
Forge's `broadcast/` output is not committed, and the deployment record is. You need Foundry
1.7.1, Python 3.12 or later and PowerShell.

### 1. Accounts and inputs

| Account | What it does |
| --- | --- |
| Deployer | Sends every deploy transaction and `configure`; holds nothing afterwards |
| Network | A deployed Safe: its own code a Safe 1.3.0 or 1.4.1 proxy, canonical singleton, threshold at least 2, plain-key owners, no module, no guard. It calls `acceptNetwork()` after the deploy |
| Pausers (3), curation signers (2), storage operator, platform, curator | The genesis file's holders. Curation signers sign off-chain only |
| Network fee recipient, museum, marketplace owner | No role. Existing accounts, named in `deploy.env` |
| Keeper | No role. Runs the permissionless steps ([`keeper/`](../keeper/README.md)) |

The public inputs of one deployment live in `config/sepolia-<round>/`: `accounts.json` (holders
and the network Safe), `genesis.json`, `deploy.env` and `manifest-epoch0.json`. The commands in
the next steps show r6. r6 to r13 reuse r5's network Safe and holders, and r7 to r13 were built
the same way:

- r7: `make_genesis.py r7 r6` and `make_manifest.py r7 r6 <commit>`.
- r8 and r9: the same with `r8 r7`, then `r9 r8`.
- r10: `make_genesis.py` from its own `accounts.json`, which names the same Safe and holders,
  and `make_manifest.py r10 r9 <commit>`.
- r11: `make_genesis.py` from its own `accounts.json`, a copy of r10's, and
  `make_manifest.py r11 r10 <commit>`. Its `deploy.env` sets no `AUCTION_DURATION`, so r11
  runs the 24-hour 1/1 auction of the launch defaults. r10 set it to 1 hour.
- r12: the same as r11, with `make_manifest.py r12 r11 <commit>`. Its `deploy.env` sets no
  `AUCTION_DURATION` either.
- r13: the same as r12, with `make_manifest.py r13 r12 <commit>`.

### 2. Genesis and manifest

1. Write the genesis file, which is the committed policy with r5's holders, and check it:

   ```bash
   python script/sepolia/make_genesis.py r6 r5
   python tools/check_genesis.py --config config/sepolia-r6/genesis.json
   ```

2. Write the manifest. This first pass has no addresses:

   ```bash
   python script/sepolia/make_manifest.py r6 r5 <commit>
   ```

3. Simulate the deployment in PowerShell. Nothing is broadcast:

   ```powershell
   ./script/sepolia/deploy.ps1 -SignerModule <path> -EnvFile config/sepolia-r6/deploy.env -Log sim.txt
   ```

4. Write the manifest again, with the addresses in `sim.txt`:

   ```bash
   python script/sepolia/make_manifest.py r6 r5 <commit> sim.txt
   ```

5. Simulate again and compare the addresses with step 3's. None can have moved, because the
   manifest's hash is not an input to any address.

### 3. Simulate, then broadcast

`deploy.ps1` without `-Broadcast` simulates. It prints every address and runs the
`DeployGuards` checks that `DeployCore.s.sol` calls off anvil:

- the genesis file is not the committed example;
- the network is a bare Safe: a canonical singleton, no module and no guard, with a
  threshold of at least 2 and owners that are keys without code;
- every holder is reachable (not a placeholder or a system address), none names a network
  role, and none is a contract of the deployment;
- there are at least two curation signers;
- the policy is the committed one;
- there is no brake.

The Safe check starts with the wallet's own runtime code. That code must be the proxy a
canonical Safe 1.3.0 or 1.4.1 factory creates, which the check knows by two pinned code hashes.
Only then does it read the Safe's singleton, threshold, owners, modules and guard. The check
refuses a wallet with any other code, whatever it answers. It also refuses an address with no
code yet (deploy the Safe first) and an EIP-7702 delegated account.

r6's simulation needed 37 transactions: the factory, one per contract, and the install. Forge
estimated 147,288,593 gas in total, at Prague pricing with forge's 1.3 multiplier.

Sepolia reprices state creation (the Glamsterdam fork), which forge cannot simulate. The
broadcast therefore skips forge's replay and takes each limit from the node's
`eth_estimateGas` (`--skip-simulation --slow`). Before the broadcast, publicnode's
`eth_estimateGas` put the Renderer's creation at 38,217,377 gas, the largest it estimated. That
estimate supplied the deployer's factory as a state override, because the factory does not
exist before the broadcast. Several creations can be estimated only once the contracts they read exist, so the node
estimates them during the broadcast. Broadcast through an endpoint whose `eth_estimateGas` cap
is above the largest creation. publicnode's cap is 50M gas, which r5's largest creation
exceeded at 51.2M. r6 to r13 were broadcast through Tenderly's public gateway:

```powershell
./script/sepolia/deploy.ps1 -SignerModule <path> -EnvFile config/sepolia-r6/deploy.env `
  -Broadcast -Rpc https://sepolia.gateway.tenderly.co -Log run.txt
```

The broadcast needs the deployer key to itself. Forge fixes each transaction's nonce before it
sends the first, and with `--slow` it stops when the account's nonce is not the one it
expects. r12's first attempt stopped this way before it sent anything, because another sender
used the key. No contract existed yet, so the run was started afresh once the key was quiet.

If the broadcast stops partway, resume it with `-Resume`. Forge sends the transactions it
recorded that are not yet mined, without simulating again. Forge recorded a nonce for each
transaction, so the script, the namespace, the environment and the deployer's nonce must be as
the stopped run left them. Do not run the script afresh: the factory creates each address once,
so a fresh run stops at the first contract that exists.

`-Resume` does not recover from a transaction that was mined and failed. Such a transaction
created nothing, because the factory's call reverts whole, proxy included. It still used its
nonce, so sending it again moves the deployer's nonce past the ones recorded for the
transactions after it. This case did not occur on r6, and the recovery was not rehearsed there.

To recover, do what the operator did on r5 when forge stopped partway:

1. Take the calldata forge recorded in `broadcast/DeployCore.s.sol/11155111/run-latest.json`.
2. Send the failed transaction first, then every later one in order. Send each from the
   deployer at its current nonce, with a gas limit taken from the node.
3. Read the result back with `VerifyCore.s.sol`.

The addresses and the record the script already wrote stay valid, because no address depends on
the deployer's nonce. The factory's address depends on the namespace and the deployer, and each
contract's on the factory and its name.

r6's broadcast, on 23 November 2026 with `-PriorityFee 10000000`, ran without a stop. It sent 37
transactions in 37 consecutive blocks and used 709,793,904 gas, for 0.0071 Sepolia ETH. The
largest was `IndependentEditionAuction`'s creation, at 37,788,154 gas. The node estimated every
creation once the contracts before it existed, `IndependentStreamRegistry`'s included
(37,739,713 gas used).

### 4. After the broadcast

1. The network accepts. The Safe calls `acceptNetwork()` on the manager:
   `flows.ps1 -Step safeCall -Safe <network> -To <manager> -Data 0xa503fb3e -Label acceptNetwork`.
   Before it signs or sends anything, the driver requires the endpoint to report chain ID
   11155111. It computes the Safe transaction hash itself, from the call and Sepolia's chain ID
   ([`SafeTx.ps1`](sepolia/SafeTx.ps1)), and the owners sign that hash. The driver asks the
   Safe for the same hash through the endpoint only to compare the two, and a difference stops
   the step.
2. Read the deployment back. Set `DEPLOYMENT=deployments/11155111/core-<timestamp>.json` and
   the `deploy.env` variables, then run `forge script script/VerifyCore.s.sol --rpc-url <rpc>`.
   Run it after the network has accepted: off anvil it refuses before. A round deployed with
   `AUCTION_DURATION` reads back only with the same `AUCTION_DURATION`. The script makes these
   checks, in this order:
   - On Sepolia it requires the record's delegation contract to be the official one, with its
     pinned code. It then runs the deploy's guards again on the genesis file's network and
     holders: the network must still be a bare Safe on a supported proxy.
   - It checks the permanent wiring, the genesis modules and minters, and that
     nothing else of the deployment mints. It checks the four settings at their launch values,
     every module's manager and wiring, the effect of every genesis wiring call and the
     governance configuration.
   - It requires the manager's `pendingNetwork()` to be zero. After an executed
     `transferNetwork(next)` the manager still answers the outgoing network as `network()`
     until `next` calls `acceptNetwork()`, and the governance configuration still reads back.
     The read-back fails in that interval with
     `Mismatch("StreamAccessManager.pendingNetwork", next)`.
   - It reads back the configuration the constructors stored and
     compares it with this run's parameters: the English auction's duration, extension window,
     increment share and refusal gas; both edition auctions' configuration and payout gas; and
     the ETH increment floor. For the entropy module it compares the coordinator, subscription,
     key hash, callback gas, confirmations, payment mode and retry delay. No wrapper is set at
     genesis.
   - It asks the endpoint for every `MinterAdded` log of `Stream6529` and
     `StreamEditions6529` since `forkBlock` (`eth_getLogs`, `LOG_BLOCK_RANGE` blocks per
     request). It requires exactly one per token, its genesis minter. A genesis minter that is
     not a contract of the deployment therefore fails the check.
   - It asks in the same way for the statement log's entries of the
     governance chain and requires exactly one: the epoch-0 manifest this run was given
     (`MANIFEST_PATH` or `MANIFEST_DIGEST`, and `MANIFEST_URI`). The entry's logged head must be
     the chain's stored head, and its statement the expected one.
   - It asks for the configurator's `GovernanceConfigured` log and requires
     exactly one, whose three hashes are the ones this run's genesis file, manifest and wiring
     produce. A genesis that granted a key or made a wiring call the file does not name fails
     here, although every value read from state matches.
   - It asks for every log of the manager since `forkBlock` and replays the
     grants, revocations and selector mappings. It fails, and names the cause, on a role with a
     holder the file does not name (a key granted later), a configured holder that was revoked,
     a selector mapped outside the file, a closed target or a target admin delay. It prints
     scheduled operations that are still open.
   - It deploys the same build again in memory from the record's `forkBlock` and
     compares every contract's address and runtime code with the chain's. The endpoint must
     serve the state of `forkBlock`: use an archive endpoint such as
     `https://sepolia.gateway.tenderly.co`, or run the read-back while the endpoint still serves
     that block's state.

   A run that passes prints `runtime code equal to the build's, contracts:` and the number of
   contracts compared. A check that fails stops the script with an error that names it, such as
   `Stream6529.RENDERER announced at genesis`.

   The read-back reads the state genesis left, so it passes at the chain's head only while the
   instance's governance is as installed. A module announced later, a changed setting, a new
   minter, or a key granted or revoked since genesis stops it. On r6 a renderer was announced
   after genesis, so r6 reads back at a block before the announcement (`--fork-block-number`).
   r7 and r8 are kept unchanged and read back at the head.

   For an instance whose network changed holders or mappings on purpose,
   `ALLOW_GOVERNANCE_CHANGES=1` prints each difference found in the manager's logs and goes on.
   With the same setting a pending network transfer is printed, as
   `governance differs: a network transfer is pending, to: <next>`, and no longer fails the
   run. The summary line `network transfer pending, to (zero: none):` repeats the address. The
   genesis hashes must still match.

   What the logs show is as complete as the endpoint's answer. The genesis comparison fails on
   a missing log: an endpoint that has dropped old logs answers an empty list, and the read-back
   then fails at that check. A later grant that the endpoint alone leaves out is not seen. The
   [known limitations](../docs/audit/known-limitations.md#release-evidence) record this as
   `LIM-REL-2`.

   `forge script script/VerifyCore.s.sol --sig "holders()" --rpc-url <rpc>` with `DEPLOYMENT`
   alone prints who holds each role at the block it reads.
3. Set up VRF. The subscription owner adds the entropy module as a consumer and funds the
   subscription.
4. Complete the record. After the read-back has passed, run
   `python script/sepolia/make_record.py <record> r6 <commit> --confirmed`. It adds to the
   record its chain ID, instance, source commit, first and last block, genesis and manifest
   hashes, and every contract's code hash, creation transaction and block. The scripts keep
   reading the `<name>: <address>` entries.
5. Verify the sources on Sourcify. Run
   `./script/sepolia/sourcify.ps1 -Record <record> -Out sourcify.json` from the deployed commit,
   after `forge build`.
6. Write the gas table: `python script/sepolia/deploy_gas.py deploy-gas.json <record>`.
7. Run the flows:
   `./script/sepolia/flows.ps1 -SignerModule <path> -State <state.json> -Record <record> -Step <step>`.
   The script's header lists the steps, with examples.
   - `-Step prague` replays each transaction at Prague prices.
   - The `independent*` steps deploy an artist's own Independent Stream 1/1 contract, list it
     and start a sale there. `-Token <address>` points `bid`, `settle`, `finalize` and `sync`
     at it.
   - `independentEditionsDeploy` and `independentEditionsList` add its editions contract.
     `-Work 1` selects an edition master, `independentOpenEdition` opens its edition sale, and
     `-Editions <address>` points the edition steps at that sale. `-Work 2` to `-Work 4` are
     further edition masters of the same pair of contracts.
   - `-MoveSigner <role>` names the consolidated wallet that signs the artist's move for a
     start.
   - `starterRequest` writes a start as a request file for the reference keeper's `--starts`
     folder.
   - `independentStartNoBid` starts an Independent Stream work with no bid.
   - `restart` offers an unsold work again. `-ExpectRevert` records a refusal: too early, or a
     6529 Stream sale.
   - `clock` saves the four words that `auctionClock` returns, under the name given with
     `-Label`.

   `restart` and `clock` are for r8 and later. On r6 and r7 `auctionClock` returns three words,
   which `clock` cannot decode. From r8 on, `EnglishAuction.restart` waits 15 minutes after the
   ended sale's end; on r6 and r7 it has no such wait.
8. Open [the gate](sepolia/open-gate.md), on a test instance only. `flows.ps1 -Step gateDeploy` creates
   [`SepoliaOpenGate`](sepolia/SepoliaOpenGate.sol), and `-Step gateGrant` has the network Safe
   grant it `CURATION_SIGNER` and `PLATFORM`, with no delay. Any wallet can then run the curated
   path with no curation step. `-Step gateRevoke` closes the gate. The gate refuses every chain
   but Sepolia and a local development chain, and it must never be deployed on mainnet. Open it
   after the read-back and the record: the grants are governance changes, so
   `VerifyCore.s.sol` then passes at the head only with `ALLOW_GOVERNANCE_CHANGES=1`.

## Operating procedures

These procedures are the network's current practice. The contracts enforce who can make
each call and after what delay. They do not enforce when the network makes a call, or the
points of care. The
[governance spec](../docs/spec/governance.md) sets the rules, and the
[role matrix](../docs/audit/roles.md) says which role can call each function.

### Modules and minters

`Stream6529`, `StreamEditions6529`, `StreamDirectory6529` and every Independent Stream token hold
their rules in replaceable modules, in named slots: `RENDERER`, `TERMS` and `RECORDS` on the tokens;
`ACCOUNTS`, `INDEPENDENT_STREAM`, `INDEPENDENT_TERMS` and `INDEPENDENT_RECORDS` on
`StreamDirectory6529`. Sale contracts are minters.

| Step | Call | Who | When |
| --- | --- | --- | --- |
| Announce a module | `proposeModule(slot, module)` | The network | Any time; the module must have code. It becomes ready `moduleDelay` later. A new proposal for the same slot replaces the pending one |
| Activate it | `activateModule(slot)` | Anyone | From the ready time |
| Withdraw an announcement | `cancelModule(slot)` | The network | At once, before the module takes effect; the installed module stays |
| Remove a module | `removeModule(slot)` | The network | At once; it also clears a pending proposal |
| Add a minter | `addMinter(minter)` | The network | Active `moduleDelay` later |
| Remove a minter | `removeMinter(minter)` | The network | At once. It still finishes the sales it started |
| Rescue a token | `Stream6529.rescue(tokenId, to)` | The network | `rescueDelay` after its minter was removed, for a token with no outcome |
| Rebind an edition | `StreamEditions6529.rebind(editionId, minter)` | The network | `rebindDelay` after its minter was removed, for an edition with no seal |

An Independent Stream token's own `RENDERER` slot is its artist's. A finalized work keeps the
renderer it pinned whatever the slot holds later.

### The four settings

Each is a value stored in a permanent contract. The network changes it with no delay, and
every change emits an event with the old and the new value. The three delays take any value
including zero. `setUnclaimedPeriod` refuses a period under 30 days
(`UnclaimedPeriodTooShort`). A pending module keeps the ready time it was given.

| Setting | Contract | Setter | Launch value |
| --- | --- | --- | --- |
| `moduleDelay` | `Stream6529`, `StreamEditions6529`, `StreamDirectory6529` (each its own) | `setModuleDelay` | 604,800 s (7 days) |
| `rescueDelay` | `Stream6529` | `setRescueDelay` | 1,209,600 s (14 days) |
| `rebindDelay` | `StreamEditions6529` | `setRebindDelay` | 1,209,600 s (14 days) |
| `unclaimedPeriod` | `StreamDirectory6529` (read by the escrow, the split ledger and both auctions) | `setUnclaimedPeriod` | 15,552,000 s (180 days) |

The launch values are in `config/genesis.core.example.json` (`settings`) and read back by
`VerifyCore`. On Sepolia every network call goes through the Safe (`flows.ps1 -Step safeCall`).

### Points of care

- Independent Stream tokens: their `rescue`, `setRescueDelay`, `rebind` and `setRebindDelay`
  pass only for a role member who calls directly, with no delay. The token asks the manager
  whether the caller is allowed to call the matching `StreamDirectory6529` function
  immediately. Keep those `StreamDirectory6529` roles at no delay: adding one would lock these
  functions, scheduled calls included.
- Editions: a sale contract can close a work's edition for good by sealing it at zero
  (`StreamEditions6529.seal(editionId, 0)` with no copies minted). Add only sale contracts that
  seal at the count sold.
- Replacing modules ([checklist](../docs/operations/replacing-modules.md)): a replacement accounts module must serve every existing account under its
  existing ID (wallets, payout addresses, freezes). It does so by reading through to the module
  it replaces or by importing its accounts. A test must prove this before the module is
  announced; [`AccountsSuccessor.t.sol`](../test/integration/AccountsSuccessor.t.sol) is the
  model. A replacement mint policy starts with no content releases and no barred items: a
  burned work's content stays unmintable until the network releases it again there. A new
  instance needs its role-map entries.
- Media locations: a finalized work's content hashes are fixed in `StreamWorkFacts6529`, a
  permanent contract. The replaceable delivery module (`WorkRules.setDelivery`) decides where
  its off-chain copies are served from.
- Unclaimed shares: an artist payee who cannot release (a frozen account, or one whose payout
  address does not resolve) can still be marked, and the share forfeited to the network after
  `unclaimedPeriod`.

### Handing the network over

`acceptNetwork` moves the network address and the five network roles. It does not revoke any
operational role, a grant to the outgoing network's own address included, and it does not
change the brake. The incoming network works from the
[handover checklist](../docs/operations/network-handover.md): it lists the holders from the
manager's logs (`VerifyCore.s.sol --sig "holders()"`), revokes what was not agreed and replaces
the brake.

### Pauses and disputes

- A pauser pauses with no delay, and the network unpauses with no delay.
- A pauser pauses one 1/1 sale for a dispute (`pause(saleId, disputeRef)`), once per sale, for
  at most `MAX_PAUSE` (3 days). The network resumes it, or cancels it citing the latest dispute
  outcome the platform recorded in the statement log.

### Keepers

Every keeper step is permissionless. The reference keeper ([`keeper/`](../keeper/README.md))
does six things:

- it starts 1/1s through `SaleStarter` (auction, vaults and record in one transaction);
- it opens the edition auction beside every edition master;
- it settles both auctions;
- it finalizes records after the notice;
- it deploys missing vaults;
- it sends credits that waited `unclaimedPeriod` to the network.

## Environment reference

| Variable | On anvil | Off anvil (Sepolia) |
| --- | --- | --- |
| `GENESIS_CONFIG` | `config/genesis.core.example.json` | Required |
| `DEPLOY_NAMESPACE` | `keccak256("6529-stream/core")` | Required |
| `NETWORK_FEE_RECIPIENT`, `MUSEUM`, `MARKETPLACE_OWNER` | Placeholders | Required |
| `MANIFEST_PATH` or `MANIFEST_DIGEST`, `MANIFEST_URI` | A placeholder digest | Required (`MANIFEST_PATH` is hashed with SHA-256) |
| `AUCTION_DURATION` | 24 hours | Optional; a testnet round can shorten the 1/1 auction to 1 hour, as r10 did. r11 to r13 leave it unset and run 24 hours |
| `ACCEPT_NETWORK` | `1` accepts in the same run | Leave unset: the Safe accepts |
| `VRF_COORDINATOR`, `VRF_SUBSCRIPTION_ID`, `VRF_KEY_HASH`, `VRF_NATIVE_PAYMENT`, `VRF_CALLBACK_GAS_LIMIT` (200,000), `VRF_CONFIRMATIONS` (3), `VRF_RETRY_DELAY` (3 days) | Unset: no entropy module | The round's subscription |
| `DELEGATION_CONTRACT` | A mock is deployed | Unused: the official Sepolia deployment |
| `DEPLOYMENT` | (`VerifyCore.s.sol`) the record to read back | Same |
| `LOG_BLOCK_RANGE` | (`VerifyCore.s.sol`) blocks per `eth_getLogs` request, 5,000 | Same; lower it for an endpoint with a smaller limit |
| `ALLOW_GOVERNANCE_CHANGES` | (`VerifyCore.s.sol`) unset: a difference between the manager's logs and the genesis file fails, and so does a pending network transfer | `1` prints each difference and goes on, for an instance changed on purpose |
