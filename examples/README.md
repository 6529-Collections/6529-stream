# Integration examples

Each example is one Foundry test file that does one common integration job against 6529 Stream,
through the real contracts.

The examples share one setup, [`ExampleBase.sol`](ExampleBase.sol). It deploys the whole system
with the deploy library that the deploy script uses,
[`script/DeployCore.sol`](../script/DeployCore.sol), and with the committed genesis policy,
[`config/genesis.core.example.json`](../config/genesis.core.example.json). The setup differs
from a real deployment in two ways: the network is one test key, and the first curation signer
is a test key, so that the examples can sign approvals.

The examples compile with the test suite, through
[`test/Integrators.t.sol`](../test/Integrators.t.sol), and run in CI. A contract change that
breaks one fails CI.

> Pre-audit. Interfaces can still change before the audit, and these examples change with them.

```bash
forge test --match-path "examples/*"                   # all of them, in about a second
forge test --match-path examples/BidInEth.t.sol -vvvv  # one, with a full call trace
```

The trace (`-vvvv`) shows every call and event of a transaction, with decoded arguments.

| Example | What it shows |
| --- | --- |
| [`ReadAWork.t.sol`](ReadAWork.t.sol) | Everything a marketplace or wallet shows for one work, read from Stream and `StreamWorkFacts6529`, with the network's settings and the modules in force |
| [`StartASale.t.sol`](StartASale.t.sol) | Starting a sale from the artist's signed move, with the proof `abi.encodePacked(wallet, signature)`: a preview first, then `SaleStarter`, and what to do when someone started the sale directly |
| [`BidInEth.t.sol`](BidInEth.t.sol) | Watching a 1/1 sale and bidding in ETH: the opening bid, the increment, the anti-snipe extension, being outbid, when a credit can expire, and claiming it |
| [`SettleASale.t.sol`](SettleASale.t.sol) | Settling a 1/1 and what each party receives, with `SaleSettled` decoded, and a work with no bid going to the museum |
| [`EditionSale.t.sol`](EditionSale.t.sol) | An edition sale beside an EDITION_MASTER's 1/1, from opening it to claiming copies and the refund |
| [`ReleaseFromASplit.t.sol`](ReleaseFromASplit.t.sol) | Releasing from split vaults, which the code calls split wallets: sale proceeds, a royalty, and a ClaimRouter batch |
| [`IndexFromEvents.t.sol`](IndexFromEvents.t.sol) | Rebuilding Stream's state and each work's record in `StreamWorkFacts6529` from logs alone, then checking both against the views |
| [`IndependentStreamDirectory.t.sol`](IndependentStreamDirectory.t.sol) | Deploying and joining an artist's Independent Stream pair, discovering Independent Stream contracts from events, and selling one Independent Stream work |
| [`ModuleSwap.t.sol`](ModuleSwap.t.sol) | What a module swap looks like to an integrator, for a renderer and for a minter |

What each example covers:

- `ReadAWork` reads the owner, what Stream stores (`workOf`, one plain struct), the work's
  collection and how the first sale ended. The price comes from the `PrimarySale` log. It then
  reads the permanent record in `StreamWorkFacts6529` (media, record file, license, pinned
  renderer), `tokenURI` and `royaltyInfo`.
- `StartASale` starts the sale through `SaleStarter`, with the vaults and the record in the
  same transaction.
- `BidInEth` shows that an outbid bid becomes a credit and is never pushed back.
- `SettleASale` shows what each party receives: the winner the token, the seller's split vault
  the price less the fee, and the network's fee recipient the fee.
- `EditionSale` opens the sale, which creates the edition. It then covers steps and escrow,
  `quote`, `clearing` and `bidOutcome`, the close following the 1/1, settlement, claiming
  copies and the refund, and pushing a claim for a bidder.
- `ReleaseFromASplit` has the artist pull sale proceeds. Its royalty release pays the
  network its share in the same call, and its ClaimRouter batch leaves the network's own index
  out.
- `IndexFromEvents` rebuilds the owners, the facts of each work, outcomes and prices, the
  content index and the supply.
- `IndependentStreamDirectory` deploys an artist's pair from the approved templates and
  joins it. It discovers Independent Stream contracts from `Registered` events, reads each
  entry, and sells one Independent Stream work through the same English auction.
- In `ModuleSwap` the network proposes a renderer (`ModuleProposed`), the proposal waits
  `moduleDelay`, and anyone activates it (`ModuleSet`). Open records then draw with the new
  renderer, and finalized ones keep their pinned one. A minter is added after the wait and
  removed at once.

The helpers of `ExampleBase.sol` do what off-chain tools do: they upload files, build a
package, produce the curation signer's approval and the artist's signatures, and move time
with `vm.warp`. The calls each example demonstrates are the ones a client makes. To make them from
another language, use the ABIs in [`abi/`](../abi/), as
[ABIs and interface IDs](../docs/integrators/abis-and-interface-ids.md) describes.
[Addresses](../docs/integrators/addresses.md) lists the contract addresses.

## The same reads with `cast`

