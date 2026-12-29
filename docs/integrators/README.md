# Integrator guide

A marketplace, wallet, indexer or front end reads 6529 Stream through plain view functions and events, and sends it ordinary transactions. If the system is new to you, read the three-page [overview](../overview.md) first.

> Pre-audit. See the [project status](../../README.md#status).

**Unreleased source note.** New signed primary shares and Creator metadata labels require updated replaceable modules; published `v1.0.0-rc.5` and Sepolia r13 retain historical behavior, and r13 does not accept the tagged SDK envelope. See [Primary network share](primary-network-share.md).

6529 Stream is not deployed on mainnet, and an audit can still change the interfaces. Eight Sepolia instances, r6 to r13, run the design the integrator pages describe. Build against r13, the current instance. A test-only gate, `SepoliaOpenGate`, lets any wallet register a package and create a collection there, with no curation step. r13 uses every launch default, so its 1/1 auction runs 24 hours and its edition auctions have no breadth margin. r12 and r11 are open in the same way, with a 10% breadth margin. r10 is open too, and its 1/1 auction runs 1 hour. r9 is open under the protocol's earlier name, "6529 Works". r8 runs the curated path as it is governed, r7 shows the behavior before r8's module fixes, and r6 is kept for a module swap ([Addresses](addresses.md)).

## The pages

| Page | Read it to |
| --- | --- |
| [Reading a work](reading-a-work.md) | Show a work: `tokenURI` and `uri`, the JSON, media, editions, licenses, disputes, royalties |
| [Events and indexing](events-and-indexing.md) | Index the protocol and rebuild state from logs |
| [Buying, bidding, settling and claiming](buying-bidding-settling.md) | Start and bid on auctions, settle as a keeper, buy editions, claim |
| [ABIs and interface IDs](abis-and-interface-ids.md) | Get the ABIs, detect contracts with ERC-165, recompute digests and hashes |
| [Addresses](addresses.md) | Find the deployed contracts |
| [Primary network share](primary-network-share.md) | Encode and preview the signed per-work primary split, preserve legacy params, and coordinate rollout |

The repository also holds the ABIs and code you can run:

- [`abi/`](../../abi/): the exported ABIs.
- [`examples/`](../../examples/README.md): short Foundry examples of the common jobs.
- [`keeper/`](../../keeper/README.md): a reference keeper for the permissionless steps.
- [`tools/content/`](../../tools/content/README.md): the uploader and byte verifier.

## Five things to know first

1. Each product is one token contract, deployed once and never replaced. Every 6529 Stream work is a token of one ERC-721, `Stream6529`. Every edition is a token of one ERC-1155, `StreamEditions6529`, and has its master's token ID. The token contracts take a transfer from the owner or an approved operator, as ERC-721 and ERC-1155 set out. The one exception is `rescue`: the network can move a work that a removed minter still holds with no sale outcome, once `rescueDelay` has passed since the removal.
2. `workOf` on the token and `factsOf` on `StreamWorkFacts6529` are view functions that return everything fixed about a work. `royaltyInfo` reads the token's own storage and calls no other contract.
3. A renderer builds each token's metadata on-chain, as JSON. A finalized work's renderer is pinned. Call `tokenURI` with `gas` unset, or with at least 10,000,000 ([Supply enough gas](reading-a-work.md#supply-enough-gas)).
4. Any wallet can start an auction, bid, settle, open a record, upload content, flush the escrow or release a fixed payee's share.
5. The contracts hold what they owe until someone claims it. An outbid bidder gets a credit to claim. A winner whose wallet refuses the NFT gets a pending delivery to claim.

## Conventions

- Rates are out of 100,000; 6.529% is 6,529.
- Sales are in ETH only.
- Gas figures are Prague gas unless they say Sepolia. Estimate on the chain you target.
- The network's waiting periods are settings: read `moduleDelay`, `rescueDelay`, `rebindDelay` and `unclaimedPeriod`, and do not hard-code them.
