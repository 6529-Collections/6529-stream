# Independent Stream

A 6529 Independent Stream creator has a pair of token contracts of their own, a 1/1 contract and an editions contract. The pair is the same token code as 6529 Stream and 6529 Stream Editions (`StreamBase`, `EditionsBase`) with a different gate ([ADR 0010, a plain permanent core](../../docs/adr/0010-plain-permanent-core.md)). The network lists a contract without a curation vote, and the works sell through the network's shared sale contracts.

Independent Stream records a default network share for each contract when it is listed. The network can lower that listing share with `lowerFeeShare`, and no function raises it. A tagged signed per-work primary share can raise the network share to 100% for one work and its editions; legacy items use the listing share, and royalties keep their separate terms ([Per-work primary network share](../../docs/integrators/primary-network-share.md)). A listed contract cannot leave: no function removes a listing (`IND-8` in the [Independent Stream specification](../../docs/spec/independent-stream.md)). Independent Stream works earn no TDH ([ADR 0008, 6529 Independent Stream in v1](../../docs/adr/0008-independent-stream.md)).

## Files

| File | What it is | Replaceable |
| --- | --- | --- |
| [`IndependentStream6529.sol`](IndependentStream6529.sol) | `StreamBase` with the gate. One collection, created in the constructor. | No, once a copy is deployed |
| [`IndependentStreamEditions6529.sol`](IndependentStreamEditions6529.sol) | `EditionsBase` with the gate, the partner of one `IndependentStream6529`. | No, once a copy is deployed |
| [`IndependentStreamMembership.sol`](IndependentStreamMembership.sol) | The source both tokens inherit: the creator ID, the directory and what the hooks read from them. | No: never deployed alone, part of both tokens |
| [`IndependentStreamDeployer.sol`](IndependentStreamDeployer.sol) | One per template version. It holds the version's creation code and deploys copies. | No |
| [`IndependentStreamRegistry.sol`](IndependentStreamRegistry.sol) | The Independent Stream module, and the mint policy (`IMintPolicy`) of Independent Stream works. | Yes: the directory's `INDEPENDENT_STREAM` slot |
| [`IndependentEditionAuction.sol`](IndependentEditionAuction.sol), [`IndependentEditionAuctionLens.sol`](IndependentEditionAuctionLens.sol) | The uniform-price edition sale for Independent Stream pairs, and its lens. | Yes |

`IndependentStreamDeployer` has no owner, role, fee or upgrade function. Anyone calls `deploy(salt, config)`, where `config` is the copy's ABI-encoded constructor arguments, and the deployer records each copy it created.

`IndependentStreamRegistry` holds the template versions, the listings, the delistings by contract and by account, each contract's fee share, the admitted sale contracts and the creators' item approvals. As mint policy it checks the item, its media, every collaborator's consent and the payees, and it deploys the seller vault. It also deploys the royalty vault, unless the contract's fee share is zero: the seller vault then receives the royalties.

The module decides which contracts are listed, which sale contracts mint new works and what a new work is minted with. A hostile module can therefore admit a sale contract that mints junk into a listed token. An account that minted in a 1/1 token records the outcome of, or burns, only a work it still holds with no outcome, and the 1/1 token asks no module for that. A hostile module therefore cannot move, burn or record an outcome for a work that another account holds, or one that is sold ([trust assumptions](../../docs/audit/trust-assumptions.md)). `IndependentStreamRegistry` has no function that moves money already paid.

## What an Independent Stream token asks, and whom

| Question | 1/1 token (`IndependentStream6529`) | Editions token (`IndependentStreamEditions6529`) |
| --- | --- | --- |
| Can `a` mint? | `canMint(token, a)` on the module in the directory's `INDEPENDENT_STREAM` slot. False while the slot is empty. | The same. The minter of a sealed edition mints it without this check. |
| Can `a` record an outcome or burn? | Yes, if `a` minted in this token (`hasMinted`) and still holds the work with no outcome. No module is asked. | A holder burns its own copies. |
| When was `a` removed as a minter? | `minterRemovedAt(a)` on the module, and only if `a` minted in this token. Zero while the slot is empty. | `minterRemovedAt(a)` on the module. The current time while the slot is empty. |
| Where are TERMS and RECORDS? | The directory's `INDEPENDENT_TERMS` and `INDEPENDENT_RECORDS` slots. | TERMS: the directory's `INDEPENDENT_TERMS` slot. |
| Where is RENDERER? | The token's own slot. | It has no slot. `uri` uses the renderer of the master in the 1/1 token. |
| Who is the admin? | Any wallet of the creator's account (`IAccounts.isWallet`). | The same. |
| Who is the network? | A caller the directory's AccessManager lets call the same function on the directory with no delay. | The same. |

