# Known limitations and accepted risks

6529 Stream v1 has 150 open limitations and accepted risks. Each has an ID that is never
reused, and a row that states the limit, what follows from it, what bounds the damage, and the
record that accepted it. Rows cite the specification's rule IDs. The contracts have not been
audited ([project status](../../README.md#status)).

## Types and delay classes

| Type | Meaning |
| --- | --- |
| Accepted | An ADR or a module's design records the risk as accepted or residual. Changing it needs a design decision. |
| Gap | Not implemented, or a limit of v1. A later version can close it without reopening a decision. |
| Removed or closed | The code it described is gone, or the limitation is resolved. Only the ID is kept, under [Removed and closed IDs](#removed-and-closed-ids). |

A governed function waits one of the four [delay classes](../glossary.md#delay-class). The
classes are constants in `Roles`. Rows also name waits compiled into a contract or held as a
setting, such as 15 minutes, 2 days, 14 days, 21 days and 90 days.

| Delay | Who acts with it |
| --- | --- |
| At once | NETWORK and the operational keys |
| 24 hours | PARAMETER_SETTER |
| 3 days | FUNDS_SETTER |
| 7 days | SUCCESSOR_SETTER and ADMIN |

A brake, when one is set, can delay a scheduled action once, by 7 days. [Roles](roles.md) lists
each role's selectors.

## Gas and Glamsterdam

[ADR 0004's table][adr4-table] holds every gas figure, and the rows here quote from it. Prague
gas is what `test/integration/GasReport.t.sol` measures in CI with Foundry 1.7.1. Sepolia gas is
a receipt from a Sepolia rehearsal, named by its round, such as r4 or r7.

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-GAS-1 | Accepted | CI budgets are Prague gas. Foundry 1.7.1 has no Amsterdam EVM, so no test measures Glamsterdam gas. The Glamsterdam figures in ADR 0004 are hand measurements from Sepolia receipts. | CI's figures do not bound what users pay. A steady-state `start` measures 320,993 Prague gas, under its 370,000 ceiling ([AUC-32][auc]). On Sepolia r7 the same start cost 963,757 gas. | CI gates the new slots and accounts per operation. ADR 0004 requires every figure to be measured again once mainnet's parameters are final. | [ADR 0004][adr4-decision], decisions 1 to 3 |
| LIM-GAS-2 | Accepted | State gas is outside the regular-gas limits. How the transaction gas cap treats it rests on Sepolia's behavior. That a fixed-gas call lets a callee spend the caller's state gas rests on the EIP-8037 draft, not the final EIP. [Details][n-gas-2]. | If mainnet counts state gas against the cap, content uploads, most contract creations and `configure` no longer fit. Settlers and batchers can pay for a hostile receiver's state growth. No funds are lost. | The guidance for keepers is to send at most 2^24 gas, which leaves no state gas to draw on. No contract enforces it. The uploader writes one chunk per transaction. The draw through a fixed-gas call has no on-chain fix. | [ADR 0004][adr4-decision], decision 4; [internal review of October 2026, residual risks][review-6] |
| LIM-GAS-4 | Accepted | The contracts assume that the network fee recipient and every royalty payee are existing accounts. | A payout to an empty address creates it at the payer's cost: about 184K more gas on Sepolia, by ADR 0004's measurement. A new split vault (`ISplitWallet` in the code) pays one account creation on its first payout. | None in the contracts. `ScriptIO.params`, which supplies the deployment's parameters, reverts with `MissingParameter` when `NETWORK_FEE_RECIPIENT` is zero. No script checks that a recipient is an existing account. | [ADR 0004][adr4-decision], decision 5 |
| LIM-GAS-5 | Accepted | Two gas allowances are compiled into the English auction, sized on Prague: `DELIVERY_GAS` (300,000) and `PAYOUT_GAS` (100,000). The edition auction's payout gas is a governed limit. [Details][n-gas-5]. | A receiver or wallet that writes new state can run out. The token then stays a pending delivery, or the ETH payout is escrowed ([AUC-21, AUC-23][auc]). | Check each allowance against mainnet's parameters. Governance raises the edition auction's payout gas with `setLimits`. The English auction's allowances change only with a replacement sale contract. | [ADR 0004][adr4-security], security impact |
| LIM-GAS-6 | Accepted | The claim router takes at most 50 plain or 20 signed items per batch, with Prague-sized per-item minimums and a 1,500,000-gas shortfall ceiling ([ECO-30][eco]). [Details][n-gas-6]. | A full batch of first releases can exceed one transaction, and reverts. A hostile party to an item can revert the batch while the item is offered less than the ceiling. | Split batches, simulate privately, and put contract payees and unfamiliar tokens last or alone. Check the sizes against mainnet's parameters. | [ADR 0004][adr4-security], security impact; [Economics and payouts](../spec/economics-and-payouts.md#an-artists-signed-pull-through-the-claim-router) |
| LIM-GAS-7 | Accepted | The deploy script sets the VRF callback gas limit to 200,000 unless `VRF_CALLBACK_GAS_LIMIT` gives another value. The floor is 100,000 (`MIN_CALLBACK_GAS`). The callback writes no new slot ([ENT-13][ent]). | If Chainlink lowers its coordinator's maximum below the limit, VRF works stop until the limit is lowered. | `setConfig` raises it (24 hours, at most 2× per step) and `lowerCallbackGasLimit` lowers it (7 days) ([ENT-10, ENT-11][ent]). Check it against mainnet's coordinator. | [Entropy, parameters](../spec/entropy.md#parameters-and-limits); [ADR 0003](../adr/0003-build-time-decisions.md#sales-and-auctions-amends-adr-0001-5-6-and-9) |
| LIM-GAS-8 | Gap | CI's payees are plain funded accounts, and CI counts a contract creation without pricing its code bytes. | Safe or contract payees, and split vault deployments (mostly code), cost more than CI shows. | Measure on the target chain. ADR 0004 records the Sepolia figures of r7 and r8, and keeps the r3 table as history. | [ADR 0004][adr4-consequences], "What CI cannot check" |
| LIM-GAS-9 | Accepted | ADR 0004 measured content storage at about 1,548 gas per byte on Sepolia, against 218 on Prague, and puts the cost at about 1.65 ETH per MiB at 1 gwei. | The storage estimate in [ADR 0001's section on works, content and storage](../adr/0001-v1-scope.md#8-works-content-and-storage) no longer holds. | The uploader quotes both schedules. Reads are not repriced, so the 256 KiB inline threshold stands. | [ADR 0004][adr4-consequences] |
| LIM-GAS-12 | Accepted | The 370,000 start ceiling covers packages of at most two parties. A package can name up to 16 (`Limits.MAX_PARTIES`). | A start with more parties costs more and is outside the ceiling. | None. ADR 0004's start rows measure at most two parties. Its note of 1 November 2026 gives about 453K gas for 16 parties, measured before the plain core. | [ADR 0004's table][adr4-table]; [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-GAS-13 | Accepted | A permanent contract's call into another contract forwards all the gas EIP-150 allows. A call that fails and leaves the caller at most 1/8 of the gas it held before the call reverts with `BoundedCallShortfall` ([ID-9][id], [DSP-26][dsp]). | A refusal that consumes over about 7/8 of the gas forwarded to it reads as a shortfall. A callee that catches its own out-of-gas and returns successfully has answered. An OpenZeppelin `restricted` check short of gas reports unauthorized and reverts. | Send the transaction again with more gas. | [BoundedCall](../../src/libraries/BoundedCall.sol) |

### LIM-GAS-2: state gas and the transaction gas cap

6529 Stream v1 treats EIP-7825's cap of 16,777,216 gas as a limit on regular gas only. The
evidence is that Sepolia accepted transactions above the cap.

Under the EIP-8037 draft, a transaction whose gas limit exceeds 2^24 carries a reservoir of
state gas. A call's explicit gas limit bounds only regular gas, so a callee's state creation can
draw on the caller's reservoir through a fixed-gas call. Nobody has reproduced this draw on
Sepolia.

If mainnet counts state gas against the cap:

- Content uploads break. A full chunk costs about 38.4M gas ([flows][flows]).
- The deployment breaks. On Sepolia r5 (22 November 2026), the latest round with a table of gas
  per transaction, 18 of the 30 contract creations used more than 16,777,216 gas. On r10 the
  largest creation, `IndependentEditionAuction`'s, used 37,906,096 gas. A creation is one
  transaction and cannot be spread over several.
- Genesis does not fit. `configure` installs every role, selector and genesis wiring call in one
  transaction before the configurator renounces ADMIN. On r5 it used 17,378,098 gas, above the
  cap ([deployment records][r4-gas]). A `configure` that does not fit reverts whole: the
  configurator keeps ADMIN and nothing is lost, but genesis cannot complete.

If the draft's rule holds, settlers and batchers can pay for a hostile receiver's state growth,
and a delivery's outcome can depend on the settler's gas limit.

CI tests worst cases against the cap in Prague gas ([WS-32][ws]). The NatSpec of `BoundedCall`,
`RevenuePayment` and `ClaimRouter` states this draw and the guidance for keepers. The
NatSpec of `TokenTransfer` and of the auction's `PAYOUT_GAS` and `DELIVERY_GAS` does not.

If the final rule counts state gas against the cap, the remedy is a new build and a new
deployment, rehearsed under the final rules. Contracts whose creation exceeds the cap shrink or
are split into smaller contracts. `configure` is split across transactions, which changes the configurator, or the
genesis wiring is reduced (`MAX_WIRING_CALLS`, 64 today).

### LIM-GAS-5: gas allowances in the sale contracts

The edition auction's payout gas is set with `setLimits`, from 30,000 to 3,000,000, and is
100,000 at launch ([EA-18][ed]). Both auctions are replaceable sale contracts. Since
[ADR 0007](../adr/0007-permanence.md) no permanent contract and no renderer holds a gas figure:
the renderer's reads forward all gas.

### LIM-GAS-6: claim router batches

The hostile party to an item can be a co-payee, a signed recipient or a token issuer.

Each item carries its split vault's payee list. A `Payee` is three ABI words, 96 bytes, so a
batch of 50 items with 64-payee lists carries 307,200 bytes of payee entries alone. The
figure is computed from the struct, and no transaction of that size is recorded. It exceeds the
128 KiB that geth's transaction pool accepts for one transaction, so the sender splits the
batch.

[n-gas-2]: #lim-gas-2-state-gas-and-the-transaction-gas-cap
[n-gas-5]: #lim-gas-5-gas-allowances-in-the-sale-contracts
[n-gas-6]: #lim-gas-6-claim-router-batches

## Trust and governance

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-GV-1 | Accepted | Until the 6529 chain exists, curation rests on a trusted signer. The v1 verifier trusts the signer's key and cannot check the vote the key reports. | A compromised or careless signer can approve packages the vote did not. | At least two signers. The network disables a signer at once, and re-enabling takes 7 days and a new epoch ([CUR-4, CUR-17][cur]). It revokes a root even before registration ([CUR-2][cur]). A curator logs each approval's evidence as a `CURATION_EVIDENCE` statement. | [ADR 0001](../adr/0001-v1-scope.md#accepted-risks); [ADR 0003](../adr/0003-build-time-decisions.md#security-impact) |
| LIM-GV-2 | Accepted | The contracts cannot recompute a media SHA-256 ([WS-30][ws]), and the media checks of `open` do not run at mint ([WS-2][ws]). Uniqueness keys on the declared content hash ([CUR-12][cur]). | A mis-committed item mints and can never open its record. A wrong declared hash defeats uniqueness. | The signer's tooling verifies every declared SHA-256 against the decoded bytes and simulates `open` before it attests. No contract enforces this practice. | [Curation: the signer's checks](../spec/curation.md#what-the-curation-signers-tooling-checks); [ADR 0003](../adr/0003-build-time-decisions.md#security-impact) |
| LIM-GV-3 | Accepted | Revocation is per root, and one item can be listed in several roots. Disabling a signer stops only future registrations ([CUR-16, CUR-17][cur]). | An item listed in two roots stays consumable through the other. | The network revokes every root that lists the item (`revokePackage`), or stops every package a signer registered (`killSignerApprovals`, [CUR-23][cur]), both at once. It uses a fresh signer key after a suspected compromise. | [Curation: failure modes](../spec/curation.md#failure-modes-and-recovery) |
| LIM-GV-6 | Accepted | The manager cannot list a role's members, and `GovernanceConfigurator.verify` cannot see what the genesis wiring did ([GV-13][gv]). | `verify` misses holders outside the configuration. | `VerifyCore.s.sol` replays the manager's logs and recomputes the wiring. [Details][n-gv-6]. | [Governance: genesis configure](../spec/governance.md#genesis-configure); [runbook, read back](../../script/README.md#4-after-the-broadcast) |
| LIM-GV-7 | Accepted | Each raise of a raise-only parameter at most doubles it ([GV-19][gv]). No rule limits how many raises run in one window. | Several raises scheduled together can reach a parameter's ceiling within one delay window. | The ceiling bounds the result. The network can cancel scheduled raises, and the brake, when set, can delay each once. | [ADR 0002](../adr/0002-access-manager-hardening.md#security-impact) |
| LIM-GV-8 | Accepted | `StreamAccessManager` inherits OpenZeppelin `Multicall`, whose `DELEGATECALL` to the manager itself is the one delegatecall allowed. | `tools/check_budgets.py` scans only `src/`, so the delegatecall gate does not see it. | It batches calls into the manager itself and is not a proxy. Each batched call still waits its own class delay. | [ADR 0002](../adr/0002-access-manager-hardening.md#security-impact) |
| LIM-GV-9 | Accepted | TDH votes are off-chain until the 6529 chain exists. The network address, one 6529 Safe until the TDH bridge exists, executes their result. | A governed outcome is as reliable as that Safe and the PLATFORM key that records it. | A delayed governed action waits its class, and every action is public. The brake, when set, can delay a scheduled one once. A dispute cancel and a contested replacement cite the recorded outcome ([DSP-18][dsp], [ID-7][id]). | [ADR 0003](../adr/0003-build-time-decisions.md#owner-decisions-11-october-2026) |
| LIM-GV-10 | Accepted | ARTIST statements are as strong as the artist resolver and the 7-day `setArtistResolver` behind it ([DSP-7, DSP-8][dsp]). | A resolver that vouches for anyone makes its ARTIST entries meaningless. | The resolver's code hash is checked at every use. Every entry records its resolver, so readers can discard one resolver's entries. | [Trust assumptions](trust-assumptions.md#resolvers-and-renderer-pins); [Disputes and statements](../spec/disputes-and-statements.md#who-may-write) |
| LIM-GV-11 | Accepted | Every 6529 Stream work lives in one contract, `Stream6529`, which is not a proxy. | A defect in `Stream6529` reaches every work it holds and cannot be patched. Only its modules change. | `Stream6529` leaves its rules to replaceable modules, and CI holds it to line and size budgets ([scope](scope.md)). No external audit has been done. | [ADR 0001](../adr/0001-v1-scope.md#accepted-risks) |
| LIM-GV-15 | Accepted | The Safe checks run at deployment and at each readback only. They refuse a network that is not a canonical Safe with a threshold of at least 2, plain-key owners and no module or guard (`DeployGuards.checkHolders`). | Between readbacks the Safe can add a module or guard, change owners or threshold, or gain a delegated owner. No script can tell whether the owners are the right people. | The network's current practice is to run `VerifyCore.s.sol` after governance changes and to check the Safe's owners by hand before the deployment. No contract enforces either. | [script README](../../script/README.md#3-simulate-then-broadcast) |
| LIM-GV-17 | Accepted | Stream accepts four things from modules ([the seam](../spec/stream-and-auctions.md#the-seam)). A minter mints, records an outcome, and burns a token it holds in primary sale. TERMS sets future royalties. RENDERER draws an unfinalized work. RECORDS edits a record within what `StreamWorkFacts6529` allows. | A hostile module can do each of those things. No module can move a held token or change a fact fixed at mint. The ACCOUNTS module, outside the seam, names where an artist's owed share is paid (LIM-ID-26). | A module takes effect only after the `moduleDelay` in force when it is announced on chain, 7 days at launch (LIM-GV-30). Removal is immediate. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-GV-18 | Accepted | One 6529 Safe holds the network address until the TDH bridge exists. The operational keys are ordinary roles that the network grants and revokes at once ([GV-3][gv]). [Details][n-gv-18]. | Until the bridge, every governed action depends on that one Safe. `acceptNetwork` assumes the bridge's executor can make a plain call. | Off anvil, `DeployCore.s.sol` and `VerifyCore.s.sol` refuse a network that is not a bare canonical Safe, a holder that names a network role, and fewer than two curation signers. No guard can tell who holds the owners' keys. | [ADR 0009, governance](../adr/0009-second-permanence-pass.md#governance) |
| LIM-GV-23 | Accepted | The network chooses the delivery contract ([WS-39][ws]). No code requires a successor to keep its predecessor's locators. | `WorkRules.setDelivery` (7 days) can install a delivery contract that serves any URL for media that is not inlined, for every work, finalized ones included. [Details][n-gv-23]. | A delivery contract changes no fact. When one reverts or answers malformed data, the renderer serves no locator. A replacement waits 7 days. | [Works and storage][ws] |
| LIM-GV-24 | Accepted | A delivery contract that burns all the gas it is given stops locator-served metadata until it is replaced. [Details][n-gv-24]. | `tokenURI` reverts for works whose media are served by locator. | The network replaces the delivery contract (`setDelivery`), which takes 7 days. | [Works and storage][ws] |
| LIM-GV-26 | Accepted | A handover shows only that the new network can act on the day it accepts ([GV-4][gv]). `transferNetwork(next)` only proposes. `next` holds the network roles once it calls `acceptNetwork` itself, and the old address then holds none of them (LIM-GV-33). | A new network that later loses the ability to make calls, through a broken upgrade or an unreachable quorum, leaves every governed function without a caller. Nothing in the manager can undo that. | None in the manager. Whether the new network keeps the ability to make calls depends on how the bridge's executor is built. The handover is public and waits 7 days. | [Governance](../spec/governance.md#rules-and-invariants); `NetworkAndBrake.t.sol` |
| LIM-GV-27 | Accepted | The brake delays and cannot veto ([GV-5, GV-6][gv]). No brake is installed at launch, and the network can set one (7 days). [Details][n-gv-27]. | A scheduled action that the brake delays runs no earlier than 7 days after its ready time. The brake can also delay its own removal once. | Anyone can read the class delays in force, the brake when one is set, and the manager's logs. | [Governance](../spec/governance.md#rules-and-invariants) |
| LIM-GV-28 | Accepted | An operational key is stopped by revoking it ([GV-3][gv]). The manager has no separate suspension. | A compromised PAUSER, PLATFORM, CURATOR, STORAGE_OPERATOR or curation-signer key acts until the network revokes it. | The network revokes the key at once. It also disables a curation signer (`disableSigner`) and kills its approvals (`killSignerApprovals`), both at once. | [Governance](../spec/governance.md#rules-and-invariants) |
| LIM-GV-29 | Accepted | The PLATFORM key can append a newer `DISPUTE_OUTCOME` before a scheduled `resolveContested` executes, which makes it revert with `OutcomeNotRecorded` ([ID-7][id]). | The resolution has to be scheduled again (24 hours). | The resolution executes only if no newer outcome is appended during its 24 hours. The network controls that only while it alone holds PLATFORM. [Details][n-gv-29]. | [ADR 0009][adr9-fixes] |
| LIM-GV-30 | Accepted | The waiting periods are settings the network changes at once: `moduleDelay` (7 days at launch), `rescueDelay` (14) and `rebindDelay` (14), zero allowed, and `unclaimedPeriod` (180), never under 30 days. AccessManager role delays change by a 7-day remap. | Any of these periods can change before an action that relies on it runs. Only the 30-day minimum of `unclaimedPeriod` is guaranteed. | Every change is logged with the old and new values. A module or minter already announced keeps its time. `rescue`, `rebind`, a forfeit and an expiry read the setting in force when they are called. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-GV-31 | Accepted | The network's functions on an Independent Stream token need a role with no delay. The token asks the manager whether the caller may call the matching `StreamDirectory6529` function immediately, so only a role member calling directly passes. | If the network gave that role an execution delay, `rescue`, `setRescueDelay`, `rebind`, `setRebindDelay` and `setModuleDelay` on Independent Stream tokens would refuse every call, scheduled ones included. | The network keeps the `StreamDirectory6529` roles of these functions at no delay ([role matrix](roles.md)), as the [runbook](../../script/README.md#points-of-care) says. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-GV-32 | Accepted | A replacement module inherits only through the module it names. A module deployed with no predecessor, or with other code, inherits nothing unless it is built to. [Details][n-gv-32]. | A module with no predecessor treats existing accounts as unknown and can take a revoked root's attestations again. Accounts and roots that only the replaced module holds depend on it answering. | The network deploys a replacement that names the module in force, compares the two with `script/CheckReplacement.s.sol` and follows [Replacing a module](../operations/replacing-modules.md). The module waits `moduleDelay`. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-GV-33 | Accepted | A handover moves the network address and the five network roles ([GV-4][gv]). Every operational role stays with its holder, and a brake stays the brake. [Details][n-gv-33]. | Until the new network acts, an account the former network granted a role keeps that role, and the existing brake can delay each of the new network's scheduled operations once by 7 days. | The new network lists every holder, revokes at once what was not agreed and replaces the brake (7 days): [Handing the network over](../operations/network-handover.md). | [Governance](../spec/governance.md#handing-the-network-over); `NetworkHandover.t.sol` |
| LIM-GV-34 | Accepted | An edition's royalty-rate lock is its own bit. `StreamTerms` sets it with its master's lock. An edition created after that lock stays unlocked until someone calls `lockEditionRoyaltyRate`. | While an edition's rate is unlocked, a TERMS module can change it, also when its master's rate is locked. A TERMS module can always change an edition's receiver. | Anyone can lock the edition of a rate-locked work. A TERMS module takes effect only after `moduleDelay` (LIM-GV-30), and royalties are advisory (LIM-SAL-8). | `EditionsBase.lockRoyaltyRate`; `StreamTerms.lockEditionRoyaltyRate` |
| LIM-GV-35 | Accepted | `StreamWorkFacts6529` takes more from a RECORDS module than record edits. The module can finalize a record, repin a finalized work unless the repin is locked, change a license unless it is locked or CC0, and set both locks for good. | A hostile RECORDS module can do each of these to any work with an open record. It cannot change media, a finalized record or a CC0 license, or pass a lock. | A RECORDS module takes effect only after `moduleDelay`, 7 days at launch, which the network changes at once (LIM-GV-30). | `StreamWorkFacts6529` (`setLicense`, `finalize`, `repin`, `lock`) |
| LIM-GV-36 | Accepted | An active editions minter can create an edition of any existing master that has none (`EditionsBase.create`). It chooses the royalty receiver, a rate of up to 100%, and the cap. A cap of zero means no cap until the seal. | A hostile or faulty sale contract can take a master's one edition and set its royalty receiver and maximum. | The network admits a sale contract after `moduleDelay` and removes one at once. It can rebind an unsealed edition once `rebindDelay` has passed. The admission checklist covers what a sale contract may do ([checklist](../operations/replacing-modules.md#sale-contracts-minters)). | `EditionsBase.create` |
| LIM-GV-37 | Accepted | Adding a removed minter again does not restore it at once. `addMinter` clears the removal and starts a new wait of `moduleDelay`. Until the wait ends, the contract counts as neither an active minter nor a removed one. [Details][n-gv-37]. | During the wait the contract's running sales record no sale and burn nothing on 6529 Stream, and seal nothing on 6529 Stream Editions. `rescue` and `rebind` do not reach what it holds. | Leave a removed minter removed while its sales finish: it still records outcomes and burns. Removing the re-added contract again restores that. The wait is 7 days at launch (LIM-GV-30). | `Modules.addMinter`; `StreamBase`; `EditionsBase.seal` |
| LIM-GV-38 | Accepted | A root registers once, under the approval submitted first ([CUR-2][cur]). After `killSignerApprovals` stops that signer's roots ([CUR-23][cur]), no other signer's approval registers the root again, here or in a replacement policy ([CUR-25][cur]). [Details][n-gv-38]. | A package that a second signer also approved stops with the killed signer's packages when the killed signer's approval was submitted first. Anyone can submit an approval. The package's unminted items do not start under that root. | The curation signer approves the works again as a package with a different set of items, which has a different root. The parties accept the new root, and the lead signs new moves. | `PackageRegistry.registerPackage`, `_isLiveRoot` |

### LIM-GV-6: what the readback checks

`GovernanceConfigurator.verify` reads state: the holders, selectors, role admins and role
guardians of the configuration. The manager keeps no list of members, so a holder outside the
configuration is invisible to it.

`VerifyCore.s.sol` asks the endpoint for every log of the manager since the deployment and
replays the grants, revocations and selector mappings. It fails on:

- a role with a holder the genesis file does not name;
- a configured holder that was revoked;
- a selector mapped outside the file, or a configured selector mapped to another role;
- a closed target, or a target admin delay;
- a network that has not accepted (`NetworkNotAccepted`).

The configurator's own readback, which `VerifyCore.s.sol` runs too, fails on a changed role
admin or role guardian. `VerifyCore.s.sol` also recomputes the genesis wiring and compares its
hash with the one genesis logged. With `ALLOW_GOVERNANCE_CHANGES=1` it prints the differences the
logs show and goes on.
Scheduled operations still open are printed and do not fail the readback. The replay is as
complete as the endpoint's logs (LIM-REL-2).

### LIM-GV-18: who holds the network address

One 6529 Safe holds `network` until the TDH bridge exists. It then hands over with
`transferNetwork` (7 days) and the bridge's own `acceptNetwork` ([GV-4][gv]).
[ADR 0009](../adr/0009-second-permanence-pass.md#governance) records an earlier commitment that
no 6529 entity holds a privileged role from 1 January 2027. That commitment depends on the
bridge.

The operational keys are PAUSER, CURATION_SIGNER, STORAGE_OPERATOR, PLATFORM and CURATOR.

`DeployCore.s.sol` deploys to anvil and Sepolia only, and reverts with `ChainNotAllowed` on any
other chain. Off anvil it runs four guards of `DeployGuards`:

- `checkHolders`: the network is a bare canonical Safe, no holder names a network role, and
  there are at least two curation signers. `VerifyCore.s.sol` runs this guard again.
- `checkNoBrake`: the genesis file names no brake.
- `checkPolicy`: the governed targets and the wiring are the committed ones.
- `checkHoldersAgainst`: neither the network nor a holder is a contract of the deployment.

`DeployGuards` holds three more checks, written for a mainnet genesis, that no script calls
today. `checkRoleGroups` refuses the deployer as the network or a holder, and an account
in two of three groups: the network, the pausers and the curation signers. `checkRecipients` refuses the deployer as the
museum, the marketplace owner or the network fee recipient. `checkSubscription` refuses a VRF
subscription unless the entropy module is its only consumer and, on mainnet, its owner is the
network.

### LIM-GV-23: what a delivery contract can and cannot do

A delivery contract cannot change a work's media, hashes, records, licenses, royalty rates,
renounced powers, renderer pins or on-chain completeness. The interface `IWorkDelivery` does not oblige a
successor to serve the locators its predecessor served. Whoever writes the
successor decides whether it does.

### LIM-GV-24: a delivery contract that burns gas

`preferredLocator` forwards all gas to the delivery contract. One that burns everything it is
given makes the call run short, and the call reverts.
[ADR 0007's gas rule](../adr/0007-permanence.md#2-the-gas-rule-replaces-the-first-plans-bounded-gas-rule)
forbids reading a shortfall as a refusal.

- Not affected: an on-chain complete work whose image primary is inlined and whose license is
  SPDX. It never asks the delivery contract.
- Affected: a primary that is not inlined, a non-image primary beside a preview that is not
  inlined, and a `LicenseRef` text among the media.

A work whose artist renounced the repin recovers only through `setDelivery`, so recovery needs
live governance.

The design rejected answering on a shortfall instead of reverting. A low-gas call would then
get cacheable metadata without its media.

### LIM-GV-27: what the brake reaches

A brake can delay a scheduled operation once, by 7 days after its ready time. An action with no
delay is never scheduled, so the brake cannot reach it. Any class can be shortened by a 7-day
remap, which is stock `AccessManager` behavior.

### LIM-GV-29: the network as its own PLATFORM holder

`resolveContested` takes the hash of the latest recorded outcome and waits 24 hours with that
hash fixed in its calldata. The hash binds the outcome's block time and its place in the chain
(`StatementLog`), so the outcome has to be recorded before the resolution is scheduled. The
outcome write and the execute cannot share one batch.

A PLATFORM holder that appends a newer outcome during the 24 hours voids the scheduled call. The
network rules that out only by holding PLATFORM alone for that time. No runbook describes the
procedure.

A PLATFORM grant the network gives itself outlasts a handover until the new network revokes it
(LIM-GV-33). `DeployGuards.checkRoleGroups`, the mainnet check that no script calls today,
refuses a genesis file that names the network as a holder.

### LIM-GV-32: what a replacement module inherits

A new `Accounts` deployed naming the module it replaces serves that module's accounts: IDs,
roots, wallets, payout addresses, freezes and pending changes ([ID-42 to ID-45][id]). A new
`PackageRegistry` deployed naming the policy it replaces refuses every root that policy revoked
([CUR-25][cur]). A mint policy inherits nothing else: no approvals, acceptances, move nonces,
content releases or barred items.

An accounts module with no predecessor, installed while accounts exist, treats each as unknown:

- The account's payout is not resolved, and the money stays in the vault.
- A freeze or a pending replacement is not in force.
- The address an ID was made from is that account's only wallet, also for an account that had
  moved away from it.

A mint policy with no predecessor, built on a verifier that attested before, takes those
attestations again, a revoked root's included. For that reason the network
deploys a mint policy with no predecessor on a new verifier.

Under any new mint policy a burned work's content stays unmintable
(`Stream6529.tokenOfContent`) until the network releases it again there, and that release bars
the burned item there too. A release not yet used has to be made again.

Accounts and roots that only the replaced module holds depend on it answering. If it does not
answer, they are stopped: the failure never opens an account or a root.

### LIM-GV-33: what a handover leaves in place

The operational roles are PAUSER, CURATION_SIGNER, STORAGE_OPERATOR, PLATFORM and CURATOR. A
role stays with its holder, and that includes the former network's own address if it granted
itself one. The manager keeps no list of a role's members, so it cannot revoke them at a
handover.

Until the new network acts, a PLATFORM holder still records dispute outcomes, creates
collections and adds locators. The existing brake can delay each of the new network's scheduled
operations once by 7 days, its own removal included. A handover made because the
network's key is compromised leaves those holders and that brake in place until the new network
acts.

The new network lists every holder from the manager's `RoleGranted` and `RoleRevoked` logs with
`script/VerifyCore.s.sol --sig "holders()"`.

### LIM-GV-37: a removed minter added again

A removed minter keeps its record, so it still records the outcome of a token it holds in
primary sale and burns one (`Modules._wasActiveMinter`). `addMinter` on that contract clears
the removal time and sets a new activation time, `moduleDelay` after the call. Until that time:

- on 6529 Stream, the contract mints nothing, records no outcome and burns nothing;
- on 6529 Stream Editions, it creates and seals no edition, and mints only copies of editions
  sealed before its removal;
- an edition auction's settlement, void, abandonment and close of an unsealed sale wait with
  it, because each of them seals;
- `rescue` and `rebind` are blocked, because both count from the removal time that the
  re-addition cleared.

A removed minter seals nothing either (`EditionsBase.seal`). The edition auction voids an
unsealed sale of a removed minter without sealing.

### LIM-GV-38: a root stopped with its signer

`registerPackage` records the signer whose approval was submitted, and refuses a root that is
already recorded (`PackageExists`). `killSignerApprovals` stops every root recorded for that
signer before the call. `packageOf` then reports such a root as revoked. So does `isRevoked`,
which a replacement policy asks.

A stopped root has no way back in v1, whoever else approved it. The same items are approved
again only as another root: a package with one item added, removed or changed. A one-item
package needs a second item or a changed item. Recorded acceptances and signed moves name the
old root and do not carry over.

[n-gv-6]: #lim-gv-6-what-the-readback-checks
[n-gv-18]: #lim-gv-18-who-holds-the-network-address
[n-gv-23]: #lim-gv-23-what-a-delivery-contract-can-and-cannot-do
[n-gv-24]: #lim-gv-24-a-delivery-contract-that-burns-gas
[n-gv-27]: #lim-gv-27-what-the-brake-reaches
[n-gv-29]: #lim-gv-29-the-network-as-its-own-platform-holder
[n-gv-32]: #lim-gv-32-what-a-replacement-module-inherits
[n-gv-33]: #lim-gv-33-what-a-handover-leaves-in-place
[n-gv-37]: #lim-gv-37-a-removed-minter-added-again
[n-gv-38]: #lim-gv-38-a-root-stopped-with-its-signer

## Identity and recovery

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-ID-2 | Accepted | No wallet acts for an account while it is frozen, or while a replacement is pending and has not lapsed ([ID-2, ID-8][id]). | The account cannot start sales, sign or edit records during a replacement's 14-day notice, for up to 90 days more if the replacement is contested, or during a freeze of 14 days per placement. Running sales continue. [Details][n-id-2]. | The network cancels a replacement (`cancelReplacement`) or unfreezes (`unfreeze`) at once. A freeze cannot be extended while it runs, but the network can end it and place it again ([ID-8][id]). | [Identity and recovery][id] |
| LIM-ID-3 | Accepted | A wallet can contest a replacement during its 14-day notice ([ID-7][id]). The replacement then runs only if the network upholds it within 90 days, citing an outcome recorded after the contest. Otherwise it lapses. | No wallet acts for the account for up to 14 plus 90 days. A newer recorded outcome voids a scheduled resolution (LIM-GV-29). | The network cancels the replacement at once (`cancelReplacement`). Anyone ends a lapsed contest (`expireContest`). `resolveContested` waits 24 hours. | [Identity and recovery][id] |
| LIM-ID-7 | Accepted | Every wallet of an account has the same power ([ID-2, ID-5][id]). | Whoever holds any one wallet of the account can stage an own change (2 days) and cancel the account's other own changes. The owner's other wallets can cancel that change the same way. | The network freezes the account at once (14 days, [ID-8][id]), cancels a pending own change (`cancelOwnChange`) and replaces the root with 14 days' notice ([ID-6][id]). The owner removes the wallet from the consolidation. | [Identity and recovery][id] |
| LIM-ID-9 | Accepted | A failing, malformed or changed consolidation source answers "no" for every wallet but the root ([ID-4][id]). | Only the root acts for each account until the source is fixed. A read of the source that runs short of gas reverts the transaction and never answers "no" ([ID-9][id]). | The network swaps the source (`setConsolidationSource`, 7 days). | [Identity and recovery][id] |
| LIM-ID-11 | Gap | `isArtist` is false for a subject that is not minted yet ([ID-11][id]). | ARTIST statements start at mint. | Curator and platform statements can use the pre-mint subject. | [Identity and recovery][id] |
| LIM-ID-12 | Gap | The payout check refuses by address the module's wiring, its AccessManager, its consolidation source and the contracts listed at its deployment ([ID-10][id]). It recognizes other contracts only by a rule, and only once they have code. [Details][n-id-12]. | An artist can name an unrecognized contract as the payout address. The artist's share then stalls until an own change, which waits 2 days, moves the payout address back. An unreleased share can be forfeited after the unclaimed period (LIM-ECO-13). | The accounts module checks the payout address again when the change executes ([ID-10][id]). Tools check `SplitLedger.walletFor` and `isPayoutAllowed` off-chain. A new accounts module lists the helper contracts deployed since. | [Identity and recovery][id] |
| LIM-ID-13 | Accepted | Profile fields are unverified claims. The signatures cover them, and no contract checks them against 6529 profiles. | A profile field can name another profile. | An interface that displays a profile field checks it off-chain. | [Identity and recovery](../spec/identity-and-recovery.md) |
| LIM-ID-19 | Accepted | A replacement package registry can register any address that no accounts module knows and the payout check allows ([ID-10][id]). `register` admits only the package registry installed now (`UnboundCaller` otherwise) and trusts it to have verified the account's acceptance. [Details][n-id-19]. | A registration takes nothing from an existing account. The new account's root and payout address are the registered address itself, and its ID is new. It can only pre-empt an address someone meant to register (`AccountTaken`). | The person whose address was pre-empted registers with another wallet. The network replaces the package registry (7 days). | [Identity and recovery][id] |
| LIM-ID-20 | Accepted | A replaceable consolidation source answers, live, which wallets other than the root act for an account ([ID-2, ID-4][id]). ADR 0009 accepts this as a departure from ADR 0007's rule that permanent code takes no instruction from replaceable code. | The source decides which non-root wallets act for each account. | The root never depends on the source. The network swaps the source after 7 days, and a freeze stops an account at once. | [ADR 0009][adr9] |
| LIM-ID-21 | Accepted | When a non-root wallet signed the move, the start reads the delegation contract ([CUR-10][cur]). | Foundry's gas report on Prague measures a steady-state start at 368,018 gas, against 320,993 when the root signed the move. That is about 47,000 more, inside the 370,000 ceiling ([AUC-32][auc]). Some starts on this path can pass the ceiling. [Details][n-id-21]. | Sign moves with the root for the cheapest start. | [ADR 0009][adr9]; [ADR 0004's table][adr4-table] |
| LIM-ID-22 | Accepted | After a `killSignerApprovals`, a start of a package registered before it reads one more storage word ([CUR-23][cur]). | A cold storage read costs 2,100 gas under EIP-2929. No row of the gas table measures such a start. | None needed. | [ADR 0009][adr9] |
| LIM-ID-23 | Accepted | A wallet of a frozen or delisted account can open an account of its own ([ID-8][id], [ID-13][ind]). [Details][n-id-23]. | The holder of the frozen or delisted account can act through a new account until the network reacts. | The network's monitor watches `ArtistRegistered` for wallets consolidated with a frozen or delisted root. The network freezes the new account at once or delists it (24 hours). | [ADR 0009][adr9-fixes] |
| LIM-ID-24 | Accepted | Collaborator consent has no expiry ([ID-3][id], [IND-71][ind]). `Consent(address subject,bytes32 what)` binds the contract and the item hash, with no deadline and no nonce. | Consent holds until it is used or its signing wallet leaves the account. One wallet in two accounts satisfies both. | A collaborator who withdraws moves the signing wallet out of the account before the item is used. | [ADR 0009][adr9] |
| LIM-ID-25 | Accepted | The lead-payee rule sees one account ([CUR-8][cur]). A curated item refuses the lead artist's account as a fixed payee. It cannot see a second account the lead controls, named as a collaborator and paid at a fixed address. | A freeze of the lead's account does not hold that payee's share. | The curation signer's tooling checks the parties before it attests. | [ADR 0009][adr9-fixes] |
| LIM-ID-26 | Accepted | Artist identity and payout addresses come from a replaceable accounts module ([ID-17][id]). | A new accounts module answers who acts for an artist and where vault shares are paid. The current `Accounts` code answers existing accounts from the module it replaces ([ID-42][id]). A module with other code answers as it is written. | A module takes effect only after `moduleDelay`: 7 days at launch, and the network can change it at once, zero allowed. A missing or failing module leaves money in the vaults. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ID-27 | Accepted | A freeze blocks a contest, and the network can place a freeze again ([ID-8][id]). | A freeze placed with a replacement covers the replacement's whole contest window. | None. The freeze is the network's first step against a stolen key (LIM-ID-7). | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ID-28 | Accepted | A replaced accounts module must never be named in the directory again ([ID-44][id], [ID-46][id]). The directory accepts any module the network proposes, a replaced one included, and a module named again writes again. [Details][n-id-28]. | The module named again drops what the successor recorded: an artist registered there is unknown, a root replaced there acts again, and a freeze placed there is not in force. | Only the network proposes a module, and the proposal waits `moduleDelay`, 7 days at launch (LIM-GV-30). The [checklist](../operations/replacing-modules.md#accounts-accounts-on-streamdirectory6529) forbids naming a replaced module again. To undo a replacement, deploy a module whose `previous` is the module in force. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ID-29 | Accepted | An address reserved as a new root in the replaced module when its successor is activated stays reserved there ([ID-43][id]). [Details][n-id-29]. | The address never registers as an artist and never becomes another account's root. It can still become the root of the account it was reserved for. | The [checklist](../operations/replacing-modules.md#accounts-accounts-on-streamdirectory6529) says to settle or cancel pending root changes before activating, where possible. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ID-30 | Accepted | The consolidation adapter reads at most four registrations in each direction of a pair (`MAX_REGISTRATIONS_READ`) ([the adapter](../spec/identity-and-recovery.md#the-consolidation-adapter)). | A live registration behind four that are not live is not found. The wallet then does not count as consolidated with the root, and only the account's other wallets act for it. | The network can swap the source (`setConsolidationSource`, 7 days). | `ConsolidationAdapter` contract notes |

### LIM-ID-2: the payout during a restraint

The payout address reads zero while the account is frozen, and while a pending change would
move it ([ID-10][id]).

A 6529 Stream work that names the account as a party does not start during a freeze or a
pending replacement, whatever the account accepted before ([CUR-19][cur]).

### LIM-ID-12: contracts the payout check cannot recognize

Beyond the addresses it refuses outright, the check refuses a contract only once it has code,
and only if it declares a protocol interface, is governed by the AccessManager or is a split
vault ([ID-10][id]). It does not recognize two kinds of address, and accepts both:

- A split vault's predicted address before the vault is deployed. The check cannot tell it
  from an empty account.
- A contract deployed after the accounts module that declares no protocol interface, is not
  governed by the AccessManager and is not one of the split ledger's vaults. A new helper
  contract is one example, and a contract outside the network that cannot pull is another.

### LIM-ID-19: what a package registry can register

An address that is or was a root, in the module or in any module it replaces, is never
registered again ([ID-43][id]). An accounts module deployed with no predecessor does not know
earlier accounts (LIM-GV-32).

### LIM-ID-21: starts that can pass the ceiling

A VRF item started through a non-root wallet's move can pass the 370,000 ceiling. So can any
start on this path after the network replaces the accounts module or the mint policy. Foundry's
gas report on Prague measures about 12,800 gas more for such a start while a second accounts
module has not copied the account. It measures about 8,000 more under a second mint policy
([ADR 0004][adr4-table], "After a replacement").

### LIM-ID-23: a second account for the holder of a frozen or delisted account

Package acceptance, or an Independent Stream join, by a wallet consolidated with a frozen or
delisted root creates a new account. The consolidation source answers pairs only and has no
reverse lookup.

### LIM-ID-28: naming a replaced accounts module again

The successor keeps its own copy of each account it copied. If the network later activates the
successor, or a module that reads it, the successor answers those accounts from that copy. The
copy holds no freeze or new root that the module named again recorded in the meantime.

`test_Successor_Hazard_AReplacedModuleNamedAgainAndItsSuccessorDisagree` shows both effects: the
module named again drops what the successor recorded, and the successor does not see what the
module named again recorded after it.

### LIM-ID-29: a reservation the replaced module keeps

A change pending at activation reserves its new root in the replaced module. The new module
copies the change. When the change is cancelled, lapses or fails in the new module, the replaced
module still reports the reservation and can no longer clear it. Under one module the same
cancellation frees the address.

The reservation affects only the address the change names as its new root. For an own change
that is a wallet of the account. For a replacement it is the address that signed the acceptance.

[n-id-2]: #lim-id-2-the-payout-during-a-restraint
[n-id-12]: #lim-id-12-contracts-the-payout-check-cannot-recognize
[n-id-19]: #lim-id-19-what-a-package-registry-can-register
[n-id-21]: #lim-id-21-starts-that-can-pass-the-ceiling
[n-id-23]: #lim-id-23-a-second-account-for-the-holder-of-a-frozen-or-delisted-account
[n-id-28]: #lim-id-28-naming-a-replaced-accounts-module-again
[n-id-29]: #lim-id-29-a-reservation-the-replaced-module-keeps

## Sales and auctions

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-SAL-1 | Accepted | A self-bid at the opening bid keeps a 1/1 from the museum. Genesis sets the opening bid to 0.05 ETH on the asset allowlist, so a 1/1's first bid is at least that ([AUC-16][auc]). [Details][n-sal-1]. | Anyone, the artist included, can keep an unsold 1/1 from the museum by bidding the opening bid. The work is recorded as SOLD to that bidder. The bidder pays the network fee: about 0.0125 ETH at the genesis 25%. | `PARAMETER_SETTER` changes the opening bid with `AssetAllowlist.setOpeningBid`, after a delay of 24 hours, to any value up to `type(uint96).max`. The call reverts unless it names the asset's current revision. There is no price cap. | [ADR 0001](../adr/0001-v1-scope.md#accepted-risks) |
| LIM-SAL-7 | Accepted | The ledger and the escrow handle only standard ERC-20 tokens. Sales are in ETH only. ERC-20 royalties paid to split vaults are released, and escrow credits flushed, with exact balance deltas ([ECO-23][eco]). | A fee-on-transfer or rebasing token freezes its own releases and escrow credits. A token whose `transfer` returns nothing is released and flushed. Nothing is lost: a move that is not exact reverts and changes no balance or credit. | None needed for ETH sales. | [Economics and payouts](../spec/economics-and-payouts.md) |
| LIM-SAL-8 | Accepted | Royalties are advisory: `royaltyInfo` is ERC-2981 ([AUC-7][auc]). | A marketplace can ignore them. | None on-chain. | [ADR 0001, 6529 Independent Stream](../adr/0001-v1-scope.md#16-6529-independent-stream) |
| LIM-SAL-9 | Accepted | A start can be front-run, and a move has no "not before". `MoveToStream` binds the root, item, nonce and deadline, and no start time ([CUR-10][cur]). | Anyone who sees a move can start first. The victim's `startWithBid` reverts at the cost of gas, and the work starts at a time the artist did not choose. | Front-running is accepted: the victim can bid on the started auction. A "not before" field is deferred, because it changes the signed struct for every signer and tool. Artists can revoke unused moves ([CUR-11][cur]). | [Internal review of October 2026, decisions and accepted risks][review-4] |
| LIM-SAL-10 | Accepted | Assets sent to the auction outside its own flows are stranded: a token sent with a plain `transferFrom`, an ERC-20 transferred to it directly, or ETH forced into it. [Details][n-sal-10]. | None of them is credited to anyone or counted in the auction's books. Each is the sender's loss. A rescued work is the exception. | None in v1: no sweep of stray assets is implemented. | [Internal review of October 2026, decisions and accepted risks][review-4] |
| LIM-SAL-12 | Accepted | The museum is a governed address read at settlement ([AUC-24][auc], [ECO-37][eco]). The resolver refuses only zero and system contracts. [Details][n-sal-12]. | A `setMuseum` that lands redirects every unsold 6529 Stream work settled afterwards, auctions already running included. An account unable to move ERC-721 tokens would hold the works for good. | `FUNDS_SETTER` makes the change, and it waits 3 days. The runbook checks the new museum before the change is scheduled. | [ADR 0005, the primary-sale outcome][adr5-outcome] |
| LIM-SAL-14 | Accepted | A rescue checks the token's own record only ([AUC-35][auc]). It does not see the removed minter's sale, and the token records neither who minted it nor where it has been. [Details][n-sal-14]. | A sale contract learns of the rescue when its sale is settled. A token whose sale contract recorded no outcome before the token left it is within reach of a rescue. | The network re-adds the minter when its sale should finish as a sale. A sale contract is admitted only if it mints to itself and records the outcome before any transfer out ([admission checklist](../operations/replacing-modules.md#sale-contracts-minters)). | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-SAL-16 | Accepted | An Independent Stream token whose settlement calls fail holds its sale for 2 days after the end. From then, anyone may call `settleOrRefund`, which credits the bid back when the settlement fails ([AUC-45, AUC-46][auc]). [Details][n-sal-16]. | `settle` calls into the token and pays the split vaults it names. A token whose settlement needs more than the refusal gas can be refused after 2 days. 6529 Stream's sales are never refused. | Keepers settle with `settle` first. The network raises the refusal gas, which only rises, if an Independent Stream token needs more. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-SAL-17 | Accepted | The refusal gas only rises ([the refusal exit][exit]; [ADR 0001's governance section](../adr/0001-v1-scope.md#13-governance)). A raise can never be undone. [Details][n-sal-17]. | A later fork that lowers the transaction gas cap or reprices CALL far enough stops `settleOrRefund` for good on this auction. Independent Stream sales whose tokens refuse would then hold their bids. | Raise only to a measured need, never toward the ceiling in advance. Check every fork's transaction cap and CALL pricing against the current value. The auction is replaceable. | [The refusal exit][exit] |
| LIM-SAL-18 | Accepted | An unsold 6529 Stream work goes to the museum the economics resolver names at settlement ([AUC-24][auc]). | A museum change reaches every later settlement. | `FUNDS_SETTER` makes the change, and it waits 3 days (LIM-SAL-12). A work already moved stays where it went. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-SAL-20 | Accepted | No contract enforces the keeper's start rule. The network's keeper starts every 1/1 through `SaleStarter`, which starts the sale, deploys the payout vaults and opens the record in one transaction. `EnglishAuction.start` stays permissionless. | A start made directly leaves the vaults and the record to later permissionless calls (LIM-CNT-19, LIM-ECO-7). | Anyone can make those calls later. | `test_SaleStarter_DeploysBothVaultsAndOpensTheRecord` in `EnglishAuctionEndToEnd.t.sol` |
| LIM-SAL-21 | Accepted | The English auction fixes three addresses at its deployment: the economics resolver, the asset allowlist and the directory. It reads the museum, the fee recipient at settlement and the expired-credit recipient from that resolver ([AUC-48][auc]). | After the network replaces Stream's economics resolver or the allowlist, the English auction still follows the retired ones: their museum, their fee recipient and their opening bid. | When the network replaces either, it keeps the retired contract's settings current or replaces the English auction too. | [ADR 0009][adr9-fixes] |
| LIM-SAL-22 | Accepted | An unsold Independent Stream work waits in the network's sale contract ([IND-17][ind]). | The artist cannot take it out without a sale. | The work can be offered again there for the same item, from 15 minutes after its sale's end ([AUC-55][auc]). | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-SAL-23 | Accepted | A dispute pause lets the high bidder leave a 1/1 auction at no cost ([DSP-15][dsp]). The withdrawn amount is no reserve, and a bid it outbid is not restored ([AUC-16][auc]). | Bidding starts again from the opening bid. A bidder that outbids shortly before a pause and withdraws in it displaces the standing bid, whose bidder is credited and has to bid again. | A sale takes one pause, and only a pauser key pauses ([DSP-13][dsp]). The resumed sale runs at least the governed duration ([DSP-17][dsp]), so a displaced bidder has that long to bid again at its earlier price. | `IEnglishAuction.withdrawBid` contract notes |

### LIM-SAL-1: the opening bid

The asset allowlist holds the opening bid ([ADR 0007](../adr/0007-permanence.md)). The
English auction reads ETH's opening bid from it when a bid is placed ([AUC-15][auc]). Sales are
in ETH only.

After the network fee, the rest of a self-bid's price is paid to the seller's split. A self-bid
below the opening bid is refused ([AUC-16][auc]):
`test_Museum_ASelfBidMustReachTheOpeningBid` in `Museum.t.sol` tests a self-bid of 1 wei.

### LIM-SAL-10: stray assets and rescued works

The auction refuses every safe transfer but its own mint ([AUC-29][auc]). A plain transfer
cannot be refused.

A rescued work does leave the auction. One that is back in the auction when its sale is settled
goes to the museum ([AUC-56][auc]). One that arrives after its sale closed is sent there by
anyone ([AUC-58][auc]).

### LIM-SAL-12: the museum address

Nothing on chain checks that the museum is an existing Safe or EOA able to manage ERC-721
tokens. The deploy script and the runbook check that.

The auction moves an unsold 6529 Stream work with a plain `transferFrom`, with no receiver
callback, so nothing is ever pending for the museum ([AUC-33][auc]).

### LIM-SAL-14: what a rescue reaches

`rescue` reaches a token exactly when a removed minter holds it and no sale outcome was ever
recorded for it, once `rescueDelay` has passed since the removal.

After a rescue:

- The English auction reads the recorded outcome at settlement and closes the sale with refunds,
  wherever the work is ([AUC-36][auc], [AUC-56][auc]). An edition sale that followed is void
  ([EA-22][ed]).
- Until then a rescued sale that is still running takes bids. Each is credited back once
  ([AUC-36][auc]).
- An Independent Stream work rescued after its sale had already closed unsold leaves that closed
  sale, and an edition sale that followed it, as they were.

A sold token is out of reach because its sale contract recorded the outcome before the token
left it. The English auction does so ([AUC-57][auc]). No token it sold, sent to the museum
or holds for a buyer can be rescued, whatever the network does to the minter list. A sale
contract that let a token leave with no outcome recorded would leave that token within reach, at
any address with code that the network adds and then removes as a minter.

Checking custody history in the token would cost gas on every transfer and mint for good, so
the token does not do it.

### LIM-SAL-16: the refusal exit

`settle` calls into the token and pays the split vaults it names. From 2 days after the end,
anyone may call `settleOrRefund`. It runs the settlement in one frame of fixed, governed gas. If
that frame fails, the sale closes with the bid credited back.

### LIM-SAL-17: when a fork could close the refusal exit

`settleOrRefund` needs the refusal gas, 1/63 of it more, and 1,000 gas for the call
(`BoundedCall.hasSufficientGas`). The exit stops working on this auction if a fork lowers the
transaction gas cap below that sum and the transaction's own overhead, or reprices CALL past
the 1,000 gas kept for it.

The refusal gas is at most 15,000,000. At that ceiling the sum is 15,239,096 gas, under the
EIP-7825 cap of 16,777,216. The figure is arithmetic: no test runs the exit at the ceiling.

Governance can deploy and admit a new auction with a lower value. Independent Stream tokens then
sell through it.

[n-sal-1]: #lim-sal-1-the-opening-bid
[n-sal-10]: #lim-sal-10-stray-assets-and-rescued-works
[n-sal-12]: #lim-sal-12-the-museum-address
[n-sal-14]: #lim-sal-14-what-a-rescue-reaches
[n-sal-16]: #lim-sal-16-the-refusal-exit
[n-sal-17]: #lim-sal-17-when-a-fork-could-close-the-refusal-exit

## The edition auction

The edition auction clears at one price for every winner ([EA-6][ed]). [ADR 0005][adr5] gives
the game theory of that rule and first recorded LIM-EA-1 to LIM-EA-12.

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-EA-1 | Accepted | Any bid in the soft-close window extends the close, so a one-unit bid at the base step in every window keeps a sale open. Each such bid costs its gas. Its escrow comes back unless the bid wins. | Settlement and claims wait. The backstop is a hard close: a bid in its last window extends nothing, so the sale ends like a sealed close, and a last-moment bid cannot be answered (LIM-EA-6). | The extension stops at the governed backstop ([timing][ed-timing]). A stricter rule, that only winning bids extend, was not adopted: ADR 0005 puts its cost at about 100,000 more gas per bid in the window. | [ADR 0005][adr5] |
| LIM-EA-2 | Accepted | With a margin above zero, the breadth rule tilts toward more copies. Units added at a lower step can lower the clearing price within the margin. A large winner can use this to cut its own price. | Revenue falls, by at most the margin. In [ADR 0005's example][adr5-lim], one unit at 0.0464 ETH turns 80 copies at 0.0511 ETH into 81 at 0.0464 ETH: 8% less revenue. | The margin is zero at launch ([ADR 0005 §17](../adr/0005-stream-editions-auction.md#17-amendment-14-december-2026-the-breadth-margin-launches-at-zero)), so the tilt needs the network to set one. Revenue stays at least `(100% − margin)` of `R*`. A change to the margin waits 24 hours. | [ADR 0005][adr5] |
| LIM-EA-3 | Accepted | Shill bidding. The creator, or anyone, can bid from wallets the protocol cannot link to the artist. High bids set a de facto reserve. Low ones inflate the count, for example to farm TDH. | Fewer copies at a higher price, or more copies minted to the shill. | Bids are firm and public ([EA-5][ed]), so every shill bid is a real purchase that pays the network's share. Bids from unlinked wallets cannot be stopped on-chain. | [ADR 0005][adr5] |
| LIM-EA-4 | Accepted | A dense book raises settlement cost. Bids on every step raise the clearing's cost, and a capped sale's departure sweep adds gas per departure at the cut step. The settler pays. | Settlement takes more calls, each of bounded gas: a call scans at most 24 words of the book (eight steps each), and the departure sweep runs in chunks ([ADR 0004's table][adr4-table]). | Every bid is fully escrowed with a one-unit minimum, so an attacker who fills every step pays for a unit at each. Each settler sweeps on its own, so a griefer's sweep never blocks a keeper's. | [ADR 0005][adr5]; [its amendment on settlers' sweeps][adr5-sweep] |
| LIM-EA-5 | Accepted | Demand reduction. A marginal bidder bids the lowest step that gets in, and a buyer of several copies bids for fewer. | Revenue is below what the bidders would pay. | None: it is inherent to a uniform price, and visible on the public ladder. | [ADR 0005][adr5] |
| LIM-EA-6 | Accepted | Last-block ordering. A block builder can reorder or censor bids in the final blocks, and front-running can knock out marginal winners. | A late bidder can miss the sale. | The soft close restarts the window after every bid until the backstop. In the backstop's last window ordering and sniping matter again (LIM-EA-1). Exact step payments leave no slippage, settlement uses no oracle, and refunds are pulled. | [ADR 0005][adr5] |
| LIM-EA-7 | Accepted | Supply follows claims. Copies exist only once winning bids are claimed ([EA-9][ed]). The edition auction sets no deadline for claiming a bid. | Until every winner claims, fewer copies exist than were sold. A refund, once credited, follows the unclaimed-credit rule (LIM-ECO-11). | Anyone can push a claim with `claimBidFor`, which mints to the bidder and credits its refund. | [ADR 0005][adr5] |
| LIM-EA-8 | Accepted | A master can name a sale kind that no admitted sale contract serves, and it still mints: sale kinds are opaque to the tokens. | Its edition cannot be sold until such a sale contract is admitted. | Before attesting, the curation signer's tooling checks that the named kind has an admitted sale contract that would open the item. | [ADR 0005][adr5] |
| LIM-EA-11 | Accepted | Nothing opens an edition auction automatically ([EA-1][ed]). `open` is accepted until `softWindow` before the close ([EA-25][ed]): 10 minutes after the 1/1's end at launch. The edition auction's emergency pause refuses it (`SalePaused`). | If nobody opens the sale by then, or the edition auction is paused through the window, this edition auction can never sell that work's editions. A sale opened in time with no bid seals the edition at zero for good. | The network's keeper opens the edition auction right after every edition-master start ([runbook](../../script/README.md#keepers)), and anyone can open it. An edition nobody opened stays unbound, so a later admitted sale contract of its kind can open it. | [ADR 0005][adr5]; [its amendment on binding at open][adr5-bind] |
| LIM-EA-13 | Accepted | Firm bids lock ETH until settlement ([EA-5][ed]). No bid is withdrawn. | A bidder's escrow is held through the 1/1's run, its extensions, a dispute pause of up to 3 days, the soft-close backstop and the wait for a settler. | Before settlement, a bid comes back only if the 1/1 is cancelled, which voids the sale ([EA-13][ed]), or if the sale is abandoned ([EA-19][ed]). Anyone can settle and push claims. | [ADR 0005][adr5] |
| LIM-EA-14 | Accepted | The editions of a disputed 1/1 keep selling. | Bidders can buy editions of a work that is later cancelled. | Bids stay firm during the dispute. A cancel voids the sale with full refunds ([EA-13][ed]). | [ADR 0005][adr5] |
| LIM-EA-15 | Accepted | A capped settlement needs each settler's order ([EA-8][ed]). [Details][n-ea-15]. | A reordered order reverts. An order that skips a departure strands only its sender's own sweep. It never strands the sale or another settler's sweep, and never misallocates. | `settlementOrderFor(saleId, settler)` computes each settler's rest. A stranded settler settles from another address. | [ADR 0005][adr5]; [its amendment on settlers' sweeps][adr5-sweep] |
| LIM-EA-16 | Accepted | The edition auction accepts a bid placed after the 1/1's cancellation when the close is far off. It caches the 1/1's end and reads the 1/1 on a bid only within `softWindow` of the close ([EA-13][ed]). | The bid's escrow waits for the void and is then refunded in full, like every other. Nothing is minted or paid. | Any `settle` call voids the sale at once. `endTimes(saleId).oneOfOneState` shows the cancellation before a bid. | `UniformEditionAuction` contract notes |
| LIM-EA-17 | Accepted | The lens's whole-log views run out of gas beyond about 7,000 to 9,000 departures at one step, depending on the view. [Details][n-ea-17]. | Beyond those counts, front ends lose the live clearing and quote for that sale. `bidOf`, `bidOutcome` and the paged order still answer, and settlement itself is bounded per call ([EA-8][ed]). | Keepers page with `settlementOrderFor(saleId, settler, fromPosition, max)` ([runbook](../../script/README.md#keepers)). Departures come only from raises, so each is a firm purchase. | [ADR 0005's amendment of 1 November 2026][adr5-fix] |
| LIM-EA-18 | Accepted | From a fixed 21 days after its close, anyone can `abandon` a sale that paid nothing, if its 1/1 was cancelled or its auction gives no usable answer ([EA-19][ed]). Every bid is refunded and the edition is sealed at zero. | `abandon` refuses while the 1/1 answers that it is running, paused, ended or settled. Such a sale waits, bids held, until someone settles the 1/1 and then the sale. An abandoned sale's master has an edition with no copies. | Anyone can settle a 1/1 and an edition sale. | [ADR 0005's amendment of 15 November 2026](../adr/0005-stream-editions-auction.md); `UniformEditionAuctionAbandon.t.sol` |
| LIM-EA-19 | Accepted | Bids are firm ([EA-5][ed]) for the whole open period ([EA-17][ed]). Every edition sale closes 15 minutes after its 1/1's final end, an offset compiled into the auction, plus soft-close extensions up to the backstop. | Bids stay locked from their placement to settlement. Copies mint only after settlement. | Bidders can read the 1/1's end at any time. Offering an unsold 1/1 again does not move the close. | [Editions and sales][ed] |
| LIM-EA-20 | Accepted | The edition auction stores times in 32 bits. It refuses an open from 2^32 seconds (7 February 2106), and a soft end past that time reverts with `ClockOverflow`. | No edition sale opens on this edition auction from that date. | The network replaces the edition auction before then. | `test_Clocks_RevertAtTheBoundInsteadOfWrapping` |
| LIM-EA-21 | Accepted | A sale contract can close an edition for good by sealing it at zero ([ED-25][ed]). `StreamEditions6529.seal` takes any supply not below the copies minted, zero included. | An edition sealed at zero never mints a copy. | Only the edition's own sale contract seals. The network adds sale contracts after `moduleDelay`, removes a faulty one at once, and can rebind an unsealed edition with no copies. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-EA-22 | Accepted | After a restart, an edition sale shows the 1/1 end it recorded ([EA-17][ed], [IND-56][ind]). The sale caches its 1/1's end and reads it again only on a bid or raise near the close, and at settlement. [Details][n-ea-22]. | `endTimes(saleId)` can show an end other than the 1/1's, in two cases. Neither moves money. | The sale settles and every bidder claims. `endTimes(saleId)` shows the close in force. | `UniformEditionAuction` contract notes |
| LIM-EA-23 | Accepted | The lens and settlement round the network fee differently. `Clearing.networkFee` is `floor(revenue * feeShare / 100,000)`. Settlement rounds the seller's part down and pays the network the rest. | Under the governed ladder bounds the two never differ: a base price is a power of ten of at least 10^12 wei, so every revenue is a multiple of 10^10 wei and both divisions are exact. | `SaleSettled` logs the two amounts settlement paid. A sale contract with other ladder bounds can show the 1-wei difference. | `IUniformEditionAuction.Clearing` contract notes |
| LIM-EA-24 | Accepted | A sale counts its live units in 32 bits ([EA-24][ed]). One bid of a sale with no cap can hold all 2^32 - 1 of them. In a capped sale that takes at least `(2^32 - 1) / cap` bids, rounded up. | Later bids revert with `InvalidQuantity` once the units are full, and that sale takes no other bidder. | Bids are firm ([EA-5][ed]), so the units are paid for: at least 4,294 ETH at the lowest base price, held until settlement. A unit that wins is bought. | `IUniformEditionAuction.InvalidQuantity` contract notes |

### LIM-EA-15: settlement orders and shared relayers

A shared public relayer such as Multicall3 is one settler for all its callers, who share one
sweep. Keepers settle directly or through their own contract
([runbook](../../script/README.md#keepers)).

Losing bidders also pay gas for their bid and their refund claim. `quote` and
`lowestWinningStep` show before bidding whether a bid would win now.

### LIM-EA-17: the lens beyond several thousand departures

ADR 0005 measured the figures through the edition auction, with the log in its worst order
([ADR 0005's amendment of 1 November 2026][adr5-fix]). `clearing` and `quote` cost about
5,000 gas a departure at the cut step. The ADR does not name the hardfork or the tool. Against
an `eth_call` limit of 50,000,000 gas:

| View | Departures that fit |
| --- | --- |
| `clearing`, `quote` | about 9,000 |
| `departures` | about 8,000 |
| `settlementOrder`, the two-argument `settlementOrderFor` | about 7,000 |

The paged `settlementOrderFor` costs `O(n log max)`: about 21,900,000 gas for a page of 96 at
10,000 departures. No bid is withdrawn, so a departure comes only from a raise.

### LIM-EA-22: the cached 1/1 end

A work is offered again only from 15 minutes after its sale's end ([AUC-55][auc]), so the
edition sale's bidding is never cut short. The sale shows an end other than the 1/1's in two
cases:

1. A dispute pause moved the 1/1's end after the sale last read it, and nobody bid in between.
   After the restart, `endTimes(saleId)` reports a close counted from the earlier end. The sale
   was open until its real close, which had passed.
2. The end of a dispute pause that ran out is computed from the auction's settings until a call
   writes it. If the network lowers `duration` in between, the written end is earlier than the
   one an edition sale recorded, and that sale closes 15 minutes after the end it recorded.

An edition sale follows the restarted 1/1 in one case, and only for that one further sale. The
case is that four things happen in a single block: the edition sale is opened, `duration` is
changed, the 1/1 is settled and the work is offered again.

[n-ea-15]: #lim-ea-15-settlement-orders-and-shared-relayers
[n-ea-17]: #lim-ea-17-the-lens-beyond-several-thousand-departures
[n-ea-22]: #lim-ea-22-the-cached-11-end

## Economics and payouts

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-ECO-1 | Accepted | A token that blocks an account, as USDC can, blocks payments to that account and releases from it. | Payments to a blocked account are escrowed and cannot flush. A blocked fixed payee's royalty share stays in its royalty vault. Once marked, it can be sent to the network after the unclaimed period, 180 days at launch ([ECO-44][eco]). | A blocked fixed payee releases to another address with `releaseTo` ([ECO-17][eco]). `recover` (3 days) moves an escrow credit. [Details][n-eco-1]. | [Economics and payouts][eco]; [ADR 0003](../adr/0003-build-time-decisions.md#economics-amends-adr-0001-7) |
| LIM-ECO-2 | Accepted | Rotating a payout address does not revoke its release signatures ([ECO-20][eco]). | If the payout returns to an earlier address, that address's unexpired authorizations work again. | Revoke nonces with `SplitLedger.revokeNonce`, or sign short deadlines. | [Economics and payouts](../spec/economics-and-payouts.md#an-artists-signed-pull-through-the-claim-router) |
| LIM-ECO-3 | Accepted | Anyone can release a fixed payee to its own account ([ECO-15][eco]), and that release can land before the payee's signed release. | A signed release of an exact amount then reverts without consuming its nonce ([ECO-22][eco]). The funds are already the payee's. | Sign `type(uint256).max` to take whatever is due. | [Economics and payouts](../spec/economics-and-payouts.md#an-artists-signed-pull-through-the-claim-router) |
| LIM-ECO-4 | Accepted | `setFeeTerms` recognizes only some system contracts as invalid recipients ([ECO-3][eco]). Sales pay the recipient the economics resolver names at settlement. A royalty vault names, for good, the fee recipient current when its work was minted ([ECO-43][eco]). | A recipient that refuses ETH from a 100,000-gas call, or a system contract the resolver does not recognize, is never paid. Its fees collect in the escrow, and the network moves its own credits without consent ([ECO-28][eco]). | `setFeeTerms` waits 3 days, and the network changes the fee vault's destination in 3 days. `EconomicsResolver`'s notes say the runbook checks that a new recipient exists and accepts ETH. `script/README.md` has no such step. | `EconomicsResolver` contract notes |
| LIM-ECO-5 | Gap | No settlement recorder exists. The single-use settlement keys of [ADR 0001's economics section](../adr/0001-v1-scope.md#7-economics) are not implemented. | There is no shared on-chain settlement record. Each sale contract's own state prevents a second settlement ([AUC-20][auc]). | None needed for v1's sale contracts. | [ADR 0001, economics](../adr/0001-v1-scope.md#7-economics) |
| LIM-ECO-6 | Accepted | A split vault freezes an asset that does not move exact amounts ([ECO-23, ECO-24][eco]). [Details][n-eco-6]. | The affected asset stays in the vault. Its payees cannot release it, and it cannot be forfeited either. The vault's other assets are unaffected. | A vault cannot be changed. A marketplace chooses the royalty token, so the risk is limited to non-standard tokens paid as royalties. | [Economics and payouts][eco] |
| LIM-ECO-7 | Accepted | Funds paid to a split vault's address before the vault is deployed need one later `createWallet`: a CREATE2 of 66 bytes and one storage word ([ECO-11, ECO-39][eco]). [Details][n-eco-7]. | In Foundry's gas report, a `createWallet` for a seller vault with one artist payee costs 96,160 Prague gas. [ADR 0004][adr4-table] estimates 0.43M under Glamsterdam, unmeasured. If deploying a vault ever became impossible, funds at never-deployed addresses would stay there. | The edition auction deploys the seller's and royalty receiver's vaults at `open` ([EA-20][ed]). `SaleStarter` deploys the vaults of a 1/1 in the start transaction. A direct start leaves them to a later `createWallet`. | [Economics and payouts](../spec/economics-and-payouts.md#payee-lists-wallets-and-the-split-ledger) |
| LIM-ECO-8 | Accepted | `sweepExcess` is bounded per token address ([ECO-40][eco]). No on-chain check can see that two addresses share one balance. | For a token with two addresses over one balance, a sweep of the uncredited address takes the credits' backing. A positive rebase makes creditors' growth sweepable, and a negative rebase leaves the last flush short. | A sweep is a network decision and waits 3 days. The network can choose not to sweep such a token. | [Economics: the escrow][eco] |
| LIM-ECO-9 | Accepted | The split ledger fails closed on several non-standard tokens and recipients. [Details][n-eco-9]. | A refused release leaves the tokens in the vault. Where the recipient caused the refusal, the payee can use `releaseTo`. A fee-on-transfer token cannot be released at all (LIM-ECO-6). An ERC-721 sent to a vault with `transferFrom` is stuck. | Use standard tokens, do not read the ledger's accounting inside a release callback, and never send NFTs to a split vault. | [Economics: payee lists, wallets and the split ledger](../spec/economics-and-payouts.md#payee-lists-wallets-and-the-split-ledger) |
| LIM-ECO-10 | Accepted | Every release from a royalty vault also pays the network fee vault its share ([ECO-43][eco]). | A release costs more gas, more for an ERC-20 than for ETH. No recorded measurement gives the amounts. A token that refuses the vault leaves the network's share due while the payee's release stands. | Only the network is paid this way. Other fixed payees are not pushed, so none of them can block another's release. | `NetworkShare.t.sol` |
| LIM-ECO-11 | Accepted | Unclaimed shares and credits go to the network after the unclaimed period ([ECO-44 to ECO-46][eco]). `StreamDirectory6529.unclaimedPeriod` is 180 days at launch. The network changes it at once, never under 30 days, and a forfeit or expiry reads it when attempted. | A change applies to marks and credits already running: a share marked 30 days ago can be forfeited as soon as the period is 30 days. Money that arrives after a mark is never taken by that mark. | Claim within the period. Every change of the setting is logged with the old and new values. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ECO-12 | Accepted | A governed vault's forward log can name a token the vault never held. `forwardERC721` and `forwardERC1155` are permissionless and take any token address, so a contract that does nothing makes the vault emit `TokenForwarded`. | An indexer that trusts the log alone can be misled. | Key the log on the token address and match the token's own `Transfer` ([events](../integrators/events-and-indexing.md#caveats)). | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ECO-13 | Accepted | A payee who cannot release can still be marked and forfeited ([ECO-44][eco]). An artist payee with a frozen account or an unresolved payout address cannot release. A mark still starts, and the share goes to the network after the period. | A long freeze or an unresolved account can cost the artist that share. | A freeze lasts 14 days per placement. The period is 180 days at launch. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ECO-14 | Accepted | A release also pays the network fee vault, from a balance read after the payee's transfer. The ledger records the reading taken before it. A token whose reported balance changes during a release can make the two disagree. | A later release of that token from that vault can revert with an arithmetic panic, until the vault's reported receipts return to the earlier level. ETH is unaffected, and so are tokens whose balances change only by transfers. | A vault cannot be changed. A marketplace chooses the royalty token, so the risk is limited to non-standard tokens paid as royalties (LIM-ECO-6). | `SplitLedger._due` contract notes |
| LIM-ECO-15 | Accepted | The split ledger keeps a vault's books for each token address ([ECO-13][eco]). No on-chain check can see that two addresses share one balance (LIM-ECO-8). | For a token with two addresses over one balance, releases through both addresses can pay one payee more than its share of that token, and the vault's other payees less. | Sales pay ETH only, so such a token reaches a vault only as a royalty paid in it or a direct transfer. ETH and single-address tokens are unaffected. No test puts such a token in a split vault. | [Economics: payee lists, wallets and the split ledger](../spec/economics-and-payouts.md#payee-lists-wallets-and-the-split-ledger) |

### LIM-ECO-1: where `recover` can move a credit

`recover` has three branches ([role matrix](roles.md)):

- A split vault's credit moves only to a replacement vault of identical configuration.
- Another account's credit moves only to the replacement that account itself named.
- The network's own credit moves to any address but zero, the escrow or itself, with no consent.

### LIM-ECO-6: assets that do not move exact amounts

A release requires both balances to move by exactly the amount. It fails for a token that moves
a wei more or less than asked, charges a fee on transfer or rounds shares. A negative rebase
(`ObservedDecreased`) stops that asset's releases until receipts reach the recorded mark again.
A token whose `transfer` returns nothing releases normally.

Unclaimed shares of assets that move normally can be marked and, once the unclaimed period has
passed since the mark, forfeited to the network ([ECO-44][eco]). A frozen asset cannot.

### LIM-ECO-7: vaults that are not deployed yet

ADR 0004 estimates the Glamsterdam cost from 1,542 gas per code byte. By the same arithmetic,
the 66 bytes of a vault would fill a 60M-gas block only at about 586 times that price. No run
measured either figure. Deployed vaults are not affected by any such change.

### LIM-ECO-9: ledger edge cases

The ledger refuses, and the tokens stay in the vault:

- a token whose `transfer` returns more than 32 bytes;
- a fee-on-transfer token;
- an ETH recipient whose fallback returns more than 32 bytes.

The vault itself copies a callee's whole return. Its 66 bytes of code set no bound on the size
of that return. A large return makes only that failing release cost more gas, or reverts it
with `BoundedCallShortfall`. Nothing is recorded, and no other payee, asset or vault is
affected.

A vault used as an ERC-1271 signer reverts with `BoundedCallShortfall` in place of
`InvalidSignature`. A vault used as an `asset` reverts with `TokenReadFailed`. Nothing moves.

`released` and `totalReleased` are updated before the transfer, and their getters do not check
the lock, so inside a release callback they already count the release. `observed` and
`releasable` revert while a release of the vault is in progress.

For a legacy NFT that has `transfer(address,uint256)`, a release of an amount could move the
token whose ID equals that amount.

[n-eco-1]: #lim-eco-1-where-recover-can-move-a-credit
[n-eco-6]: #lim-eco-6-assets-that-do-not-move-exact-amounts
[n-eco-7]: #lim-eco-7-vaults-that-are-not-deployed-yet
[n-eco-9]: #lim-eco-9-ledger-edge-cases

## Content, records and rendering

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-CNT-1 | Accepted | A work depends on off-chain storage until someone uploads its media and `markOnChainComplete` marks it on-chain complete ([WS-17][ws]). | The media depends on Arweave and IPFS, and `tokenURI` serves the preferred locator. | The network pays for the Arweave and IPFS copies: two pinning providers and a 6529 node today. Locators are append-only, and dead ones are marked and passed over. Anyone can pay for the on-chain upgrade. | [ADR 0001, works, content and storage](../adr/0001-v1-scope.md#8-works-content-and-storage) |
| LIM-CNT-2 | Accepted | Locators are checked for shape only ([WS-18][ws]). | A registered locator can point at other bytes. An Arweave Name System (ArNS) undername can be 43 characters long, the length of a transaction ID, so the shape check accepts it. | The storage operator chooses the preferred copy only among the locators registered for the file ([WS-22][ws]). No contract checks the bytes a locator serves, and no record says how the operator checks a copy. Quotas apply per file ([WS-19][ws]). | [Works and storage: locators](../spec/works-and-storage.md#add-a-locator-and-switch-the-preferred-location); [ADR 0001, works, content and storage](../adr/0001-v1-scope.md#8-works-content-and-storage) |
| LIM-CNT-3 | Accepted | No contract recomputes the declared SHA-256 ([WS-30][ws]). Every chunk's keccak256 is checked at every read ([WS-28][ws]). | The declared digest can be checked only off-chain. A wrong digest makes a different file ID and cannot displace the honest file. | Verify off-chain. Curation checks digests (LIM-GV-2). | [Reading a work: media](../integrators/reading-a-work.md#media-inline-or-by-locator) |
| LIM-CNT-4 | Accepted | `license_url` links to spdx.org over HTTPS ([RND-24][rnd]). | The URL is not content-addressed. | The license text is in the content store, on-chain from finalize ([WS-9][ws]), and named as `license_text_file`. | [Rendering: license fields](../spec/rendering-and-tokenuri.md#license-fields) |
| LIM-CNT-5 | Gap | The renderer limits a record: 12,288 bytes (`Limits.MAX_RECORD_BYTES`), 1,024 units (values, keys and backslash escapes), depth 8, 32 attributes with four keys, 512 `%` and `#`, and numbers of at most 24 bytes ([RND-10, RND-12][rnd]). `StreamWorkFacts6529` has no such limits. | A record over a cap renders core-only metadata marked `"record_status":"invalid"` and never reverts ([RND-9][rnd]). The artist can fix it until finalize. | Keep the rest in linked files. Write non-ASCII text as UTF-8, never as `\uXXXX` escapes. | [Rendering: rules](../spec/rendering-and-tokenuri.md#rules) |
| LIM-CNT-6 | Gap | Trait names are printable ASCII only (`Renderer`). | A non-ASCII trait name invalidates the record. Look-alikes that depend on the font, such as `l` and `I` or `0` and `O`, remain. | The renderer's own traits come first ([RND-14][rnd]), and a record cannot use one of their names ([RND-13][rnd]). | [Rendering: rules](../spec/rendering-and-tokenuri.md#rules) |
| LIM-CNT-7 | Gap | The renderer has no page that unpacks a gzip file. `Gzip` and `GzipBase64` files are served by locator only ([RND-18][rnd]). | Compressed media never inlines. | A later renderer can add one. Renderers are pinned per work. | [Rendering: media selection](../spec/rendering-and-tokenuri.md#media-selection) |
| LIM-CNT-8 | Gap | The renderer bundles no dependencies ([RND-19][rnd]). | A script whose record declares `dependencies` is served by locator. | None in v1. | [Rendering: the page around a script](../spec/rendering-and-tokenuri.md#the-page-around-a-script) |
| LIM-CNT-9 | Gap | The renderer inlines a script of up to 8 KiB in `tokenURI` (128 KiB in `fullTokenURI`) with at most 1,024 `<`, and `Identity` media up to an eighth of the threshold, 32 KiB at launch ([RND-17, RND-19][rnd]). | Larger files are served by locator. | Store media meant to inline as attested `Base64`. | [Rendering: media selection](../spec/rendering-and-tokenuri.md#media-selection) |
| LIM-CNT-10 | Accepted | Renderer pins fail closed ([RND-2][rnd]). | A finalized work whose pinned renderer's code changed has no metadata until it is repinned. | The network alone repins a finalized work (`repinRenderer`), unless the artist renounced `RENDERER_REPIN`. The RENDERER module draws unfinalized works ([RND-1][rnd]). The network replaces it on `Stream6529`, and the artist on an Independent Stream contract. [Details][n-cnt-10]. | [Rendering: failure modes](../spec/rendering-and-tokenuri.md#failure-modes-and-recovery) |
| LIM-CNT-11 | Accepted | A manifest holds up to 4,096 chunks (`ContentStore.MAX_CHUNKS`, [WS-26][ws]). A large one is registered in pieces from list chunks (`registerManifestList`, [WS-51][ws]). One-call registration (`registerManifest`) suits only small manifests. | The uploader's gas model puts a one-call registration of 512 chunks at 58,191,604 gas under Glamsterdam. By list, no transaction exceeds one chunk's write, 38,479,491 gas in the model, which fits the 50M estimate cap of geth and reth. | The uploader registers by list (`--manifest list`, or `auto` above 16 chunks) and resumes with `--only-missing`. | [uploader README](../../tools/content/README.md#gas-schedules-the-cap-and-quotes), which compares the model with Sepolia receipts |
| LIM-CNT-12 | Gap | The statement log is append-only and open ([DSP-1][dsp]). It has no removal and no pause, does not check that a `supersedes` target exists, and accepts any token as a subject. | Wrong entries stay, and supersession is resolved off-chain. | Readers filter by role and resolver, and key subjects on the official addresses. | [Disputes and statements](../spec/disputes-and-statements.md#subjects-and-kinds); [ADR 0001, disputes](../adr/0001-v1-scope.md#12-disputes) |
| LIM-CNT-13 | Accepted | No contract enforces the conventions. Only the curation signer's tooling and readers check the declarations document, the conservation floor and the convention statement kinds ([DCL-1 to DCL-33][dcl]). | A reader that skips the checks required by `DCL-2` shows unchecked claims. The conservation floor shows that the copies existed at approval, and nothing after it. A power is renounced only when `IWorkPowers` reports it. | The rules, schemas and reference tools are published ([`tools/conventions`](../../tools/conventions/README.md)). | [ADR 0006](../adr/0006-work-powers-and-conventions.md), decision 3 |
| LIM-CNT-14 | Accepted | A renunciation in the RECORDS module cannot be undone ([WS-37, WS-38][ws]). [Details][n-cnt-14]. | Once renounced, the work keeps its rate, its license or its renderer pin for good. | The reference tools in [`tools/conventions`](../../tools/conventions/README.md) show what a renunciation stops before the artist signs. | [ADR 0006](../adr/0006-work-powers-and-conventions.md#accepted-risks) |
| LIM-CNT-16 | Accepted | A renounced renderer repin cannot be undone ([WS-37, WS-38][ws]). Once a work's lead artist renounces `WorkPowers.RENDERER_REPIN`, which is possible only after finalize, `repinRenderer` reverts for that work from then on. | If a later protocol change breaks the pinned renderer, the work's `tokenURI` can revert or show less for good. The record and the license stay on-chain, as does the media of an on-chain complete work. [Details][n-cnt-16]. | The fact sheet of `tools/conventions` shows the renunciation on the `renderer` row (`until: renounced`). | [ADR 0006](../adr/0006-work-powers-and-conventions.md), amendment |
| LIM-CNT-17 | Accepted | No contract makes an added store keep serving its files, and the network chooses which stores to add ([WS-41][ws]). `addStore` (7 days) pins a store by its code hash and cannot pin what the store serves. [Details][n-cnt-17]. | If the store stops serving, the file stays recorded as complete there. Nothing on chain clears the record. Readers hash every byte again, so a store can fail to serve content and can never alter it. | Review each store before `addStore`: its bytes must not be removable. Upgrade such works into the content store. The content stays on Arweave and IPFS. | [Works and storage][ws] |
| LIM-CNT-19 | Accepted | Logs show a work's parties only once its record opens ([WS-44][ws]). `WorkMinted` does not carry them, to keep the start inside its gas budget. [Details][n-cnt-19]. | A work started directly can stay unopened, its parties known only from the approved package off chain. | The network's keeper starts every 1/1 through `SaleStarter`, which opens the record in the start transaction (LIM-SAL-20). The curation signer's tooling simulates `open` before attesting. | [ADR 0007](../adr/0007-permanence.md) |
| LIM-CNT-20 | Accepted | `StreamWorkFacts6529` holds no renderer budget. A record is one chunk of at most 24,575 bytes, and a preview has no bound there. The pinned renderer decides what it shows. | A record the pinned renderer refuses renders core-only metadata with a record status. A preview over the renderer's bound is served by locator. [Details][n-cnt-20]. | Before finalizing, an artist renders the record with the renderer that finalize will pin. No contract requires it. | [Rendering and tokenURI](../spec/rendering-and-tokenuri.md) |
| LIM-CNT-21 | Accepted | The renderer inlines only from the content store, and inlines a primary file only for a work marked on-chain complete ([RND-17][rnd], [WS-17][ws]). [Details][n-cnt-21]. | A file held only in an added store is never inlined and is served by locator. Its work cannot be marked on-chain complete. An on-chain complete work whose primary cannot inline can show no media URL. | Anyone writes the file's chunks to the content store (`writeChunk` or `linkChunk`) and then attests it complete (`attestComplete`). `markOnChainComplete` then passes. A renderer that reads `WorkRules.fileStore` can also be pinned. | [Works and storage][ws] |
| LIM-CNT-22 | Accepted | `tokenURI` reads no file that has a chunk linked from more than 3 parts (`Renderer.MAX_PARTS_PER_CHUNK`). Anyone can link a chunk from up to 256 parts, before or instead of a whole write. | `tokenURI` serves such a file by its locator and shows such a record as `incomplete`. `fullTokenURI` reverts where it cannot inline ([RND-21][rnd]). The 8M bound ([RND-26][rnd]) holds whatever the part count. | Anyone writes the chunk whole, or links it again from fewer parts. Either replaces the link, so the part count only falls. [Details][n-cnt-22]. | `TokenUriBudget.t.sol`; `ContentStorePermanence.t.sol` |
| LIM-CNT-23 | Accepted | A replaceable module answers where a finalized work's off-chain media is served from. `StreamWorkFacts6529` keeps the content hashes for good. The locators come from the delivery module (`WorkRules.setDelivery`). | A new delivery module can point a finalized work's media at other copies. | Readers check every fetched file against its SHA-256. The renderer checks a served locator's kind, length and characters only. The `ar://` and `ipfs://` shape check is in the replaceable delivery contract. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-CNT-24 | Accepted | A record that was never opened before its token was burned can never be opened ([WS-3][ws], [RND-29][rnd]). A record opens for a live token only. [Details][n-cnt-24]. | The copies of an edition whose master was burned unopened render at most the core facts and the dispute statement, for good. | Anyone can open a record from the mint on, and `SaleStarter` opens it in the start transaction (LIM-CNT-19). | [ADR 0010](../adr/0010-plain-permanent-core.md) |

### LIM-CNT-10: the renderer slot of an Independent Stream contract

On an Independent Stream 1/1 contract the RENDERER slot is the artist's ([IND-77][ind]). A wallet
of the artist's account announces a module, and anyone installs it once the contract's
`moduleDelay` has passed. A wallet of the artist's account can also empty the slot at once
(`test_RemoveModule_TheArtistEmptiesTheSlotAndItsAnnouncementAtOnce`). While the slot is empty,
`tokenURI` of every unfinalized work of that contract reverts, and finalize reverts with
`NoRenderer`.

A pin stores the renderer's address and code hash ([RND-3][rnd]). It does not fix what that code
reads. A renderer that reads another contract, or storage of its own that someone can write, can
change its output while its code stays the same. On an Independent Stream contract the artist
chooses the renderer that finalize pins, and renouncing `RENDERER_REPIN` needs only the artist's
signature (LIM-CNT-14). The tests of a pin cover a renderer whose code changes ([RND-2][rnd]). None
covers a renderer whose output changes under the same code.

### LIM-CNT-14: what a renunciation needs and blocks

Renouncing `ROYALTY_RATE` or `RELICENSE` needs the artist's signature and the network's role on
`renounce` (PARAMETER_SETTER, 24 hours). Renouncing `RENDERER_REPIN` needs only the artist's
signature.

Renouncing `RELICENSE` also blocks a later move to CC0 and any correction of the license-text
pointer.

### LIM-CNT-16: what can break a pinned renderer

A change to how existing code hashes are computed, or a renderer dependency that stops
answering, could break a pinned renderer. The renderer forwards all gas, so a gas repricing
alone makes a render cost more gas and does not break it.

### LIM-CNT-17: files in an added store

Added stores are append-only. A wallet of the work's artist, or the storage operator, records
that a file is complete in an added store (`WorkRules.setFileStore`, which logs `FileStoreSet`).
The call checks every chunk of the file against that store. Nothing on chain clears the record if the store later stops serving. Anyone can
complete the file in the content store as well.

The network can retire a store (`retireStore`, 24 hours). A retired store counts nothing new.

The renderer inlines only from the content store (LIM-CNT-21).

### LIM-CNT-19: what a logs-only reader learns, and when

`RecordOpened` carries a work's parties, its payees with shares, its initial license, its seed
and its media list. A reader of logs alone learns them at that event and not at mint. Anyone can
open a record once the token is minted, while the token is live ([WS-3][ws]).

### LIM-CNT-20: records and previews the renderer refuses

Today's renderer refuses a record over 12,288 bytes or one that is not valid JSON. Once the work
is finalized the core-only rendering is for good, unless the network can still repin the work's
renderer (LIM-CNT-16).

The renderer's bound for a preview is 16,384 cost-weighted bytes (`Limits.MAX_PREVIEW_BYTES`).

### LIM-CNT-21: an on-chain complete work with no media URL

The delivery contract answers the ONCHAIN location, which has no URL, when the preferred kind
that applies to a work is ONCHAIN and the work is on-chain complete. If the renderer cannot
inline that work's primary, for example because the file is over the inline limit, the metadata
carries no media URL even when live locators exist. A file preference, or a preferred kind
other than ONCHAIN, serves a locator instead. The storage operator sets both.

### LIM-CNT-22: chunks linked from parts

The file or record reads normally once the chunk is written whole or linked from 3 parts or
fewer. Uploaders write a chunk whole while a whole chunk fits one transaction. The uploader refuses a part size
that needs more than 3 parts, so a part is at least 8,192 bytes.

### LIM-CNT-24: a master burned before its record opened

The copies render only where a renderer answers. With no renderer, `uri` reverts as it does for
a live master ([RND-29][rnd]).

A burned work can no longer be edited or finalized: those record rules and the terms module act
on live tokens. `WorkRules.repinRenderer` has no such check, so the network can still repin a
burned work that was finalized.

A master burned after its record opened keeps that record, and the burn does not stop its copies
from rendering it.

[n-cnt-10]: #lim-cnt-10-the-renderer-slot-of-an-independent-stream-contract
[n-cnt-14]: #lim-cnt-14-what-a-renunciation-needs-and-blocks
[n-cnt-16]: #lim-cnt-16-what-can-break-a-pinned-renderer
[n-cnt-17]: #lim-cnt-17-files-in-an-added-store
[n-cnt-19]: #lim-cnt-19-what-a-logs-only-reader-learns-and-when
[n-cnt-20]: #lim-cnt-20-records-and-previews-the-renderer-refuses
[n-cnt-21]: #lim-cnt-21-an-on-chain-complete-work-with-no-media-url
[n-cnt-22]: #lim-cnt-22-chunks-linked-from-parts
[n-cnt-24]: #lim-cnt-24-a-master-burned-before-its-record-opened

## Entropy

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-ENT-1 | Accepted | Chainlink VRF v2.5 never expires a request, so a repeat adds another outstanding request, and the first delivery wins ([ENT-4, ENT-5][ent]). | While several requests for a content are outstanding, whoever can withhold or order their deliveries (the oracle, a searcher or a block builder) chooses which of their random words becomes the seed. | Repeats back off exponentially, which limits how many words there are to choose from: at most 15 requests in a year at the 3-day base. The choice remains. [Details][n-ent-1]. | [Entropy: first delivery wins](../spec/entropy.md#first-delivery-wins); [ADR 0003](../adr/0003-build-time-decisions.md#sales-and-auctions-amends-adr-0001-5-6-and-9) |
| LIM-ENT-2 | Accepted | A hostile approved package can spend the subscription's funds on draws: `requestSeed` has no role ([ENT-1, ENT-17][ent]). | It can spend one draw per content, plus the repeats the backoff allows for each undelivered draw: at most 14 a year each at the 3-day base, per coordinator tenure ([ENT-5][ent]). A request made before a revocation still delivers. | The network revokes the package at once and keeps little in the subscription. No record sets the amount. Independent Stream requests never use the subscription ([ENT-21][ent]). | [Entropy: the request gate](../spec/entropy.md#the-request-gate) |
| LIM-ENT-3 | Accepted | The entropy module does not support Chainlink's `migrate`. A pending request blocks cancelling a subscription, and other consumers of a shared subscription can drain it. | A coordinator change orphans pending requests ([ENT-8][ent]). An old subscription cannot be cancelled while one of its requests is pending, so its balance stays in it until then. | Use a dedicated subscription and follow the documented coordinator change. `DeployGuards.checkSubscription` requires the module to be the only consumer, but no script calls it today. `VerifyCore.s.sol` reads back the stored subscription ID. It does not read the subscription's consumers. | [Entropy: coordinator change](../spec/entropy.md#coordinator-change) |
| LIM-ENT-4 | Accepted | VRF works need a mint policy that names an entropy module ([ENT-12][ent]). | Without such a mint policy, VRF items do not start. | The mint policy is a module the network can replace. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-ENT-5 | Accepted | The owner of the VRF subscription can cancel it or remove the module at once, outside the governed delays. `DeployGuards.checkSubscription` requires a mainnet owner to be the network, but no script calls it today. | If the subscription is cancelled, curated VRF works cannot start until a new subscription is funded and `setConfig` (24 hours) points the module at it. | The network keeps little in the subscription, and no record sets the amount. Its current practice is to watch the coordinator's `SubscriptionCanceled`, `SubscriptionConsumerRemoved` and `SubscriptionOwnerTransferRequested` events. | [script README, after the broadcast, step 3][script-vrf] |
| LIM-ENT-7 | Accepted | A module replacement can redraw the seed of content that is not minted yet. A coordinator replacement orphans pending requests, and each pending content is requested again. Seeds already delivered survive a coordinator replacement ([ENT-8][ent]). | After a module replacement, such content can get a different seed from the one first delivered. Minted works keep their seeds: the seed is stored in the token at mint ([ENT-18][ent]). | The network replaces the module or coordinator while no request is pending, or publishes the redraw. | [Entropy](../spec/entropy.md) |
| LIM-ENT-8 | Accepted | Independent Stream VRF is paid by the requester and is off at launch ([ENT-20 to ENT-22][ent]). The wrapper address is zero at launch, so no request is possible until the network sets one (`setWrapper`, 7 days). [Details][n-ent-8]. | `requestIndependentSeed` refuses a caller that cannot receive the returned overpayment. An Independent Stream VRF work mints only after its seed is delivered. | Read the wrapper's quote before requesting. | `VrfEntropyIndependent.t.sol` |
| LIM-ENT-9 | Accepted | A wallet of the artist can still buy an Independent Stream seed for a contract on a suspended template ([ENT-20][ent]). `requestIndependentSeed` asks the module's `isActive`, which also passes a suspended template and refuses a revoked one. | The artist pays for a seed that the artist's contract cannot use while the template stays suspended. Nothing of the network's is used. | None. The requester pays and chooses to ask. | `VrfEntropyModule.requestIndependentSeed`; `IndependentStreamRegistry.isActive` |
| LIM-ENT-10 | Accepted | The entropy module asks the package registry it was deployed with. It does not follow a replacement of the mint policy ([ENT-23][ent]). | A new policy that names the old module gets no seed for a root approved only in the new policy. The old module still requests for a root revoked only in the new policy. | A new mint policy comes with an entropy module deployed for it. `script/CheckReplacement.s.sol` refuses a candidate whose module asks another registry. The network revokes in both policies until the old module is removed from the subscription. | [Replacing a module](../operations/replacing-modules.md#mint-policy-packageregistry) |

### LIM-ENT-1: how many requests can be outstanding

The k-th repeat waits `retryDelay * 2^(k-1)`, capped at 30 days. Let `m` be the number of
repeats whose wait is below the cap. After an undelivered period
`T >= (2^m - 1) * retryDelay`, the number of requests to one coordinator in one tenure is at
most:

```text
1 + m + floor((T - (2^m - 1) * retryDelay) / 30 days)
```

At the 3-day base `m = 4`, so at most 15 requests exist after a year. A fixed 3-day delay would
allow 122. A coordinator replacement restarts the count. A coordinator restored after another
(A, then B, then A again) can also deliver its requests from its earlier tenure.

A repeat never invalidates an earlier request ([ENT-5][ent]). If it did, an observer could
discard a word it disliked.

### LIM-ENT-8: the requester's payment

`requestIndependentSeed` forwards the wrapper's own quote to Chainlink's VRF v2.5 wrapper and
returns anything paid above it.

[n-ent-1]: #lim-ent-1-how-many-requests-can-be-outstanding
[n-ent-8]: #lim-ent-8-the-requesters-payment

## Independent Stream

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-IND-1 | Accepted | The network receives nothing from a sale on a marketplace that ignores ERC-2981, a sale at a 0% royalty rate (there is no floor), an off-chain sale after a self-bid at the opening bid, or a side payment ([residual leakage](../spec/independent-stream.md#residual-leakage-accepted)). | The Independent Stream module cannot see these sales. A replacement Independent Stream module or sale contract could take a different fee. | No listed contract sells through the network's sale contracts without the share ([IND-52, IND-54][ind]). The share in force is the module's record, which only ever falls ([IND-73][ind]). A new module waits `moduleDelay` (LIM-GV-30), a new sale contract 7 days (`setAdapter`). | [ADR 0008][adr8] |
| LIM-IND-2 | Accepted | A bug in an approved template version is in every copy deployed from it. | Deployed code never changes, so each copy keeps the bug. | The network suspends or revokes the version, each after 24 hours ([IND-45, IND-46][ind]). Suspension stops new joins, works and edition sales. Revocation ends running sales with refunds and can be reversed. Artists deploy a fixed version as a new contract. | [ADR 0008][adr8] |
| LIM-IND-3 | Accepted | An Independent Stream 1/1 token is a full contract that carries no records. It is not a proxy or a clone. | Each artist pays to deploy one. On Sepolia at block 12,194,775, under its Glamsterdam gas rules, a deployment used 22,953,317 gas. `flows.ps1 -Step prague` replayed it under Prague gas rules for 3,143,311 gas ([flows, step 85][flows-r7]). | None. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-IND-4 | Accepted | After a delisting, the views of a sale that follows a 1/1 report the 1/1 cancelled ([IND-58][ind]). An adopted sale that runs on its own still reads as open, and `clearing`, `quote`, `lowestWinningStep` and `bidOutcome` report winners until someone settles. | A reader of those views alone can think the sale still runs, while `bid` reverts and `settle` voids the sale with refunds. | Read `IndependentEditionAuctionLens.isTarget` beside the views. | [ADR 0008][adr8]; `UniformEditionAuctionLens` |
| LIM-IND-6 | Accepted | Two kinds of work can never be offered again: a work cancelled by a dispute, and a work whose content is barred (`EnglishAuction.restart`, `IndependentStreamRegistry.isBarred`). | A dispute cancel burns the token and refunds the bid. | None for the work itself. After an upheld dispute the network can release a burned token's content to be minted again (`releaseContent`, 24 hours). | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-IND-7 | Accepted | Through `StreamDirectory6529` ([IND-4][ind]) the network names four modules for every deployed Independent Stream token: the accounts module, which answers who acts for the artist; the Independent Stream module, which answers who can mint; and the shared TERMS and RECORDS modules. | A new module applies to every Independent Stream token from the moment it is installed. | Each module takes effect only after `moduleDelay`, 7 days at launch. The network can change that setting at once, with no floor. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-IND-8 | Accepted | An Independent Stream module deployed without naming the module it replaces serves only what it lists itself. A module that names its predecessor reads that module's listings through (LIM-IND-10). | A module with no predecessor, installed before its listings are migrated, serves fewer tokens. | The network deploys a replacement that names the module in force, or migrates the listings before installing it. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-IND-9 | Accepted | The Independent Stream module answers who mints into an Independent Stream token ([IND-30][ind], [IND-76][ind]). The token has no minter list of its own. | A wrong module can mint new tokens into an Independent Stream contract. It cannot move, burn or record again a token that is sold or that another account holds. | A module takes effect only after `moduleDelay`, which the network can change at once (LIM-GV-30). No held token depends on it. A missing module stops more than minting ([details](#an-empty-independent_stream-slot)). | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-IND-10 | Accepted | A successor module copies a listing once, and the module it replaced still takes listings ([IND-41][ind], [IND-67][ind]). [Details][n-ind-10]. | A change made in the replaced module after the successor copied a listing does not reach the successor. A master the successor has already paired can get a second editions contract listed through the replaced module. | The edition auction opens a sale only for the editions contract its master's entry names, so the second one sells nothing ([IND-78][ind]). At a replacement the network retires the replaced module as a writer. | [ADR 0010](../adr/0010-plain-permanent-core.md) |
| LIM-IND-11 | Accepted | The network can remove the Independent Stream module at once (`removeModule`, no delay). An empty slot stops every Independent Stream token's new mints, editions and seals, and the English auction then serves no Independent Stream token. | Running Independent Stream sales take no bids and settle unsold with the bid credited back. An open edition sale is voided with refunds. `rescue` and `rebind` wait ([details](#an-empty-independent_stream-slot)). | The network replaces the module and does not leave the slot empty ([Replacing a module](../operations/replacing-modules.md#independent-stream-module-independentstreamregistry)). A replacement waits `moduleDelay`. | `Modules.removeModule`; `IndependentStreamMembership`; `EnglishAuction` |
| LIM-IND-12 | Accepted | An item approval is bound to the wallet that made it ([IND-80][ind]), not to a moment in the account's history. | An approval made with a stolen key mints until that wallet leaves the account or the account is frozen. It mints again if the freeze ends with no replacement staged, or if the wallet is consolidated with the root again. | Any wallet of the account withdraws an approval with `revokeItem`. The network freezes the account and stages the replacement during the freeze, so the account does not act again before the old root is gone. | [Independent Stream](../spec/independent-stream.md) |

### LIM-IND-10: listings in a replaced module

A successor reads a listing or a template version through to the module it replaced until it
first writes that listing or version itself: a status, a lowered share or a partner. From then
on it answers from its own copy. `register` needs no role. Until the network retires the replaced module as a
writer, an artist can still list a contract in it, and the successor serves it by reading
through.

The successor does not see a later delisting, lowered share or partner recorded in the replaced
module for a listing it has copied. It serves a second editions contract listed through the
replaced module, for a master it has already paired, beside the first.

A later sale contract for editions needs the same check the edition auction makes. After a
replacement the network makes every later change in the successor
([Replacing a module](../operations/replacing-modules.md#independent-stream-module-independentstreamregistry)).

[n-ind-10]: #lim-ind-10-listings-in-a-replaced-module

## Release evidence

| ID | Type | Limitation | Consequence | Mitigation or procedure | Source |
| --- | --- | --- | --- | --- | --- |
| LIM-REL-1 | Gap | `VerifyCore.s.sol` compares each genesis contract's runtime code with the checkout's own build. It checks no contract created after genesis. [Details][n-rel-1]. | A reader without the deployment's inputs, or one checking a contract created after genesis, relies on a block explorer's source match. | CBOR metadata with an IPFS hash is on (`bytecode_hash = "ipfs"`), so Sourcify and Etherscan can report exact matches. | [script README](../../script/README.md#4-after-the-broadcast); [`script/VerifyCore.s.sol`](../../script/VerifyCore.s.sol); [`foundry.toml`](../../foundry.toml) |
| LIM-REL-2 | Accepted | `VerifyCore.s.sol` learns of later role changes from the endpoint's logs, so its view is as complete as those logs. The manager keeps no list of members to check the replay against. [Details][n-rel-2]. | An endpoint that leaves out a later `RoleGranted` hides that grant from `VerifyCore.s.sol`. A holder named in the genesis file is still checked against the chain's state. | Run `VerifyCore.s.sol` against an endpoint you trust, or against two. `ALLOW_GOVERNANCE_CHANGES=1` reports later changes without failing, for an instance whose network changed holders on purpose. | [script README](../../script/README.md#4-after-the-broadcast); `DeployCoreSafety.t.sol` |

### LIM-REL-1: what the bytecode check covers

`VerifyCore.s.sol` deploys the checked-out build again, in the script's memory, from the state
of the record's `forkBlock`. It compares every genesis contract's address and runtime code with
the chain's. It needs three inputs: the deployment's commit, the deploy's environment and an RPC
endpoint that serves the state of `forkBlock`.

It does not cover a contract created after genesis, such as an Independent Stream pair or a
split vault. No check in the repository shows that a second machine or toolchain produces the
same build.

### LIM-REL-2: what `VerifyCore.s.sol` reads from the logs

`VerifyCore.s.sol` compares the hashes genesis logged (`GovernanceConfigured`) with the genesis
file's. The check fails when the log is missing or its hashes differ. The hashes differ when genesis
added a holder or a wiring call that the genesis file does not name.

For what happened since, it replays the manager's logs (`eth_getLogs`). It fails when a role
has a holder that the genesis file does not name, or a selector has a role that the file does
not name.

[n-rel-1]: #lim-rel-1-what-the-bytecode-check-covers
[n-rel-2]: #lim-rel-2-what-verifycoressol-reads-from-the-logs

## Accepted behavior without an ID

These behaviors are by design. A behavior that departs from an ADR is in the
[register of differences](../spec/README.md#differences-from-the-adrs).

- A bid on an edition sale whose edition was rebound, or whose sale contract was removed, is
  refunded in full when the sale is voided. The edition auction checks the edition's minter when
  it settles and does not check it at each bid.
- A sub-delegate can add a wallet to an account. This is the delegation contract's own rule (use
  case 998), and it follows from consolidation being the identity
  ([Identity and recovery](../spec/identity-and-recovery.md#the-consolidation-adapter)).
- Replacing the RECORDS module does not undo five of its acts. They are finalizing a record,
  making a work CC0, locking a license or a pin, locking the royalty rate, and repinning a
  finalized work
  ([ADR 0010](../adr/0010-plain-permanent-core.md)).
- The accounts module names the payout address of an artist's share, including shares already in
  a split vault ([ADR 0010](../adr/0010-plain-permanent-core.md)).
- The permanent tokens do not log their immutables. Indexers read `facts`, `stream`, `directory`
  and `artistId` from the contract. `Stream6529` does not log its name either.
  `IndependentStream6529` logs its name once, in `CollectionCreated`. The constructor of
  `Stream6529` does log its genesis modules and minters (`ModuleSet`, `MinterAdded`).
- The constructors of `Stream6529` and `StreamEditions6529` check one address argument only: they
  refuse a zero genesis minter. `VerifyCore.s.sol` reads every argument back. The Independent Stream tokens refuse a zero `facts`, `stream` or `directory` and
  an `artistId` of zero or over 160 bits.
- The escrow's aged, maturing and recent amounts are rebuilt from the logs of two contracts: the
  escrow's own, and the directory's `UnclaimedPeriodSet`, ordered by block and log index. `test_RevenueEscrow_EveryEventReplaysToTheSameState` replays both logs to the same state.
- `CURRENCY_DEFAULT` means ETH. A signed item can name it, so a later mint policy must keep that
  meaning for items signed before it.
- `lowerFeeShare` lowers only the share of the split ledger's network fee vault. The fee
  recipient it is given must be `SplitLedger.network()`, which is fixed in permanent code, so the
  seller and the fee recipient cannot be swapped. A work whose royalty vault names another fee
  recipient keeps its share under this TERMS module.
- The English auction's end after an expired dispute pause follows the current `duration`
  setting. A pause longer than the maximum counts as resumed. Until the next write to the sale
  stores the end, the end is computed from the setting in force at that moment.
- A store is selected for a file in one call. `WorkRules.setFileStore` checks every chunk of the
  file against the added store in that call. An added store therefore cannot be selected for a
  file too large for one such scan, and that file stays served by the content store.
- `CoreFactory.create` reports a failed creation as `CreateFailed(salt)` and does not pass on the
  constructor's own revert data. The reason has to be read from a trace of the transaction.

### An empty `INDEPENDENT_STREAM` slot

While the slot is empty:

- No Independent Stream token mints or creates an edition, except that an edition sealed before
  still mints up to its seal.
- No sale contract seals an edition, because the editions contract reads every sale contract as
  removed.
- An edition sale that is open is voided with full refunds, and its edition stays without a seal.
- `rescue` waits and no edition is rebound, because the module also holds the record of removed
  sale contracts.
- The English auction takes no bid on a running Independent Stream 1/1. Its settlement credits
  the standing bid back and ends the sale unsold, and the work cannot be offered again while the
  slot is empty.

Transfers ask no module.

The network empties the slot with `removeModule`, which has no delay (LIM-IND-11).

A missing module stops more than [IND-30][ind] says. IND-30 says a missing or failing module
"stops minting only", and the specification's failure table says that Independent Stream tokens
"mint nothing; everything else works". Neither lists
sealing, `rescue` or rebinding. The NatSpec of `IndependentStreamMembership` states the effect on
minting, sealing, `rescue` and rebinding, and that of `IndependentStreamEditions6529` states that
nothing new is sealed or rebound.

A replacement module carries the removals over. For that reason the network replaces the module
and does not leave the slot empty
([Replacing a module](../operations/replacing-modules.md#independent-stream-module-independentstreamregistry)).

## Removed and closed IDs

These IDs described code that was removed or limitations that were resolved. The file's git
history holds the full rows. No ID is used again.

| Area | Removed or closed |
| --- | --- |
| Gas | LIM-GAS-3, LIM-GAS-10, LIM-GAS-11 |
| Trust and governance | LIM-GV-4, LIM-GV-5, LIM-GV-12, LIM-GV-13, LIM-GV-14, LIM-GV-16, LIM-GV-19, LIM-GV-20, LIM-GV-21, LIM-GV-22, LIM-GV-25 |
| Identity and recovery | LIM-ID-1, LIM-ID-4, LIM-ID-5, LIM-ID-6, LIM-ID-8, LIM-ID-10, LIM-ID-14, LIM-ID-15, LIM-ID-16, LIM-ID-17, LIM-ID-18 |
| Sales and auctions | LIM-SAL-2, LIM-SAL-3, LIM-SAL-4, LIM-SAL-5, LIM-SAL-6, LIM-SAL-11, LIM-SAL-13, LIM-SAL-15, LIM-SAL-19 |
| The edition auction | LIM-EA-9, LIM-EA-10, LIM-EA-12 |
| Content, records and rendering | LIM-CNT-15, LIM-CNT-18 |
| Entropy | LIM-ENT-6 |
| Independent Stream | LIM-IND-5 |

[adr4-table]: ../adr/0004-gas-budgets-under-glamsterdam.md#the-table
[adr4-decision]: ../adr/0004-gas-budgets-under-glamsterdam.md#decision
[adr4-consequences]: ../adr/0004-gas-budgets-under-glamsterdam.md#consequences
[adr4-security]: ../adr/0004-gas-budgets-under-glamsterdam.md#security-impact
[adr5]: ../adr/0005-stream-editions-auction.md
[adr5-lim]: ../adr/0005-stream-editions-auction.md#known-limitations
[adr5-bind]: ../adr/0005-stream-editions-auction.md#6-amendment-31-october-2026-the-edition-is-bound-when-its-sale-opens
[adr5-sweep]: ../adr/0005-stream-editions-auction.md#9-amendment-1-november-2026-each-settler-sweeps-on-its-own
[adr5-outcome]: ../adr/0005-stream-editions-auction.md#11-amendment-31-october-2026-stream-records-each-11s-primary-sale-outcome-owner-decision-17
[adr5-fix]: ../adr/0005-stream-editions-auction.md#12-amendment-1-november-2026-fix-pass-a-of-the-rc2-review
[adr8]: ../adr/0008-independent-stream.md
[adr9]: ../adr/0009-second-permanence-pass.md
[adr9-fixes]: ../adr/0009-second-permanence-pass.md#review-fixes-17-november-2026
[flows]: ../../deployments/11155111/flows.md#budgets-under-glamsterdam-r2
[flows-r7]: ../../deployments/11155111/flows-r7.md
[r4-gas]: ../../deployments/11155111/README.md
[script-vrf]: ../../script/README.md#4-after-the-broadcast
[review-4]: https://github.com/6529-Collections/6529-stream/blob/581cfb6f/docs/security/internal-review-2026-10.md#4-decisions-and-accepted-risks
[review-6]: https://github.com/6529-Collections/6529-stream/blob/581cfb6f/docs/security/internal-review-2026-10.md#6-residual-risks-and-recommended-next-steps
[auc]: ../spec/stream-and-auctions.md#rules-and-invariants
[exit]: ../spec/stream-and-auctions.md#a-token-that-will-not-settle
[cur]: ../spec/curation.md#rules-and-invariants
[dsp]: ../spec/disputes-and-statements.md#rules-and-invariants
[eco]: ../spec/economics-and-payouts.md#rules-and-invariants
[ed]: ../spec/editions-and-sales.md#rules-and-invariants
[ed-timing]: ../spec/editions-and-sales.md#timing-beside-the-11
[ent]: ../spec/entropy.md#rules-and-invariants
[gv]: ../spec/governance.md#rules-and-invariants
[id]: ../spec/identity-and-recovery.md#rules-and-invariants
[rnd]: ../spec/rendering-and-tokenuri.md#rules-and-invariants
[ind]: ../spec/independent-stream.md#rules-and-invariants
[ws]: ../spec/works-and-storage.md#rules-and-invariants
[dcl]: ../spec/declarations-and-conventions.md#rules-and-invariants
