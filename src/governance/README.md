# governance

One `StreamAccessManager`, a subclass of OpenZeppelin 5.7.0's `AccessManager`, governs every
6529 Stream contract that has governed functions. It adds a network, a brake and a grant
counter to OpenZeppelin's manager. The network is one address that alone holds the network
roles, and those roles form four delay classes. The brake is one optional address that can
delay a scheduled operation once. The counter records the grants that made each account a
member of each role.

`GovernanceConfigurator` is a one-shot contract that installs the genesis configuration in one
transaction.

## Files

| File | What it is |
| --- | --- |
| `Roles.sol` | Internal library: the role IDs, the class delays, `isNetworkRole`, `executionDelay` and `label`. |
| `StreamAccessManager.sol` | OpenZeppelin's `AccessManager` with the network, the brake and six overrides. |
| `GovernanceConfig.sol` | Internal library: `validate`, `validateWiring`, `genesisInterface`, `isGenesisSelector`, `install`, `verify` and `hasRecord`. |
| `GovernanceConfigurator.sol` | Deploys its own `StreamAccessManager` and installs one configuration on it. |
| `BoundedParameter.sol` | Internal library for raise-only parameters: each raise at most doubles the value and never passes a ceiling fixed in the target's code. |

`Roles` defines role IDs 0 to 12, with ID 3 unused. The class delays are no delay (`NETWORK`),
24 hours (`PARAMETER_SETTER`), 3 days (`FUNDS_SETTER`) and 7 days (`ADMIN` and
`SUCCESSOR_SETTER`). The brake's delay is 7 days. `Eip712CurationVerifier` and
`EconomicsResolver` import `Roles`; the other governed contracts use `restricted` and name no
role.

`StreamAccessManager` adds `network`, `pendingNetwork`, `transferNetwork` and `acceptNetwork`
for the network, and `brake`, `setBrake`, `brakeOnce` and `notBefore` for the brake. A
scheduled operation expires 14 days after its ready time. The manager refuses to grant a
network role, to remap one of its own selectors and to close itself.

`GovernanceConfigurator` runs `configure(cfg, manifestHash, wiring)` for its `deployer` only.
`configure` installs the configuration, proposes the network and renounces the configurator's
installer record, so a second call is unauthorized and reverts. `verify(cfg)` reverts if the configurator still holds its installer record. It also reverts
on the first difference between the manager and `cfg`: the network, the brake, a role's admin,
guardian or grant delay, a closed target, a mapped selector or a named holder. It cannot list
holders that `cfg` does not name. An indexer finds those from `RoleGranted` events.

The one user of `BoundedParameter` in `src/` is `VrfEntropyModule`, for its callback gas limit.

## Entry points

| Caller | Calls | [Rules](../../docs/spec/governance.md#rules-and-invariants) |
| --- | --- | --- |
| The network | `schedule`, then `execute` or the target itself after the class delay; `cancel` of any operation | `GV-1`, `GV-2`, `GV-8` |
| The network, 7 days | `transferNetwork`, `setBrake`, remaps, closures, role settings, `updateAuthority` | `GV-4`, `GV-5`, `GV-9` |
| The network, no delay | `grantRole` and `revokeRole` of an operational key | `GV-3` |
| The proposed network | `acceptNetwork` ([Handing the network over](../../docs/spec/governance.md#handing-the-network-over)) | `GV-4` |
| The brake | `brakeOnce(operationId)` | `GV-6` |
| An operational key | Its mapped functions with no delay; `renounceRole` for itself | `GV-3` |
| The deployer | `GovernanceConfigurator.configure` ([Genesis configure](../../docs/spec/governance.md#genesis-configure)) | `GV-10` to `GV-12` |
| Any caller, by `eth_call` | `GovernanceConfigurator.verify`, after the network accepts | `GV-13` |
| Every governed contract | `canCall`, through `restricted` | |

`Eip712CurationVerifier` also reads the `CURATION_SIGNER` role by its ID, with `hasRole`.
`StatementLog.appendSigned` accepts a `CURATOR` or `PLATFORM` signer only when
`canCallWithDelay` answers for its `appendCurator` or `appendPlatform` selector with no delay
([Roles that targets read directly](../../docs/spec/governance.md#roles-that-targets-read-directly)).

## Developer notes

- The delay of each network role is a constant in `Roles`, and `hasRole` returns it for the
  network. The network can remap a selector to another role with one 7-day action
  (`setTargetFunctionRole`), so a function keeps its delay until such a remap.
- `moduleDelay`, `rescueDelay`, `rebindDelay` and `StreamDirectory6529.unclaimedPeriod` are
  settings stored in the permanent contracts, each with a launch value. No role delay applies
  to them: the network changes each through the `NETWORK` role with no delay
  ([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)).
- To add a governed function:
  1. Mark it `restricted`. It must meet `GV-15` to `GV-21` in the
     [rules](../../docs/spec/governance.md#rules-and-invariants).
  2. Map its selector in `config/make_core_genesis.py`, which writes
     [`config/genesis.core.example.json`](../../config/genesis.core.example.json). An unmapped
     selector falls back to `ADMIN`, 7 days.
  3. Run `python tools/gen_role_matrix.py`. It regenerates the
     [role and permission matrix](../../docs/audit/roles.md), which lists every selector with
     its role and delay.
  4. If genesis wiring must call the function, add its selector to
     `GovernanceConfig.genesisInterface`.
- The manager's own storage is three addresses (`network`, `pendingNetwork`, `brake`) and two
  mappings: the brake marks, and `_grants`, which counts how many times an account became a
  member of a role (`grantCount`). The rest is OpenZeppelin's.
- [ADR 0001, section 13](../../docs/adr/0001-v1-scope.md#13-governance) and
  [ADR 0002](../../docs/adr/0002-access-manager-hardening.md) record the earlier model. [Governance](../../docs/spec/governance.md) describes the current one.
- `Multicall`'s self-`delegatecall` is inherited from OpenZeppelin and only batches calls into
  the manager. `tools/check_budgets.py` scans `src/` for `delegatecall` and does not see it.
- `test/governance/` holds the unit tests, the role-map tests, the genesis configuration and
  wiring tests and an invariant suite (`forge test --match-path "test/governance/*"`). `NetworkAndBrake.t.sol`,
  `GovernanceConfigurator.t.sol`, `GovernanceInvariant.t.sol` and `GenesisWiringPorted.t.sol`
  build on [`GovernanceFixture.sol`](../../test/helpers/GovernanceFixture.sol), which deploys
  and configures a `StreamAccessManager` with one network, one brake and the operational keys.

### Overrides of OpenZeppelin

Each override relies on how OpenZeppelin 5.7.0 routes its calls. Recheck each one when you
upgrade OpenZeppelin.

- `hasRole`: `canCall`, `_canCallSelf` and `_canCancel` ask it, so the network roles answer
  from the `network` slot on each of those paths.
- `_grantRole`: every grant goes through it. Refusing network roles there covers `grantRole`
  and a repeated grant. The constructor's grant to the installer is allowed.
- `_consumeScheduledOp`: `execute`, a target's `consumeScheduledOp` and the manager's own
  delayed functions reach it, so a brake mark holds on each path.
- `expiration`: `getSchedule`, `_consumeScheduledOp` and `_checkNotScheduled` read it
  through `_isExpired`.
- `_setTargetFunctionRole` and `_setTargetClosed`: the public setters route through them.
