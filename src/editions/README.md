# editions

6529 Stream Editions (`6529STREAMEDITIONS`) is the one shared ERC-1155 of editions. Each
edition shares the token ID of its master, a 6529 Stream work. The token's code is in
[`src/core/`](../core/): `EditionsBase.sol` holds the rules and `StreamEditions6529.sol` adds
the minter list and the TERMS slot
([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). A replaceable edition sale contract
decides when an edition exists and on what terms. The deploy script names one such contract as
genesis minter, the uniform-price edition auction (`UniformEditionAuction`) in
[`sales/`](../sales/README.md)
([ADR 0005](../../docs/adr/0005-stream-editions-auction.md)).

## Files

| File | What it is |
| --- | --- |
| [`../core/EditionsBase.sol`](../core/EditionsBase.sol) | The ERC-1155, shared with each Independent Stream artist's editions. It implements [`IEditions`](../interfaces/core/IEditions.sol). |
| [`../core/StreamEditions6529.sol`](../core/StreamEditions6529.sol) | 6529 Stream Editions: `EditionsBase` with `Modules`, and the network as admin. |
| `EditionRules.sol` | Internal library: the validity rule for edition terms. |

`EditionRules.isValid` accepts edition terms with a nonzero sale kind and at most 64 bytes of
`params`. The package registry applies it when it admits an edition master. The edition sale
contract checks the terms of its own sale kind when it opens the sale.

## Entry points

| Caller | Calls | What the token enforces |
| --- | --- | --- |
| An active minter (an edition sale contract) | `create(editionId, maxSupply, royaltyReceiver, royaltyRate)` | An edition is created once, for a master that exists and is not burned. The caller becomes its only minter. |
| The edition's minter | `mint(to, editionId, amount, unitPrice)`, `seal(editionId, supply)` | Copies minted never pass the maximum. A seal happens once, between the count minted and the maximum. Burned copies still count toward the maximum. |
| A removed minter | `mint` | Only for editions it sealed before its removal. It seals nothing. |
| The TERMS module | `setRoyalty`, `lockRoyaltyRate` | `setRoyalty` takes a rate of at most 100,000 (`Core.DENOMINATOR`), a nonzero rate needs a nonzero receiver, and a locked rate cannot change. `lockRoyaltyRate` fixes an existing edition's rate for good. |
| The TERMS module, or the RECORDS module of the master's token | `emitMetadataUpdate` | The caller only. |
| The network | `rebind`, `setRebindDelay`, the module and minter functions, `setOwner`, `setContractURI` | `rebind` moves an edition with no seal to another active minter, once `rebindDelay` has passed since its minter's removal. |
| A holder | `burn`, transfers and approvals | `burn` takes copies only from the caller's balance. Transfers, approvals and balances are OpenZeppelin's, unchanged. A module or minter moves a copy only as its holder or as an operator the holder approved. |

Of the master, `create` checks only that the token exists and is not burned. The uniform-price
edition auction checks that the work is an edition master before it calls `create`.

An edition that is unsealed when its minter is removed is frozen: no copy is minted and no
seal is set until the network acts. The
network either calls `rebind` to give it another active minter, or adds the old minter again,
which mints and seals once its wait (`moduleDelay`) has passed. A minter added again is no longer
removed, so `rebind` refuses its editions. A removed minter still mints the
editions it sealed before its removal, up to the seal, so the winners of those sales are served.

## Developer notes

- The token is OpenZeppelin's ERC-1155 with one `Edition` struct per edition, in two storage
  slots. `EditionsBase.sol` and `StreamEditions6529.sol` contain no assembly. A transfer makes
  no external call except the receiver's ERC-1155 acceptance check. `royaltyInfo` reads only
  the token's own storage.
- `rebindDelay` is 14 days at deployment and `moduleDelay` is 7 days. Both are settings of the
  network, which changes either at once and can set it to zero. Neither is a fixed promise. A
  change to `moduleDelay` applies to modules announced and minters added after it. `rebind`
  reads `rebindDelay` when it is called.
- Every state change emits an event.
  [`LogReplayEditions.t.sol`](../../test/replay/LogReplayEditions.t.sol) replays a history that
  emits every event the token can emit, and rebuilds every getter from the logs alone. `ContractURISet` carries the URI, which ERC-7572's `ContractURIUpdated` does
  not.
- The tests are `test/core/Editions*.t.sol` (unit, fuzz, hostile modules and minters,
  invariants), `test/symbolic/EditionsCoreSymbolic.t.sol` (Halmos) and the replay test above.
