# Governance

One OpenZeppelin 5.7.0 `AccessManager`, subclassed as `StreamAccessManager`, is the authority
of every governed 6529 Stream contract. `SplitLedger` and `StreamWorkFacts6529` are unowned.

- One address, the network, holds every network power. Today that is one 6529 Safe. A handover
  to a new address, such as the TDH-governed account once the bridge exists, takes two steps:
  the network proposes and the new address accepts.
- Each network power is in a delay class: at once, 24 hours, 3 days or 7 days. One 7-day action
  of the network can remap a function to another class, so a function's delay holds only until
  such a remap.
- The waits inside the permanent contracts are stored settings with launch values, separate
  from the role delays. The network changes them
  [at once](#settings-of-the-permanent-contracts).
- The brake is an optional second address. It can make each scheduled network action wait 7
  more days, once. A zero brake address means no brake.
- Pauser, curation signer, storage operator, platform and curator keys are operational roles
  that the network grants and revokes at once.

`GovernanceConfigurator` installs the genesis configuration in one transaction.

> The contracts have not been audited ([project status](../../README.md#status)).

## Settings of the permanent contracts

The permanent contracts hold no fixed waiting period
([ADR 0010, the plain permanent core](../adr/0010-plain-permanent-core.md)). Each wait is a
stored value with a launch value. The network changes it through the `NETWORK` role with no
delay on the change, and the contract emits the old and the new value. `moduleDelay`,
`rescueDelay` and `rebindDelay` have no floor, zero included. `unclaimedPeriod` is never under
30 days.

An Independent Stream token has no mapping of its own in the manager. Its `rescue`, `rebind`
and delay setters ask the AccessManager of `StreamDirectory6529` whether the caller can call
the same selector on the directory at once. The genesis configuration maps `setModuleDelay`,
`setRescueDelay`, `setRebindDelay`, `rescue` and `rebind` to `NETWORK` on the directory for
that purpose.

| Setting | Contract | Launch value | Rule for what is already running |
| --- | --- | --- | --- |
| `moduleDelay` | `Stream6529`, `StreamEditions6529`, `StreamDirectory6529`, each Independent Stream token | 7 days | An announced module or added minter keeps the time it was given |
| `rescueDelay` | `Stream6529`, each Independent Stream token | 14 days | Read when a rescue is attempted |
| `rebindDelay` | `StreamEditions6529`, each Independent Stream Editions token | 14 days | Read when a rebind is attempted |
| `unclaimedPeriod` (never under 30 days) | `StreamDirectory6529` (read by `SplitLedger`, `RevenueEscrow` and the auctions) | 180 days | `SplitLedger` reads it when a forfeit is attempted, and the English auction and the edition auctions when a credit expiry is attempted. `RevenueEscrow` reads it at each deposit, recovery and expiry, and an amount it already aged stays aged |

Adding a module or a minter waits `moduleDelay`, and removing one is immediate. Anyone can
install an announced module once its time has come.

## Roles

| Role | ID | Held by | Delay at genesis | Used for |
| --- | --- | --- | --- | --- |
| `ADMIN` | 0 | The network | 7 days | The manager's own administration (remaps, closing targets, `updateAuthority`, `transferNetwork`, `setBrake`) and every unmapped selector |
| `NETWORK` | 1 | The network | none | Powers used at once, including the module functions, the minter functions and the setters of the four settings that GV-25 maps to it |
| `PAUSER` | 2 | Operational keys | none | `pause` selectors |
| (unused) | 3 | | | |
| `CURATION_SIGNER` | 4 | Operational keys | none | Nothing mapped: the curation verifier reads membership |
| `STORAGE_OPERATOR` | 5 | Operational key | none | Preferred-location setters, `markLocatorDead` and `setFileStore` |
| `MINTER`, `KEEPER` | 6, 7 | Nobody | none | Unused: each token's minter list gates minting, and every upkeep call is permissionless |
| `PLATFORM` | 8 | Operational key | none | Collections, locators, platform statements |
| `PARAMETER_SETTER` | 9 | The network | 24 hours | Sale parameters, defaults for new works, staging and resolving the replacement of an account's root, delisting and template status, content release, lowering a fee share, `WorkRules.renounce`, retiring a store, registering a dependency and `setContractURI` |
| `FUNDS_SETTER` | 10 | The network | 3 days | Fee terms, the museum, the fee recipient vault's destination, the escrow's `recover` and `sweepExcess`, relicense and royalty-rate changes of a work, `setOwner` |
| `SUCCESSOR_SETTER` | 11 | The network | 7 days | Swaps of pinned dependencies on managed contracts, the museum vault's destination, `setAdapter`, `repinRenderer`, `enableSigner`, `addStore`, `setDelivery`, `appendGovernanceManifest` and `lowerCallbackGasLimit` |
| `CURATOR` | 12 | Operational key | none | Curator statements |

`GovernanceConfig.validate` rejects a configuration that maps a selector to `PUBLIC`. The
[role and permission matrix](../audit/roles.md), generated from
[`config/genesis.core.example.json`](../../config/genesis.core.example.json), names the role of
each selector.

### Roles that targets read directly

Three checks ask the manager when the call is made, and a revoked key fails each of them in the
block of its revocation:

- `StatementLog.appendSigned` accepts a `CURATOR` or `PLATFORM` signer only when the manager lets
  that signer call `appendCurator` or `appendPlatform` with no delay.
- The curation verifier accepts a signer only if it holds `CURATION_SIGNER` with no delay and is
  not disabled.
- A locator added by someone other than the work's artist, or by anyone once the work is
  finalized, must pass the manager's check for `addLocator`, which genesis maps to `PLATFORM`.

### Configuration epochs and governance manifests

An epoch is the roles, holders, delays and mappings in force, and each epoch has a JSON
manifest. Genesis emits the manifest's hash in `GovernanceConfigured`, beside the hash of the
installed configuration and the hash of the wiring calls, and records it in the statement log.
The network records a later epoch's hash in the statement log with
`appendGovernanceManifest`, at the 7-day class. The
deployment readback (`script/VerifyCore.s.sol`) recomputes the three hashes from the genesis
file, the manifest and the wiring calls, and compares them with the configurator's
`GovernanceConfigured` log.

## A scheduled network action

The network schedules a delayed call, which waits its class delay and then runs by `execute`
or a direct call. The brake can mark the operation once (`brakeOnce`), and it then runs no
earlier than 7 days after the ready time it had when it was marked. The mark is that fixed time,
and only running the operation clears it. Cancelling and scheduling the operation again keeps
the old time and gains no new 7 days: `brakeOnce` reverts with `AlreadyBraked`, also when the
old time has already passed. An operation not run within 14 days of its ready time expires.

## Cancellation rules

The account that scheduled an operation can cancel it, and so can the network. The brake,
pausers and outsiders cannot.

## Suspension of operational keys

The network revokes an operational key at once, because `NETWORK` administers every
operational role. A key can renounce its own role. The verifier's `disableSigner` also stops a
curation signer at once.

<a id="genesis-configure"></a>

## Genesis configuration

1. The deployer deploys the configurator, whose constructor deploys the manager.
2. The deployer deploys every target with the manager as its authority.
3. The deployer calls `configure(cfg, manifestHash, wiring)` once. The call runs the allow-listed
   wiring calls, maps every selector, grants the operational keys, sets the brake if one is
   named, proposes the network and renounces the configurator's own role. A wiring call that
   reverts aborts the whole configuration.
4. The network calls `acceptNetwork`.
5. `verify(cfg)`, called by `eth_call`, reads the roles, holders and mappings back and reverts
   on the first difference.

The permanent contracts take their genesis modules and minters as constructor arguments, so no
wiring call installs one.

## Handing the network over

The network schedules `transferNetwork(next)` at the 7-day class, and `next` takes over only by
calling `acceptNetwork` ([the operator's procedure](../operations/network-handover.md)). That call moves the network address and, with it, the five network
roles (`ADMIN`, `NETWORK`, `PARAMETER_SETTER`, `FUNDS_SETTER`, `SUCCESSOR_SETTER`). From that
block the former network holds none of them, and the operations it scheduled under a network
role cannot run.

The call moves nothing else. The operational roles are ordinary grants: `PAUSER`,
`CURATION_SIGNER`, `STORAGE_OPERATOR`, `PLATFORM` and `CURATOR`, and the unused `MINTER` and
`KEEPER`. Every holder keeps its role
until the new network revokes it with one call and no delay, and that includes the former
network's own address if it granted itself one. The brake stays the brake until the new network
replaces or removes it with `setBrake`, at the 7-day class.

The manager keeps no list of a role's members. The `holders()` entry point of
`script/VerifyCore.s.sol` reads them from the manager's `RoleGranted` and `RoleRevoked` logs:

```sh
DEPLOYMENT=<deployment record> forge script script/VerifyCore.s.sol --sig "holders()" --rpc-url <rpc>
```


## Rules and invariants

Rule IDs use the prefix `GV`.

| ID | Rule | Enforced in | Tested by |
| --- | --- | --- | --- |
| GV-1 | Only `network()` holds the network roles; nobody can be granted one; the installer holds them only until it renounces. | `StreamAccessManager.hasRole`, `_grantRole` | `test_NobodyCanBeGrantedANetworkRole`, `testFuzz_OnlyTheNetworkHoldsTheNetworkRoles`, `test_NoNetworkBeforeAcceptance`, `test_ConfiguratorDeploysAndOwnsAStreamAccessManager` |
| GV-2 | The network acts through each class at the class's delay, a compiled constant (none, 24 hours, 3 days, 7 days), and nothing runs before it. The network can remap a selector to another class with one 7-day action. | `Roles.executionDelay`, OpenZeppelin `schedule` | `test_EachClassRunsAtItsDelayAndNotBefore`, `test_ManagerAdministrationIsTheSevenDayClass`, `test_TheNetworkActsAtOnceThroughTheNetworkRole`, `test_UnmappedSelectorFallsBackToTheSevenDayClass` |
| GV-3 | Operational keys act with no delay; the network grants and revokes them at once; a key can renounce its role. | `GovernanceConfig.install` | `test_OperationalKeysAreGrantedAndRevokedAtOnce`, `test_EveryRoleIsLabelledAndOperationalKeysAnswerToTheNetworkAtOnce` |
| GV-4 | `transferNetwork(next)` only proposes, and `next` takes over by `acceptNetwork`. The former network then holds no network role. The handover leaves every operational role and the brake as they are until the new network revokes or replaces them. | `StreamAccessManager.transferNetwork`, `acceptNetwork` | `test_TransferNetworkTakesEffectOnlyOnAccept`, `test_TransferCanBeWithdrawnOrReplaced`, `test_OnlyTheNetworkCanStartATransfer`, `test_Handover_AnOperationalRoleOfTheFormerNetworkLastsUntilTheNewNetworkRevokesIt`, `test_Handover_KeysTheFormerNetworkGrantedToOthersStayUntilRevoked`, `test_Handover_TheBrakeStaysUntilTheNewNetworkReplacesIt`, `test_Handover_TheLogsNameEveryKeyTheNewNetworkMustReview` |
| GV-5 | `setBrake` is the network at the 7-day class; zero means no brake. | `StreamAccessManager.setBrake` | `test_OnlyTheBrakeCanBrake`, `test_TheBrakeCanDelayItsOwnRemovalOnce`, `test_NoBrakeIsAllowed` |
| GV-6 | Only the brake brakes, once per operation until it runs. The operation then cannot run before the ready time it had when braked plus 7 days, and a cancel and reschedule keeps that fixed time. | `StreamAccessManager.brakeOnce` | `test_TheBrakeDelaysAnOperationOnce`, `test_TheBrakeAlsoHoldsADirectDelayedCall`, `test_CancelAndRescheduleDoesNotEscapeTheBrake`, `test_AnActionWithNoDelayCannotBeBraked` |
| GV-7 | A scheduled operation expires 14 days after its ready time. | `StreamAccessManager.expiration` | `test_ABrakedOperationDoesNotExpireBeforeItCanRun` |
| GV-8 | Only the scheduler or the network can cancel an operation. | OpenZeppelin `_canCancel` | `test_CancellationIsTheSchedulerOrTheNetwork` |
| GV-9 | The manager's own selectors cannot be remapped and the manager cannot be closed. | `StreamAccessManager._setTargetFunctionRole`, `_setTargetClosed` | `test_TheManagerCannotBeRemappedOrClosed` |
| GV-10 | A configuration names a network. Its grants are of operational roles only and none is repeated. Each target has code and this manager as its authority. Each selector appears once and never maps to `ADMIN`, `CURATION_SIGNER` or `PUBLIC`. | `GovernanceConfig.validate` | `test_RejectsAMissingNetwork`, `test_RejectsGrantsOfNetworkRoles`, `test_RejectsInvalidGrants`, `test_RejectsInvalidTargets`, `test_RejectsOneSelectorInTwoClasses` |
| GV-11 | Only `deployer` configures, once; the configurator ends with no role. | `GovernanceConfigurator.configure` | `test_OnlyDeployerCanConfigure`, `test_ConfigureIsOneShot` |
| GV-12 | Genesis wiring has at most 64 allow-listed calls on configured targets, runs before mapping, and any revert aborts the configuration. | `GovernanceConfig.validateWiring`, `GovernanceConfig.install` | `test_RejectsMoreThanTheWiringBound`, `testFuzz_OnlyGenesisSelectorsPassValidation`, `test_RejectsWiringOnAnUnconfiguredTarget`, `test_WiringRunsBeforeSelectorsAreMapped`, `test_RevertingWiringCallAbortsTheWholeConfiguration` |
| GV-13 | Readback reverts on the first difference in the network, the brake, a role's administration, or a configured target, selector or holder. It does not find a holder the configuration does not name: those are read from `RoleGranted` logs. | `GovernanceConfigurator.verify`, `GovernanceConfig.verify` | `test_ConfigureInstallsTheWholeEpochInOneTransaction`, `test_ReadbackDetectsRemappedSelector`, `test_ReadbackDetectsMissingHolder` |
| GV-14 | Once the network has accepted, exactly one address holds the network roles after any sequence of calls by any callers, and it is `network()`. Between `configure` and the first `acceptNetwork`, no address holds them. | `StreamAccessManager.hasRole`, `_grantRole`, `acceptNetwork` | `invariant_ExactlyOneAddressHoldsTheNetworkRoles` |
| GV-15 | Every `restricted` function is mapped to exactly one role, or listed as genesis-only or deferred. | `tools/check_genesis.py` | `test_RoleMap_EveryRestrictedFunctionIsMapped`, `test_RoleMap_AnUnmappedRestrictedFunctionFailsTheCheck`, `test_RoleMap_NothingIsMappedThatDoesNotExist`, `test_GenesisOnlySelectorsAreNotMapped` |
| GV-16 | Governed functions are non-payable. | Each target | `test_GovernedFunctionsRejectValueThroughExecute`, `test_EveryGovernedSelectorIsNonPayable` |
| GV-17 | Module setters for funds, recipients, verifiers and sale parameters are compare-and-set. | Each setter | `test_StaleCompareAndSetOperationReverts` |
| GV-18 | Every governed setter emits an event. The event carries the old and the new value, or the key and its new state; `setContractURI` emits the new URI alone. | Each setter's event | `test_SetDelay_OnlyTheNetworkAtOnceWithOldAndNew`, `testFuzz_SetRescueDelay_OnlyTheNetworkEventCarriesOldAndNew`, `test_RebindDelay_FourteenDaysAtLaunchOnlyTheNetworkSetsItZeroAllowed`, `testFuzz_SetUnclaimedPeriod_OnlyTheNetworkEventCarriesOldAndNew`, and the tests listed in the note on GV-18 |
| GV-19 | A raise through `BoundedParameter` at most doubles the value and never passes the ceiling. The VRF callback gas limit, which uses it, can also be lowered (`lowerCallbackGasLimit`). | `BoundedParameter` | `test_RaiseRejectsMoreThanDouble`, `test_RaiseRejectsAboveCeiling`, `testFuzz_RaiseMatchesSpecification` |
| GV-20 | A contract installed by a governed setter is checked for code where it is set, and pinned to the code hash the setter takes, where it takes one. | `Dependency`, each setter | `test_Propose_RefusesAnAddressWithoutCode`, `test_AddMinter_OnlyTheNetworkWithCodeAndNotTwice`, and the tests listed in the note on GV-20 |
| GV-21 | `unpause` and the dispute `resume` and `cancel` are the network's at once. | `EnglishAuction.unpause`, `UniformEditionAuction.unpause` | `test_Unpause_TheNetworkUnpausesAtOnce`, `test_Resume_TheNetworkResumesAtOnce`, `test_Cancel_TheNetworkCancelsAtOnce`, `test_GenesisConfig_EachPauserStopsTheSalesAtOnceAndOnlyTheNetworkResumes` |
| GV-23 | An added module or minter is usable only once the `moduleDelay` in force when it was announced has passed, and a later change of the setting leaves it alone. Zero allows it at once. Removal is immediate. | `ModuleSlots`, `Modules` | `testFuzz_AModuleWaitsTheModuleDelayInForce`, `testFuzz_AChangedModuleDelayLeavesAPendingAnnouncementAlone`, `test_AZeroModuleDelayInstallsAtOnce`, `testFuzz_AMinterWaitsAndIsRemovedAtOnce`, `test_AModuleIsRemovedAtOnce` |
| GV-24 | A rescue or a rebind is refused until the setting in force at the attempt has passed since the minter's removal. Zero allows it at once. Only the network changes the settings. | `StreamBase.rescue`, `EditionsBase.rebind`, the setters | `testFuzz_ARescueWaitsTheRescueDelayInForce`, `test_AZeroRescueDelayRescuesAtOnce`, `testFuzz_ARebindWaitsTheRebindDelayInForce`, `testFuzz_TheUnclaimedPeriodIsTheNetworksSetting` |
| GV-25 | Except `activateModule`, which anyone can call, every module function, every minter function and every setter of the four settings on `Stream6529`, `StreamEditions6529` and `StreamDirectory6529` maps to `NETWORK`, and nobody else can call them. | `config/genesis.core.example.json` | `test_TheModuleMinterAndSettingFunctionsAreTheNetworksAtOnce`, `test_NobodyButTheNetworkCallsTheGovernedFunctions` |

### Notes on the rules

GV-18. The other tests:

- `test_Propose_AnnouncesAndDoesNotInstall`
- `test_RemoveModule_AtOnceAndCancelsAnAnnouncement`
- `test_CancelModule_KeepsTheLiveModule`
- `test_AddMinter_ActiveAfterSevenDays`
- `test_RemoveMinter_AtOnceKeepsItsRecord`
- `test_SetOwner_EventAndValue`
- `test_SetContractURI_EventAndValue`
- `test_SetConfig_WithinBoundsAndCompareAndSet`
- `test_SetStreamPolicy_CompareAndSetAndChecked`
- `test_Unpause_TheNetworkUnpausesAtOnce`
- `test_SetConfig_CompareAndSetAndLocksPerSale`
- `test_SetLimits_CompareAndSetBoundsAndEvent`
- `test_SetTarget_OnlyEditions`
- `test_SetFeeTermsIsCompareAndSet`
- `test_SetRoyaltyRateIsCompareAndSetOnItsOwnRevision`
- `test_SetDefaultLicenseIsCompareAndSetAndValidated`
- `test_SetMuseum_IsCompareAndSet`
- `test_IncrementFloorIsCompareAndSet`
- `test_OpeningBid_LivesInTheStatusWord`
- `test_SetDestinationIsCompareAndSet`
- `test_SetArtistResolver_SwapsAndEmits`
- `test_setVerifier`
- `test_setEntropyModule`
- `test_disableSigner_immediateAndOneWay`
- `test_enableSigner_restores`
- `test_SetConsolidationSource_SwapsTheSourceWithItsPin`
- `test_SetPackageRegistry_SwapsTheOnlyRegisterCaller`
- `test_SetConfig_UpdatesAndEmits`
- `test_SetCoordinator_SwapsAndEmits`
- `test_SetWrapper_IsGovernedCompareAndSetAndPinned`
- `test_LowerCallbackGasLimit_EmitsTheOldAndTheNewConfiguration`
- `test_SetDelivery_TheNetworkSwapsToASuccessorThatNamesThisModule`
- `test_Stores_TheNetworkAddsAndRetires`
- `test_FileStore_TheArtistChoosesAStoreThatServesEveryChunk`
- `test_SetRoyaltyRate_EmitsRoyaltySetOnTheTokenAndBumpsTheVersion`
- `test_Setters_TheStorageOperatorOnlyAndTheyRefresh`
- `test_Setters_RefreshTheTokenAndItsEditions`
- `test_LowerFeeShare_DeploysTheNewVaultFirstAndKeepsTheRate`
- `test_SetEditions_TheNetworkPairsAMatchingEditionsContract`
- `test_ApproveTemplate_RecordsAndLogs`
- `test_Templates_EveryTransitionEmitsTemplateSetWithTheNewStatus`
- `test_SetAdapter_AddRemoveReAdd`
- `test_SetStatus_DelistsAndRelistsWithEvents`
- `test_SetAccountDelisted_DelistsEveryContractOfTheAccount`
- `test_LowerFeeShare_LowersAndLogs`
- `test_SetEntropyModule_SetsAndLogs`
- `test_Register_ResolvesWithManifestFlags`
- `test_Deprecate_IsAFlagOnly`
- `test_Replacement_LogsAndAppliesTheWholeIdentity`

GV-20. A setter that checks through `Dependency` also refuses an EIP-7702 delegated account
and, where it names an interface, requires that interface through ERC-165. The permanent
contracts apply the same code rule, through `Installable`, to an announced module, an added
minter and a pinned renderer (`test_ProposeModule_RefusesADelegatedAccount`,
`test_AddMinter_RefusesADelegatedAccount`, `testFuzz_SameRuleAsDependency`,
`test_Repin_RefusesADelegatedAccount`). The code is read when the module is announced or the
minter added, and not again when it becomes active.
`IndependentStreamRegistry.setEntropyModule` refuses a nonzero address without code and accepts
zero, for no module. It is not compare-and-set.

The other tests:

- `test_ProposeModule_OnlyTheRendererSlotAndOnlyCode`
- `test_setVerifier_rejectsBadVerifier`
- `test_setEntropyModule`
- `test_SetCoordinator_RejectsStaleAndCodelessValues`
- `test_SetCoordinator_PinsTheCodeHash`
- `test_SetWrapper_RefusesAnAccountWithoutCode`
- `test_SetWrapper_RefusesADelegatedAccount`
- `test_SetWrapper_IsGovernedCompareAndSetAndPinned`
- `test_SetConsolidationSource_SwapsTheSourceWithItsPin`
- `test_SetPackageRegistry_SwapsTheOnlyRegisterCaller`
- `test_SetArtistResolver_RejectsUnsuitableResolvers`
- `test_SetDelivery_TheNetworkSwapsToASuccessorThatNamesThisModule`
- `test_Stores_TheNetworkAddsAndRetires`
- `test_SetStreamPolicy_CompareAndSetAndChecked`
- `test_SetAdapter_Refusals`
- `test_CheckUnchanged_RefusesCodeOnEitherSideOfThePin`
- `test_SetEntropyModule_RefusesAnAddressWithoutCode`
- `test_SetEntropyModule_SetsAndLogs`

GV-25. On an Independent Stream token, the network's functions follow the directory's mapping,
and the artist's account administers the RENDERER slot (IND-77).

### Retired rule IDs

A retired ID is not reused.

| ID | Rule | Enforced in | Tested by |
| --- | --- | --- | --- |
| GV-22 | Retired: the rule set one-shot binds for calls between contracts. The permanent contracts take their genesis modules and minters as constructor arguments. | | |

## Events

The manager adds `NetworkTransferStarted`, `NetworkTransferred`, `BrakeSet` and
`OperationBraked` to OpenZeppelin's events. The settings emit `ModuleDelaySet`,
`RescueDelaySet`, `RebindDelaySet` and `UnclaimedPeriodSet`.
[Events and indexing](../integrators/events-and-indexing.md) has every signature and topic.

## Failure modes and recovery

| Failure | Recovery |
| --- | --- |
| The network's key is compromised | The network schedules `transferNetwork` to a new address, at the 7-day class. The new network then reviews every operational holder and the brake ([checklist](../operations/network-handover.md#if-the-outgoing-key-is-not-trusted)) |
| The network address is lost | None on chain. Today the network is a Safe, whose owners can replace an owner key with a threshold of their signatures |
| The brake is compromised | The network replaces or removes it with `setBrake`, at the 7-day class. The brake can delay that operation once, by 7 days. Until it is replaced, it can delay each scheduled network action once, by 7 days |
| An operational key is compromised | The network revokes it at once |
| An operation expires or is stale | Schedule it again with the current value |

A handover away from a compromised key waits 7 days, and the brake, if there is one, can add 7
more, once per scheduled action. Until the new address accepts, whoever holds the key has every
network power, acts at once through `NETWORK` and can cancel the scheduled `transferNetwork`.

## References

Code: [`StreamAccessManager.sol`](../../src/governance/StreamAccessManager.sol),
[`GovernanceConfigurator.sol`](../../src/governance/GovernanceConfigurator.sol),
[`GovernanceConfig.sol`](../../src/governance/GovernanceConfig.sol),
[`Roles.sol`](../../src/governance/Roles.sol), [`Modules.sol`](../../src/core/Modules.sol).
Tests: [`test/governance/`](../../test/governance/), [`test/deploy/`](../../test/deploy/).
Related: [role matrix](../audit/roles.md), [trust assumptions](../audit/trust-assumptions.md).
