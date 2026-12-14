# Identity and recovery

Artists act through accounts. An account is a consolidated identity: one artist ID and any
number of wallets, all equal. The accounts module, `Accounts`, answers who an artist is, which
wallets act for it and where it is paid. `Accounts` is a replaceable module in the `ACCOUNTS` slot
of the permanent [`StreamDirectory6529`](../../src/core/StreamDirectory6529.sol), and the network
can replace it after `moduleDelay` (7 days at launch). Of an artist's identity, a token stores only the artist ID.

> The contracts have not been audited ([project status](../../README.md#status)).

## Contracts

| Contract | Kind | What it does |
| --- | --- | --- |
| `Accounts` ([`IAccounts`](../../src/interfaces/core/IAccounts.sol), [`IArtistRegistry`](../../src/interfaces/IArtistRegistry.sol)) | module (slot `ACCOUNTS` of `StreamDirectory6529`) | Accounts, wallets, signatures and consent, own changes, replacements, contests, freezes, payout addresses. |
| [`ConsolidationAdapter`](../../src/identity/ConsolidationAdapter.sol) | consolidation source of `Accounts`, replaceable by the network | Answers whether two wallets are consolidated, from two-way registrations in the 6529 delegation contract. |
| [`StreamDirectory6529`](../../src/core/StreamDirectory6529.sol) | permanent | `payoutAddress(artistId)` forwards to the ACCOUNTS module. The split ledger asks it for an artist's payout address when it releases the artist's share from a vault. |

## How accounts work

### Artist ID and wallets

An artist ID is the `uint160` of the account's first root. Every address that has been a root
maps to the ID (`artistIdOf`), and no function of the module clears that mapping. An address
that neither this module nor a module it replaces knows as a root or a former root is its own
single-wallet account.

`isWallet(accountId, wallet)` is true for the root and for any wallet the consolidation source
says is consolidated with it, read at each call. It is false for every wallet while the account
is frozen, or while a replacement is pending and has not lapsed. All wallets are equal: any of them signs,
cancels or contests. If the source fails, only the root acts.

### Signatures and consent

`requireSigned(accountId, digest, proof)` passes only when a wallet of the account signed the
digest. A wallet can be a contract (ERC-1271) or an EIP-7702 account.

`requireConsent(accountId, what, proof)` checks a consent that is good only for the contract
that asks: the signed digest, `consentDigest(msg.sender, what)`, names the caller. The digest is
in this module's EIP-712 domain, so a consent signed for one accounts module fails in the module
that replaces it. The digest has two fields, the caller and `what`. `Accounts` adds no deadline or nonce to it
and records no use of a consent, so in `Accounts` it verifies for as long as the signer is a
wallet of the account. A caller that wants a deadline puts it inside `what` and checks it
itself, as the Independent Stream module does for a listing (IND-65). No wallet verifies while the
account is frozen, or while a replacement is pending and has not lapsed.

### Payout address

`payoutAddress(artistId)` is where the split ledger pays the artist's share. It reads zero while
the account is frozen or a pending change would move it, and the share then stays in the vault.
A contested replacement that has lapsed no longer counts as pending.

Only the payout address can release an artist's share. `release` and `releaseTo` revert with
`NotPayoutAddress` for any other caller, and `releaseWithAuthorization` needs a signature of the
payout address. A contract of the network cannot call `release` or `releaseTo`, so a
share whose payout address named one would never be released. A share that stays in a
vault is not held for the artist without limit. Anyone can mark it (`mark`), and once the
unclaimed period has passed since the mark, anyone can send it to the network (`forfeit`).
Neither call asks for the payout address, so a freeze, a pending change or a missing accounts
module does not stop that clock.

The module checks a payout address when it is set and again when the change takes effect. It
refuses:

- the module's wiring, including its AccessManager and its consolidation source;
- the contracts listed at its deployment;
- the split ledger's deployed vaults (a vault address that is predicted and not yet deployed
  passes);
- every contract that declares a network contract's interface through ERC-165;
- every contract the AccessManager governs.

Of the addresses it does not refuse by address, it accepts every account with no code. It also
accepts a contract that declares no network contract's interface and is not governed by the
AccessManager, such as a smart account, a multi-signature wallet or an artist's own split
contract outside the network. Apart from the module's wiring and the split ledger's vaults, a contract of the
deployment that fits that description is refused only if the deployer lists it at deployment. `isPayoutAllowed(address)` answers the
check.

### Replacing the accounts module

A new `Accounts` is deployed naming the module it replaces (`previous`). For every account it
has not recorded, it answers from that module's record. The account keeps its ID, root, payout
address, freeze and pending change. An account whose root has changed keeps the ID made from its
first root. That first address is not an account of its own, and it cannot register again. It
acts for the account only while the consolidation source says it is consolidated with the
current root, and it is paid only while it is the account's payout address. The new module asks its own consolidation source which wallets are
consolidated with the root.

The new module never registers an address the replaced module knows. Only the module the
directory names changes accounts: a module that waits for activation and a module that has been
replaced change nothing. The new module's first change to an inherited account copies the
record, `copyAccounts` copies a list of them, and from then on the new module alone answers for
a copied account. The operator's steps are in
[Replacing a module](../operations/replacing-modules.md#accounts-accounts-on-streamdirectory6529).

### Which works are the artist's

`isArtist(token, id, account)` answers whether `account` is a wallet of the work's lead artist.
It reads the artist ID from `IStream(token).workOf(id)`, for 6529 Stream and Independent Stream
tokens alike. For an edition it reads the master that the `IEditions` contract names (`stream()`,
same ID). A token that answers neither, or answers malformed data, gives false, and so does a
token call that fails for lack of gas.

### The consolidation adapter

`ConsolidationAdapter.isConsolidated(root, wallet)` is true while each of the two holds a live
registration of the other for all collections (delegation use case 999). There is no minimum
age. The adapter reads at most 4 registrations in each direction (`MAX_REGISTRATIONS_READ`), so
a live registration behind four others is not found. A read that fails counts as no
registration, except a read that runs short of gas, which reverts.

The delegation contract lets a wallet's sub-delegate (use case 998) register delegations for
it. An artist who appoints a sub-delegate gives it the means to add a wallet to the account.

## Change kinds

| Action | Who | Wait (compiled in this module) | Who stops it |
| --- | --- | --- | --- |
| Own change of root or payout | any wallet signs; anyone relays | 2 days | any wallet, or the network, at once |
| Replacement of the root | the network at the 24-hour class, with the new root's acceptance | 14 days' notice | the network at once; any wallet can contest during the notice |
| Contest of a replacement | any wallet, during the notice | the replacement runs only if the network upholds it within 90 days of the contest, at the 24-hour class; otherwise it lapses | the network withdraws the replacement at once |
| Freeze | the network, at once | lasts 14 days per placement | the network ends it early |

A freeze stops every wallet and zeroes the payout, and `executeChange` reverts while it runs. **A
freeze blocks
a contest**: no wallet acts while frozen, so a freeze placed with a replacement covers its whole
contest window. The network can end a freeze and place another, or place a new one when the
first ends. The network can uphold a contested replacement during a freeze, and the freeze then
continues for the new root.

A freeze also holds a renderer announced for the account's Independent Stream token. The token
installs an announcement only while the wallet that made it is a wallet of the account
([IND-79](independent-stream.md#rules-and-invariants)). A pending replacement holds it the same
way. After the replacement the old root's announcement stays held for as long as the old root
is not a wallet of the account, and the new root can cancel it. It would install only if the
new root consolidated with the old root before the activation.

The network resolves a contest with `resolveContested(artistId, uphold, outcomeRef)`. The call
reverts unless `outcomeRef` is the account's latest recorded dispute outcome
(`OutcomeNotRecorded`) and differs from the outcome recorded when the contest was made
(`OutcomePredatesContest`). An uphold also reverts before the notice ends (`ChangeNotDue`).

The four waits are constants compiled into the accounts module (`OWN_CHANGE_DELAY`,
`REPLACEMENT_NOTICE`, `CONTEST_LAPSE`, `FREEZE_PERIOD`). The network can replace that module, so
a later accounts module can carry other values.

## Rules and invariants

| ID | Rule | Tests |
| --- | --- | --- |
| ID-1 | An artist ID is the `uint160` of its first root, created by the package registry (`register`) or, with the wallet's own signature, by the Independent Stream module (`registerIndependent`). | `test_Register_*`, `test_RegisterIndependent_*` |
| ID-2 | A wallet acts for an account exactly when it is the root or consolidated with it, the account is not frozen, and no replacement is pending that has not lapsed. The exception is a contest during a replacement's notice. | `test_IsWallet_*`, `invariant_RequireSignedPassesExactlyForTheAccountsWallets` |
| ID-3 | `requireSigned` passes only for a wallet of the account that signed; `requireConsent` only for the asking contract. | `test_RequireSigned_*`, `test_RequireConsent_BindsTheCaller` |
| ID-4 | The root never depends on the consolidation source; a failing source is "no" for every other wallet. | `test_Accounts_RootNeverDependsOnTheSource` |
| ID-5 | An own change waits 2 days, is cancelled by any wallet or the network at once, and moves the root only to a wallet of the account. | `test_OwnChange_*`, `test_CancelOwnChange_ByTheNetwork` |
| ID-6 | A replacement is staged only by the network with the new root's acceptance, waits 14 days, and the network can withdraw it at once. | `test_Replacement_*`, `test_CancelReplacement_ByTheNetwork` |
| ID-7 | A wallet contests a replacement only during its notice. A contested replacement runs only if the network upholds it within 90 days, citing an outcome recorded after the contest and not before the notice ends; otherwise it lapses. | `test_Contest_*` |
| ID-8 | A freeze lasts 14 days per placement, stops every wallet, zeroes the payout and holds pending changes. It blocks a contest, and the network can end it and place it again. An upheld contested replacement still executes during a freeze. | `test_Freeze_*`, `test_Freeze_AnUpheldContestedReplacementStillExecutes` |
| ID-9 | Every read of another contract forwards all gas, and a shortfall reverts, never "no". `isArtist` is the exception: a token call that fails for lack of gas answers false. | `test_GasRule_*` |
| ID-10 | A payout that cannot pull is refused when a change is staged, when it executes and at registration. `payoutAddress` is zero while frozen or while a pending change would move it. | `test_PayoutValidation_*`, `test_Payout_RefusesEveryContractOfTheDeployment`, `test_Payout_AcceptsAccountsThatCanPull`, `test_Payout_AGovernedContractDeployedWhileTheChangeWaitsIsCaughtAtExecution`, `test_GasRule_TheGovernedProbeNeverAnswersForGas` |
| ID-11 | `isArtist` is true only for a wallet of the work's lead artist. | `test_IsArtist_AStreamWorkAnswersForEveryWalletOfTheLead`, `test_IsArtist_AnEditionAnswersThroughItsMaster`, `test_IsArtist_AFrozenAccountIsNo`, `test_IsArtist_AnythingElseIsNo` |
| ID-15 | The network replaces the consolidation source with `setConsolidationSource(expected, next, nextCodeHash)`. The call reverts unless `expected` is the current source, and `next` must be a consolidation source whose code hash is `nextCodeHash`. | `test_SetConsolidationSource_SwapsTheSourceWithItsPin` |
| ID-16 | A wallet can be any account `SignatureVerifier` verifies, including ERC-1271 and EIP-7702 accounts. | `test_ContractRoot_StagesByPreApproval`, `test_7702Account_PreApprovalAndECDSABothWork` |
| ID-17 | `StreamDirectory6529.payoutAddress` forwards to the ACCOUNTS module. The call reverts when the module is missing, reverts or burns its gas, and never answers a default. | `testFuzz_PayoutAddress_ForwardsToTheAccountsModule`, `test_PayoutAddress_RevertsWithoutAModule`, `test_PayoutAddress_RevertsWhenTheModuleReverts`, `testFuzz_PayoutAddress_RevertsWhenTheModuleBurnsItsGas` |
| ID-42 | A module deployed with `previous` answers an account it has not recorded from the replaced module's record, read at each use, through any number of replacements. | `test_Successor_AnswersAnAccountItHasNotRecordedFromThePredecessor`, `test_Successor_AMovedAccountsFirstAddressHasNoWallet`, `test_Successor_AFreezeOrAPendingReplacementInThePredecessorStopsTheAccount`, `test_Successor_AnInheritedAccountUsesThisModulesConsolidationSource`, `test_Successor_ADifferentSourceHereDecidesTheWalletsOfAnInheritedAccount`, `test_Successor_APayoutThisModuleRefusesIsNotCarried`, `test_Successor_AnAllowedPayoutIsCarried`, `test_AccountsSuccessor_*`, `invariant_ASuccessorAnswersAsTheModuleItReplaces`, `test_ModuleSwap_ANewAccountsModuleKeepsEveryAccountAndFreeze` |
| ID-43 | A module never registers an address the module it replaces knows as a root, a former root or a reserved root. An account's new root must be free in both modules. | `test_Successor_NeverRegistersAnAddressThePredecessorKnows`, `test_Successor_ANewRootMustBeFreeInThePredecessorToo`, `test_Successor_AnAddressNobodyKnowsIsItsOwnAccountAndRegistersHere`, `test_AccountsSuccessor_TheFirstAddressOfAMovedAccountCannotRegisterOrBePaid`, `test_Successor_TheFirstModuleReplacesNone` |
| ID-44 | The first change a module makes to an inherited account copies its record, freeze and pending change (`AccountInherited`), and `copyAccounts` does so for a list, for anyone. From then on the module answers for the account from its own record. | `test_Successor_AFreezeHereCopiesTheAccountAndThisModuleAnswersAlone`, `test_Successor_AnOwnChangeHereIsSignedInThisModulesDomain`, `test_Successor_APendingOwnChangeIsCopiedAndCancelledHere`, `test_Successor_APendingReplacementIsCopiedAndExecutedHere`, `test_Successor_APendingReplacementIsCopiedAndWithdrawnHere`, `test_Successor_AContestedReplacementNeedsAnOutcomeRecordedAfterTheCopy`, `test_Successor_ARefusedCallCopiesNothing`, `test_Successor_AWalletRevokesItsNonceHere`, `test_Successor_ACopyNeverRemapsAnAddressRecordedHere`, `test_Successor_ACopyLeavesBehindAChangeWhoseRootIsReservedHere`, `test_Successor_CopyAccountsCopiesAListForAnyone`, `test_Successor_APayoutContractCannotStopACopyOrAFreeze`, `test_Successor_CopiesEachAccountOnItsOwn`, `test_Successor_ACopyTakesTheWholeIdentityAndMapsRootAndIdAddress`, `test_Successor_ACopiedOwnChangeLeavesTheAccountActing`, `test_Successor_AnIdWiderThanAnAddressIsNeverCopied` |
| ID-45 | A replaced module that does not answer (a revert, no data, the wrong size) leaves the accounts only it holds with nobody acting and their payout zero, and nothing is registered or copied. | `test_Successor_APredecessorThatStopsAnsweringStopsOnlyItsOwnAccounts`, `test_Successor_AClaimByThePredecessorGivesNoPowerOverAnAccountRecordedHere`, `test_Successor_ThePredecessorMustBeAnAccountsModule`, `test_GasRule_AReadOfThePredecessorNeverAnswersForGas`, `test_GasRule_AnAccountRecordedHereNeverReadsThePredecessor` |
| ID-46 | Only the module the directory's ACCOUNTS slot names creates or changes an account. Every other accounts module refuses such a call and copies nothing. | `test_Successor_WritesNothingBeforeItIsInForce`, `test_Successor_AFreezeAndAReplacementDuringTheWaitReachIt`, `test_Successor_AReplacedModuleWritesNothing`, `test_AccountsSuccessor_AFreezePlacedDuringTheWaitIsServedAndLiftedInTheNewModule`, `test_AccountsSuccessor_AChangeInTheOldModuleDuringTheWaitIsCarried` |

### Notes on the rules

ID-9. The reads are of the consolidation source, of the replaced module, of a payout candidate
(its ERC-165 probes and its `authority()` answer) and of a signer's ERC-1271 check.

ID-10. The module refuses its wiring and the split ledger's vaults by address. Any other
contract of the deployment that neither declares a network interface nor is governed by the
AccessManager is refused only if the deployer lists it at deployment.

ID-42. The module answers the root, the acting root (none while frozen, or while a replacement
is pending and has not lapsed), the payout address, the freeze and the pending change.
Consolidated wallets are its own source's answer. A payout address it refuses by address is
answered as none, without a call to that address. The first address of an account whose root
has changed is not an account of its own, and is a wallet of the account only while
consolidated with the current root.

ID-43. An address that neither the module nor any module it replaces knows is its own
single-wallet account and registers with the ID its address gives. An address is not free for
an account if it is or was another account's root, or if another account's pending change
reserves it, in either module. An account's own root or former root is free for that account:
no other account can have reserved it.

ID-44. A call that is refused copies nothing. A copy calls no address the account chose, so a
payout contract cannot stop a copy, a freeze or a replacement. A change to a copied account is
signed in the copying module's EIP-712 domain. A copied contest is resolved only by an outcome
recorded for the copying module after the copy. What the copying module recorded comes first: a
copy never moves an address the module already maps, and it leaves behind a pending change
whose new root a change pending in the copying module reserves.

ID-45. An account the new module recorded acts, is paid and is frozen without a read of the
replaced module. Naming a new root for one still needs the replaced module's answer. A read
that runs short of gas reverts. An address the replaced module claims for an account the new
module recorded gains nothing. The replaced module must declare the accounts interface.

ID-46. A module announced and not yet activated, and a module that has been replaced, refuse
the call from every caller, the network and the account's wallets included. An authorized caller
gets `NotModule`. A caller the manager does not admit to a governed function gets
`AccessManagedUnauthorized` first, and `register` from any caller but the package registry
reverts with `UnboundCaller` first. A module that waits for activation
reads the module in force at each use, so a freeze or a change made there during the wait holds
in the new module.

The Independent Stream listing rules (ID-12 to ID-14) are on the
[Independent Stream page](independent-stream.md).

### Retired rule IDs

ID-18 to ID-41 are retired and not reused. They were the rules of the earlier artist registry:
its snapshot of at most 16 wallets, its dormancy clock, its governed timers and its bindings. The accounts
module replaced that registry, and ID-1 to ID-17 and ID-42 to ID-46 are the rules in force.

## Failure modes and recovery

| Failure | Effect | Recovery |
| --- | --- | --- |
| A root key is stolen | The thief can stage an own change of root or payout, which waits 2 days | Any wallet cancels the change until the account is frozen. The network freezes the account, which holds the change, and cancels it, both at once. A new root takes a replacement: 24 hours to stage, then 14 days' notice. |
| The root changed, and the old root signed moves or acceptances that are not used yet | The change voids none of them. Each verifies while the old root is a wallet of the account, which it is while consolidated with the new root (ID-42) | The new root removes its consolidation with the old root, and a wallet of the account revokes each outstanding move nonce (`PackageRegistry.revokeMove`). The steps are under the table. |
| The consolidation source fails | Only roots act | The network replaces the source with `setConsolidationSource`, at the 7-day class. |
| The accounts module is missing or fails | `StreamDirectory6529.payoutAddress` reverts, so no artist's share is released. A share that was marked can still be forfeited to the network after the unclaimed period | The network installs a module in `StreamDirectory6529` (after `moduleDelay`). |
| A replaced accounts module stops answering its successor | Accounts only it holds have nobody acting and their payout held. A marked share can still be forfeited. No new artist registers. Accounts the new module recorded keep acting, being paid and being frozen, but none names a new root. | The network installs another module (after `moduleDelay`). |

### What the old root signed

A change of root does not void what the old root signed. `PackageRegistry` checks a signature
when it is used, and asks the accounts module whether the signing wallet is a wallet of the
account at that time (ID-2). The old root is one while it is consolidated with the new root
(ID-42). An own change leaves it so, because it moves the root only to a consolidated wallet
(ID-5).

To dispose of the old root's unused signatures after a change of root:

1. **Remove the consolidation.** The new root revokes its registration of the old root in the
   delegation contract. The adapter counts a pair only while both registrations are live, so
   the old root stops being a wallet of the account in the same transaction. Its unused moves
   and acceptances no longer verify. Only the new root, or a sub-delegate it appointed, can
   register the pair again.
2. **Revoke the outstanding move nonces.** A wallet of the account calls
   `PackageRegistry.revokeMove(artistId, nonce)` for each move the old root signed
   ([CUR-11](curation.md#rules-and-invariants)). A revoked nonce never verifies, whoever is
   consolidated later.
3. **Wait out what is left.** A move and an acceptance each carry a deadline and verify no
   later. An acceptance has no nonce to revoke.

An acceptance the registry has already recorded is a record, and no signature is checked
again for it. It stays through a change of root (`acceptedAs`).
