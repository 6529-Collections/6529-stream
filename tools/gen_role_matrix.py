#!/usr/bin/env python3
"""Generate the role and permission matrix, docs/audit/roles.md, from the genesis configuration.

The matrix lists every restricted function of every governed contract in
`config/genesis.core.example.json` (the plain-core stack, ADR 0010): its selector, the AccessManager role it maps to, the role's delay
class and delay, and who can cancel it while it waits. It also lists the single network
authority, the brake, the roles and their holders, the genesis-only bindings, the deferred functions, the genesis wiring calls
and the AccessManager's own administrative functions.

Before rendering it checks what it can check from the configuration alone: every selector is
the keccak-256 of its signature, every role named exists, every delay equals its role's
execution delay, and every note this script adds still names a configured function. The
deeper checks (compiled selectors, every `restricted` function in src/ mapped) are
`tools/check_genesis.py`'s.

Usage, from anywhere:
  python tools/gen_role_matrix.py            rewrite docs/audit/roles.md
  python tools/gen_role_matrix.py --check    fail if docs/audit/roles.md is not current (CI)
  python tools/gen_role_matrix.py --stdout   print the matrix

Standard library only. Keccak-256 comes from tools/content/keccak.py.
"""

from __future__ import annotations

import argparse
import difflib
import importlib.util
import json
import sys
from pathlib import Path

CONFIG = "config/genesis.core.example.json"
OUTPUT = "docs/audit/roles.md"

# Delay classes, as in src/governance/Roles.sol and tools/check_genesis.py.
CLASS_DELAY = {"immediate": 0, "24h": 86_400, "3d": 259_200, "7d": 604_800}
CLASS_NAME = {
    "immediate": "No delay",
    "24h": "24 hours",
    "3d": "3 days",
    "7d": "7 days",
}

