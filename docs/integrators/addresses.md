# Addresses

6529 Stream is deployed on Sepolia only. Each instance there has a deployment record that pins
every contract's address and code hash, and you read the addresses from that record:

```sh
jq -r '.Stream6529' deployments/11155111/core-1797299760.json
# 0x44eDf7d0424D3692A31884313B38984A8F06dA8D
```

The Sepolia instances are testnet rehearsals of pre-audit code, with throwaway signers
([project status](../../README.md#status)). Do not send them value you care about.

| Network | Chain ID | Instance | Source | Record |
| --- | ---: | --- | --- | --- |
| Ethereum mainnet | 1 | Not deployed | | |
| Sepolia | 11155111 | r13 (current instance, open gate) | `main` at `83b9ac91` | [`core-1797299760.json`](../../deployments/11155111/core-1797299760.json) |
| Sepolia | 11155111 | r12 (earlier instance, open gate) | `main` at `75eb6977` | [`core-1796927916.json`](../../deployments/11155111/core-1796927916.json) |
| Sepolia | 11155111 | r11 (earlier instance, open gate) | `main` at `aa6fa59b` | [`core-1796556948.json`](../../deployments/11155111/core-1796556948.json) |
| Sepolia | 11155111 | r10 (earlier instance, open gate) | `main` at `c6d49658` | [`core-1795871904.json`](../../deployments/11155111/core-1795871904.json) |
| Sepolia | 11155111 | r9 (earlier instance, open gate, earlier name) | `main` at `355a7a71` | [`core-1795840548.json`](../../deployments/11155111/core-1795840548.json) |
| Sepolia | 11155111 | r8 (earlier instance) | `main` at `961bc956` | [`core-1795440624.json`](../../deployments/11155111/core-1795440624.json) |
| Sepolia | 11155111 | r7 (reference instance) | `main` at `5de6abaa` | [`core-1795423896.json`](../../deployments/11155111/core-1795423896.json) |
| Sepolia | 11155111 | r6 (module-swap test instance) | `main` at `2aac8579` | [`core-1795412520.json`](../../deployments/11155111/core-1795412520.json) |
| Sepolia | 11155111 | r5 (superseded) | `main` at `ca02473` | [`1795338612.json`](../../deployments/11155111/1795338612.json) |

r6 to r13 run the plain core ([ADR 0010](../adr/0010-plain-permanent-core.md)), the design the
integrator pages describe. They are eight separate deployments with different addresses, so use
one instance's record throughout and never mix two. They share the network Safe, the holders'
keys and the VRF subscription.

r5 runs the design that preceded the plain core, and its contracts do not implement the
interfaces the integrator pages describe. Rounds r1 to r4 ran earlier designs still. Their records stay in
[`deployments/11155111/`](../../deployments/11155111), described in the
[Sepolia README](../../deployments/11155111/README.md).

## Which instance to use

- r13 is the instance for a test page. It uses every launch default, so its 1/1 English
  auction runs 24 hours and its edition auctions have a breadth margin of zero. It is **not
  curated**: a test-only contract, `SepoliaOpenGate` at
  `0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A`, holds `CURATION_SIGNER` and `PLATFORM`, so any
  wallet can register a package and create a collection without a curation step
  ([The open gate](../../script/sepolia/open-gate.md)). The gate refuses every chain but
  Sepolia and a local development chain, and must never be deployed on mainnet. Governance is
  otherwise as genesis installed it. The ABIs in [`abi/`](../../abi/) are r13's.
- r12 is open in the same way, through its own `SepoliaOpenGate` at
  `0x247c07467B9bcEC064b7cC9E0836381DC96DCE02`. It runs the code of `v1.0.0-rc.4`, from before
  the changes merged between `75eb6977` and `83b9ac91`, and its edition auctions have a
  breadth margin of 10%. Three entries of its ABIs differ from r13's:
  - `editionOf` of the editions contracts returns one member fewer: it has no
    `royaltyRateLocked`;
  - `IndependentStreamRegistry.itemOf` returns one member fewer: it has no `approver`;
  - the `ItemApproval` event has no indexed `wallet`, so its topic differs.

  Everything else that r13's ABIs hold and r12's do not is an added function, event or
  error. Three interface IDs changed with them: those of `IEditions`, `ITerms` and
  `IIndependentStream`. The editions contracts report `IEditions` through ERC-165, so
  `supportsInterface` answers true for `0xb4dad938` on r12 and for `0x9d3473c7` on r13. An
  Independent Stream 1/1 token reports `IIndependentStream`: `0x38e21cce` on r12 and
  `0x97b531fb` on r13. Take r12's ABIs and interface IDs from the `v1.0.0-rc.4` tag.
- r11 is open in the same way, through its own `SepoliaOpenGate` at
  `0x6AF9db18fbcA636e4b88C2Dc62a4C6010F962435`. It runs the code from before the changes merged
  between `aa6fa59b` and `75eb6977`, with r12's launch defaults.
- r10 is open in the same way, through its own `SepoliaOpenGate` at
  `0xD40A02677136bd5F147775FC2C143d90c42A424F`. It is the first instance of the renamed code,
  so its records and signing domains say 6529 Stream, as those of r11 to r13 do. Its 1/1
  English auction runs 1 hour (`AUCTION_DURATION=3600`), where theirs runs 24 hours.
- r9 is open in the same way, through its own `SepoliaOpenGate` at
  `0x843d8DCdD279215225f39AFCA33a5Fd4E84370Ac`. It was deployed before the rename of
  28 November 2026, as was every instance before it. Each of them keeps the protocol's earlier
  name, "6529 Works", in its records and in every signing domain (for example
  `6529 Works Package Registry`). r9's signing domains therefore differ from those of r10 to
  r13, and a page built for r9 does not sign for them.
- r8 is curated: only its curation signers approve packages.
  Its permanent contracts are the same source as r7's. Its modules carry the fixes of
  `961bc956`:
  - an edition sale no longer follows a 1/1 offered again;
  - `EnglishAuction.restart` waits 15 minutes after the ended sale's end;
  - `auctionClock` answers a fourth value, when the work was last offered again;
  - `EconomicsResolver` refuses a zero fee recipient;
  - `IndependentStreamRegistry.setEntropyModule` refuses an address with no code.

  Governance is as genesis installed it.
- r7 shows the behavior before those module fixes. Governance is as genesis installed it.
- r6 runs the same contracts as r7 and is kept for the module swap: a renderer is announced
  for `Stream6529`'s `RENDERER` slot and can be activated from 30 November 2026,
  06:18:12 UTC.

## Checking an instance yourself

### Code

[`script/VerifyCore.s.sol`](../../script/VerifyCore.s.sol) reads back the module slots, the
minters, the settings, the stored configuration, the epoch-0 manifest and the governance
configuration from the chain. It then deploys the same build again in memory from the record's
`forkBlock` and compares every contract's address and runtime code with the chain's.

You need Foundry and an endpoint that serves the state of `forkBlock` and `eth_getLogs` from
`forkBlock` to the latest block, such as an archive endpoint.

1. Check out the instance's source commit, from the Source column of the table above.
2. Copy into that checkout, from `main`, the instance's record and its `config/sepolia-rN/`
   directory. The source commit does not hold the record, which was written after the
   broadcast. For r7 to r13 it does not hold the `config/sepolia-rN/` directory either.
3. Export the variables of the instance's `deploy.env` into your shell, for example
   [`config/sepolia-r13/deploy.env`](../../config/sepolia-r13/deploy.env). r13's file sets no
   `AUCTION_DURATION`, so first unset one left in the shell by an earlier instance: the
   read-back compares the auction's duration with it.
4. Set `DEPLOYMENT` to the instance's record, for example
   `deployments/11155111/core-1797299760.json`.
5. Run the script:

   ```sh
   forge script script/VerifyCore.s.sol --rpc-url https://sepolia.gateway.tenderly.co
   ```

The last thing the script logs is `runtime code equal to the build's, contracts:` and the
number of contracts it compared, so a passing run ends with that line. The line is quoted from
the script's source and not from a run. A failed comparison stops the run and names what
differs. The
[runbook](../../script/README.md#4-after-the-broadcast) describes every check. The script
checks the state genesis left, so how you run it depends on what has changed since:

| Instance | How to run it |
| --- | --- |
| r7, r8 | At the chain's head. Both are kept in the genesis state. |
| r9 to r13 | At the head with `ALLOW_GOVERNANCE_CHANGES=1`, which prints the two role grants to the gate. Each passed without it at the head before those grants. |
| r6 | At a block before the renderer announcement, with `--fork-block-number 12193897`. A run at the head stops at `Stream6529.RENDERER announced at genesis` ([Reading r6 back later](../../deployments/11155111/README.md#reading-r6-back-later)). |

r6, r7 and r8 passed the script on 23 November 2026, r9 and r10 on 28 November 2026, r11 on
6 December 2026, r12 on 10 December 2026 and r13 on 15 December 2026.
Sourcify holds an exact match, for both the runtime and the creation code, for all 35
contracts of each of r6 to r13.

### Governance

The run under [Code](#code) also reads back the governance configuration. The genesis policy
each instance installed is committed under `config/`, for example
[`config/sepolia-r13/genesis.json`](../../config/sepolia-r13/genesis.json).
[`tools/gen_role_matrix.py`](../../tools/gen_role_matrix.py) generates the
[role matrix](../audit/roles.md) from the genesis configuration on `main`,
`config/genesis.core.example.json`.

### Settings

Read the four waiting periods from the chain. For example, on r13's `Stream6529`:

```sh
cast call 0x44eDf7d0424D3692A31884313B38984A8F06dA8D "moduleDelay()(uint48)" --rpc-url "$RPC_URL"
# 604800 [6.048e5]
```

That answer, read on 15 December 2026, is 7 days in seconds. The network can change the four
settings, so they can differ from their launch values.

| Setting | Read it on | Launch value |
| --- | --- | ---: |
| `moduleDelay()` | `Stream6529`, `StreamEditions6529` and `StreamDirectory6529`, each with its own | 7 days |
| `rescueDelay()` | `Stream6529` | 14 days |
| `rebindDelay()` | `StreamEditions6529` | 14 days |
| `unclaimedPeriod()` | `StreamDirectory6529` | 180 days |
