# records

This folder holds two contracts. `StatementLog` is an append-only, signed log in which
artists, owners, curators and the platform publish statements about a work, an approved item,
an artist or the governance configuration. `WorkRules` is the replaceable RECORDS module: it
decides who can change a work's record in `StreamWorkFacts6529`, and when.

The log carries artist statements, provenance and fixity records, curation evidence, dispute
outcomes and governance manifests. It also returns a work's latest dispute outcome to the
renderer. Its rules are `DSP-1` to `DSP-12` and `DSP-26` in
[Disputes and statements](../../docs/spec/disputes-and-statements.md#rules-and-invariants).
The formulas for the entry hash and the chain head are in
[ABIs and interface IDs](../../docs/integrators/abis-and-interface-ids.md#statement-entry-hash-and-chain-head).
The rules of `WorkRules` are `WS-7`, `WS-8`, `WS-10`, `WS-11`, `WS-13` to `WS-15`, `WS-37` to `WS-39`
and `WS-41` in [Works and storage](../../docs/spec/works-and-storage.md).

## Files

| File | What it is |
| --- | --- |
| `StatementLog.sol` | The log. It holds no value and has no pause, edit or delete function. |
| `WorkRules.sol` | The RECORDS module of 6529 Stream. Independent Stream tokens reach it through the directory's `INDEPENDENT_RECORDS` slot. |
| [`IStatementLog`](../interfaces/IStatementLog.sol) | The log's interface, with the `Role` enum, the `Statement` struct, the events and the errors. |
| [`HashRef`](../interfaces/types/HashRef.sol) | The content hash type, with the numbers of its well-known algorithm IDs. |
| [`StatementKinds`](../interfaces/types/StatementKinds.sol) | The well-known kind labels, constants only. |
| [`IArtistRoleResolver`](../interfaces/IArtistRoleResolver.sol) | The one question the log asks about `ARTIST` statements. `Accounts` implements it. |

The log accepts any nonzero algorithm ID in a `HashRef` and never interprets it (`DSP-2`).

Three statement kinds are reserved. `DISPUTE_OUTCOME` is written only as `PLATFORM`,
`CURATION_EVIDENCE` only as `CURATOR`, and `GOVERNANCE_MANIFEST` only by
`appendGovernanceManifest` (`DSP-4`). Five more are convention kinds: content-change proposal
and acceptance, catalogue entry, citation and custody attestation. The log accepts them under
every role, and readers apply the rules on their writers and schemas
([Declarations and conventions](../../docs/spec/declarations-and-conventions.md)).

## Entry points

### `StatementLog`

| Caller | Calls | Rules |
| --- | --- | --- |
| An artist of the subject, or an owner of its token | `append(role, statement)` | `DSP-2`, `DSP-3`, `DSP-6`, `DSP-7` |
| The `CURATOR` and `PLATFORM` roles | `appendCurator`, `appendPlatform` | `DSP-3`, `DSP-4` |
| Anyone, relaying a signer's EIP-712 authorization | `appendSigned(role, statement, signer, nonce, deadline, signature)` | `DSP-9` |
| A signer | `revokeNonce` | `DSP-9` |
| The `SUCCESSOR_SETTER` role, 7 days | `appendGovernanceManifest`, `setArtistResolver(expected, next, nextCodeHash)` | `DSP-4`, `DSP-5`, `DSP-8` |
| The renderer and `Accounts` | `latestDisputeOutcome` | `DSP-12` |
| The English auction | `disputeOutcomeOf` | `DSP-18` |
| Anyone | The views, `chainOf` among them | `DSP-1` |

The role matrix maps `appendCurator` and `appendPlatform` with no delay
([role matrix](../../docs/audit/roles.md#statementlog)). `appendGovernanceManifest` is the only
writer of `GOVERNANCE_MANIFEST`, and the only path on which the AccessManager is recorded as
the signer. The matrix asks for one manifest per configuration epoch; the contract does not
count them.

### `WorkRules`

| Caller | Calls | What it does |
| --- | --- | --- |
| Any wallet of the lead artist's account | `setRecord`, `finalize` | Replaces the descriptive record until finalize, and finalizes at any time. |
| Anyone, once the first sale has an outcome | `finalize` | The first call records a notice. A call from 14 days after it (`FINALIZE_NOTICE`) finalizes. Both need this contract to be the token's RECORDS module (`WS-56`). |
| The `FUNDS_SETTER` role, 3 days | `relicense`, `setRoyaltyRate` | Needs the EIP-712 consent of every party as well. |
| The `SUCCESSOR_SETTER` role, 7 days | `repinRenderer`, `setDelivery`, `addStore` | Repins a finalized work's renderer; replaces the delivery contract; adds a store. |
| Anyone, relaying the lead artist's signature | `renounce` | Gives up powers for good. A royalty or license power also needs the `PARAMETER_SETTER` role, 24 hours. |
| The lead artist's account, or `STORAGE_OPERATOR` | `setFileStore` | Chooses the store that serves one media file. |
| The `PARAMETER_SETTER` role, 24 hours | `retireStore` | Retires an added store. |

Each consent is bound to `workStateHash`, which commits to the address of `WorkRules` and to a
version that every applied change raises. A consent therefore applies once, and does not carry
over to a successor module. `StreamWorkFacts6529` and the token enforce what `WorkRules` cannot
change: the media, the record after finalize, a CC0 license and each lock.

A change that the metadata shows emits ERC-4906 through the token. `WorkRules` emits the same
event through the editions contract the token's TERMS module pairs with it, and only when that
contract names the token as its `stream()` (`RND-30` in
[Rendering and tokenURI](../../docs/spec/rendering-and-tokenuri.md#rules)).

## Developer notes

- Per subject the log stores a `Chain` of two words. The entry count and the index of the
  latest dispute outcome share one word, and the chain head is the other. A subject with a
  dispute outcome also has one word in `_latestDispute`, the entry hash. Relay nonces are a
  per-signer bitmap of 256 nonces to a word.
- Every state change of the log can be rebuilt from `StatementAppended`, `StatementRelayed`,
  `NonceRevoked` and `ArtistResolverSet` without a call. An indexer rebuilds a subject's
  history from the events and checks it against `chainOf`.
- [`StatementLogGolden.t.sol`](../../test/records/StatementLogGolden.t.sol) pins the type
  hashes, the domain tags, the entry hash and the head as fixed hex. An independent Python
  implementation produced the values, and the test also checks the digest against Forge's
  typed-data encoder. Signers and indexers compute the same values, so a change to a hash
  breaks them.
- To authorize a statement's role, the log consults the AccessManager only for `CURATOR` and
  `PLATFORM`. The direct paths use `restricted`. The relay uses `canCallWithDelay` and accepts
  only an immediate answer with no delay. `ARTIST` and `OWNER` never
  consult it, so no governance role writes an artist or owner statement (`DSP-6`). An `ARTIST`
  entry is only as strong as the installed resolver, which the `SUCCESSOR_SETTER` role can
  replace after 7 days (`LIM-GV-10` in
  [known limitations](../../docs/audit/known-limitations.md)).
- The ERC-165 probes, `ownerOf`, `balanceOf`, `itemHashOf` and the ERC-1271 check forward all
  the gas EIP-150 allows through `BoundedCall`. Each copies at most 32 bytes of return data,
  except `itemHashOf`, which copies at most 36 so that its revert can be read. A read that runs short reverts with `BoundedCallShortfall`
  (`DSP-26`). The call to the resolver's `isArtist` is a plain call.
- Only a full 32-byte answer to `ownerOf` counts as ERC-721. After any other answer the log
  tries `balanceOf`.
- The item fallback of `latestDisputeOutcome` needs three things from a token: ERC-165
  support for `IStream`, `itemHashOf(uint256)` answering one word, and OpenZeppelin's
  `ERC721NonexistentToken(uint256)` for a burned or unminted token. A token that does not
  declare `IStream` reads zero (`DSP-12`).
- The log does not check `supersedes` on-chain, which would cost one more storage write per
  entry. Readers check it against the rebuilt chain (`LIM-CNT-12` in
  [known limitations](../../docs/audit/known-limitations.md#content-records-and-rendering)).
- `test_Gas_PerAppend` in [`StatementLog.t.sol`](../../test/records/StatementLog.t.sol) logs
  the execution gas of one append on seven paths under Forge.

## Tests

The suites of both contracts are in `test/records/`
(`forge test --match-path "test/records/*"`).

For the log they are unit and policy tests, golden vectors, and an invariant suite whose
handler rebuilds hashes and heads from events with
[`StatementModel.sol`](../../test/records/StatementModel.sol).
[`StatementLogOwnerRead.t.sol`](../../test/records/StatementLogOwnerRead.t.sol) reads
unmodified OpenZeppelin tokens and return-data bombs.
[`StatementLogGasRule.t.sol`](../../test/records/StatementLogGasRule.t.sol) wraps each
dependency so that a call costs 1x to 100x its base, and runs each call short of gas.

For `WorkRules` they are unit tests, tests against a hostile accounts module and a hostile
TERMS module, and tests of the ERC-4906 events a change emits and of the editions contract that
receives them. `WorkRules` has no invariant suite of its own.

`test/integration/Dispute.t.sol` runs a dispute on the deployed stack.