# Notes the matrix adds to configured functions, keyed by (contract, signature); a contract of
# "*" matches every contract. Each key must name at least one configured function, so a
# renamed or removed function fails generation instead of leaving a stale note.
NOTES: dict[tuple[str, str], str] = {
    # The permanent contracts (ADR 0010). Their waiting periods are the network's settings,
    # listed under "Settings of the permanent contracts".
    ("*", "proposeModule(bytes32,address)"):
        "Announces a module; anyone installs it once `moduleDelay()` has passed. An announcement "
        "keeps the time it was given if the setting changes.",
    ("*", "setModuleDelay(uint48)"):
        "The setting has no floor, and zero is allowed. `ModuleDelaySet` logs the old and the "
        "new value.",
    ("*", "addMinter(address)"): "Active once `moduleDelay()` has passed.",
    ("Stream6529", "removeMinter(address)"):
        "The removed minter cannot mint. For a token it holds with no outcome recorded, it can "
        "still record the outcome once or burn the token.",
    ("StreamEditions6529", "removeMinter(address)"):
        "The removed minter creates and seals no edition. It still mints copies of editions it "
        "sealed before its removal, up to the seal. An edition still open then takes no seal and "
        "no copy until the network rebinds it.",
    ("Stream6529", "setRescueDelay(uint48)"):
        "Zero is allowed. The contract reads the setting when a rescue is attempted.",
    ("Stream6529", "rescue(uint256,address)"):
        "Only a token a removed minter still holds with no outcome ever recorded, once "
        "`rescueDelay()` has passed since the removal. The English auction records the outcome "
        "before a work leaves it, so `rescue` cannot move a work it sold.",
    ("StreamEditions6529", "setRebindDelay(uint48)"):
        "Zero is allowed. The contract reads the setting when a rebind is attempted.",
    ("StreamEditions6529", "rebind(uint256,address)"):
        "Only an edition with no seal, once `rebindDelay()` has passed since its minter was "
        "removed. The named minter must be active, and it becomes the edition's minter.",
    ("StreamDirectory6529", "setUnclaimedPeriod(uint48)"):
        "A period under 30 days is refused. The split ledger and the escrow read the setting "
        "when a forfeit or an expiry is attempted, so a change applies to marks and credits "
        "already running.",
    ("StreamDirectory6529", "setRescueDelay(uint48)"):
        "The directory has no such function. Each Independent Stream token checks the caller of "
        "its own `setRescueDelay` against this selector on the directory.",
    ("StreamDirectory6529", "rescue(uint256,address)"):
        "The directory has no such function. Each Independent Stream token checks the caller of "
        "its own `rescue` against this selector on the directory.",
    ("StreamDirectory6529", "setRebindDelay(uint48)"):
        "The directory has no such function. Each Independent Stream Editions token checks the "
        "caller of its own `setRebindDelay` against this selector on the directory.",
    ("StreamDirectory6529", "rebind(uint256,address)"):
        "The directory has no such function. Each Independent Stream Editions token checks the "
        "caller of its own `rebind` against this selector on the directory.",
    ("Stream6529", "createCollection(string,bytes32)"): "No function renames a collection.",
    ("*", "setOwner(address)"): "The marketplace `owner()`.",
    ("*", "setContractURI(string)"): "Contract-level metadata (ERC-7572).",
    # The modules: replaceable; their compiled numbers are theirs.
    ("WorkRules", "relicense(address,uint256,(string,bytes32),(uint8,uint256,bytes32,bytes32,bytes32,(address,uint8)[],(uint256,address,uint32)[],(string,bytes32),uint8,bytes32,(bytes32,address,bytes),(uint32,address,bytes32,bytes)),bytes32,uint64,bytes[])"):
        "Also needs every party's signed consent. `StreamWorkFacts6529` refuses a license that "
        "leaves CC0, and the call reverts once the license power is renounced.",
    ("WorkRules", "setRoyaltyRate(address,uint256,uint24,(uint8,uint256,bytes32,bytes32,bytes32,(address,uint8)[],(uint256,address,uint32)[],(string,bytes32),uint8,bytes32,(bytes32,address,bytes),(uint32,address,bytes32,bytes)),bytes32,uint64,bytes[])"):
        "Also needs every party's signed consent; refused once the rate is locked in the token.",
    ("WorkRules", "repinRenderer(address,uint256,address,bytes32)"):
        "Refused once the lead artist has renounced the repin power. The "
        "renunciation is a lock in `StreamWorkFacts6529`.",
    ("WorkRules", "renounce(address,uint256,uint16,bytes32,uint64,bytes)"):
        "Anyone relays the lead artist's signature. A call that renounces the royalty or "
        "license power also needs this role.",
    ("WorkRules", "setDelivery(address,address)"):
        "Replaces the delivery contract (locators and preferences). No fact of any work changes.",
    ("WorkRules", "addStore(address,bytes32)"):
        "Adds a store in which media can be found complete. A store is never removed, only "
        "retired, and is pinned by its code hash.",
    ("WorkRules", "retireStore(uint256)"): "No file can choose a retired store. Files that chose it keep their record.",
    ("WorkRules", "setFileStore(address,uint256,bytes32,uint256)"):
        "A wallet of the lead artist's account can also call it.",
    ("WorkDelivery", "addLocator(address,uint256,bytes32,(uint8,string))"):
        "Before finalize, a wallet of the lead artist's account can also call it directly.",
    ("WorkDelivery", "markLocatorDead(address,uint256,bytes32,uint256)"):
        "A dead locator is never served, and a file preference that names one is passed over.",
    ("StreamTerms", "lowerFeeShare(address,uint256,address,address,uint32,uint32)"):
        "Lowers the network's share and never raises it. For a new share above zero, the call "
        "deploys the new split vault, then sets that vault as the royalty receiver. At a zero share "
        "the receiver is the seller.",
    ("PackageRegistry", "releaseContent(address,uint256,bytes32,uint256)"):
        "After an upheld dispute, lets a burned token's content mint again, only in an item "
        "whose lead artist the release names.",
    ("PackageRegistry", "setEntropyModule(address,address)"): "Also a genesis wiring call.",
    ("IndependentStreamRegistry", "approveTemplate(address,uint32,uint8)"):
        "Also a genesis wiring call.",
    ("IndependentStreamRegistry", "setAdapter(address,uint8,bool)"):
        "Also a genesis wiring call.",
    ("IndependentStreamRegistry", "setEntropyModule(address)"): "Also a genesis wiring call.",
    ("PackageRegistry", "revokePackage(bytes32,bytes32)"):
        "Also revokes a root before it is registered.",
    ("PackageRegistry", "setVerifier(address,address,bytes32)"):
        "The call retires the verifier it replaces. It refuses the current verifier and any "
        "verifier retired before (`Dependency.InvalidDependency`).",
    ("PackageRegistry", "killSignerApprovals(address)"):
        "Every package the signer approved before the kill stops authorizing mints.",
    ("CurationVerifier", "disableSigner(address)"):
        "Ends the signer's epoch; only `enableSigner` undoes it, under a new epoch.",
    ("CurationVerifier", "enableSigner(address)"): "Starts a new signer epoch.",
    ("Accounts", "freeze(uint256)"):
        "A freeze lasts 14 days (a constant in this module). No wallet acts, and payouts read zero. "
        "A freeze blocks a contest of a replacement, and the network can end a freeze and place "
        "another.",
    ("Accounts", "cancelReplacement(uint256)"): "Withdraws the network's own pending replacement.",
    ("Accounts", "cancelOwnChange(uint256)"):
        "Cancels an account's own pending change; the account can stage a new one.",
    ("Accounts", "stageReplacement(uint256,(address,address,bytes32,bytes32),bytes32,uint64,bytes)"):
        "Needs the new root's acceptance and gives 14 days' notice (a constant in this module). Any "
        "wallet of the account can contest during the notice unless the account is frozen.",
    ("Accounts", "setConsolidationSource(address,address,bytes32)"):
        "`Accounts` checks the source's code hash at every read of it.",
    ("Accounts", "resolveContested(uint256,bool,bytes32)"):
        "Must cite the `DISPUTE_OUTCOME` statement recorded after the contest.",
    ("IndependentStreamRegistry", "setAccountDelisted(uint256,bool,bytes32)"):
        "With `delisted` true, from execution every contract the account listed reads `DELISTED`: "
        "it takes no new works, and its running sales end unsold with refunds. The account lists "
        "no new contract. With `delisted` false, the delisting ends.",
    ("IndependentStreamRegistry", "lowerFeeShare(address,uint32)"): "Lower only.",
    ("IndependentStreamRegistry", "reinstateTemplate(address)"):
        "Moves a revoked template version back to approved.",
    ("StatementLog", "appendCurator((address,uint256,bytes32,bytes32,(uint16,bytes32),string,"
     "bytes32,bytes32))"): "Grant this role with no delay: a relayed `appendSigned` refuses "
     "a delayed signer, and a delayed holder could only schedule this call.",
    ("StatementLog", "appendPlatform((address,uint256,bytes32,bytes32,(uint16,bytes32),string,"
     "bytes32,bytes32))"): "PLATFORM is the only writer of `DISPUTE_OUTCOME`, here or by a relayed "
     "`appendSigned`. Grant this role with no delay, as for `appendCurator`.",
    ("StatementLog", "appendGovernanceManifest((address,uint256,bytes32,bytes32,(uint16,bytes32),"
     "string,bytes32,bytes32))"): "One entry per configuration epoch. Also a genesis wiring call.",
    ("StatementLog", "setArtistResolver(address,address,bytes32)"):
        "The log checks the resolver's code hash again at every artist statement.",
    ("*", "pause()"): "Stops new sales only; running sales, settlement and claims continue.",
    ("EnglishAuction", "pause(uint256,bytes32)"):
        "The dispute pause. Each sale can have one, and it ends by itself after `MAX_PAUSE`, "
        "3 days.",
    ("EnglishAuction", "resume(uint256)"): "Ends the dispute pause at any time while it runs.",
    ("EnglishAuction", "cancel(uint256,bytes32)"):
        "For an upheld dispute, at any time while the dispute pause runs. The call cites the "
        "token's `DISPUTE_OUTCOME` statement, burns the token and credits the standing bid back to "
        "its bidder.",
    ("*", "setTarget(address,bool)"): "Also a genesis wiring call.",
    ("AssetAllowlist", "setOpeningBid(address,uint64,uint256)"):
        "The lowest first bid the English auction accepts in ETH. Also a genesis wiring call.",
    ("EconomicsResolver", "setFeeTerms(bytes32,uint64,address,uint32)"):
        "The fee share applies to new works only. The fee recipient applies to every sale that "
        "settles after the change. The call refuses the zero address and each protocol contract that declares an "
        "interface it cannot be paid through.",
    ("EconomicsResolver", "setRoyaltyRate(bytes32,uint64,uint32)"): "New works only.",
    ("EconomicsResolver", "setDefaultLicense(bytes32,uint64,(string,bytes32))"): "New works only.",
    ("EconomicsResolver", "setMuseum(uint64,address)"):
        "Where 6529 Stream works with no bid go at settlement. The call refuses the zero address and every address "
        "`setFeeTerms` refuses as a fee recipient.",
    ("FeeRecipientVault", "setDestination(uint64,address)"):
        "Where every held and future network fee goes.",
    ("MuseumVault", "setDestination(uint64,address)"):
        "Where every work and every payment the museum vault holds or later receives goes.",
    ("RevenueEscrow", "recover(address,address,address)"): "A split wallet's credit moves "
     "only to a replacement wallet with the identical payee configuration. The network's own "
     "credits need no consent. Any other account's credit moves only to the replacement it named "
     "with `consentToRecovery`.",
    ("DependencyRegistry", "register(bytes32,bytes32,bytes32)"):
        "The file must be complete in the content store. No function rewrites or removes a "
        "registered version.",
    ("DependencyRegistry", "deprecate(bytes32,bytes32)"): "A one-way flag; the version stays readable.",
    ("EntropyModule", "lowerCallbackGasLimit(uint32,uint32)"):
        "Lowers the limit only, never below `MIN_CALLBACK_GAS`, 100,000 gas.",
}

