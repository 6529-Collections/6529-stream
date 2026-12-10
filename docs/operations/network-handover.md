# Handing the network over

A handover moves a deployment's network address, and the five network roles with it, to a new
address. The new address is a 6529 Safe today and the TDH bridge's executor later. The
operational roles and the brake stay as they are, so you review them before and after the
handover.

The rule is `GV-4` in the
[governance specification](../spec/governance.md#handing-the-network-over), whose rule table
names the tests that cover a handover. The [role matrix](../audit/roles.md) says who may call
what.

> Pre-audit, Sepolia only. The contracts do not enforce this checklist: it is the network's
> procedure.

## What a handover moves, and what it does not

| | At `acceptNetwork` | Afterwards |
| --- | --- | --- |
| The network address and the five network roles (`ADMIN`, `NETWORK`, `PARAMETER_SETTER`, `FUNDS_SETTER`, `SUCCESSOR_SETTER`) | Move to the new address. The former address holds none of them | The former network's scheduled operations can no longer run |
| Operational roles (`PAUSER`, `CURATION_SIGNER`, `STORAGE_OPERATOR`, `PLATFORM`, `CURATOR`), whoever holds them, the former network's own address included | Unchanged | Each holder acts until the new network revokes it (`revokeRole`, at once) |
| The brake, if one is set | Unchanged | It can delay one scheduled operation of the new network once, by 7 days, its own removal included, until the new network replaces or removes it (`setBrake`, 7 days) |
| Module slots, minters, the four settings, vault destinations, fee terms | Unchanged | The new network's to change, each at its class |

The manager keeps no list of a role's members, so the handover cannot revoke them and nobody can
read them from the contract. You read them from its logs.

## Before the handover is proposed

1. **List what is held.** You need the deployment record and an RPC endpoint that serves logs
   from the deployment block on:

   ```bash
   DEPLOYMENT=deployments/<chain>/core-<timestamp>.json \
     forge script script/VerifyCore.s.sol --sig "holders()" --rpc-url <rpc>
   ```

   The script prints the network, a pending network, the brake, every account that holds each
   role and the scheduled operations still open. It builds the holders from every `RoleGranted`
   and `RoleRevoked` the manager logged since its deployment, and prints what the manager
   answers for each one now. It sends no transaction and needs no key.
   `--fork-block-number <block>` gives the list as of a block. The list is as complete as the
   endpoint's logs, so use an endpoint you trust, or two.
2. **Compare with the configuration.** Run the full [read-back](../../script/README.md#4-after-the-broadcast)
   with the genesis file. It fails, naming the account, when a role has a holder the file does
   not name. On an instance whose network changed holders on purpose, set
   `ALLOW_GOVERNANCE_CHANGES=1`: the read-back then prints every such difference and goes on.
3. **Decide each holder with the incoming network**: keep it, or revoke it. A grant the outgoing
   network made to its own address is on this list like any other. `PLATFORM` is an example
   (`LIM-GV-29` in the
   [known limitations](../audit/known-limitations.md#trust-and-governance)).
4. **Decide the brake**: keep the address, replace it, or remove it.
5. **Let scheduled operations run or cancel them.** After acceptance the outgoing network's
   scheduled operations cannot run and the new network must schedule them again.

## The handover

1. The outgoing network schedules `transferNetwork(next)` on the manager and executes it after
   7 days. It is still the network until the new address accepts. Before or during this wait it
   may revoke the holders that are not to stay, and remove a brake (7 days).
   From the execution until `next` accepts, the manager's `pendingNetwork()` is `next`. The
   full [read-back](../../script/README.md#4-after-the-broadcast) fails on it unless
   `ALLOW_GOVERNANCE_CHANGES=1` is set.
2. `next` calls `acceptNetwork()` itself. Nothing changes before this call. The call shows that
   `next` can make a call on that day (`LIM-GV-26`).

## After acceptance, by the new network

1. **List the holders again**, as in step 1 before the proposal, at the block after acceptance.
   The outgoing network was able to grant roles until that block.
2. **Revoke every holder that was not agreed**, the outgoing network's own address included:
   `revokeRole(role, account)`, at once. A curation signer is also stopped by the verifier's
   `disableSigner`.
3. **Replace or remove the brake** if it was not agreed: schedule `setBrake(next)` (7 days). The
   existing brake may delay that operation once, by 7 more days.
4. **List once more** and keep the output with the handover's record. The review has succeeded
   when the list shows exactly the agreed holders and the agreed brake.
5. **Record the new configuration epoch**: a governance manifest naming the new network and the
   holders in force, appended to the statement log
   ([governance specification](../spec/governance.md#configuration-epochs-and-governance-manifests)).

## If the outgoing key is not trusted

When a handover replaces a network key that someone else may hold, that key was able to grant
roles and schedule a brake during the 7-day wait. Treat every operational holder and the brake
as untrusted until you have reviewed them. Do steps 1 to 4 of
[After acceptance](#after-acceptance-by-the-new-network) at once. Until you do, an unreviewed
holder keeps these powers:

- a pauser can pause;
- one curation signer alone can approve a package: the verifier accepts the attestation of any
  one active signer, and anyone can then register the package root;
- `PLATFORM` can record dispute outcomes, create collections and add locators;
- a brake adds 7 days, once, to each delayed operation.

Review each curation signer by itself, because one is enough to approve. For each signer that
was not agreed, call `disableSigner(signer)` on the verifier and
`revokeRole(CURATION_SIGNER, signer)` on the manager. Both take effect at once. `disableSigner`
ends the signer's epoch, so no approval it signed before the call registers a root. A root that
the signer's approval already registered stays live: `killSignerApprovals(signer)` on the
package registry stops the unminted items of every such root, and `revokePackage` stops one
root ([CUR-16, CUR-23](../spec/curation.md#rules-and-invariants)).

A registered root starts no sale by itself. The mint policy authorizes an item only when every
party the item names has accepted the root and a wallet of the lead artist's account has signed
the move ([CUR-6, CUR-10](../spec/curation.md#rules-and-invariants)). The parties are the
accounts the package names.
