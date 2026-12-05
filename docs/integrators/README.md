# Integrator guide

A marketplace, wallet, indexer or front end reads 6529 Stream through plain view functions and
events, and sends it ordinary transactions. If the system is new to you, read the three-page
[overview](../overview.md) first.

> Pre-audit. See the [project status](../../README.md#status).

There is no mainnet deployment, and an audit can still change the interfaces. Five Sepolia
instances run this design, r6 to r10. Build against r10, the current instance: a test-only gate
opens it to any wallet, with no curation step. Each of the other four serves a narrower test
([Addresses](addresses.md)).

## The pages

| Page | Read it to |
| --- | --- |
| [Reading a work](reading-a-work.md) | Show a work: `tokenURI` and `uri`, the JSON, media, editions, licenses, disputes, royalties |
| [Events and indexing](events-and-indexing.md) | Index the protocol and rebuild state from logs |
| [Buying, bidding, settling and claiming](buying-bidding-settling.md) | Start and bid on auctions, settle as a keeper, buy editions, claim |
| [ABIs and interface IDs](abis-and-interface-ids.md) | Get the ABIs, detect contracts with ERC-165, recompute digests and hashes |
| [Addresses](addresses.md) | Find the deployed contracts |

The repository also holds code you can run:

- [`abi/`](../../abi/): the exported ABIs.
- [`examples/`](../../examples/README.md): short Foundry examples of the common jobs.
- [`keeper/`](../../keeper/README.md): a reference keeper for the permissionless steps.
- [`tools/content/`](../../tools/content/README.md): the uploader and byte verifier.

## Five things to know first

1. **One permanent contract per product.** Every Stream work is a token of one ERC-721. Every
   edition is a token of one ERC-1155 and has its master's token ID. Ownership and transfers
   never depend on any other contract.
2. **Facts are plain views.** `workOf` on the token and `factsOf` on `StreamWorkFacts6529` give
   everything fixed about a work. `royaltyInfo` is two storage reads.
3. **Metadata is on-chain JSON**, built by a renderer. A finalized work's renderer is pinned.
   Call `tokenURI` with `gas` unset, or with at least 10,000,000
   ([Supply enough gas](reading-a-work.md#supply-enough-gas)).
4. **Most actions are permissionless**: start, bid, settle, open a record, upload content, flush
   the escrow, release a fixed payee.
5. **Money moves by pull.** An outbid bidder gets a credit to claim. A winner whose wallet
   refuses the NFT gets a pending delivery to claim.

## Conventions

- Rates are out of 100,000; 6.529% is 6,529.
- Sales are in ETH only.
- Gas figures are Prague gas unless they say Sepolia. Estimate on the chain you target.
- The network's waiting periods are settings: read `moduleDelay`, `rescueDelay`, `rebindDelay`
  and `unclaimedPeriod`, and do not hard-code them.
