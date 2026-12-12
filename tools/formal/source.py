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
MANIFEST = Path(__file__).with_name("sources.json")

# The declarations each hand-written model was compared with. A model covers
# only the steps it lists, so verify_sources() records every file that can
# change those steps or add another. The arithmetic in Splits.entitlement is
# translated separately from its syntax tree.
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


def compiler_settings(text):
    """Return the compiler settings that foundry.toml gives the default profile."""
    try:
        profile = tomllib.loads(text).get("profile")
    except tomllib.TOMLDecodeError as error:
        raise ValueError(f"foundry.toml is not valid TOML: {error}") from error
    profile = profile.get("default") if isinstance(profile, dict) else None
    if not isinstance(profile, dict):
        raise ValueError("foundry.toml needs a [profile.default] table")
    for field in ("solc_version", "evm_version"):
        if not isinstance(profile.get(field), str):
            raise ValueError(f"foundry.toml [profile.default] needs {field} as a string")
    remappings = profile.get("remappings")
    if not isinstance(remappings, list) or not all(isinstance(item, str) for item in remappings):
        raise ValueError("foundry.toml [profile.default] needs remappings as a list of strings")
    return profile


def compile_sources():
    profile = compiler_settings((ROOT / "foundry.toml").read_text("utf-8"))
    solc = compiler(profile["solc_version"])
    # Every file under src, so that a contract inheriting from a modeled one
    # is seen wherever it is declared. The answer also holds each imported file.
    paths = sorted(path.relative_to(ROOT).as_posix() for path in (ROOT / "src").rglob("*.sol"))
    request = {
        "language": "Solidity",
        "sources": {p: {"urls": [p]} for p in paths},
        "settings": {
            "remappings": profile["remappings"],
            "evmVersion": profile["evm_version"],
            "outputSelection": {"*": {"": ["ast"]}},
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
    return {path: source["ast"] for path, source in result["sources"].items()}


def declarations(tree, name):
    for node in tree["nodes"]:
        if node.get("name") == name:
            yield node
        if node["nodeType"] == "ContractDefinition":
            yield from declarations(node, name)


def frame(trees, group):
    """List the files where an edit can change or add a step of the group's model.

    These are the model's own files, each file with a contract that inherits
    from one declared there, and every file those import at any depth.
    """
    roots = set(MODELS[group])
    modeled = {node["id"] for path in roots for node in trees[path]["nodes"]
               if node["nodeType"] == "ContractDefinition"}
    files, pending = set(), list(roots)
    for path, tree in trees.items():
        if any(node["nodeType"] == "ContractDefinition"
               and modeled.intersection(node["linearizedBaseContracts"])
               for node in tree["nodes"]):
            pending.append(path)
    while pending:
        path = pending.pop()
        if path not in files:
            files.add(path)
            pending += [node["absolutePath"] for node in trees[path]["nodes"]
                        if node["nodeType"] == "ImportDirective"]
    return files


def fingerprint(source):
    """Hash a source file. A Windows checkout gives the same digest."""
    return hashlib.sha256(source.replace(b"\r\n", b"\n")).hexdigest()


def source_files(trees):
    """Return the digest of each framed file and the groups that depend on it."""
    users = {}
    for group, files in MODELS.items():
        for path, names in files.items():
            for name in names:
                if not any(declarations(trees[path], name)):
                    raise ValueError(f"Missing {path} {name}")
        for path in frame(trees, group):
            users.setdefault(path, []).append(group)
    digests = {path: fingerprint((ROOT / path).read_bytes()) for path in sorted(users)}
    return digests, users


def read_manifest(path):
    try:
        expected = json.loads(path.read_text("utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise ValueError(f"Cannot read {path}: {error}") from error
    if not isinstance(expected, dict) or not all(
        isinstance(value, str) and re.fullmatch("[0-9a-f]{64}", value)
        for value in expected.values()
    ):
        raise ValueError(f"{path} must map source paths to lowercase SHA-256 digests")
    return expected


def verify_sources(trees):
    expected = read_manifest(MANIFEST)
    current, users = source_files(trees)
    if current != expected:
        changed = sorted(p for p in set(current) | set(expected) if current.get(p) != expected.get(p))
        detail = "; ".join(
            f"{path} ({', '.join(users[path]) if path in users else 'no model depends on it now'})"
            for path in changed
        )
        raise ValueError(f"Review these models against the changed Solidity files: {detail}")
    groups = {g: sorted(path for path in current if g in users[path]) for g in MODELS}
    return {"files": current, "groups": groups}
