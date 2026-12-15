#!/usr/bin/env python3
"""Plant one fault at a time in a permanent token and run the any-call proof that must fail.

The any-call proofs (test/symbolic/StreamAnyCallSymbolic.t.sol and
EditionsAnyCallSymbolic.t.sol) pass on the code as it is. That says little unless they also
fail on code that breaks a rule. Each fault below is one exact text replacement in
src/core/StreamBase.sol, src/core/EditionsBase.sol or src/core/Modules.sol, with the one proof
that states the rule it breaks. A run plants the fault, runs that proof with Halmos, and
restores the file:

    python tools/planted_faults.py token                 # every fault of the ERC-721
    python tools/planted_faults.py editions seal-twice   # one fault of the ERC-1155

Run it in a scratch checkout: it edits src/ while it runs. It needs Foundry and Halmos
(requirements-tools.lock). The exit status is 0 only when every fault run was caught.
`CAUGHT` means the proof failed with a counterexample; `MISSED` means it passed, so the proof
does not cover the rule; `BROKEN` means the run gave neither (the fault did not compile, or
the solver timed out). tools/test_planted_faults.py keeps the list in step with the source.
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path
from typing import NamedTuple

ROOT = Path(__file__).resolve().parent.parent
BASE = "src/core/StreamBase.sol"
EDITIONS = "src/core/EditionsBase.sol"
MODULES = "src/core/Modules.sol"


class Fault(NamedTuple):
    """One planted fault: the file, the proof that must fail, and the replacement."""

    path: str
    check: str
    old: str
    new: str


_OUTCOME_GUARD = (
    "if (_ownerOf(tokenId) != msg.sender || !_wasMinter(msg.sender) || w.outcome != Outcome.NONE)"
)
_RESCUE_GUARD = (
    "            w.outcome != Outcome.NONE || removedAt == 0"
    " || block.timestamp < removedAt + rescueDelay"
)
_SEAL_GUARD = "        if (e.supplySealed || supply < e.minted || supply > e.maxSupply) {"
_REBIND_GUARD = "            previous == address(0) || e.supplySealed || removedAt == 0"
_INTERNAL_RULE = (
    "    // ------------------------------------------------------------------------------ internal\n"
)

TOKEN: dict[str, Fault] = {
    "outcome-overwritten": Fault(
        BASE,
        "check_AnyCallKeepsARecordedOutcome",
        _OUTCOME_GUARD,
        "if (_ownerOf(tokenId) != msg.sender || !_wasMinter(msg.sender))",
    ),
    "outcome-by-any-minter": Fault(
        BASE,
        "check_AnyCallRecordsAnOutcomeOnlyForTheHolderOrARescue",
        _OUTCOME_GUARD,
        "if (!_wasMinter(msg.sender) || w.outcome != Outcome.NONE)",
    ),
    "seed-cleared-by-lock": Fault(
        BASE,
        "check_AnyCallKeepsTheMintFacts",
        "        _works[tokenId].royaltyRateLocked = true;\n",
        "        _works[tokenId].royaltyRateLocked = true;\n        _works[tokenId].seed = 0;\n",
    ),
    "lock-by-anyone": Fault(
        BASE,
        "check_AnyCallChangesARoyaltyOnlyForTerms",
        "    function lockRoyaltyRate(uint256 tokenId) external {\n        _onlyTerms();\n",
        "    function lockRoyaltyRate(uint256 tokenId) external {\n",
    ),
    "locked-rate-changes": Fault(
        BASE,
        "check_AnyCallChangesARoyaltyOnlyForTerms",
        "                || (w.royaltyRateLocked && rate != w.royaltyRate)\n",
        "",
    ),
    "rescue-of-a-finished-work": Fault(
        BASE,
        "check_AnyCallMovesAFinishedWorkOnlyForItsHolder",
        _RESCUE_GUARD,
        "            removedAt == 0 || block.timestamp < removedAt + rescueDelay",
    ),
    "burn-of-a-finished-work": Fault(
        BASE,
        "check_AnyCallMovesAFinishedWorkOnlyForItsHolder",
        _OUTCOME_GUARD,
        "if (_ownerOf(tokenId) != msg.sender || !_wasMinter(msg.sender))",
    ),
    "rescue-from-an-active-minter": Fault(
        BASE,
        "check_AnyCallMovesAnUnsoldWorkOnlyForItsHolderOrARescue",
        _RESCUE_GUARD,
        "            w.outcome != Outcome.NONE || block.timestamp < removedAt + rescueDelay",
    ),
    "transfer-needs-the-manager": Fault(
        BASE,
        "check_AHolderCanAlwaysTransfer",
        _INTERNAL_RULE,
        "    function _update(address to, uint256 tokenId, address auth)\n"
        "        internal\n        virtual\n        override\n        returns (address)\n    {\n"
        "        if (auth != address(0)) _checkNetwork();\n"
        "        return super._update(to, tokenId, auth);\n    }\n\n" + _INTERNAL_RULE,
    ),
    "burn-counts-two": Fault(
        BASE,
        "check_AnyCallOnlyCountsUp",
        "        ++totalBurned;\n",
        "        totalBurned += 2;\n",
    ),
    "burn-counts-down": Fault(
        BASE,
        "check_AnyCallOnlyCountsUp",
        "        ++totalBurned;\n",
        "        --totalBurned;\n",
    ),
    "live-content-minted-again": Fault(
        BASE,
        "check_AnyCallKeepsTheTokenOfAContent",
        "        if (existing != 0 && _ownerOf(existing) != address(0)) {\n"
        "            revert ContentAlreadyMinted(f.contentHash, existing);\n        }\n",
        "        existing;\n",
    ),
}

EDITION: dict[str, Fault] = {
    "seal-twice": Fault(
        EDITIONS,
        "check_AnyCallKeepsASeal",
        _SEAL_GUARD,
        "        if (supply < e.minted || supply > e.maxSupply) {",
    ),
    "seal-above-the-maximum": Fault(
        EDITIONS,
        "check_AnyCallKeepsTheSupplyRules",
        _SEAL_GUARD,
        "        if (e.supplySealed || supply < e.minted) {",
    ),
    "seal-below-the-count": Fault(
        EDITIONS,
        "check_AnyCallKeepsTheSupplyRules",
        _SEAL_GUARD,
        "        if (e.supplySealed || supply > e.maxSupply) {",
    ),
    "rebind-of-a-sealed-edition": Fault(
        EDITIONS,
        "check_AnyCallChangesTheMinterOnlyByARebind",
        _REBIND_GUARD,
        "            previous == address(0) || removedAt == 0",
    ),
    "rebind-from-an-active-minter": Fault(
        EDITIONS,
        "check_AnyCallChangesTheMinterOnlyByARebind",
        _REBIND_GUARD,
        "            previous == address(0) || e.supplySealed",
    ),
    "create-without-a-master": Fault(
        EDITIONS,
        "check_AnyCallCreatesAnEditionOnlyForItsMinter",
        "        IERC721(stream).ownerOf(editionId);\n",
        "",
    ),
    "royalty-by-anyone": Fault(
        EDITIONS,
        "check_AnyCallChangesARoyaltyOnlyForTerms",
        "    function setRoyalty(uint256 editionId, address receiver, uint24 rate) external {\n"
        "        _onlyTerms();\n",
        "    function setRoyalty(uint256 editionId, address receiver, uint24 rate) external {\n",
    ),
    "lock-by-anyone": Fault(
        EDITIONS,
        "check_AnyCallChangesARoyaltyOnlyForTerms",
        "    function lockRoyaltyRate(uint256 editionId) external {\n        _onlyTerms();\n",
        "    function lockRoyaltyRate(uint256 editionId) external {\n",
    ),
    "locked-rate-changes": Fault(
        EDITIONS,
        "check_AnyCallChangesARoyaltyOnlyForTerms",
        "                || (e.royaltyRateLocked && rate != e.royaltyRate)\n",
        "",
    ),
    "burn-from-anyone": Fault(
        EDITIONS,
        "check_AnyCallTakesCopiesOnlyForTheirHolder",
        "    function burn(uint256 editionId, uint256 amount) external {\n"
        "        _burn(msg.sender, editionId, amount);\n",
        "    function burn(uint256 editionId, uint256 amount) external {\n"
        "        _burn(owner, editionId, amount);\n",
    ),
    "removal-of-a-stranger": Fault(
        MODULES,
        "check_AnyCallLeavesTheZeroAddressNoMinter",
        "        if (m.activeFrom == 0 || m.removedAt != 0) revert NotMinter(minter);\n",
        "        if (m.removedAt != 0) revert NotMinter(minter);\n",
    ),
    "transfer-needs-the-manager": Fault(
        EDITIONS,
        "check_AHolderCanAlwaysTransfer",
        "    /// @dev Reverts unless the caller is the TERMS module.",
        "    function _update(address from, address to, uint256[] memory ids, uint256[] memory values)\n"
        "        internal\n        override\n    {\n"
        "        if (from != address(0) && to != address(0)) _checkNetwork();\n"
        "        super._update(from, to, ids, values);\n    }\n\n"
        "    /// @dev Reverts unless the caller is the TERMS module.",
    ),
}

#: Suite name: the Halmos test contract, its file, and its faults.
SUITES: dict[str, tuple[str, str, dict[str, Fault]]] = {
    "token": ("StreamAnyCallSymbolicTest", "test/symbolic/StreamAnyCallSymbolic.t.sol", TOKEN),
    "editions": (
        "EditionsAnyCallSymbolicTest",
        "test/symbolic/EditionsAnyCallSymbolic.t.sol",
        EDITION,
    ),
}

_ANSI = re.compile(r"\x1b\[[0-9;]*m")
_RESULT = re.compile(r"\[(PASS|FAIL|ERROR|TIMEOUT)\]|Error|error\[")


def source_text(root: Path, path: str) -> str:
    """The file's text with LF line ends, as the faults are written."""
    return (root / path).read_bytes().decode("utf-8").replace("\r\n", "\n")


