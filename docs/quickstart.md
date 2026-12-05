# Quickstart

You build the contracts, run the tests and the CI checks, and then run a script that sells two
works on a local node: one curated work with its edition, and one Independent Stream work. Run
every command from the repository root.

> Pre-audit. See the [project status](../README.md#status).

## Prerequisites

| Tool | Version | Notes |
| --- | --- | --- |
| [Foundry](https://book.getfoundry.sh/getting-started/installation) (`forge`, `cast`, `anvil`) | v1.7.1, as CI pins it | `foundryup --install 1.7.1`. Forge downloads solc 0.8.37 itself on the first build. |
| Python | 3.10 or later | CI runs the tools on 3.12.13, and no other version is tested. The tools use the standard library only. The docs write `python`. Where your system has only `python3`, use that. |
| Git | any recent | The OpenZeppelin and forge-std libraries are git submodules. |
| Bash | any | For the local walkthrough. On Windows, use Git Bash. The other commands also work in PowerShell. |

## 1. Clone and build

```bash
git clone --recurse-submodules https://github.com/6529-Collections/6529-stream.git
cd 6529-stream
forge build
```

- If you cloned without submodules, run `git submodule update --init` first.
- The first build compiles every file and runs solc as a single job, so it is the slowest.
  Later builds compile only what changed.
- `forge build` also lints `src/` and `script/`. The build output leaves out three lints:
  `unsafe-typecast`, `incorrect-shift` and `block-timestamp`. Every hit of theirs was reviewed,
  and `foundry.toml` gives the reason for each. When you review a change to `src/`, list their
  hits with `forge lint --only-lint unsafe-typecast incorrect-shift block-timestamp`.

## 2. Test

```bash
forge test --no-match-test "^invariant"      # unit, fuzz and integration
forge test                                    # everything, the invariant campaigns included
```

- The stateful invariant campaigns (256 runs of depth 128 each) take most of the full run's
  time. CI runs them in parallel test jobs. Use the first command while you work and the full
  run before a pull request.
- The fork tests are skipped unless you set an RPC URL ([fork tests](../test/fork/README.md)).
  The test that writes the keeper's fixture skips itself unless `KEEPER_FIXTURE_DIR` is set.
  The keeper's own tests run it.
- [Testing](testing/README.md) and the [test map](../test/README.md) say how to run one file,
  one contract or one test, and describe every other layer of the suite.

## 3. Run the CI checks

```bash
forge fmt --check
python tools/check_budgets.py --profile default   # rebuilds with sizes; slow after a change
python tools/check_genesis.py                     # about 1 minute (one forge inspect per contract)
python tools/check_natspec.py
python tools/check_docs_facts.py --artifacts out  # after forge build
python tools/check_markdown_links.py
python tools/gen_role_matrix.py --check
```

[Testing](testing/README.md#what-ci-runs) says what each gate checks and what else CI runs.

## 4. Run the whole system locally

```bash
bash script/local/walkthrough.sh
```

The script starts its own `anvil` node on port 8545. If another node answers there, the script
stops with `Something already answers on <url>`: stop that node, or set `WALKTHROUGH_PORT` to a
free port. The script takes about a minute after the build and runs these steps:

1. It deploys every contract with [`script/DeployCore.s.sol`](../script/DeployCore.s.sol),
   installs the genesis configuration with anvil's test accounts as the network and the role
   holders, and has the network accept (`ACCEPT_NETWORK=1`).
2. It reads every contract back with [`script/VerifyCore.s.sol`](../script/VerifyCore.s.sol).
3. It runs phase 1. The artist stores content on-chain. The keeper registers a curated
   package, and the artist accepts it. A bidder starts the 1/1 auction with a bid, the keeper
   opens the edition auction beside it, two accounts bid for copies, and a second bidder
   outbids the first on the 1/1. The artist also deploys an Independent Stream 1/1 contract,
   lists it and approves one work, and a bidder starts that work's auction with a bid.
4. It moves the clock 24 hours and runs phase 2. The keeper settles both 1/1 auctions, the
   outbid bidder claims the refund, the artist finalizes both records, `tokenURI` returns the
   JSON, and the network proposes a second renderer.
5. It moves the clock one hour and runs phase 3. The keeper settles the edition auction at one
   clearing price, and both bidders claim their copies and refunds. The artist releases the
   seller vault, and the network's fee vault forwards the fees to the fee recipient.
6. It moves the clock past `moduleDelay` and runs phase 4, in which anyone activates the
   proposed renderer.

Every account is one of anvil's default test accounts, and the script uses no real key.
[`script/local/`](../script/local/README.md) says what each phase does and prints, and how to
explore the node afterwards. To deploy by hand instead, follow the runbook's
[local dry run](../script/README.md#local).

The run has succeeded when the script prints the step `Done` and then a line that starts
`Deployment record: deployments/31337/core-<timestamp>.json`. The script exits with a non-zero
status at the first failed step, and a failed `forge` step prints its output first.