In the 1/1 token the admin sets the owner and the contract URI, and proposes, cancels and removes the renderer (`proposeModule`, `cancelModule`, `removeModule`). Anyone installs a proposed renderer with `activateModule` once the `moduleDelay` in force at the proposal has passed, while the wallet that proposed it is still a wallet of the creator's account. A later change to `moduleDelay` does not move the time of a pending proposal.

The network's functions are `rescue`, `setRescueDelay` and `setModuleDelay` on the 1/1 token, and `rebind` and `setRebindDelay` on the editions token. The network maps those five selectors once, on the `StreamDirectory6529` target with no delay, and that mapping serves every Independent Stream token. A pair holds three waits: `rescueDelay` (14 days at deployment) and `moduleDelay` (7 days at deployment) on the 1/1 token, and `rebindDelay` (14 days at deployment) on the editions token. The network changes each in one call, with no delay, and can set it to zero.

## Entry points

- Deploy and list. Any caller deploys `IndependentStream6529` through the deployer of the 1/1 template version, with `deploy(salt, abi.encode(name, symbol, facts, directory, artistId, owner, renderer))`. Anyone then relays `IndependentStreamRegistry.register(token, Join)` with a wallet's consent to `listingSubject`, and, for a new creator, the registration signature. The editions contract is deployed naming the 1/1 token and is listed after it.
- Sell a 1/1. Any wallet of the creator's account calls `approveItem(token, itemHash, royaltyRate)`, and the module records that wallet as the approver. An admitted sale contract then calls `authorize(token, abi.encode(IndependentMint(item, media, consents)))` and mints with the facts `authorize` returns. `authorize` uses the approval only while the approver is a wallet of the creator's account (`IND-80`). Each collaborator consents to `Core.independentConsent(itemHash, royaltyRate)` for the token. An unsold work stays in the sale contract's custody and can be offered again there.
- Govern. The `PARAMETER_SETTER` role, with a delay of 24 hours, calls `approveTemplate`, `suspendTemplate`, `resumeTemplate`, `revokeTemplate`, `reinstateTemplate`, `setStatus`, `setAccountDelisted`, `lowerFeeShare` and `releaseContent`. The `SUCCESSOR_SETTER` role, with a delay of 7 days, calls `setAdapter` and `setEntropyModule` ([role matrix](../../docs/audit/roles.md#independentstreamregistry)).
- Replace. A new `IndependentStreamRegistry` names its predecessor as `previous`. It reads through it for the listings, account delistings, template versions and sale contracts it has not recorded itself, so no creator signs again. It does not inherit item approvals, releases or barred items. Once the directory installs the new module, the old one authorizes nothing.

## Developer notes

- The 1/1 token holds ownership, the facts of each work stated at mint, each work's royalty receiver and rate, and the outcome of each work's first sale. It holds no records, items, locators, vaults or custody. Records are in the shared `StreamWorkFacts6529`, and the rules are in the shared modules.
- The module identifies a template version by its deployer. `directory`, `artistId`, `facts` and `stream` are immutables, so two copies with different values have different runtime code. The module lists a contract only if an approved deployer recorded it.
- The tests are in `test/independent/`, with the invariant suite in `test/independent/invariant/`. [Testing](../../docs/testing/README.md) gives the command for one module's unit tests, `forge test --match-path "test/<module>/*"`. The replay test is `test/replay/LogReplayIndependent.t.sol`, and the Halmos proofs are in `test/symbolic/IndependentSymbolic.t.sol`. `test/integration/` holds the tests of a pair sold through the shared sale contracts ([sales](../sales/README.md)).
