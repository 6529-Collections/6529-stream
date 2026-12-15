# economics

These contracts route the money of 6529 Stream. `EconomicsResolver` holds the economics that a
new work locks at mint. `SplitLedger` deploys the split wallets that pay artists and other payees, and keeps their
accounting. `RevenueEscrow` holds a payment that a wallet refused.
`ClaimRouter` batches claims, and `GovernedVault` holds the network's own money.

The rules are the `ECO-*` rows of
[Economics and payouts](../../docs/spec/economics-and-payouts.md). The `AUC-*` rules cited
here are in [Stream and auctions](../../docs/spec/stream-and-auctions.md), and the `EA-*` rules
are in [Editions and sales](../../docs/spec/editions-and-sales.md). The decisions behind the
`ECO-*` rules are in
[ADR 0001, section 7, economics](../../docs/adr/0001-v1-scope.md#7-economics) and
[ADR 0003, economics](../../docs/adr/0003-build-time-decisions.md#economics-amends-adr-0001-7).

## Files

| File | What it is |
| --- | --- |
| `EconomicsResolver.sol` | The governed economics of each product for new works, and the address of the 6529 Network Museum. |
| `AssetAllowlist.sol` | The English auction's opening bid and increment floor, for ETH. |
| `SplitLedger.sol` | The split contract: it deploys every split wallet, keeps its accounting and executes every release. |
| `SplitVault.sol` | The 66 bytes of EVM code of a split wallet, documented byte by byte. |
| `GovernedVault.sol` | The network fee recipient and the museum, as contracts. |
| `RevenueEscrow.sol` | Credits for payments that a wallet refused. |
| `ClaimRouter.sol` | Batch claims through the ledger. It has no storage. |
| `RevenuePayment.sol` | Internal library for payers: pay the wallet in ETH with exactly the gas limit the payer passes, and credit the escrow if the wallet refuses. |
| `TokenTransfer.sol`, `Splits.sol` | Internal libraries: ERC-20 moves checked by exact balance deltas; payee-list validation, royalty payees and share arithmetic. |
| [`interfaces/`](interfaces/) | The interfaces of these contracts, `IArtistPayoutResolver` included, except `IEconomicsResolver`, which is in [`src/interfaces/`](../interfaces/). |

### `EconomicsResolver`

For each product the resolver holds the fee share, the fee recipient, the royalty rate and the
default license. `newWorkTerms` answers the terms a new work locks. The resolver also holds
`museum`, the address an unbid 6529 Stream work goes to (`ECO-37`). A change applies to new
works only (`ECO-6`), with two exceptions. A sale pays the network's fee to the fee recipient
current at settlement, and the auction reads `museum` when it settles an unbid work.

### `AssetAllowlist`

The allowlist holds two settings for ETH, the opening bid and the increment floor.
`setOpeningBid` and `setIncrementFloor` are each compare-and-set on ETH's revision. The English
auction reads both settings when a bid is placed. No
other asset can be admitted, and no function deprecates ETH (`ECO-38`). A withdrawal never
reads the allowlist (`ECO-25`).

### `SplitLedger` and `SplitVault`

The ledger has no owner, no governed function and no `delegatecall`. `walletFor` predicts a
wallet's CREATE2 address from its payee list and a salt, and `createWallet` deploys a
`SplitVault` there. A vault holds ETH and ERC-20s, accepts ETH from anyone, and moves funds
only on the ledger's instruction (`ECO-39`).

A payee can release `floor(observed × share / 100,000)` less what it has already released,
where `observed` is the wallet's balance plus everything released from it. Anyone releases a
fixed payee's share, and only to that payee's own account (`ECO-15`). An artist-resolved payee
is paid only on the call or the signature of the artist's current payout address (`ECO-16`).
The ledger reads that address from `resolver`, which is `StreamDirectory6529`.

A signed release (`releaseWithAuthorization`) pays on an EIP-712 authorization that the
payee's current payout address signed. The ledger records each used nonce in a per-account
bitmap shared across wallets, and `revokeNonce` marks one used (`ECO-20`, `ECO-21`).

Money leaves a wallet for someone other than its payees in one case. Anyone can `mark` a
payee's unreleased share. Once the unclaimed period has passed since the mark, anyone can
`forfeit` what is still unreleased of the marked amount to the network (`ECO-44`). The period
is `StreamDirectory6529.unclaimedPeriod`, 180 days at launch and never under 30, and the ledger reads it when a
forfeit is attempted. A payee who cannot release, such as a frozen or unresolved artist
account, can still be marked and forfeited (`LIM-ECO-13`).

`network`, a constructor argument, is the network fee vault. Every release from a wallet that
names it as a payee also pays the fee vault its share of the same asset (`ECO-43`).

`test/economics/SplitVaultReference.sol` is the same vault in Solidity, and
`SplitVaultDifferential.t.sol` runs every call shape against both.

### `GovernedVault`

A governed vault receives ETH, ERC-20s, ERC-721s and ERC-1155s. Anyone can forward what it
holds, and only to its destination (`ECO-41`). Only the network changes the destination, after
a delay of 3 days for the fee vault and 7 days for the museum vault. The fee vault is
deployed before the ledger, which names it as `network`.

### `RevenueEscrow`

A payer that cannot deliver to a wallet credits the escrow for that wallet, and anyone can
`flush` a credit to the wallet it was made for (`ECO-26`, `ECO-27`).

`recover` is governed. It moves a split wallet's credit only to a wallet with an identical
payee configuration. It moves a credit of the network's own accounts anywhere the network names except the zero
address, the escrow and the account itself. It moves any other account's credit only to the replacement that account named with
`consentToRecovery` (`ECO-28`).

`expire` moves a credit to the network fee vault's credit once the money has itself waited the
unclaimed period. The escrow groups an account's credits in one asset in windows. A window takes credits for one
period from its first credit, and all of its credits can move once a period has passed since
its last one. An amount stays the account's for at least one period after
it was credited, and `expire` can move it less than two periods after it was credited
(`ECO-45`). The escrow reads
the period at every deposit, recovery and expiry,
and an amount it has already counted as aged stays aged. The fee vault's own credit never
expires.

`sweepExcess` is governed. It moves at most the escrow's balance of the asset it names, less
that asset's `totalOwed` (`ECO-40`). The bound is per token address, so it does not hold for a
token with two addresses over one balance (`LIM-ECO-8`). `locked()` is true while a call holds
the escrow's reentrancy guard. The English auction reads it before a settlement attempt
(`ECO-47`).

### `ClaimRouter`

One batch holds at most 50 plain items or 20 signed items. In continue mode, where a failed
item is skipped, a batch holds at most 8 items (`ECO-30`). A plain item pays only a fixed
payee's own account, and a signed item pays only where the payee signed. The router has no
`receive` function and holds no funds (`ECO-29`).

## Entry points

| Caller | Calls | Rules |
| --- | --- | --- |
| `PackageRegistry.authorize`, which `EnglishAuction` calls when a sale starts | `newWorkTerms(PRODUCT_STREAM, payees)` | `ECO-6`, `ECO-7` |
| `IndependentStreamRegistry` | `economics(PRODUCT_INDEPENDENT)` | `ECO-6` |
| The edition auction's lens, in `masterTerms`, which the auction's `open` calls | `newWorkTerms(PRODUCT_EDITIONS, payees)` | `ECO-6`, `ECO-7`, `EA-2` |
| The English auction, at a bid | `openingBid(ETH)`, `incrementFloor(ETH)` | `AUC-15` |
| A sale contract, at settlement | `museum()`, `networkFeeRecipient(product)`, and `RevenuePayment` to the seller and the fee recipient | `ECO-26`, `EA-12` |
| Anyone | `createWallet`, `release` for a fixed payee, `mark`, `forfeit`, `flush`, `expire`, `claim`, and a governed vault's `forward` and `releaseToDestination` | `ECO-9` to `ECO-15`, `ECO-27`, `ECO-29`, `ECO-30`, `ECO-41`, `ECO-43` to `ECO-45` |
| An artist's current payout address | `release`, `releaseTo`, `revokeNonce`, or a signature that anyone submits with `releaseWithAuthorization` or `claimSigned` | `ECO-16`, `ECO-17`, `ECO-20` to `ECO-22` |
| An account with an escrow credit | `consentToRecovery(replacement)` | `ECO-28` |
| The `PARAMETER_SETTER` role, 24 hours | `setRoyaltyRate`, `setDefaultLicense`, `setOpeningBid`, `setIncrementFloor` | `ECO-2`, `ECO-4`, `ECO-5` |
| The `FUNDS_SETTER` role, 3 days | `setFeeTerms`, `setMuseum`, `recover`, `sweepExcess`, the fee vault's `setDestination` | `ECO-2` to `ECO-5`, `ECO-28`, `ECO-40` |
| The `SUCCESSOR_SETTER` role, 7 days | The museum vault's `setDestination` | `ECO-41` |

The spec gives the payment and release sequences under
[Flows](../../docs/spec/economics-and-payouts.md#flows), and recovery under
[Failure modes and recovery](../../docs/spec/economics-and-payouts.md#failure-modes-and-recovery). The
[role matrix](../../docs/audit/roles.md#economicsresolver) lists each selector, and
[Events and indexing](../../docs/integrators/events-and-indexing.md) lists the events.
Integrators start at
[Buying, bidding and settling](../../docs/integrators/buying-bidding-settling.md).

## Developer notes

- A sale contract pays the seller and the fee recipient through `RevenuePayment`, which
  credits the escrow when the wallet refuses the payment (`ECO-26`).
- A payment can reach a wallet address before the vault is deployed. The funds are split once
  someone calls `createWallet` (`ECO-11`, `LIM-ECO-7`). The edition auction deploys a sale's
  wallets when the sale opens (`EA-20`).
- Of a wallet's payee list the ledger stores one word, the payee hash (`configOf`), and takes
  the list in calldata. `recover` compares the `configOf` of both wallets, so both must be deployed.
- A wallet's init code is constant, so its address depends on the documented vault bytes and
  on no compiler. Do not add a constructor argument.
- `Splits.validate` reads no state. A check that read another contract could change its answer
  after a wallet's address was paid, and leave the wallet impossible to deploy.
- Keep the allowlist out of the wallet and the escrow (`ECO-25`).
- Deploy the fee vault first, then the ledger with the vault as `network`. The ledger checks
  only that `network` has code and is not an EIP-7702 delegated account, so the deploy script
  must pass the right vault.
- `_payNetwork` finds the fee vault in the payee list by binary search. It runs only after the
  main release succeeded. A release succeeds only for a deployed wallet, whose list is
  canonical, so the search is valid.
- A wallet release, the escrow's flush and sweep, and a governed vault's forward accept an
  ERC-20 that returns nothing from `transfer` (`ECO-23`). The last three use
  `transferExactAllowingNoReturn`, and each still requires both balances to move by exactly
  the amount. The escrow's deposit uses `pullExact`, which counts only a `transferFrom` that
  returns `true`. `TokenTransfer.transferExact` has no caller.
- The vault copies a callee's whole return data, and the ledger copies one word of it (the
  NatSpec of `SplitVault`). `test_Golden_InitCodeHashAndRuntime` pins the vault's bytes.
- Rerun [`GasCap.t.sol`](../../test/economics/GasCap.t.sol) after you change a batch bound, a
  per-item minimum or the signature bound of continue mode (`ECO-31`, `LIM-GAS-6`).
- The [audit scope](../../docs/audit/scope.md#contracts-in-scope) gives the bytecode sizes:
  `SplitLedger` and `RevenueEscrow` under the permanent core, `EconomicsResolver` and
  `ClaimRouter` under modules.
  [ADR 0004](../../docs/adr/0004-gas-budgets-under-glamsterdam.md#the-table) gives the gas
  budgets.
- `test/economics/` holds the unit and fuzz tests and `GovernedVaultInvariant.t.sol`, and
  `test/economics/invariant/` holds `EconomicsInvariant.t.sol` with its handler.
  [Testing](../../docs/testing/README.md) gives the command for one module's unit tests,
  `forge test --match-path "test/<module>/*"`. `test/symbolic/` holds Halmos proofs of
  the payee rules of `Splits` and of the state rules of the ledger and the escrow, for ETH
  only.
  `test/integration/EscrowRecovery.t.sol` runs an escrow recovery with the other contracts
  deployed.
- [Known limitations](../../docs/audit/known-limitations.md#economics-and-payouts) lists
  `LIM-ECO-1` to `LIM-ECO-13` for these contracts. All are accepted except `LIM-ECO-5`, a gap:
  v1 has no settlement recorder. Two accepted gas limits in the same file also apply,
  `LIM-GAS-2` and `LIM-GAS-6`.
