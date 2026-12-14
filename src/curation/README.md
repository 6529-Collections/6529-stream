# curation

`PackageRegistry` records the package roots a curation signer has approved, and
`Eip712CurationVerifier` checks that signer's approval of a root. A root is registered with
that approval and accepted by every party of an item. The item's lead artist then signs its
move to 6529 Stream. Each item is admitted once, when its auction starts.

`PackageRegistry` is 6529 Stream's mint policy
([`IMintPolicy`](../interfaces/core/IMintPolicy.sol)). The sale contract calls `authorize` on
it and then mints in `Stream6529` with the facts it answers. `Stream6529` never calls the
registry. The rules are the `CUR-*` rows of [Curation](../../docs/spec/curation.md), and what
the signer's off-chain tooling must check is under
[What the curation signer's tooling checks](../../docs/spec/curation.md#what-the-curation-signers-tooling-checks).

The decisions behind this folder are in
[ADR 0001, section 3, curation and approved packages](../../docs/adr/0001-v1-scope.md#3-curation-and-approved-packages),
with the linked-pair exception of
[section 6, 6529 Editions](../../docs/adr/0001-v1-scope.md#6-6529-editions), and in
[ADR 0003](../../docs/adr/0003-build-time-decisions.md). Three accepted limits apply
(`LIM-GV-1` to `LIM-GV-3` in
[known limitations](../../docs/audit/known-limitations.md#trust-and-governance)): the v1
verifier trusts the signer's key, some checks are left to the curation tooling, and revocation
is per root.

## Files

| File | What it is |
| --- | --- |
| `PackageRegistry.sol` | The package registry and mint policy. It implements [`IPackageRegistry`](../interfaces/IPackageRegistry.sol), `IMintPolicy`, [`IItemApprovals`](../interfaces/IItemApprovals.sol) and [`IRevokedRoots`](../interfaces/IRevokedRoots.sol). |
| `Eip712CurationVerifier.sol` | The v1 [`ICurationVerifier`](../interfaces/ICurationVerifier.sol). It accepts an EIP-712 `PackageApproval` signed by an active `CURATION_SIGNER` over its current signer epoch. |

`PackageRegistry` holds the package roots and their status, the acceptances of each party, the
move nonces of each artist, the current verifier, and the releases and barred items that
follow an upheld dispute. As mint policy it checks an item, reads the seed of a VRF item and
answers the facts and terms of the new work (`MintFacts`, `MintTerms`).

Item hashes and package leaves come from
[`StreamHashing`](../interfaces/types/StreamHashing.sol), and typehashes from
[`Typehashes`](../interfaces/types/Typehashes.sol). The validity rule for edition terms is
[`EditionRules`](../editions/EditionRules.sol).

## Entry points

| Caller | Calls | Rules |
| --- | --- | --- |
| Anyone | `registerPackage(root, evidenceHash, attestation)` with the signer's approval | `CUR-2` to `CUR-5` |
| Anyone, relaying a party's proof | `acceptPackage(root, acceptance, proof)` | `CUR-7`, `CUR-19` |
| A wallet of the artist's account | `revokeMove(artistId, nonce)` | `CUR-11` |
| An edition sale that opens (view) | `isApprovedItem(root, itemHash, proof)` | `CUR-24` |
| An active minter of the bound Stream, at a start | `authorize(token, request)` | `CUR-1`, `CUR-6`, `CUR-8` to `CUR-10`, `CUR-12`, `CUR-15`, `CUR-19` |
| Anyone (view) | `preview(token, request)` | `CUR-27` |
| The entropy module (views) | `packageOf`, `consumedItemOf` | `ENT-1` in [Entropy](../../docs/spec/entropy.md#rules-and-invariants) |
| The `NETWORK` role, no delay | `revokePackage`, `killSignerApprovals`, and the verifier's `disableSigner` | `CUR-16`, `CUR-17`, `CUR-23` |
| The `PARAMETER_SETTER` role, 24 hours | `releaseContent` | `CUR-14` |
| The `SUCCESSOR_SETTER` role, 7 days | `setVerifier`, `setEntropyModule`, and the verifier's `enableSigner` | `CUR-17`, `CUR-18` |

A party's proof is `abi.encodePacked(wallet, signature)`. When the accepting account has no
artist ID yet, `acceptPackage` creates its identity by calling `register` on the accounts
module.
`authorize` asks the accounts module about every party after the lead (`activeAuthorityOf`). A
recorded acceptance does not count while its account is frozen or a replacement of its root is
pending: the start reverts with `PartyNotAccepted`.
`preview` runs the item checks of `authorize` (`CUR-8`, `CUR-9`, and the distinct parties and
roles of `CUR-6`) and none of its other checks.
Genesis wiring calls `bindStream` once. The spec lists the call sequences under
[Flows](../../docs/spec/curation.md#flows), and the
[role matrix](../../docs/audit/roles.md#packageregistry) gives each selector.

## Developer notes

### One mint per item

An item mints once because `Stream6529` keeps one live token per content hash
(`tokenOfContent`). When that token was burned after an upheld dispute, the content mints
again only after `releaseContent` names the burned token and a beneficiary. Only an item whose
lead artist is the beneficiary can then mint it. The release bars the burned item
(`isBarred`), and the next mint uses the release up.

### Replacing the policy

`previous` names the policy this one replaces, and is zero for the first. `isRevoked(root)` is
true for a root in three cases: it was revoked here, also in advance; it was registered here
by a signer whose approvals were killed since; or `previous` reports it as revoked.

A root that `previous` reports as revoked is never registered here and is not live here,
whenever it was revoked. With a predecessor, each registration, acceptance, start and
`isApprovedItem` makes one read of it that forwards all gas. A root passes only when the
predecessor answers one zero word for it. A predecessor that reverts, returns no data or
returns the wrong size refuses every root, and a read that runs short of gas reverts.

Approvals, acceptances, move nonces, releases and barred items are not inherited
([Replacing a module](../../docs/operations/replacing-modules.md)).

### Item values

`PackageItem.kind`, `seedPolicy` and `Party.role` are `uint8`s, so the permanent contracts
decode any value. For a new item this policy refuses a kind, a seed policy or a party role it
does not know, with `InvalidItem` or `InvalidSeedPolicy` (`CUR-9`). A successor policy can
accept new values.

### The cost of `authorize`

`authorize` runs inside every auction start. Its row in
[ADR 0004](../../docs/adr/0004-gas-budgets-under-glamsterdam.md#the-table) gives it a
regression ceiling and no new storage slot. Adding a call or a write to `authorize` moves
every `start` row of the gas report.

Its external calls are:

- the directory's `moduleOf(ACCOUNTS)`, and the accounts module's `activeAuthorityOf` for the
  lead artist;
- `requireSigned` on the accounts module when the move is signed by a wallet other than the
  root, which reads the consolidation source;
- an ERC-1271 check when the signer is a contract;
- `isMinter` and `tokenOfContent` on `Stream6529`;
- the resolver's `newWorkTerms`, which derives the seller's wallet with `walletFor` and, when
  the fee share is not zero, the royalty receiver's wallet too;
- for a VRF item, the entropy module's `isDeliveredContent` and `seedOfContent`;
- with a predecessor, its `isRevoked`.

A move signed by the root is verified in the registry itself. Consent is read from
`acceptedAs`. The kill epoch sits in the same storage word as `stream`, which a start reads
anyway.

### Move nonces

Each artist has a bitmap of 255 nonces per word, with a sentinel in bit 255 of every written
word. The acceptance that creates an identity writes the sentinel into word 0. Tools use
nonces in order from 0, so an artist's first 255 starts write no new slot for the nonce.

### Rules to keep under test

- Revocation is per root, not per item.
- A verifier swap does not check registered roots again.
- The verifier's code hash is checked again at every registration.
- A retired verifier cannot be installed again.
- `disableSigner` stops only future registrations by that signer. `killSignerApprovals` also
  stops every package the signer registered before the kill.

### Size and tests

- The [audit scope](../../docs/audit/scope.md#modules) lists `PackageRegistry` with 4,130
  bytes of EIP-170 margin.
- `test/curation/` holds the unit tests, the invariant suites of the registry and of the
  curation signers, and `PackageRegistryGas.t.sol`, which measures `authorize` cold as the sale contract makes the
  call (`forge test --match-path 'test/curation/**'`).
- `test/symbolic/` holds Halmos proofs of the signer-epoch encoding
  ([Testing](../../docs/testing/README.md)).
- `test/integration/CuratedSale.t.sol` runs a curated sale on the deployed stack.