# Notes that replace the configuration's own note for the manager's added functions (the
# `manager` section of the configuration), where the matrix states the rule more precisely.
MANAGER_NOTES: dict[str, str] = {
    "transferNetwork(address)": "Proposes the next network address (zero withdraws); it takes "
    "effect when that address calls `acceptNetwork`, and the old address then holds none of the "
    "network roles.",
    "acceptNetwork()": "Only the pending network can call it. The call completes a handover. The old address then "
    "holds none of the network roles; operational roles and the brake are unchanged until the "
    "new network revokes or replaces them.",
}

# Rewordings of the configuration's notes for the manager's added functions. Unlike
# MANAGER_NOTES these are optional: a configuration without the function is not an error.
MANAGER_REWORDS: dict[str, str] = {
    "setBrake(address)": "Sets the brake, or removes it with zero. None is installed at launch.",
    "brakeOnce(bytes32)": "Only the brake can call it. The call delays one scheduled operation by "
    "7 days, once per operation.",
}

# Notes that replace the configuration's note for an unused role.
UNUSED_NOTES: dict[str, str] = {
    "MINTER": "Each token's own minter list gates minting: the network adds a minter with "
    "`addMinter`, and the minter is active once `moduleDelay()` has passed.",
    "KEEPER": "Every upkeep call is permissionless, and no selector maps to `KEEPER`.",
}

