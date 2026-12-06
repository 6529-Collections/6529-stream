# script/local

One command deploys 6529 Stream on a fresh `anvil` node, takes one curated work from upload to
payout, sells one Independent Stream work and swaps one module:

```bash
bash script/local/walkthrough.sh
```

You use it to learn the protocol, or to check a change against
[`DeployCore.s.sol`](../DeployCore.s.sol), the script that also deploys to Sepolia. To deploy to
Sepolia, follow the [runbook](../README.md).

Before you run it:

- Install `forge`, `cast` and `anvil`, and Python 3.12 or later. CI runs it on Python 3.12.13.
- Run `forge build`.
- Work from the repository root, in bash (Git Bash on Windows).
- Leave port 8545 free, or set `WALKTHROUGH_PORT` to a free port. The script starts and stops
  its own node, and exits before it starts one if something already answers on the port.

When every step has passed, the script prints `=== Done` and the path of the deployment record.
It exits non-zero at the first failed step and prints that step's output. CI runs it after the
build, in the `Local walkthrough` job.

| File | What it is |
| --- | --- |
| [`walkthrough.sh`](walkthrough.sh) | Starts `anvil`, deploys 6529 Stream, accepts the network, reads the deployment back, runs the four phases with the clock moved between them, and stops the node |
| [`make_genesis.py`](make_genesis.py) | Writes `config/local/genesis.core.anvil.json`, a git-ignored copy of the committed policy (`config/genesis.core.example.json`) with anvil's test accounts as the network and holders |
| [`Walkthrough.s.sol`](Walkthrough.s.sol) | The flow, as a forge script with four entry points: `curate()`, `settle()`, `editions()` and `swap()` |

## What it runs

1. The script runs [`DeployCore.s.sol`](../DeployCore.s.sol) with the local genesis file, anvil
   account 14 as the fee recipient and `ACCEPT_NETWORK=1`, so the network (anvil account 1)
   accepts in the same run. The deploy script writes the record to
   `deployments/31337/core-<timestamp>.json`, which is git-ignored.
2. [`VerifyCore.s.sol`](../VerifyCore.s.sol) reads every contract of the record back. It then
   deploys the same build again in memory from the block before the deployment and compares
   every contract's runtime code. It checks:
   - the addresses each contract stores for the others, and the genesis modules and minters;
   - the four settings (`moduleDelay`, `rescueDelay`, `rebindDelay` and `unclaimedPeriod`) at
     their launch values;
   - the effect of each wiring call that genesis made, and the governance configuration;
   - the auctions' stored configuration and the ETH increment floor;
   - the tokens' `MinterAdded` logs, which must name the two genesis minters and nothing else.

   The [runbook](../README.md#4-after-the-broadcast) describes each check.
3. Phase 1 runs `curate()`:
   - The platform key creates a collection.
   - The artist stores a small SVG and a JSON record in the content store.
   - The curation signer at anvil account 2 signs the package root, the keeper registers the
     package, and the curator appends the curation evidence statement.
   - The artist accepts the package, which creates the artist's account, and signs "move to
     Stream".
   - Bidder A starts the 1/1 auction with a 0.1 ETH bid. The work is minted into the auction's
     custody.
   - The keeper opens the edition auction beside it, which creates the edition and deploys the
     seller and royalty vaults. Two accounts bid for copies.
   - Bidder B bids 0.2 ETH on the 1/1.
   - The keeper opens the work's record in `StreamWorkFacts6529`.
   - The artist deploys an Independent Stream 1/1 contract from the approved template, lists it
     in the Independent Stream module and approves one work. Bidder B starts that work's auction
     with a 0.06 ETH bid.
4. Phase 2 runs `settle()` 24 hours later. The keeper settles both 1/1 auctions, and bidder B
   owns both works. Bidder A claims the outbid refund. The artist finalizes both records, which pins the
   current renderer. The script checks that the 6529 Stream work's `tokenURI` is not empty, and
   prints its length and first 60 characters. The network proposes a second renderer for
   6529 Stream.
5. Phase 3 runs `editions()` one hour later. The keeper settles the edition auction at one clearing
   price, and both bidders claim their copies and refunds. The artist releases the seller vault,
   and the network's fee vault forwards the fees to the fee recipient.
6. Phase 4 runs `swap()` once `moduleDelay` has passed. The keeper, which holds no role,
   activates the proposed renderer. The finalized work keeps the renderer it pinned.

The accounts are anvil's defaults (mnemonic `test test ... junk`), which are public test keys.
The node starts with 20 accounts:

| Index | Account |
| --- | --- |
| 0 | Deployer |
| 1 | Network: every network role |
| 2, 3 | Curation signers |
| 4 | Platform |
| 5 | Curator |
| 6 | Artist |
| 7, 8 | Bidders A and B |
| 9 | Keeper, and an edition bidder |
| 10 to 12 | Pausers (no transactions) |
| 13 | Storage operator (no transactions) |
| 14 | Network fee recipient (no transactions) |

## Notes for developers

- The phases broadcast with `--skip-simulation`, so each transaction's gas limit is the node's
  `eth_estimateGas`. Forge's own estimate is the gas used times 1.3. That is too low for a call
  that checks it can forward a fixed amount of gas before it makes a call.
  `EnglishAuction.settle` is one: it forwards `DELIVERY_GAS` (300,000) to deliver the work. With
  forge's limit the transaction reverts on chain although the simulation passed. If your client
  sends `settle`, take its gas limit from `eth_estimateGas`.
- `KEEP_ANVIL=1 bash script/local/walkthrough.sh` leaves the node running, so you can call the
  contracts with `cast`. The addresses are in the deployment record. This command reads the
  `tokenURI` of token 1:
  `cast call <Stream6529> "tokenURI(uint256)(string)" 1 --rpc-url http://127.0.0.1:${WALKTHROUGH_PORT:-8545}`.
  The URL uses the node's port: `WALKTHROUGH_PORT` if you set it, otherwise 8545.
- The local deploy has no entropy module, so the walkthrough runs no VRF seed. It also runs no
  dispute, identity change, rescue, rebind or credit expiry. The
  [tests](../../test/README.md) cover all six on the same contracts.