Set `RPC_URL` and the addresses from a deployment record: `STREAM`, `FACTS` for WorkFacts,
`AUCTION`, `EDITION_AUCTION`, `EDITIONS`, `LEDGER` for SplitLedger, `DIRECTORY` and
`INDEPENDENT_STREAM`. Set `ME` to your own address, `ARTIST_ID` to an artist's ID and `TOKEN` to
the address of an Independent Stream contract. The bid signs with the Foundry keystore named
`me`.

```bash
# A work: owner, metadata, royalty, what Stream stores, and its record in WorkFacts
cast call "$STREAM" "ownerOf(uint256)(address)" 1 --rpc-url "$RPC_URL"
cast call "$STREAM" "tokenURI(uint256)(string)" 1 --rpc-url "$RPC_URL"
cast call "$STREAM" "royaltyInfo(uint256,uint256)(address,uint256)" 1 1000000000000000000 --rpc-url "$RPC_URL"
cast call "$STREAM" "workOf(uint256)((bytes32,uint160,uint32,uint32,uint8,uint8,uint8,address,uint24,bool,bytes32))" 1 --rpc-url "$RPC_URL"
cast call "$FACTS" "factsOf(address,uint256)((bytes32,bytes32,address,bool,bool,bool,bool,bool,bytes32,string,(bytes32,uint8)[]))" "$STREAM" 1 --rpc-url "$RPC_URL"

# The network's settings (read them; never assume a number) and a module slot
cast call "$STREAM" "moduleDelay()(uint48)" --rpc-url "$RPC_URL"
cast call "$STREAM" "rescueDelay()(uint48)" --rpc-url "$RPC_URL"
cast call "$DIRECTORY" "unclaimedPeriod()(uint48)" --rpc-url "$RPC_URL"
cast call "$STREAM" "moduleOf(bytes32)(address)" "$(cast format-bytes32-string RENDERER)" --rpc-url "$RPC_URL"
cast call "$STREAM" "pendingModule(bytes32)((address,uint48))" "$(cast format-bytes32-string RENDERER)" --rpc-url "$RPC_URL"

# A 1/1 sale: its derived ID, state and end, the minimum bid, your credit
SALE=$(cast call "$AUCTION" "saleIdOf(address,uint256)(uint256)" "$STREAM" 1 --rpc-url "$RPC_URL" | cut -d' ' -f1)
cast call "$AUCTION" "auction(uint256)((address,uint256,address,uint256,address,address,uint256,uint64,uint64,uint8))" "$SALE" --rpc-url "$RPC_URL"
cast call "$AUCTION" "minimumBid(uint256)(uint256)" "$SALE" --rpc-url "$RPC_URL"
cast call "$AUCTION" "claimable(address)(uint256)" "$ME" --rpc-url "$RPC_URL"

# Bid 0.1 ETH (recipient zero: the token goes to you if the bid wins)
cast send "$AUCTION" "bid(uint256,address)" "$SALE" 0x0000000000000000000000000000000000000000 \
  --value 0.1ether --account me --rpc-url "$RPC_URL"

# An edition sale: its ID, the price of a step, and what a bid of 2 at step 10 would win
ESALE=$(cast call "$EDITION_AUCTION" "saleIdOf(address,uint256)(uint256)" "$EDITIONS" 1 --rpc-url "$RPC_URL" | cut -d' ' -f1)
cast call "$EDITION_AUCTION" "stepPrice(uint256,uint256)(uint256)" "$ESALE" 10 --rpc-url "$RPC_URL"
cast call "$EDITION_AUCTION" "quote(uint256,uint256,uint256)((uint256,uint256,uint256,uint256,(uint256,uint256,uint256,uint256,uint256,uint256,bool,uint256,uint256,uint256)))" "$ESALE" 10 2 --rpc-url "$RPC_URL"

# A split vault: what a payee can release (ETH), named by its payee list and salt. A seller
# vault with the artist as its only payee: (artistId, zero account, 100% = 100,000).
cast call "$LEDGER" "releasable((uint256,address,uint32)[],bytes32,address,uint256)(uint256)" \
  "[($ARTIST_ID,0x0000000000000000000000000000000000000000,100000)]" \
  0x0000000000000000000000000000000000000000000000000000000000000000 \
  0x0000000000000000000000000000000000000000 0 --rpc-url "$RPC_URL"

# The Independent Stream entry of an Independent Stream contract
cast call "$INDEPENDENT_STREAM" "entry(address)((uint8,address,uint256,uint32,bytes32,uint32,uint8))" "$TOKEN" --rpc-url "$RPC_URL"
```

`cast call` prints large numbers with a scientific-notation suffix (`1234 [1.234e3]`), and
`cut -d' ' -f1` keeps the number. To read events, use `cast logs`:

```bash
cast logs --address "$AUCTION" "BidPlaced(uint256,address,address,uint256,uint64)" \
  --from-block <deploy block> --rpc-url "$RPC_URL"
```

## Running the jobs as a keeper

The [reference keeper](../keeper/README.md) implements the permissionless steps that keep sales
moving, with tests on a local anvil chain: start through `SaleStarter`, open edition sales,
settle, finalize, expire aged credits, forfeit marks and deploy vaults.
