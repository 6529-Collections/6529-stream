# libraries

These libraries are compiled into the contracts that use them. No function is `external` or `public`, so no library here is deployed or linked, and none counts against the budget of five linked libraries. They cover signature verification, install checks for contracts, EIP-7702 detection, bounded external calls, chunk storage in contract code, JSON escaping, UTF-8 validation, the recognition of protocol contracts, and the aging of unclaimed credits.

## Files

| File | What it does | Used by |
| --- | --- | --- |
| `SignatureVerifier.sol` | The shared signature check. | The package registry, the curation verifier, `Accounts`, `WorkRules`, the statement log, the split ledger, `IndependentStreamRegistry` |
| `Dependency.sol` | The install check for a contract that another contract calls, binds, lists or pins, and the check of a pinned code hash at use. | 12 contracts, among them the package registry, `Accounts`, the statement log, the split ledger and both auctions |
| `DelegatedEOA.sol` | Detects an EIP-7702 delegation designator (`0xef0100` and an address). | `Dependency`, `SignatureVerifier` |
| `BoundedCall.sol` | External calls that copy a bounded return and revert when the call ran short of gas. | See [Bounded calls](#bounded-calls) |
| `SSTORE2.sol` | Stores a chunk of at most 24,575 bytes as the code of a CREATE2 contract. `readVerified` checks the bytes it reads against a keccak256 hash. | `ContentStore`, `IndependentStreamDeployer`; the renderer uses its size constant |
| `JsonEscape.sol` | JSON string escaping (`escape`). | `Renderer` |
| `Utf8.sol` | RFC 3629 UTF-8 validation, resumable across chunks. | `Renderer`, the statement log |
| `ProtocolContracts.sol` | Whether an address declares, by ERC-165, the interface of a protocol contract that can neither pull a payout nor accept an ETH payment. | `Accounts` (payout validation), `EconomicsResolver` (fee recipient) |
| `AgedCredits.sol` | The rule for unclaimed credits: only money that has itself waited the unclaimed period goes to the network. | `EnglishAuction`, the edition auctions |
| `PrimarySaleTerms.sol` | Canonical tagged primary-share reader for `6529STREAM_PRIMARY_TERMS_V1`; it validates the share and returns a read-only view into the original parameter memory, which callers do not mutate. See [Per-work primary network share](../../docs/integrators/primary-network-share.md). | `PackageRegistry`, `IndependentStreamRegistry`, `EnglishAuction`, `UniformEditionAuctionLens`, `IndependentEditionAuctionLens` |

### Signatures

`SignatureVerifier` is the one shared signature library that the "Hardening" part of [ADR 0001, section 11](../../docs/adr/0001-v1-scope.md#11-artist-identity-and-recovery) asks for. It accepts a low-s ECDSA signature of 65 bytes, or 64 bytes in ERC-2098 form. For an EIP-7702 delegated account it tries `ecrecover` first and then ERC-1271 through the delegate. For any other contract it uses ERC-1271, and accepts only a return of exactly 32 bytes that holds the magic value. It rejects a signature longer than 65,536 bytes before any call. `check` reverts with `InvalidSignature(signer)` and `checkDeadline` with `SignatureExpired(deadline)`.

The library tracks no replay. It accepts a 65-byte signature and its ERC-2098 form, so a caller must never key replay protection on the signature bytes. The caller makes a signed payload single-use, in one of three ways:

- a nonce it spends: `PackageRegistry` spends a move nonce, `StatementLog` a relay nonce and `SplitLedger` a release nonce;
- a one-time record: `PackageRegistry` records an acceptance once per root and account;
- a state hash that the approved change replaces: `WorkRules` binds each consent to one.

A deadline (`checkDeadline`) only ends a signature's validity. It does not stop a replay before that time, so a new signed path also needs a nonce, a one-time record or such a state hash.

### Install checks

`Dependency.check` reverts with `InvalidDependency` unless the address has code and is not an EIP-7702 delegated account. The overloads add ERC-165 support for a given interface, and `checkPinned` adds a match with a pinned code hash. `checkUnchanged` reverts with `DependencyCodeChanged` when a pinned contract's code hash differs at use. The module slots and minter lists of the permanent core do not use this library: they check only that the address has code.

### Bounded calls

The forward-all family is `tryReadAll`, `tryCallAll`, `tryReadWordAll` and the ERC-165 probes `supportsERC165`, `supportsInterface` and `supportsInterfaceUnchecked`. Each function forwards all the gas EIP-150 allows, which is all but 1/64, and compiles in no gas number. `tryReadAll` and `tryCallAll` copy at most `maxReturn` bytes of return data. `tryReadWordAll` and the probes copy at most 32.

A shortfall is a call that fails and leaves the caller at most 1/8 of the gas it held before the call. The function then reverts with `BoundedCallShortfall(target)`, so a shortfall is not returned as a refusal, an empty answer or a default. Take a callee that runs out of gas up to eight frames below the caller, through frames that each forward all the gas EIP-150 allows. It leaves the caller at most 11.8% of that gas, which is under 1/8 whatever gas the transaction carries. The library accepts two residual cases. A refusal that consumes more than about 7/8 of the gas forwarded reverts as a shortfall, and the caller retries with more gas. A callee that catches its own out-of-gas and then returns successfully has answered.

The fixed-gas family caps both the gas forwarded and the return data. No contract in `src/` calls its read functions (`tryRead`, `read`, `readWord`, `readString`). `RevenuePayment` and `EnglishAuction` call `hasSufficientGas`, which tells a caller whether it holds enough gas to forward a fixed amount in full. It counts regular gas only: `LIM-GAS-2` in [known limitations](../../docs/audit/known-limitations.md) covers the state gas of the EIP-8037 draft.

The forward-all family removes the gas cap and keeps the return-data bound, so a callee cannot make its caller copy more than the caller asked for. The statement log's rule is `DSP-26` in [Disputes and statements](../../docs/spec/disputes-and-statements.md#rules-and-invariants), and the renderer's rules are `RND-6` and `RND-7` in [Rendering and tokenURI](../../docs/spec/rendering-and-tokenuri.md#rules-and-invariants).

The forward-all family is used by the content store, the renderer, `Accounts`, the consolidation adapter, the package registry and the curation verifier. The split ledger, the revenue escrow, `GovernedVault`, the statement log, the entropy module, `GovernanceConfig` and the edition auction's lens use it too, and so do `SignatureVerifier`, `Dependency` and `ProtocolContracts`.

## Developer notes

- [`test/helpers/GasRule.sol`](../../test/helpers/GasRule.sol) is the stress harness for the gas rule. Wrap a dependency in a `Burner`, which makes each call cost a multiple of a base amount. `GasRuleAssertions` then asserts the same answer at 1x to 100x, and that a shortfall never answers. Tests that use it are named `test_GasRule_*`.
- `ProtocolContracts` does not recognize an address without code, or a contract that declares none of the interfaces `isProtocolContract` asks for. A split vault's predicted address before deployment is such an address: no on-chain check can tell it from an empty account. `LIM-ID-12` and `LIM-ECO-4` in [known limitations](../../docs/audit/known-limitations.md) are the limits this leaves in `Accounts` and `EconomicsResolver`.
- `Utf8` and `JsonEscape` run inside `tokenURI`. Rerun `test/integration/TokenUriBudget.t.sol` after you change either.
- `forge test --match-path 'test/libraries/**'` runs nine test files: one each for `BoundedCall`, `DelegatedEOA`, `Dependency`, `JsonEscape`, `SSTORE2`, `SignatureVerifier` and `Utf8`, `BoundedCallForwardAll.t.sol` for the forward-all family, and `GasRuleLibraries.t.sol`, which runs the gas-rule stress on the libraries that call `BoundedCall`. `ProtocolContracts` and `AgedCredits` have no test file of their own in that folder. `GasRuleLibraries.t.sol` covers the `ProtocolContracts` probe, and `test/integration/invariant/StreamLifecycleInvariant.t.sol` exercises `AgedCredits`.
- Halmos proofs of `BoundedCall`, `Utf8` and `JsonEscape` are in [`test/symbolic/`](../../test/symbolic/), and [Testing](../../docs/testing/README.md) says how to run them. The proofs of `Utf8` and `JsonEscape` cover every input of up to 4 bytes and do not reach the word-at-a-time paths, which need at least 32 bytes. The differential fuzz tests in `test/libraries` and `test/content/renderer` cover those paths.