# Notes that replace, or supply, the configuration's note for a genesis wiring call.
WIRING_NOTES: dict[tuple[str, str], str] = {
    ("PackageRegistry", "bindStream(address)"):
        "the one Stream the package registry binds to; the registry refuses a second bind",
    ("AssetAllowlist", "setOpeningBid(address,uint64,uint256)"):
        "the ETH opening bid is 0.05 ETH, so a 1-wei self-bid cannot keep an unsold work from "
        "the museum",
    ("StatementLog", "appendGovernanceManifest((address,uint256,bytes32,bytes32,(uint16,bytes32),"
     "string,bytes32,bytes32))"): "The epoch-0 governance manifest statement",
}

# The AccessManager's own restricted functions (OpenZeppelin 5.7.0, `_getAdminRestrictions`),
# and the target function every managed contract inherits from AccessManaged. "admin" is the
# ADMIN role's execution delay; "target" adds the target's admin delay (the larger applies).
MANAGER_FUNCTIONS: tuple[tuple[str, str, str, str], ...] = (
    ("grantRole(uint64,address,uint32)", "`NETWORK`, for an operational role", "none",
     "No grant delay. Nobody can be granted a network role: the call reverts with "
     "`NetworkRoleNotGrantable`."),
    ("revokeRole(uint64,address)", "`NETWORK`, for an operational role", "none",
     "Takes effect at once."),
    ("renounceRole(uint64,address)", "The holder itself", "none",
     "The second argument must be the caller."),
    ("labelRole(uint64,string)", "`ADMIN`", "admin", ""),
    ("setRoleAdmin(uint64,uint64)", "`ADMIN`", "admin", ""),
    ("setRoleGuardian(uint64,uint64)", "`ADMIN`", "admin", ""),
    ("setGrantDelay(uint64,uint32)", "`ADMIN`", "admin",
     "A reduction of the delay takes effect after a wait as long as the reduction, and never "
     "sooner than `minSetback()`, 5 days."),
    ("setTargetAdminDelay(address,uint32)", "`ADMIN`", "admin",
     "A reduction of the delay takes effect after a wait as long as the reduction, and never "
     "sooner than `minSetback()`, 5 days."),
    ("setTargetFunctionRole(address,bytes4[],uint64)", "`ADMIN`", "target", ""),
    ("setTargetClosed(address,bool)", "`ADMIN`", "target", ""),
    ("updateAuthority(address,address)", "`ADMIN`", "target",
     "Moves one target to another authority. The manager checks nothing about the new "
     "authority, and the target's `setAuthority` reverts with `AccessManagedInvalidAuthority` if "
     "the new authority has no code."),
    ("setAuthority(address)", "`ADMIN`, through the manager's `execute`", "target",
     "A function of each managed contract. It accepts only the manager as caller and reverts "
     "if the new authority has no code."),
)

_KECCAK = None


