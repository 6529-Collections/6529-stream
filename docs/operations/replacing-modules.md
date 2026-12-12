# Replacing a module

The network replaces a module of `Stream6529`, `StreamEditions6529`, `StreamDirectory6529` or an
Independent Stream token by announcing a new instance and activating it after `moduleDelay`.
Tokens, the facts of finished works and money already owed do not depend on any module, so a
replacement never changes them.

The [runbook](../../script/README.md#modules-and-minters) has the calls and their timing, and
the [governance spec](../spec/governance.md) has the rules. The contracts do not enforce these
steps.

## Every module

1. **Deploy the new instance** with the same constructor arguments as the one it replaces,
   unless a change is the point of the replacement. The accounts module and the mint policy
   take one more argument, `previous`: the instance being replaced, or zero for the first
   one of a deployment.
2. **Map its roles before it takes effect.** A new instance is a new address, so the role map
   has no entries for it. Until the network maps them, each of its restricted functions
   belongs to `ADMIN` (the network, 7 days). For each restricted function, call
   `setTargetFunctionRole(newInstance, selectors, role)` on the manager with the role the
   [role matrix](../audit/roles.md) gives the instance it replaces.
3. **Carry state over** where the module holds any, as its section says.
4. **Announce it**: `proposeModule(slot, newInstance)`. It becomes ready `moduleDelay` later.
   `cancelModule(slot)` withdraws an announcement before it takes effect.
5. **Activate it**: anyone calls `activateModule(slot)` from the ready time.
6. **Read it back**: the slot names the new instance, and the checks of its section pass.

## Accounts (`ACCOUNTS` on `StreamDirectory6529`)

Tokens and vaults name artists by ID, and an ID is the address the artist first registered
with. A module that knew nothing of an artist would treat that first address as the account,
even after the account had moved to another address. So a new `Accounts` is deployed naming
the module it replaces (`Wiring.previous`), and:

- **One module writes.** Every function that creates or changes an account works only in
  the module the directory names (`NotModule` otherwise).
  - A module that is announced and not yet activated changes nothing and copies nothing. It
    only reads the module in force. So a freeze, a replacement or an account's own change made
    during the wait is what it serves at activation.
  - A module that has been replaced changes no more, for the network and for every wallet, so
    the record its successor reads stands still.
  - During the wait, act in the module in force. After activation, act in the new one.
- **Never name a replaced module again.** Move the slot only forward. To undo a
  replacement, deploy a new module whose `previous` is the module in force. Never propose
  a module that was replaced, and never activate one that was replaced and then passed
  over. Nothing in the contracts stops it, and two records then disagree
  ([`LIM-ID-28`](../audit/known-limitations.md#identity-and-recovery)):
    - Going back alone drops what the successor recorded: an artist registered there is
      unknown, a root replaced there acts again, a freeze placed there is not in force.
    - Named again, the replaced module writes again. If its successor, or a module that reads
      the successor, is activated later, the successor answers every account it had copied
      from that earlier copy, without the freeze or the new root recorded since.
- **What it inherits.** For an account it has not recorded, the new module answers from the
  record of the module it replaces, read at each use. That record gives the root, whether
  anybody may act (a freeze, a pending replacement), the payout address and the pending
  change. Every address that has been a root still names its account. An account that moved
  keeps its ID, its new root and its payout address, and the address its ID was made from has
  no power.
- **What it decides itself.** The new module's own consolidation source says which wallets
  are consolidated with a root, also for inherited accounts. The old module's source decides
  nothing once it is replaced. The new module refuses some payout addresses by address: a
  contract of the deployment, or a vault of the split ledger. When the old module holds such
  an address for an account, the account is not paid: the share is held, and the account
  names another address in the new module. The payout contract itself is not called for
  this, so it cannot stand in the way.
- **What it never does.** It never creates an account for an address the old module knows as
  a root or a former root, or reserves for a pending change (`AccountTaken`). Only an address
  no module of the chain knows registers as a new artist, with the ID its address gives.
- **A reservation the old module holds at activation stays.** A change pending in the old
  module reserves its new root there. The new module copies the change. When the copied change
  is cancelled, lapses or fails in the new module, the old module still reports the address
  as reserved and can no longer clear it. The address never registers as an artist and never
  becomes another account's root. It can still become the root of the account it was
  reserved for. Only an address that agreed to be the new root is affected. Settle or
  cancel pending root changes before activating where possible
  ([`LIM-ID-29`](../audit/known-limitations.md#identity-and-recovery)).
- **The first change copies the account.** The first time a function of the new module changes
  an inherited account, it copies the record there, with its freeze and its pending change. It
  emits `AccountInherited`, and `ChangeStaged` for the pending change. The functions are `freeze`,
  `unfreeze`, `stageReplacement`, `stageChange`, `revokeNonce`, a cancel, a contest and an
  execution. `copyAccounts(ids)` does the same for a list, and anyone may call it. From then on
  the new module alone answers for that account.
  - A copy calls only the old module and the statement log, never an address the account
    chose, so nothing an account does can hold up a freeze or a replacement.
  - What the new module recorded comes first. An address it already maps to an account keeps
    that account. A pending change is left behind when a change pending in the new module
    reserves its new root: the account is copied without it.
  - A change is signed in the new module's EIP-712 domain, at the account's nonce there (zero
    until its first change there).
  - A contested replacement that was copied is resolved by a DISPUTE_OUTCOME recorded for the
    new module's address after the copy. Copy the account first, then record the outcome.
  - The copy maps the root and the address the ID is made from. Any other address that was a
    root before the copy is still looked up in the old module.
- **What it does not inherit.** Nothing signed in the old module's EIP-712 domain verifies in
  the new one. That covers used replacement acceptances, the change nonce and the consents
  made with `consentDigest`: an artist's consent to an Independent Stream listing and a
  collaborator's consent to an Independent Stream work. Consents of those two kinds not yet
  used are signed again for the new module. A wallet's signature for an account created
  through the Independent Stream module (`registerIndependent`) is bound to the old module in
  the same way.
- **What stays valid.** A consent to a relicense, a royalty-rate change or a renunciation is
  signed in the EIP-712 domain of `WorkRules`, not of the accounts module. `WorkRules` asks
  the accounts module in force only whether the signer is a wallet of the account
  (`requireSigned`). An unused consent stays valid until its deadline passes, the work's
  state hash changes, or its signer is no longer a wallet of the account. No test signs such
  a consent before a replacement of the accounts module and uses it after.
  An Independent Stream item approval is not a signature. The Independent Stream module asks the
  accounts module in force whether the wallet that approved the item is a wallet of the account
  ([`IND-80`](../spec/independent-stream.md#rules-and-invariants)), so an approval stands when
  the new module answers yes. No test approves an item before a replacement of the accounts
  module and mints it after.
- **The list of refused payout contracts is a constructor argument** (`notPayouts`). Pass
  the old list and add what was deployed since. A new module refuses an inherited payout
  address by address only. It refuses the zero address, itself, the contracts in its own
  wiring, its manager, its consolidation source, the contracts on this list, and any vault
  of the split ledger, which it recognizes without the list. Its other payout rules call
  the address, and they apply to an address named in the new module, not to one read or
  copied from the old module.
- **What a read of the old module costs.** A start whose artist the new module has not
  copied pays for those reads. One replacement back, they add about 5,600 gas when the root
  signed the move and about 12,800 when another wallet did.
  The Forge test [`SuccessorStartGas.t.sol`](../../test/integration/SuccessorStartGas.t.sol)
  measures them in Prague gas, over a whole start transaction with every contract cold. A
  copied account starts for what it cost before the replacement. The ceilings of the
  [gas table](../adr/0004-gas-budgets-under-glamsterdam.md#the-table) are budgets of a first
  deployment, and they hold for copied accounts. A start signed by a consolidated wallet of an
  account not yet copied passes the 370,000 ceiling. So copy the accounts after activation,
  with `copyAccounts`.
- **A chain of replacements** works the same way: each module asks the one it replaced. Each
  generation adds reads for accounts no later module recorded.
- **If the old module stops answering**, its accounts have nobody acting and their payout
  held, and no new artist registers. With the current code it cannot stop answering, short
  of running out of gas. The accounts the new module recorded keep acting, being paid and
  being frozen. Naming a new root for one of them still needs the old module's answer,
  because the address must be known to be free. A read that runs short of gas reverts. The
  remedy is another replacement.

Before announcing a new accounts module:

1. **Deploy it with `previous` set to the module in force**, with the same consolidation
   source and wiring, and the `notPayouts` list.
2. **Map its roles** (step 2 of [Every module](#every-module)), `freeze` and `unfreeze`
   first: an unmapped `freeze` would wait 7 days.
3. **Compare it with the module in force.** Run
   [`script/CheckReplacement.s.sol`](../../script/CheckReplacement.s.sol) with two lists:
   every artist ID (`ArtistRegistered`, `AccountInherited`) and every address that was ever a
   root (`ChangeExecuted`, `AccountInherited`). The candidate must answer alike for the root,
   the acting root, the payout address, the freeze, the pending change and each wallet.
   - The check covers only what is on its lists. Build them from the whole event history of
     the module in force and of every module before it, following `previous()` back to the
     first. A module emits nothing for an account it only reads from the one it replaced, so
     its own events leave such accounts out.
   - With `DIRECTORY` set, the script also checks that the candidate is wired to take over:
     - the candidate reads this directory (a module that reads another never writes, and the
       module it replaces writes no more either);
     - the candidate's `previous` is the module the directory names;
     - `freeze`, `unfreeze`, `stageReplacement`, the two cancels, `resolveContested` and the
       two setters belong to the same roles as on the module in force.
   - Run it again right before activation.
   - [`AccountsSuccessor.t.sol`](../../test/integration/AccountsSuccessor.t.sol) shows the
     whole replacement on the deployed stack, a moved account included.
4. **Bind the package registry** as the new module's `register` caller (a constructor
   argument), so new artists can still accept a package.
5. **Settle or cancel pending root changes** in the module in force where possible, before
   the activation: a new root still reserved there at activation stays reserved.

After it takes effect:

1. **Copy the accounts**: `copyAccounts` with every artist ID, in batches, starting with the
   artists who have a sale coming. Then read a sample of copied accounts back in the new
   module. Do not use the comparison script for this: it is for before the activation.
   Afterwards the old module is no longer in force, and the two differ by design wherever the
   new module has recorded something: a change made since, or a copied contested replacement,
   which waits for an outcome recorded after its copy.
2. Check `payoutAddress` for a sample of artists with money waiting, including every artist
   whose account has moved.
3. Set the statement log's artist resolver, as
   [Settings that follow a replaced module](#settings-that-follow-a-replaced-module)
   says.
4. Tell artists and collaborators which signatures must be made again: account changes,
   listing consents and Independent Stream collaborator consents signed for the old module.
   Consents to a relicense, a royalty-rate change or a renunciation stay valid, as **What
   stays valid** above says.

A module with other code must do the same by its own means. It must serve every existing
account under its existing ID, with the same wallets, payout address, pending change and
freeze, and give no power to an address that lost it. A module that cannot must not be activated
while any artist has money waiting or a work that can still be edited.

## Mint policy (`PackageRegistry`)

A curator's attestation is signed in the verifier's domain and names no registry. A second
registry on the same verifier would therefore take any attestation the first took. So a new
`PackageRegistry` is deployed naming the one it replaces (`previous`), and:

- **What it inherits: revocations.** A root the old policy reports as revoked (`isRevoked`)
  is never registered in the new one and is not live there. That covers a root revoked after
  registration, a root revoked in advance, and every root a signer registered before its
  approvals were killed. The new policy asks the old one at each use, so a revocation made
  in the old policy after the replacement still stops the root in the new one. A kill made
  in the old policy stops only the roots that signer registered in the old policy. A root
  it registered only in the new policy needs the kill there. A chain of replacements works
  the same way.
- **What the read costs.** The read costs each start under the new policy about 8,000 gas,
  measured by [`SuccessorStartGas.t.sol`](../../test/integration/SuccessorStartGas.t.sol) in
  the same way as the accounts figures.
  That takes a start signed by a consolidated wallet past the gas table's 370,000 ceiling. A
  root-signed start stays inside it.
- **What it does not inherit.**
  - Approvals. A root that was approved and never revoked is registered again in the new
    policy, by anyone, with the attestation it already has.
  - Acceptances and move signatures. They are signed in the registry's own domain, so every
    party accepts again and the lead artist signs the move again. Move nonces start again at
    zero.
  - Retired verifiers. Do not build the new policy on a verifier the old one retired.
  - Content releases and barred items. Content uniqueness still holds through
    `Stream6529.tokenOfContent`. So the content of a burned work stays unmintable until the
    network releases it again in the new policy (`releaseContent`), which bars the burned
    item there too. A release made in the old policy and not yet used must be made again.
- **Revoke and kill in both until the transition is over.** A revocation or a kill made in
  the new policy does not reach the old one. A sale contract may still be reading the old
  policy during the transition. A kill made in the old one does not reach roots registered only in
  the new one. Until every sale contract reads the new policy, do both in both. A root
  registered in the new policy before the sale contracts switch is covered by the same rule:
  the new policy never copies anything from the old one, it asks at each use.
- **If the old policy stops answering**, every root is refused in the new one. A read that
  runs short of gas reverts.
- **The entropy module does not follow the policy.** `VrfEntropyModule` gates curated seed
  requests on the package registry it was deployed with (`packageRegistry()`, fixed in the
  module, [`ENT-23`](../spec/entropy.md#rules-and-invariants)). A policy deployed with the
  genesis constructor arguments names no entropy module, and it refuses to start every `VRF`
  item until it names one. So a new mint policy comes with a new entropy module:
  1. Deploy a `VrfEntropyModule` with the old module's arguments, and with the new policy and
     its code hash as the package registry.
  2. Map its roles, as step 2 of [Every module](#every-module) says.
  3. The owner of the VRF subscription adds the new module as a consumer.
  4. Name it in the new policy: `setEntropyModule(address(0), newModule)` (7-day class).
     Schedule it before the sale contracts switch. The check below passes only once it has
     executed.

  What the new pair does not take over:
  - Draws. A seed the old module delivered for content that is not minted yet is not read by
    the new policy. The content is requested again in the new module and can get another seed
    ([`LIM-ENT-7`](../audit/known-limitations.md#entropy)).
  - The old module's gate. The old module keeps taking requests for roots the old policy
    approves, and the subscription pays for them while the old module is one of its consumers.
    A revocation made only in the new policy does not stop them. Revoke in both policies until
    the subscription's owner removes the old module.
  - The Independent Stream module's pointer. That module names its own entropy module
    (`IndependentStreamRegistry.setEntropyModule`, 7-day class) and can keep the old one: an
    Independent Stream request is gated through the directory, not the package registry.

**A policy with no predecessor, on a new verifier.** A policy deployed with `previous` zero
inherits nothing. Deploy one when the old policy itself is what must be left behind, or when
the old policy does not declare `IRevokedRoots`: an instance of earlier code cannot be named
as `previous`. Deploy it only on a new `Eip712CurationVerifier` instance. The domain of a
new verifier is new, so no earlier attestation verifies. Never deploy a policy with no
predecessor on a verifier that has attested before: it would take any attestation an earlier
policy took, and it would inherit none of the revocations. The curation signers then attest
again every root that is to carry over, including the roots of edition masters whose 1/1 is
running. The new policy records no revocation of the old one. So before you run
`script/CheckReplacement.s.sol`, the network revokes in the new policy every root the old
policy reports as revoked: `revokePackage` accepts a root that is not registered yet.
Without that step the script reverts with `RootNotRevoked`.

Before switching the sale contracts to a new mint policy, run
[`script/CheckReplacement.s.sol`](../../script/CheckReplacement.s.sol) with every root of
`PackageRevoked` and every root registered by a signer named in `SignerApprovalsKilled`. Take
them from the events of the old policy and of every policy before it. Each root the old policy
reports as revoked must be revoked in the candidate. A root left off the list is not checked.
[`MintPolicySuccessor.t.sol`](../../test/integration/MintPolicySuccessor.t.sol) shows a
replacement with a predecessor and one without, on the deployed stack.

The script also compares the entropy module, so name the new module in the candidate before
you run it. It reverts with `EntropyModuleMissing` when the old policy names an entropy module
and the candidate names none. It reverts with `EntropyModuleAsksAnotherPolicy` when the module
the candidate names asks another package registry, for example the old module named again.
The script reads only which registry the module names. It does not read the module's roles,
coordinator, configuration or subscription.
[`ReplacementCheck.t.sol`](../../test/integration/ReplacementCheck.t.sol) shows both refusals,
and a `VRF` work that starts under a new policy and the entropy module deployed for it. Its
coordinator is a mock, so no test covers the subscription steps.

## Independent Stream module (`IndependentStreamRegistry`)

Replace it with `proposeModule` and `activateModule`. Do not empty the slot with `removeModule`.
The module holds the record of removed sale contracts, and the permanent tokens ask it. A
successor reads through to the module it replaces, so removals carry over.

While the slot is empty, nothing new happens on an Independent Stream token:

- no token is minted, no edition is created and none is sealed (the editions contract reads
  every sale contract as removed);
- `rescue` and `rebind` are refused.

An edition sale that is open then is voided with full refunds, and its edition stays without
a seal. Once a module is in the slot again, the network can rebind such an edition after
removing its sale contract.

Transfers, and the minting of an edition that was sealed before, do not depend on the slot.

**Retire the replaced module as a writer.** The replaced module keeps its storage and still
answers calls. An artist can still list a contract in it (`register` needs no role), and the
successor serves that listing by reading through. A listing or template version that the
successor has written once is its own copy from then, and no longer follows the replaced module
([`LIM-IND-10`](../audit/known-limitations.md#independent-stream)). So:

1. **Write nothing in the successor before it is active.** A listing copied early (`setStatus`,
   `lowerFeeShare`, a registration of its partner) misses what the current module records for
   it during the wait.
2. **Once the successor is active, stop the replaced module from listing.** `register` needs
   an approved version, so no version may stay approved or be resumed in the replaced module.
   For each template version, in one batch, first give the successor its own copy with two
   calls that leave the version's status as it was, then close the version in the replaced
   module. Which calls depends on the status the version has:

   | The version is | In the successor | In the replaced module |
   | --- | --- | --- |
   | approved | `suspendTemplate(deployer)`, then `resumeTemplate(deployer)` | `revokeTemplate(deployer)` |
   | suspended | `resumeTemplate(deployer)`, then `suspendTemplate(deployer)` | `revokeTemplate(deployer)` |
   | revoked | `reinstateTemplate(deployer)`, then `revokeTemplate(deployer)` | nothing: it is revoked there already |

   The replaced module then lists nothing more. The successor's versions keep their statuses
   and its listings are served as before
   ([`test_OnePair_ARetiredModuleTakesNoMoreListings`](../../test/integration/IndependentOnePair.t.sol),
   `test_OnePair_RetiringKeepsASuspendedAndARevokedVersionAsTheyWere`).
3. **Remove its setter rights.** Close the replaced module in the manager
   (`setTargetClosed(replacedModule, true)`), so no later call changes a status, a share or a
   sale contract there by mistake. From then every change is made in the successor.
4. **Read it back.** For every editions contract the successor serves,
   `entry(entry(editions).partner).partner` is that editions contract.

The edition auction enforces one rule whether or not these steps were taken: it opens a sale
only for the editions contract that its master's entry names
([`IND-78`](../spec/independent-stream.md#rules-and-invariants)). A second editions contract
listed for a master through the replaced module opens no sale and is never minted by the
auction. A later sale contract for editions needs the same check.

## Settings that follow a replaced module

Three contracts keep their own pointer to a module instead of reading it at each use. The
network updates the first as part of the replacement, and deploys the other two again:

- **`StatementLog.setArtistResolver(expected, next, codeHash)`** (7-day class). The statement
  log asks its artist resolver who is an artist of a work, pins that resolver's code hash and
  records the resolver in every ARTIST statement. When the contract that answers changes, for
  example to a new accounts module, set the new one here. Statements already written keep the
  resolver that vouched for them.
- **The edition auction's lens names the package registry it was deployed with**
  (`UniformEditionAuctionLens.packageRegistry()`, fixed in the lens). It asks that registry
  whether a master's item is still approved when an edition sale is opened. A new mint policy
  therefore comes with a new edition auction and lens, added as a minter of
  `StreamEditions6529`. The old auction keeps settling the sales it opened.
- **The entropy module names the package registry it was deployed with**
  (`VrfEntropyModule.packageRegistry()`, fixed in the module). It asks that registry whether a
  root is approved before it requests a seed. A new mint policy therefore comes with a new
  entropy module, as [Mint policy](#mint-policy-packageregistry) says.

## Sale contracts (minters)

**Before a sale contract is admitted** (`addMinter`, or `setAdapter` for Independent Stream
tokens), check in its code that:

- it mints every token to itself, never straight to a buyer: only the minter that holds a token
  can record the token's outcome or burn it;
- it records the outcome (`recordPrimarySale`) before any transfer of the token out of its
  custody, on every path: a sale, an unsold work sent to the museum, a refund;
- it closes a sale whose work the network rescued with refunds, reading the outcome the token
  recorded, as the English auction does
  ([`AUC-36`, `AUC-56`](../spec/stream-and-auctions.md#rules-and-invariants)).

`rescue` reaches any token that a removed minter holds with no outcome recorded, and the token
contract keeps no custody history. A token that left its sale contract with no outcome would
stay within reach at any address with code that is later added and removed as a minter
([`LIM-SAL-14`](../audit/known-limitations.md#sales-and-auctions)). The English auction keeps these
rules ([`AUC-57`](../spec/stream-and-auctions.md#rules-and-invariants)).

For Independent Stream tokens, the Independent Stream module's
`setAdapter(adapter, form, admitted)` admits a sale contract for one token form (ERC-721 or
ERC-1155).

**After a sale contract is removed:**

- A removed sale contract still finishes the sales it started.
- A token left in a removed sale contract with no outcome can be rescued after `rescueDelay`
  (`Stream6529.rescue`).
- An edition with no seal can be rebound after `rebindDelay` (`StreamEditions6529.rebind`),
  then opened with `adopt` or closed with `closeEdition` on the new edition auction.
- A rescue ends the work's sale, and two calls close it. Once the sale in the removed English
  auction has reached its end, anyone calls `settle` on it: the standing bid is credited back
  and the sale reads cancelled. If an edition sale followed that 1/1, anyone then calls
  `settle` on the edition auction for it: that call voids it, and its bidders claim their
  refunds (`claimBid`). Until each call is made, the bids of that sale stay where they are.
- Name a rescue recipient other than the sale contract. A rescued work that is in the English
  auction when its sale is settled is sent to the museum. One that reaches the auction after
  its sale closed is sent there by anyone with `sendRescuedToMuseum(saleId)`.

## Work rules (`RECORDS` and `INDEPENDENT_RECORDS`)

At genesis `WorkRules` fills two slots: `RECORDS` on `Stream6529` and `INDEPENDENT_RECORDS` on
`StreamDirectory6529`. `StreamWorkFacts6529` keeps every work's facts and locks, so a new
instance changes none of them
([`ModuleSwap.t.sol`](../../test/integration/ModuleSwap.t.sol),
`test_ModuleSwap_RulesComeOnlyFromTheNewModule`).

- **A new instance starts with its own state.** It holds no finalize notice, no added store,
  no artist's choice of a store for a file and no work version. A notice recorded in the old
  instance no longer counts, and the 14 days start at the notice recorded in the new one
  (`test_ModuleSwap_AFinalizeNoticeCountsOnlyInTheActiveRules`). The network adds each store
  again with `addStore` (7 days), and each file's store is then chosen again with
  `setFileStore`.
- **Consents signed for the old instance do not verify.** A consent names the work's state
  hash, and that hash includes the address of the instance.
- **Renunciations stay.** They are locks in the permanent contracts
  (`test_Renounce_SurvivesEveryReplacementOfTheModule`).
- **A delivery contract names one instance for good.** `WorkDelivery.records` is fixed at
  deployment. Every write to the delivery contract ends with a call to that instance, which
  asks the token to emit a metadata event. The token refuses a caller that is no longer its
  `RECORDS` module (`NotMetadataSource`). So once the instance is replaced for a token that
  has works, every write to its delivery contract for that token reverts: adding a locator,
  marking one dead and setting a preference. The delivery contract's reads still answer.
- **Choose one of two paths before the announcement.** Keep the old delivery contract, and
  accept that its locators and preferences no longer change. Or deploy a delivery contract
  that names the new instance, set it with `setDelivery` (7 days), and set every locator and
  preference again, as [Delivery](#delivery-workrulessetdelivery) says. `setDelivery` accepts
  only a delivery contract whose `records()` is the instance it is called on.

No test writes to a delivery contract after its `RECORDS` instance was replaced.

## Terms (`TERMS` and `INDEPENDENT_TERMS`)

At genesis `StreamTerms` fills three slots: `TERMS` on `Stream6529`, `TERMS` on
`StreamEditions6529` and `INDEPENDENT_TERMS` on `StreamDirectory6529`. The tokens keep each
royalty receiver, rate and lock, so a new instance changes none of them
(`test_ModuleSwap_TermsComeOnlyFromTheNewModule`, which replaces all three slots).

- **Announce the three slots together, and activate them together.** While `Stream6529` and
  `StreamEditions6529` name different instances, a change that must reach both tokens reverts
  with `NotModule`. That covers a royalty-rate change of a master that has an edition. It also
  covers a `lowerFeeShare` for a work whose edition has the work's royalty receiver. No test
  covers slots that name different instances.
- **Set the pairings again.** The constructor pairs `Stream6529` with `StreamEditions6529`.
  A pairing the network set with `setEditions` (7 days) is state of the old instance, so the
  network sets it again on the new one. An Independent Stream pair is read from the
  Independent Stream module and needs no call.

## Delivery (`WorkRules.setDelivery`)

`StreamWorkFacts6529` keeps a finalized work's content hashes, and no module changes them. Where
the work's off-chain copies are served from is the delivery module's answer, so a new delivery
module needs the locators of existing works set again.

## Renderer (`RENDERER`)

A finalized work keeps the renderer it pinned. Works not yet finalized render with the new one
from its activation.