def verdict(output: str) -> str:
    """CAUGHT for a failed proof, MISSED for a passed one, BROKEN for neither."""
    if "[FAIL]" in output:
        return "CAUGHT"
    return "MISSED" if "[PASS]" in output else "BROKEN"


def run_fault(root: Path, contract: str, name: str, fault: Fault) -> str:
    """Plants `fault`, runs its proof, restores the file, prints and returns the verdict."""
    target = root / fault.path
    original = target.read_bytes()
    text = original.decode("utf-8").replace("\r\n", "\n")
    count = text.count(fault.old)
    if count != 1:
        print(f"BROKEN {name}: the text to replace occurs {count} times in {fault.path}", flush=True)
        return "BROKEN"
    started = time.time()
    try:
        target.write_text(text.replace(fault.old, fault.new), encoding="utf-8", newline="\n")
        run = subprocess.run(
            ["halmos", "--no-status", "--contract", contract, "--function", fault.check],
            cwd=root,
            env=dict(os.environ, FOUNDRY_PROFILE="symbolic"),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
    finally:
        target.write_bytes(original)
    output = run.stdout + run.stderr
    result = verdict(output)
    print(f"{result} {name} by {fault.check} in {time.time() - started:.0f}s", flush=True)
    for line in [line for line in output.splitlines() if _RESULT.search(line)][:4]:
        print("    " + _ANSI.sub("", line)[:220], flush=True)
    return result


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("suite", choices=sorted(SUITES), help="which token's faults to plant")
    parser.add_argument("names", nargs="*", help="fault names (default: every fault of the suite)")
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout to edit and run in")
    parser.add_argument("--list", action="store_true", help="print the fault names and exit")
    args = parser.parse_args(argv)
    contract, _, faults = SUITES[args.suite]
    if args.list:
        print("\n".join(faults))
        return 0
    unknown = [name for name in args.names if name not in faults]
    if unknown:
        parser.error(f"unknown fault: {', '.join(unknown)}")
    names = args.names or list(faults)
    caught = sum(run_fault(args.root, contract, name, faults[name]) == "CAUGHT" for name in names)
    print(f"{caught} of {len(names)} planted faults caught", flush=True)
    return 0 if caught == len(names) else 1


if __name__ == "__main__":
    sys.exit(main())
