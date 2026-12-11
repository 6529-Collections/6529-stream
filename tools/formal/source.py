"""Read fresh, typed syntax trees from the compiler that Forge installed."""

import hashlib
import json
import os
import re
import subprocess
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STREAM = "src/core/StreamBase.sol"
EDITIONS = "src/core/EditionsBase.sol"
TYPES = "src/interfaces/core/CoreTypes.sol"
DIRECTORY = "src/interfaces/core/IDirectory.sol"
SPLITS = "src/economics/Splits.sol"
LEDGER = "src/economics/SplitLedger.sol"
ESCROW = "src/economics/RevenueEscrow.sol"
MATH = "lib/openzeppelin-contracts/contracts/utils/math/Math.sol"

# These declarations support hand-written models. A digest only detects edits.
# The arithmetic in Splits.entitlement is translated separately from its AST.
MODELS = {
    "works": {
        STREAM: ["mint", "_inPrimarySale", "burn", "rescue", "recordPrimarySale", "totalSupply"],
        TYPES: ["Outcome", "Work", "MintFacts"],
    },
    "royalties": {
        STREAM: ["royaltyInfo"],
        EDITIONS: ["royaltyInfo"],
        TYPES: ["DENOMINATOR", "Edition", "Work"],
        MATH: ["mul512", "mulDiv"],
    },
    "editions": {EDITIONS: ["create", "mint", "seal", "burn", "rebind"], TYPES: ["Edition"]},
    "ledger": {
        LEDGER: ["_release", "_payNetwork", "_due", "_move", "observed", "releasable"],
        SPLITS: ["validate", "MAX_PAYEES", "DENOMINATOR"],
    },
    "escrow": {
        DIRECTORY: ["unclaimedPeriod"],
        ESCROW: [
            "Credit", "_rolled", "_period", "_credit", "_add", "_take", "owed", "flush",
            "depositERC20", "depositETH", "recover", "expire", "sweepExcess",
        ],
    },
}


def compiler(version):
    home = Path.home()
    roots = [home / ".svm"]
    if sys.platform == "win32" and os.getenv("APPDATA"):
        roots.append(Path(os.environ["APPDATA"]) / "svm")
    elif sys.platform == "darwin":
        roots.append(home / "Library/Application Support/svm")
    else:
        data = Path(os.environ.get("XDG_DATA_HOME", ""))
        if data.is_absolute():
            roots.append(data / "svm")
        roots.append(home / ".local/share/svm")
    for root in roots:
        binary = root / version / f"solc-{version}"
        if binary.is_file():
            return binary
    raise FileNotFoundError(f"Run forge build to install solc {version}. Checked {roots}")


def compile_sources():
    profile = tomllib.loads((ROOT / "foundry.toml").read_text("utf-8"))["profile"]["default"]
    solc = compiler(profile["solc_version"])
    paths = sorted({path for group in MODELS.values() for path in group})
    request = {
        "language": "Solidity",
        "sources": {p: {"urls": [p]} for p in paths},
        "settings": {
            "remappings": profile["remappings"],
            "evmVersion": profile["evm_version"],
            "outputSelection": {p: {"": ["ast"]} for p in paths},
        },
    }
    proc = subprocess.run(
        [solc, "--base-path", ".", "--standard-json"], cwd=ROOT,
        input=json.dumps(request).encode(), stdout=subprocess.PIPE, timeout=90, check=True,
    )
    result = json.loads(proc.stdout)
    for error in result.get("errors", []):
        if error["severity"] == "error":
            raise ValueError(error["formattedMessage"])
    return {p: result["sources"][p]["ast"] for p in paths}


def declarations(tree, name):
    for node in tree["nodes"]:
        if node.get("name") == name:
            yield node
        if node["nodeType"] == "ContractDefinition":
            yield from declarations(node, name)


def digest(trees, group):
    pieces = []
    for path, names in MODELS[group].items():
        source = (ROOT / path).read_bytes()
        for name in names:
            nodes = list(declarations(trees[path], name))
            if not nodes:
                raise ValueError(f"Missing {path} {name}")
            for node in nodes:
                start, size, _ = map(int, node["src"].split(":"))
                pieces.append(source[start:start + size].replace(b"\r\n", b"\n"))
    return hashlib.sha256(b"\0".join(pieces)).hexdigest()


def read_manifest(path):
    try:
        expected = json.loads(path.read_text("utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise ValueError(f"Cannot read {path}: {error}") from error
    if not isinstance(expected, dict) or not all(
        isinstance(value, str) and re.fullmatch("[0-9a-f]{64}", value)
        for value in expected.values()
    ):
        raise ValueError(f"{path} must map model names to lowercase SHA-256 digests")
    return expected


def verify_sources(trees):
    expected = read_manifest(Path(__file__).with_name("sources.json"))
    current = {g: digest(trees, g) for g in MODELS}
    if current != expected:
        changed = sorted(k for k in set(current) | set(expected) if current.get(k) != expected.get(k))
        raise ValueError(f"Review these models against the changed Solidity declarations: {changed}")
    return current
