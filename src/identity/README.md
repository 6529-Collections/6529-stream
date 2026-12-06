# identity

`Accounts` is the accounts module: it records who an artist is and where the account's money
goes. An account is a 6529 consolidated account, which is a root wallet and
every wallet consolidated with it, all with the same rights. `ConsolidationAdapter` reads the
consolidations from the 6529 delegation contract.

An account changes its own root, payout or profile after a wait of 2 days. The network can
replace a root after 14 days' notice, which a wallet of the account can contest, and can
freeze an account at once for 14 days. These waits are compiled into `Accounts`. The network can replace the module, so the waits are
its current rules, and the permanent contracts do not promise them. The permanent
[`StreamDirectory6529`](../core/StreamDirectory6529.sol) names the current module in its
`ACCOUNTS` slot
([ADR 0010, a plain permanent core](../../docs/adr/0010-plain-permanent-core.md)). The rules are
the `ID-*` rows of [Identity and recovery](../../docs/spec/identity-and-recovery.md), and the
decisions behind them are in
[ADR 0001, section 11, artist identity and recovery](../../docs/adr/0001-v1-scope.md#11-artist-identity-and-recovery).

## Files

| File | What it is |
| --- | --- |
| `Accounts.sol` | The accounts module. It implements [`IArtistRegistry`](../interfaces/IArtistRegistry.sol). |
| `ConsolidationAdapter.sol` | `IConsolidationSource`, declared in `IArtistRegistry.sol`, over the 6529 delegation contract. |

`IArtistRegistry` extends three interfaces. [`IAccounts`](../interfaces/core/IAccounts.sol)
says who can act for an account. [`IArtistRoleResolver`](../interfaces/IArtistRoleResolver.sol)
is `isArtist`, which the statement log asks.
[`IArtistPayoutResolver`](../economics/interfaces/IArtistPayoutResolver.sol) is
`payoutAddress`, which `SplitLedger` reads through `StreamDirectory6529.payoutAddress` when it
pays an artist-resolved payee.

`ConsolidationAdapter.isConsolidated(root, wallet)` is true for a live, two-way consolidation
of use case 999 that covers all collections. It sets no minimum age.

## Entry points

| Caller | Calls |
| --- | --- |
| A contract that checks an account: the Independent Stream tokens and module, `PackageRegistry`, `WorkRules`, `WorkDelivery`, `VrfEntropyModule` | `isWallet`, `requireSigned`, `requireConsent`, `consentDigest` |
| `PackageRegistry` | `register`, when an accepting account has no artist ID; `activeAuthorityOf` |
| The Independent Stream module, named in the directory's `INDEPENDENT_STREAM` slot | `registerIndependent`, with the wallet's own signature; `activeAuthorityOf`; `payoutAddress` |
| Anyone, with a signature from a wallet of the account | `stageChange` |
| Anyone | `executeChange` once a change is due, `expireContest` once a contest has lapsed, `copyAccounts` |
| A wallet of the account | `cancelChange`, `revokeNonce` |
| The `NETWORK` role, no delay | `freeze`, `unfreeze`, `cancelReplacement`, `cancelOwnChange` |
| The `PARAMETER_SETTER` role, 24 hours | `stageReplacement`, `resolveContested` |
| The `SUCCESSOR_SETTER` role, 7 days | `setConsolidationSource`, `setPackageRegistry` |
| The statement log | `isArtist` |
| `StreamDirectory6529` | `payoutAddress` |

`cancelChange` cancels an account's own change or contests a replacement. It reverts while
the account is frozen.

The constructor takes the module's contracts in `Accounts.Wiring`: the directory, 6529 Stream,
6529 Stream Editions, the split ledger, the statement log, the first package registry and the
module it replaces. The constructor sets all of them. Only the package registry can change
afterwards, through `setPackageRegistry`.

## Freeze and contest

- Nobody can contest a replacement while the account is frozen. A freeze placed together with
  a replacement therefore leaves no moment to contest it. A contest binds only a network that
  does not also freeze the account.
- `freeze` reverts while a freeze runs. Once the freeze has ended, or the network has lifted
  it with `unfreeze`, the network can freeze the account again at once, for another 14 days.
- While an account is frozen, no wallet acts for it and no pending change executes, except
  through the network's own `resolveContested`. Its payout address reads zero, so its money
  stays in the vaults.

## Developer notes

### What `isArtist` answers

`isArtist(token, id, account)` answers whether `account` is a wallet of the work's lead account
(`ID-11`). It finds the lead artist of any token that answers `IStream.workOf`, which covers
6529 Stream and every Independent Stream token. For an edition it follows `IEditions.stream()`
to the master and uses the same ID. It answers false for a token that answers neither call, or
that answers malformed data.

### Which payout addresses are refused

A payout address cannot be any of these:

- the zero address, this module, the directory, 6529 Stream or 6529 Stream Editions;
- the split ledger or a vault it has deployed;
- the statement log, the package registry, the AccessManager or the consolidation source;
- a contract listed at deployment in `notPayouts`;
- a contract that declares, by ERC-165, a protocol interface that `ProtocolContracts`
  recognizes, or the interface of a module host, the directory, the record contract, a mint
  policy or an Independent Stream gate;
- a contract whose `authority()` is this module's AccessManager.

The module checks the address when a change is staged, when it executes and at registration
(`ID-10`), and `isPayoutAllowed(address)` answers the same check. It accepts an address with no
code unless the address is one of the first four items above, so it accepts a split wallet's
predicted address until the vault is deployed. It accepts a contract that is none of the above
(`LIM-ID-12` in [known limitations](../../docs/audit/known-limitations.md#identity-and-recovery)).

### Replacing the module

`previous` names the module this one replaces, and is zero for the first.

- For an account it has no record of, the module answers from the record of `previous`. That
  covers `artistIdOf`, `activeAuthorityOf`, `authorityOf`, `payoutAddress`, `frozenUntil`,
  `artist`, `pendingChange` and `reservedFor`. Each read forwards all gas. Which wallets are
  consolidated with a root is always the answer of this module's own source.
- `register` and `registerIndependent` revert with `AccountTaken` for an address that
  `previous` knows as a root, a former root or a reserved root.
- Every function that creates or changes an account reverts with `NotModule` unless the
  directory's `ACCOUNTS` slot names this module. A module that is announced and not yet
  activated creates and changes no account, and neither does a module that was replaced.
- The first function that changes an inherited account copies its record, its freeze and its
  pending change, and emits `AccountInherited`. `copyAccounts` copies a list of accounts for
  anyone. A copy calls no address that the account chose. `changeNonce` counts from zero in
  the new module.

While a replaced module does not answer (`ID-45`):

- The accounts it alone holds have no wallet acting and their payout held, and they cannot be
  copied.
- No address registers.
- No account can name a new root, because the module must know that the address is free.
- An address that was a root before a copy, other than the current root and the address the ID
  is made from, is not resolved.

An account recorded in the new module still acts, signs, is paid, changes its payout and can
be frozen ([Replacing a module](../../docs/operations/replacing-modules.md)).

### Reads and waits

- For a wallet other than the root, `isWallet` makes one call to the consolidation source
  through `BoundedCall.tryReadWordAll`, which forwards all gas. A shortfall reverts, and any
  answer other than `true` counts as "no". The root needs no read of the source (`ID-4`).
- The compiled waits are `OWN_CHANGE_DELAY` 2 days, `REPLACEMENT_NOTICE` 14 days,
  `CONTEST_LAPSE` 90 days and `FREEZE_PERIOD` 14 days.

### Tests

`test/identity/` holds the tests of both contracts
(`forge test --match-path "test/identity/*"`). `test/integration/IdentityRecovery.t.sol` runs
consolidated accounts, an account's own change and a network replacement with the other
contracts deployed, and `test/integration/AccountsSuccessor.t.sol` holds the tests of a module
replacement.
