# Reference keeper

[`keeper.py`](keeper.py) is a reference implementation of the permissionless steps that keep
6529 Stream sales moving. It is standard-library Python that reads the chain over JSON-RPC and
sends transactions with Foundry's `cast send`.

> Pre-audit reference code. It has no monitoring, alerting, retry schedule, gas-price policy or
> key management. Use it to learn what a keeper does, to test locally, or as the starting
> point of your own.

## What it does

Each run reads the deployment's event logs from `--from-block` and the contracts' views, and
keeps no state of its own between runs. It decides which steps are due now, simulates each
with `eth_call`, and sends only those that would succeed. A step someone else already took is no longer due, so two
keepers, or a keeper and anyone else, can run side by side. Run it on a schedule, every few
minutes. Each run picks up where the chain is.

The keeper handles sales in ETH only. It depends on two waiting periods that are network
settings, so it reads them on every run and never assumes their values. They are the unclaimed
period (`StreamDirectory6529.unclaimedPeriod()`, 180 days at launch) and the rescue period
(`Stream6529.rescueDelay()`, 14 days at launch).

| Step | When it is due | Call |
| --- | --- | --- |
| `start` | A request in `--starts` whose content has no live token | `SaleStarter.start(auction, stream, mintData, media)`: the sale, the work's vaults and its record in one transaction |
| `start`, already started | Someone started the same item directly, so `SaleStarter.start` would revert | `SplitFactory.createWallet` for each missing vault and `StreamWorkFacts6529.open(stream, tokenId, item, media)`, all permissionless |
| `open` | An edition master's 1/1 has started and is not cancelled, its edition sale is not open, and at least `softWindow` is left before that sale's close ([EA-25](../docs/spec/editions-and-sales.md#rules-and-invariants)) | `UniformEditionAuction.open(editions, tokenId, abi.encode(item, packageRoot, proof))`, which also creates the edition |
| `settle` | A 1/1 auction has ended | `EnglishAuction.settle(saleId)` |
| `editions` | An edition sale is past its close (or its 1/1 was cancelled) and not settled | `settle(saleId, settlementOrderFor(saleId, keeper))`, repeated until it returns true; the settlement seals the edition at the count sold |
| `abandon` | `abandonable(saleId)` is true (21 days after the close, when the 1/1 never completed) | `abandon(saleId)` |
| `adopt` | The network moved an edition to the edition auction (`EditionRebound`) and it has no sale there | Nothing is sent: `adopt` is the network's action. The keeper prints it |
| `finalize` | A work's finalize notice has come due (`WorkRules.FINALIZE_NOTICE`, 14 days) | `WorkRules.finalize(token, tokenId, 0)` |
| `vaults` | A work's seller vault, or its royalty vault, is not deployed | `SplitFactory.createWallet(payees, 0)`, once for each missing vault |
| `attest` | An opened work is not marked complete on chain | `ContentStore.attestComplete(fileId, 512)` for each media file not yet walked, then `StreamWorkFacts6529.markOnChainComplete(token, tokenId)`. A file with a missing chunk is skipped until the chunk is written |
| `expire` | Money credited in either auction, or in the revenue escrow, has itself waited the unclaimed period | `EnglishAuction.expireCredit(account)`, `UniformEditionAuction.expireCredit(account, 0)`, `RevenueEscrow.expire(wallet, 0)` |
| `forfeit` | A split-vault mark the payee has not released up to is older than the unclaimed period | `SplitFactory.forfeit(payees, salt, 0, index)` |
| `rescues` | A removed minter still holds an unsold token, and the rescue period has passed since the removal | Nothing is sent: `Stream6529.rescue(tokenId, to)` is the network's action. The keeper prints it |
| `release` (opt-in, `--release`) | A fixed payee of a split vault has ETH to release | `ClaimRouter.claim(claims, true)` in batches of at most `MAX_CONTINUE_CLAIMS` (8) |
| `mark` (opt-in, `--mark`) | A payee other than the network has ETH releasable and no pending mark | `SplitFactory.mark(payees, salt, 0, index)`, which starts the payee's unclaimed period |
| `notice` (opt-in, `--notice`) | A work's first sale has an outcome and it has no finalize notice | `WorkRules.finalize(token, tokenId, 0)` from a non-artist, which records the notice |

A split vault is the contract the code calls a split wallet (`createWallet`).

`open` follows the rule of `UniformEditionAuction.open`. The contract takes the open until the
edition sale's close, which is `CLOSE_OFFSET` (15 minutes) after the 1/1's end. The window stays
open after the 1/1 has settled. While the 1/1 is paused for a dispute, the contract takes the open
at any time. It never takes one beside a cancelled 1/1. The keeper reads `CLOSE_OFFSET` and the
1/1's end from the chain.

`vaults` builds the seller vault from the item's payees. It builds the royalty vault from the
seller vault, the network fee recipient and the sale's fee share, and sends that creation only
when the list gives the work's royalty receiver.

`release` leaves the network's own index out of a batch that releases another payee of the
same vault.

`mark` and `notice` start clocks that move money or fix a record, so they run only when asked.

The rules behind each step are in the specification, under
[sales](../docs/spec/stream-and-auctions.md), [editions](../docs/spec/editions-and-sales.md)
and [payouts](../docs/spec/economics-and-payouts.md), and in
[Buying, bidding, settling and claiming](../docs/integrators/buying-bidding-settling.md).

### Expiry: only money that has waited

Both auctions keep one credit per account under one rule (`src/libraries/AgedCredits.sol`): a
total, the part that has been waiting (`aged`) and when it started (`since`). Only `aged` can go
to the network, once `since` plus the unclaimed period has passed. Money credited later waits
on its own. The keeper reads `creditOf(account)` from the edition auction and `expiresAt(account)`
(`since` plus the period) from the English auction. The escrow keeps its own windows, and the
keeper asks it what an expiry would move now (`expirableAt(wallet, 0, now)`).

The keeper finds the escrow's wallets in two of its logs. A deposit logs `Credited` for the
wallet. `RevenueEscrow.recover` moves a credit to a replacement wallet and logs `Recovered`, with
no `Credited` for the replacement, so the keeper reads the replacement from `Recovered`.

### Start requests

A start needs the artist's signed move, which only exists off chain. Each file in `--starts`
is one request:

```json
{
  "mintData": "0x...  abi.encode(StreamMintRequest(packageRoot, item, proof, move))",
  "media": "0x...     abi.encode(MediaFile[]), in the order the item's mediaHash commits to",
  "proof": "0x...     optional: abi.encode(bytes32[]), the item's Merkle proof for the edition sale's open (default: the proof in mintData)"
}
```

The keeper reads the item, its payees and its content hash out of `mintData`. It assumes the
standard (canonical) ABI encoding that `abi.encode` and ethers produce.

A burned token is not live. `Stream6529.tokenOfContent` keeps naming it and `workOf` keeps
answering for it, so the keeper asks `ownerOf`, which reverts for a burned token. A sale cancelled
for an upheld dispute burns its token. The mint policy then refuses the content until the network
releases it (`PackageRegistry.releaseContent`), and after the release it takes only another item,
whose lead artist the release names. Until the release, each run simulates the start, prints
`skip` and sends nothing. Remove the burned item's request from `--starts`: the release bars that
item for good, and the keeper matches a request to a work by content hash alone.

The `editions`, `abandon` and `expire` steps run on `UniformEditionAuction` and, when the
deployment record names it, on `IndependentEditionAuction`, the Independent Stream edition auction.
The `settle` step runs on every sale of `EnglishAuction`. The `forfeit`, `mark` and `release`
steps run on every split vault. So these steps cover Independent Stream works too.

The `attest`, `finalize` and `notice` steps cover 6529 Stream works and, when the deployment
record names `IndependentStreamRegistry`, the opened records of Independent Stream works. The
keeper reads the 1/1 tokens the registry lists from its `Registered` logs, and their records
from the `RecordOpened` logs of `StreamWorkFacts6529`. A token the network has delisted stays
covered, because its works keep their records. The label of such a step names the token's
address.

`StreamWorkFacts6529` opens a record for any contract that answers `itemHashOf`. The keeper
acts only on the records of `Stream6529` and of the listed tokens. For the record of any other
contract it sends nothing and reads no view.

The `start`, `open`, `adopt`, `vaults` and `rescues` steps cover 6529 Stream only. The keeper
does not start an Independent Stream sale or open its edition sale.

### What it does not do

- It does not watch for anything between runs, alert anyone, or retry on a schedule.
- It does not bid, claim on anyone's behalf (except the fixed-payee pushes of `--release`), push
  edition claims (`claimBidFor`), flush the escrow, or call `settleOrRefund` for an Independent
  Stream sale that will not settle.
- It does not page `settlementOrderFor` for large edition books.
- It holds no role: anything it sends, anyone may send. Its key only pays gas. It prints
  network actions (`rescue`, `adopt`) and never sends them.
- It never reads, prints or accepts a private key. Foundry signs: `--account <name>`
  uses a keystore created with `cast wallet import` (cast asks for the password, or reads
  `--password-file`), and `--unlocked` lets a local node sign with its own accounts.

## Run it

You need Foundry (`forge`, `cast`, `anvil`) and Python 3.10 or later.

You also need a deployment record: the JSON file that `script/DeployCore.s.sol` writes,
`deployments/<chain>/core-<time>.json`, which maps each contract name to its address. The local
walkthrough writes one on anvil ([script/README.md](../script/README.md)). The keeper reads the
current contract names, so on Sepolia it works with instance r6 and later. The records of r1 to
r5 use the names of their time and are kept as deployed.

```bash
# See what is due, sending nothing:
python keeper/keeper.py --rpc-url http://127.0.0.1:8545 \
  --deployment deployments/31337/core-<time>.json \
  --from 0x70997970C51812dc3A010C7d01b50e0d17dc79C8 --dry-run

# Send, signed by anvil's own account:
python keeper/keeper.py --rpc-url http://127.0.0.1:8545 \
  --deployment deployments/31337/core-<time>.json \
  --from 0x70997970C51812dc3A010C7d01b50e0d17dc79C8 --unlocked --starts ./starts

# On a public network, with a Foundry keystore:
python keeper/keeper.py --rpc-url "$RPC_URL" --deployment <record>.json \
  --from <keeper address> --account keeper
```

`--steps` picks the steps to run, comma-separated. `--from-block` sets where log reading
starts; the default is the record's `startBlock`, or 0 when the record has none. On a
long-lived chain, set it to the deployment block.

`--log-window` sets the most blocks one `eth_getLogs` request covers (default 45,000, at
least 1). For each log read, the keeper reads the latest block number once and asks for the
blocks from `--from-block` to it in consecutive windows, so set the window at or below the
node's range limit. A request that gets HTTP 429, an HTTP 5xx status or a timeout is tried
again after waits of 1, 2, 4 and 8 seconds, five tries in all. If the fifth try fails, the run
stops with that error. A JSON-RPC error reply, such as a revert or a refused block range, is
not retried, and neither is any other failure. Nothing is retried between runs.

## How it is tested

```bash
forge build
KEEPER_E2E_REQUIRE=1 python -m unittest keeper.test_keeper -v
```

[`test_keeper.py`](test_keeper.py) holds unit tests and anvil tests.

The unit tests need no node. They cover:

- the hand-written ABI encoding;
- the royalty payee ordering;
- the ClaimRouter batch rule and the mark rule;
- the expiry rule under the period in force, and an escrow credit moved by a recovery;
- the start rule for the content of a burned token;
- the open rule for each state of the 1/1 and on each side of the edition sale's close;
- the royalty vault check;
- the rescue and adopt reports;
- the attest, finalize and notice steps for a record of a listed Independent Stream token, and
  for a record of a contract the registry does not list;
- request and record parsing;
- the log windows and the request retries;
- that every function and event signature the keeper writes by hand is in the exported ABIs in
  [`abi/`](../abi/).

The anvil tests run the keeper against a deployed stack.
[`test/KeeperFixture.t.sol`](test/KeeperFixture.t.sol) deploys the whole stack with the deploy
library and the committed genesis policy. It registers a curated two-work package (an edition
master and an original). It also registers a second package of one item, which has the
original's media and a record of its own, for a start after a burn. It writes the chain state
with `vm.dumpState`. Each test loads that state into a fresh anvil node and runs the keeper with
`--unlocked`.

One test takes a full sale through these steps:

1. two starts through `SaleStarter`, and the edition sale opened;
2. a stored file marked complete on chain, and a second once its missing chunk is written;
3. bids on both auctions;
4. both 1/1s and the edition sale settled, and the edition sealed;
5. a royalty pushed through the ClaimRouter, with the network paid in the same call;
6. an outbid credit and an edition refund expired after the unclaimed period;
7. a finalize notice and the finalize after it;
8. a mark and its forfeit.

Other tests cover:

- steps someone else took first (a direct start, a settlement by a stranger);
- `--dry-run`;
- a rescue reported only after the rescue period;
- a work burned when its sale is cancelled for a dispute: the keeper starts the content again
  in another item once the network has released it, and not before;
- an edition sale opened after a stranger settled its 1/1, and not tried from the sale's close;
- an escrow credit the network recovered to a replacement wallet, which the keeper expires
  after the unclaimed period.

The burn test and the recovery test act for the network, which is one of the node's own
accounts. They schedule a delayed call in the AccessManager, move the clock past the delay and
execute it. The burn test also acts for a pauser key and the platform key of the committed
genesis policy: the test tells the node to send for them (`anvil_impersonateAccount`).

Without `anvil`, `forge` or `cast` on the PATH, the anvil tests are skipped. With
`KEEPER_E2E_REQUIRE=1` they fail instead, which is what CI sets. The fixture compiles with the
test suite through `test/Integrators.t.sol`. No test runs the keeper against a public network.
The fixture lists no Independent Stream token, so only the unit tests cover the steps for an
Independent Stream work, with logs built by hand.