def keccak256(data: bytes) -> bytes:
    """Keccak-256 from tools/content/keccak.py, loaded by path (no package import needed)."""
    global _KECCAK
    if _KECCAK is None:
        path = Path(__file__).resolve().parent / "content" / "keccak.py"
        spec = importlib.util.spec_from_file_location("stream_keccak", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        _KECCAK = module.keccak256
    return _KECCAK(data)


def selector(signature: str) -> str:
    return "0x" + keccak256(signature.encode("ascii"))[:4].hex()


def format_delay(seconds: int) -> str:
    if seconds == 0:
        return "No delay"
    if seconds % 86_400 == 0 and seconds >= 3 * 86_400:
        return f"{seconds // 86_400} days"
    if seconds % 3_600 == 0:
        return f"{seconds // 3_600} hours"
    return f"{seconds} seconds"


def _split_top_level(params: str) -> list[str]:
    parts, depth, current = [], 0, []
    for c in params:
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        if c == "," and depth == 0:
            parts.append("".join(current))
            current = []
        else:
            current.append(c)
    if current:
        parts.append("".join(current))
    return parts


def short_signature(signature: str, limit: int = 24) -> str:
    """The signature with every top-level tuple longer than `limit` characters shown as (…)."""
    name, _, rest = signature.partition("(")
    params = rest[:-1]
    shown = []
    for param in _split_top_level(params):
        if param.startswith("("):
            close = param.rfind(")")
            tuple_part, suffix = param[: close + 1], param[close + 1 :]
            if len(tuple_part) > limit:
                param = "(…)" + suffix
        shown.append(param)
    return f"{name}({','.join(shown)})"


def cancel_rule(delay: int) -> str:
    if delay == 0:
        return "No: executes at once"
    return "The network or the scheduler, until it executes; the brake can delay it once"


def holder_label(label: str) -> str:
    return label.split(" (", 1)[0]


class ConfigError(Exception):
    pass


def validate(config: dict) -> None:
    """Fail on anything the matrix would render wrongly."""
    roles = {r["name"]: r for r in config["roles"]}
    for role in config["roles"]:
        cls, delay = role["executionClass"], role["executionDelay"]
        if CLASS_DELAY.get(cls) != delay:
            raise ConfigError(f"role {role['name']}: execution class {cls!r} is not {delay} seconds")
        if role.get("grantDelay", 0) != 0:
            raise ConfigError(f"role {role['name']}: grant delays are not used")
    seen: set[tuple[str, str]] = set()
    for contract in config["contracts"]:
        name = contract["name"]
        for group in ("functions", "genesisOnly", "deferred"):
            for entry in contract.get(group) or []:
                sig = entry["signature"]
                if entry["selector"] != selector(sig):
                    raise ConfigError(f"{name}.{sig}: selector {entry['selector']} is not {selector(sig)}")
                seen.add((name, sig))
                if group != "functions":
                    continue
                role = roles.get(entry["role"])
                if role is None:
                    raise ConfigError(f"{name}.{sig}: unknown role {entry['role']!r}")
                if entry["delay"] != role["executionDelay"] or entry["class"] != role["executionClass"]:
                    raise ConfigError(f"{name}.{sig}: class or delay differs from role {entry['role']}")
    for holder in config["holders"]:
        if holder["role"] not in roles:
            raise ConfigError(f"holder {holder['label']!r}: unknown role {holder['role']!r}")
    for entry in (config.get("manager") or {}).get("functions", []):
        sig = entry["signature"]
        if entry["selector"] != selector(sig):
            raise ConfigError(f"manager.{sig}: selector {entry['selector']} is not {selector(sig)}")
        role = roles.get(entry["role"])
        if role is None:
            raise ConfigError(f"manager.{sig}: unknown role {entry['role']!r}")
        if entry["delay"] != role["executionDelay"] or entry["class"] != role["executionClass"]:
            raise ConfigError(f"manager.{sig}: class or delay differs from role {entry['role']}")
    for entry in (config.get("manager") or {}).get("open", []):
        sig = entry["signature"]
        if entry["selector"] != selector(sig):
            raise ConfigError(f"manager.{sig}: selector {entry['selector']} is not {selector(sig)}")
    contracts = {c["name"] for c in config["contracts"]}
    for call in config["wiring"]:
        if call["contract"] not in contracts:
            raise ConfigError(f"wiring call on unknown contract {call['contract']!r}")
    manager = {
        f["signature"]
        for section in ("functions", "open")
        for f in (config.get("manager") or {}).get(section, [])
    }
    for sig in MANAGER_NOTES:
        if config.get("manager") is not None and sig not in manager:
            raise ConfigError(f"manager note for {sig} names no configured manager function")
    for contract, sig in NOTES:
        if contract == "*":
            if not any(s == sig for _, s in seen):
                raise ConfigError(f"note for *.{sig} names no configured function")
        elif (contract, sig) not in seen:
            raise ConfigError(f"note for {contract}.{sig} names no configured function")


def note_for(contract: str, signature: str) -> str:
    return NOTES.get((contract, signature)) or NOTES.get(("*", signature), "")


def render(config: dict) -> str:
    validate(config)
    roles = config["roles"]
    by_name = {r["name"]: r for r in roles}
    admin_delay = by_name["ADMIN"]["executionDelay"]
    holders: dict[str, list[str]] = {}
    for h in config["holders"]:
        label = holder_label(h["label"])
        holders.setdefault(h["role"], [])
        if label not in holders[h["role"]]:
            holders[h["role"]].append(label)
    unused = {u["role"]: u["note"] for u in config.get("unusedRoles", [])}
    mapped = [(c["name"], f) for c in config["contracts"] for f in c.get("functions", [])]
    full_signatures: list[tuple[str, str]] = []

    out: list[str] = []
    w = out.append
    w(f"<!-- Generated by tools/gen_role_matrix.py from {CONFIG}. Do not edit by")
    w("     hand: change the configuration, then run `python tools/gen_role_matrix.py`. -->")
    w("")
    w("# Role and permission matrix")
    w("")
    w("Each restricted function of a governed 6529 Stream contract maps to one AccessManager role.")
    w("The role sets the function's delay and who can cancel a call while it waits. The roles,")
    w("holders and delays come from the example genesis configuration,")
    w(f"[`{CONFIG}`](../../{CONFIG}), in which every")
    w("address is a placeholder.")
    w("")
    w("> The contracts have not been audited ([project status](../../README.md#status)).")
    w("")
    w("## The network and the brake")
    w("")
    w("One address, `network()`, holds every network role: ADMIN (7 days), NETWORK (no delay),")
    w("PARAMETER_SETTER (24 hours), FUNDS_SETTER (3 days) and SUCCESSOR_SETTER (7 days). Nobody")
    w("else can be granted them. Until the installer (`GovernanceConfigurator`) renounces ADMIN")
    w("at genesis, it also answers for every network role, with no delay.")
    w("The [TDH](../glossary.md#tdh) bridge is not built, and the")
    w("network is one 6529 Safe. The network hands over with `transferNetwork` (7 days) and the next")
    w("address's `acceptNetwork`. A brake, if the")
    w("network sets one (none at launch), can delay any scheduled operation once by 7 days.")
    w("")
    w("Acting as ADMIN, the network can remap any selector in the per-contract tables to another")
    w("role with one 7-day action. None of the delays in those tables is guaranteed. The")
    w("manager's own selectors cannot be remapped, so `transferNetwork` and `setBrake` always")
    w("need the network at the 7-day class.")
    w("")
    settings = config.get("settings") or []
    if settings:
        w("## Settings of the permanent contracts")
        w("")
        w("Each waiting period of a permanent contract is a stored setting with a launch")
        w("value. The network changes it at once, and the change emits an event carrying")
        w("the old and the new value. Zero is allowed for each of them except")
        w("`unclaimedPeriod`, which is never under 30 days. Read the getter for the value")
        w("in force.")
        w("")
        w("| Contract | Setting | Launch value |")
        w("| --- | --- | --- |")
        for item in settings:
            w(f"| {item['contract']} | `{item['getter']}` | {format_delay(item['launch'])} |")
        w("")
    w("## How to read the matrix")
    w("")
    w("- The Role column gives the selector's role in the `StreamAccessManager`. The network")
    w("  schedules a call whose role has a delay, waits the delay, then executes it. The")
    w("  [governance specification](../spec/governance.md) states the rules behind each delay class.")
    w("- The Cancel column says who can stop a waiting call. The network, or whoever scheduled")
    w("  an operation, can cancel it before it executes, and the brake can delay it once. A")
    w("  function with no delay executes at once, so there is nothing to cancel.")
    w("- A scheduled operation must execute within 14 days of its ready time")
    w("  (`expiration()`: one week plus the brake's 7 days), or it must be scheduled again. A")
    w("  braked operation cannot run in the first 7 of those days and can run in the last 7.")
    w(f"- An unmapped selector falls back to ADMIN and its delay ({format_delay(admin_delay)}).")
    w("- A long tuple parameter is shown as `(…)`, and [Full signatures](#full-signatures) gives")
    w("  it whole.")
    w("")
    w("## Roles")
    w("")
    w("| Role | ID | Execution delay | Held by | Holders at genesis | Mapped selectors |")
    w("| --- | ---: | --- | --- | --- | ---: |")
    for r in roles:
        count = sum(1 for _, f in mapped if f["role"] == r["name"])
        who = ", ".join(holders.get(r["name"], [])) or "none"
        if r["name"] in unused:
            who += " (unused in v1)"
        held = "`network()` only" if r.get("network") else "operational keys"
        if r.get("network"):
            who = "the network"
        w(f"| `{r['name']}` | {r['id']} | {format_delay(r['executionDelay'])} | "
          f"{held} | {who} | {count} |")
    w("")
    w("Every operational role's admin is NETWORK, so the network grants and revokes those keys at")
    w("once. Once the installer has renounced ADMIN, the network roles answer for `network()` only")
    w("([`Roles.sol`](../../src/governance/Roles.sol),")
    w("[`StreamAccessManager.sol`](../../src/governance/StreamAccessManager.sol)).")
    if unused:
        w("")
        for name, note in unused.items():
            w(f"- `{name}` is unused in v1. {UNUSED_NOTES.get(name, note)}")
    w("")
    w("## Delay classes")
    w("")
    w("| Delay class | Mapped selectors |")
    w("| --- | ---: |")
    for cls in CLASS_DELAY:
        count = sum(1 for _, f in mapped if f["class"] == cls)
        w(f"| {CLASS_NAME[cls]} | {count} |")
    w(f"| **Total** | **{len(mapped)}** |")
    w("")
    w("## Matrix by contract")
    for contract in config["contracts"]:
        functions = contract.get("functions", [])
        w("")
        w(f"### {contract['name']}")
        w("")
        source = contract["artifact"].split(":", 1)[0]
        w(f"Source: [`{source}`](../../{source}).")
        w("")
        if not functions:
            w("No mapped functions.")
            continue
        w("| Function | Selector | Role | Delay | Cancel | Notes |")
        w("| --- | --- | --- | --- | --- | --- |")
        for f in functions:
            short = short_signature(f["signature"])
            if short != f["signature"] and (f["selector"], f["signature"]) not in full_signatures:
                full_signatures.append((f["selector"], f["signature"]))
            w(f"| `{short}` | `{f['selector']}` | `{f['role']}` | "
              f"{format_delay(f['delay'])} | {cancel_rule(f['delay'])} | "
              f"{note_for(contract['name'], f['signature'])} |")
    w("")
    w("## Genesis-only bindings")
    w("")
    bindings = [(c["name"], f) for c in config["contracts"] for f in c.get("genesisOnly") or []]
    if bindings:
        w("Each binding ties one protocol contract to another, once. The configurator executes")
        w("the bindings at genesis as ADMIN with no delay, before it maps any selector, and each")
        w("target refuses a second call. The selectors stay unmapped, so any later call resolves")
        w(f"to ADMIN ({format_delay(admin_delay)}).")
        w("")
        w("| Contract | Function | Selector |")
        w("| --- | --- | --- |")
        for name, f in bindings:
            w(f"| {name} | `{f['signature']}` | `{f['selector']}` |")
    else:
        w("None. The genesis modules and minters of Stream, Editions and Directory are constructor")
        w("arguments (their addresses are predicted before deployment); every later addition waits")
        w("`moduleDelay()`.")
    deferred = [(c["name"], f) for c in config["contracts"] for f in c.get("deferred") or []]
    if deferred:
        w("")
        w("## Deferred")
        w("")
        w("Restricted functions neither mapped nor wired in v1. Until mapped, they resolve to ADMIN.")
        w("")
        w("| Contract | Function | Selector | Note |")
        w("| --- | --- | --- | --- |")
        for name, f in deferred:
            w(f"| {name} | `{f['signature']}` | `{f['selector']}` | {f.get('note', '')} |")
    w("")
    w("## Genesis wiring")
    w("")
    w("`GovernanceConfigurator.configure` executes these calls in order. It then maps the selectors,")
    w("grants the operational roles, proposes the network with `transferNetwork` and renounces")
    w("ADMIN. The network then calls `acceptNetwork`.")
    w("`GovernanceConfig.isGenesisSelector` admits only the eight selectors in the table. It does")
    w("not check their arguments.")
    w("")
    w("| # | Contract | Call | Arguments |")
    w("| ---: | --- | --- | --- |")
    for i, call in enumerate(config["wiring"]):
        args = ", ".join(_format_arg(a) for a in call.get("args", []))
        wiring_note = WIRING_NOTES.get((call["contract"], call["signature"]), call.get("note"))
        if wiring_note:
            args = f"{args} ({wiring_note})" if args else wiring_note
        if not args and call.get("statement"):
            args = f"the epoch-0 `{call['statement']['kind']}` statement about the manager"
        w(f"| {i} | {call['contract']} | `{short_signature(call['signature'])}` | {args} |")
    w("")
    w("## The AccessManager's own functions")
    w("")
    w("The first eleven functions are those of OpenZeppelin 5.7.0's `AccessManager`.")
    w("`setAuthority` is a function of each managed contract, and the last four are the functions")
    w("`StreamAccessManager` adds. Where the caller is")
    w(f"ADMIN, the delay is ADMIN's execution delay ({format_delay(admin_delay)}). For")
    w("`setTargetFunctionRole`, `setTargetClosed`, `updateAuthority` and a managed contract's")
    w("`setAuthority`, the target's admin delay applies if it is longer. Genesis sets no target")
    w("admin delay.")
    w("")
    w("| Function | Selector | Caller | Delay | Cancel | Notes |")
    w("| --- | --- | --- | --- | --- | --- |")
    for sig, caller, kind, note in MANAGER_FUNCTIONS:
        delay = 0 if kind == "none" else admin_delay
        shown = format_delay(delay)
        if kind == "target":
            shown += " (or the target's admin delay)"
        cancel = cancel_rule(delay)
        w(f"| `{sig}` | `{selector(sig)}` | {caller} | {shown} | {cancel} | {note} |")
    for f in (config.get("manager") or {}).get("functions", []):
        note = _sentence(MANAGER_NOTES.get(f["signature"])
                         or MANAGER_REWORDS.get(f["signature"], f.get("note", "")))
        w(f"| `{f['signature']}` | `{f['selector']}` | `{f['role']}` | "
          f"{format_delay(f['delay'])} | {cancel_rule(f['delay'])} | {note} |")
    for f in (config.get("manager") or {}).get("open", []):
        note = _sentence(MANAGER_NOTES.get(f["signature"])
                         or MANAGER_REWORDS.get(f["signature"], f.get("note", "")))
        w(f"| `{f['signature']}` | `{f['selector']}` | No role (checked in the function) | "
          f"{format_delay(0)} | {cancel_rule(0)} | {note} |")
    w("")
    w("`schedule`, `execute` and `cancel` are open to anyone. `schedule` and `execute` check the")
    w("caller's permission for the call they carry. `cancel` checks that its caller scheduled the")
    w("operation, holds ADMIN or holds the guardian role of the function's role.")
    w("")
    w("## Full signatures")
    w("")
    if full_signatures:
        w("| Selector | Signature |")
        w("| --- | --- |")
        for sel, sig in full_signatures:
            w(f"| `{sel}` | `{sig}` |")
    else:
        w("No signature is abbreviated.")
    w("")
    w("## Generation and checks")
    w("")
    w("[`tools/gen_role_matrix.py`](../../tools/gen_role_matrix.py) generates the matrix from the")
    w("configuration. A deployment replaces the placeholder addresses. It is allowed to change")
    w("only the holders, the network address and the brake address. `tools/check_genesis.py`")
    w("checks the configuration against the compiled selectors and every `restricted` function in")
    w("`src/` (CI job Contracts). `python tools/gen_role_matrix.py --check` fails when the")
    w("committed matrix differs from the one the configuration generates (CI job Docs).")
    return "\n".join(out) + "\n"


def _sentence(note: str) -> str:
    """The note with a closing full stop, if it has none."""
    return note if not note or note.endswith(".") else note + "."


def _format_arg(arg: object) -> str:
    if isinstance(arg, bool):
        return "`true`" if arg else "`false`"
    if arg == "0x" + "0" * 40:
        return "`address(0)`"
    if isinstance(arg, str) and arg.startswith("0x"):
        return f"`{arg[:10]}…`" if len(arg) > 42 else f"`{arg}`"
    return str(arg) if not isinstance(arg, str) else arg


def repository_root() -> Path:
    return Path(__file__).resolve().parent.parent


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", type=Path, help="repository root (default: parent of tools/)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help=f"fail if {OUTPUT} is not current")
    mode.add_argument("--stdout", action="store_true", help="print the matrix instead of writing it")
    args = parser.parse_args(argv)

    root = (args.root or repository_root()).resolve()
    # Until integration, the earlier stack's configuration is still committed beside this one.
    config = json.loads((root / CONFIG).read_text(encoding="utf-8"))
    try:
        text = render(config)
    except (ConfigError, KeyError) as error:
        print(f"FAIL {CONFIG}: {error}")
        return 1
    target = root / OUTPUT
    if args.stdout:
        sys.stdout.write(text)
        return 0
    if args.check:
        current = target.read_text(encoding="utf-8").replace("\r\n", "\n") if target.exists() else ""
        if current == text:
            print(f"role matrix: {OUTPUT} is current")
            return 0
        diff = difflib.unified_diff(
            current.splitlines(), text.splitlines(), f"{OUTPUT} (committed)", f"{OUTPUT} (generated)",
            lineterm="", n=1,
        )
        for line in list(diff)[:60]:
            print(line)
        print(f"FAIL {OUTPUT} is not current: run `python tools/gen_role_matrix.py` and commit it")
        return 1
    target.parent.mkdir(parents=True, exist_ok=True)
    with open(target, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    print(f"role matrix: wrote {OUTPUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
