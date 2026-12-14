# Convention reference tools

These tools are reference implementations of the off-chain conventions in
[Declarations and conventions](../../docs/spec/declarations-and-conventions.md). There are
five: the structural validator for the convention JSON Schemas, the conservation-floor check, a
work's fact sheet, the control-proof verifier and the custody-attestation reader check. A front
end, a venue or the curation signer's tooling can copy them, or test its own implementation
against them.

They need Python 3.12. They make no network call and hold no key: you gather every chain read
and every fetched file at one block, and pass them in as input. They use the standard library
only, except for signature recovery, which by default runs Foundry's `cast`
([Signatures](#signatures)). The tools are pre-audit software, like the contracts. Where a
tool and the spec page disagree, the spec page wins.

```bash
python -m tools.conventions validate declarations doc.json --canonical
python -m tools.conventions canonical doc.json          # the RFC 8785 canonical bytes
python -m tools.conventions floor floor-input.json      # before the curation signer attests
python -m tools.conventions fact-sheet sheet-input.json > sheet.json   # the canonical bytes
python -m tools.conventions control-proof digest proof.json
python -m tools.conventions control-proof verify proof.json --context context.json
python -m tools.conventions custody digest attestation.json
python -m tools.conventions custody check custody-input.json
```

Run the commands from the repository root. `validate`, `floor` and `control-proof verify` exit
with `1` when the input is invalid or refused. Every command exits with `2` on bad input, with
the error on standard error, and with `0` otherwise. Each command prints JSON, except the two
`digest` commands, which print the digest as `0x` hex.

## Modules

| Module | Does | Rules |
| --- | --- | --- |
| [`schema.py`](schema.py) | Validates a document against the committed schema in [`docs/spec/schemas/`](../../docs/spec/schemas/), interpreting the schema itself; `size_errors` checks the byte bounds | `DCL-1`, `DCL-2` step 4, `DCL-3` |
| [`jcs.py`](jcs.py) | RFC 8785 canonical JSON and a strict I-JSON parser | `DCL-1` |
| [`floor.py`](floor.py) | `check_floor(package, policy, contents, observed)`: the signer's `CHECK_FLOOR`; `floor_result` turns a passing result into the published floor-result.v1 object; `dependency_label` is the bytes32 `DependencyRegistry` takes | `DCL-3` to `DCL-5`, `DCL-7`, `DCL-33` |
| [`fact_sheet.py`](fact_sheet.py) | `build_fact_sheet(inputs)`: a work's fact sheet from the reads at one block | `DCL-3`, `DCL-8`, `DCL-26` to `DCL-28`, `DCL-33` |
| [`eip712.py`](eip712.py) | The two typed-data digests and `verify_signature`, as `SignatureVerifier` | `DCL-19`, `DCL-20`, `DCL-23`, `DCL-24` step 3 |
| [`control_proof.py`](control_proof.py) | `issue_challenge` and `verify_response` | `DCL-23` to `DCL-25` |
| [`custody.py`](custody.py) | `evaluate_custody(declarations, attestations, now, work=...)` | `DCL-20` to `DCL-22` |

When the schemas load, `schema.py` raises on any schema keyword it does not implement. It
checks `format: uint256` values (0 to 2<sup>256</sup> − 1). Each module's docstring
gives its exact input shapes.

## Commands

### `validate SCHEMA FILE [--canonical]`

`SCHEMA` is the schema's short name, such as `declarations`, `fact-sheet` or `control-proof`.
The command prints every violation as a JSON pointer and a message. `--canonical` also requires
the bytes to be RFC 8785 canonical, as `DCL-1` requires of every convention document.

The command also refuses a document that is too long. It measures the canonical form, with or
without `--canonical`. The bound is 65,536 bytes (`DCL-1`), or 24,575 bytes for a declarations
document (`DCL-3`). No schema states these bounds, so `schema.validate` alone does not check
them: a program that calls the module also calls `schema.size_errors`.

### `floor INPUT`

Runs `CHECK_FLOOR` of `DCL-5`. `INPUT` holds four members:

- `package`: the item, the ordered media list and `ContentStore.fileInfo` for each file,
  including the license text file. It can also hold `itemHash`, the hash of the item you are
  checking, as `coreOf` returns it.
- `policy`: the wave's `requiresDeclarations`, `waivable` and `allowsTimeCapsule`.
- `contents`: content-store bytes as `ContentStore.read` returns them, given as
  `{"file": path}` or `{"hex": "0x…"}`. It holds the declarations file's bytes and, optionally,
  a media file's.
- `observed`: what the signer's own tooling saw. It holds the observation at each storage
  receipt, the dimensions the tooling measured by decoding each image or video, and each
  dependency's resolution. It also holds `rendererModule`, the token contract's
  `moduleOf(Slots.RENDERER)`, and that module's code hash.

An observation at a storage receipt is the fetched bytes, a hash or `null`:

- `{"file": path}` or `{"hex": "0x…"}` gives the fetched bytes, which the tool checks as the
  receipt's `form` says.
  A `stored` copy is `fileInfo.length` bytes whose chunks reproduce the file ID (the committed
  chunk hashes) and that decode to the file's SHA-256. A `decoded` copy hashes to that SHA-256.
- `{"sha256": "0x…"}` gives the hash of the decoded media. It is allowed for a `decoded`
  receipt only, because a `stored` receipt always needs the bytes.
- `null` records that the fetch failed.

No contract recomputes a file's declared SHA-256 (`WS-30`). Storage is therefore met only when
something ties every file to its committed chunks: a `stored` receipt checked by its bytes, or
the file's content-store bytes in `contents`, which the tool decodes and hashes. With only
hash-observed `decoded` receipts, the check refuses.

The PRIMARY file's `fileInfo`, with its MIME type, is required. Without it the tool cannot
tell whether the work is generative, and the check refuses.

The result lists every failure with the fact it belongs to, and each fact's state: `met`,
`waived` (with its reason), `unmet`, `not_applicable` or `failed`. `ok` is false on any
refusal, and the signer then does not attest. For a passing result,
`floor.floor_result(result, itemHash)` is the floor-result.v1 object `DCL-33` puts into the
curation evidence.

The result also names the item it is about: its `itemHash` is `package.itemHash`, or `null`
when the input gave none. The tool does not compute the hash, because the input does not hold
the whole package item. `floor_result` refuses a result that names another item.

### `fact-sheet INPUT [--notes]`

Builds a work's fact sheet that validates against `fact-sheet.v1`, or fails. The sheet states
what is recorded about the work and who can change what. It carries no warnings or ratings.

The command writes the sheet as its RFC 8785 canonical bytes, with no newline after them, as
`DCL-1` requires of a convention document. Saved as written, the file passes
`validate fact-sheet sheet.json --canonical`. Redirect the output with a shell that passes bytes
through unchanged, as `bash` and `cmd` do. Windows PowerShell 5.1 adds a byte order mark and a
line ending to redirected output, and `validate` then refuses the file.

A sheet over 65,536 canonical bytes is an error, with or without `--notes`: `DCL-1` bounds a
convention document, and each `roles` row of the input adds an entry to the sheet.

`INPUT` holds `reads`: one answer for each function the spec cites, all made at one block. A
read the chain returns as a bool must be a JSON boolean. `reads.WorkMinted` holds the
`contentHash` and the `packageRoot` of the work's `WorkMinted` event, and the sheet states both
in `work` (`DCL-26`). `INPUT` also holds the documents a reader has:

- a declarations copy fetched from a locator;
- the published floor result, a floor-result.v1 object. The sheet uses it only when it names
  the work's item hash and declarations file (`DCL-33`). In its place you can give the result
  of a `floor` run of your own, made with the work's item hash as `package.itemHash`. The
  sheet holds it to the same test, and shows every fact `unmet` for a result that names
  another item or none;
- custody attestations, counted only when they are about this work (`DCL-20`);
- the winning display change;
- the `roles` rows, which are required. You compose them from the
  [role matrix](../../docs/audit/roles.md), and the tool applies `DCL-27`'s row rules to them.

The docstring of [`fact_sheet.py`](fact_sheet.py) gives the full shape.

The tool does not make the reads itself. The sheet needs reads from several contracts at one
block, so you fetch them and pin every `eth_call` to the same block hash. The chain tooling in
this repository reaches a node over JSON-RPC with `urllib`
([`tools/content/rpc.py`](../content/rpc.py)) and does not shell out to `cast call`.

`IWorkPowers` is an optional member of `reads`. Leave it out when `WorkRecords`, the tool's
name for the records reads, does not report the powers. When `IWorkPowers` is absent, the
sheet says `"available": false`. When `IWorkPowers` is present, it holds `renouncedMask`, the
`renouncedPowers(token, tokenId)` read, as `0x` hex. The names default to `ROYALTY_RATE`
(bit 0), `RELICENSE` (bit 1) and `RENDERER_REPIN` (bit 2). The covered rows default to
`royalty_rate`, `license` and `renderer` (`DCL-8`, `DCL-27`). You can give `powers` and `covers`
explicitly, but the sheet schema accepts only the `WorkPowers` names.

`--notes` prints an indented object with two members, `sheet` and `notes`, in place of the
canonical bytes. `notes` says why the declarations and custody states were chosen, and why the
conservation-floor states fell back to `unmet` when they did. The object is for a person to
read and is not a fact sheet.

### `control-proof digest FILE` and `control-proof verify FILE --context CONTEXT`

`digest` prints the EIP-712 digest of a control-proof document.

`verify` runs `DCL-24` steps 2 to 6 and `DCL-25`. The response must equal a challenge the venue
issued, and the tool builds the digest from that challenge with the venue's own chain ID.
`CONTEXT` holds:

- the venue's identity and clock;
- `challenges`: the control-proof.v1 challenge documents the venue issued and has not spent;
- the official token addresses of the chain;
- block `B` and the head;
- the reads at `B`: the signer's code, `ownerOf` (or the edition balance, or the auction's
  pending-delivery buyer) and the consolidation source's `isConsolidated(holder, signer)`.

The command recovers ECDSA signatures with `cast`. It cannot make the ERC-1271 call a contract
signer needs. A program that keeps state, or must accept contract signers, calls
`control_proof.verify_response` with its own store of issued challenges and its own `erc1271`
callable.

That store has one operation, `claim(nonce)`, which must be atomic. It returns the outstanding
challenge at most once and marks it used. The verifier calls it before any other check
(`DCL-24` steps 2 and 6).

### `custody digest FILE` and `custody check INPUT`

`digest` prints the EIP-712 digest of a custody attestation.

`check` applies `DCL-20` to `DCL-22` to a list of attestations about the work `INPUT` names in
`work`, as `{chainId, contract, tokenId}`. It discards an attestation about another work. For
each object and custodian it says which attestation counts, whether the custodian is
recognized, and whether the attestation is stale. The tool checks an attestation without
`signatureValid` with `cast` against the custodian. It treats the custodian as an account
without code unless `custodianCode` is given.

## Signatures

`eip712.verify_signature` follows `SignatureVerifier.isValid`:

- for an account without code, low-s ECDSA;
- for an EIP-7702 delegated account, ECDSA against the account first, then ERC-1271;
- for any other account with code, ERC-1271.

The module itself makes the checks before recovery: length, `v`, `r`, low `s` and ERC-2098
unpacking. The repository has no pure-Python secp256k1, so recovery is a function you can
replace, `ecdsa(signer, digest, signature65) -> bool`. The default runs
`cast wallet verify --no-hash`. You always supply the ERC-1271 call, as
`erc1271(signer, digest, signature) -> bool`, and make it at the reader's block.

## Tests

```bash
python -m unittest discover -s tools/conventions -t . -p "test_*.py"
```

The tests exercise every example file under `docs/spec/schemas/examples/`. They check the type
hashes and the two example digests against the values the spec prints. When `cast` is
installed, they recover the example signatures to the public Anvil test account 0. Without
`cast` those tests are skipped, unless you set `CONVENTIONS_CAST_REQUIRE=1`, which makes them
fail. Each test docstring names the rules it covers.
