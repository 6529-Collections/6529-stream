"""Run the proof groups and optionally write the rule index as JSON."""

import argparse
import json
import os
import re
import subprocess
from pathlib import Path

import cvc5
import z3

from tools import check_rules as rules
from .accounting import prove_editions, prove_escrow, prove_ledger
from .proof import Proofs
from .royalties import prove_royalties
from .source import MANIFEST, ROOT, compile_sources, source_files, verify_sources
from .splits import prove_splits
from .windows import prove_windows
from .works import prove_works


# Counts make removing or skipping a proof a deliberate change. The IDs name
# related rules. The statement gives the scope of the result for those rules.
GROUPS = {
    "works": (
        prove_works, 8, "AUC-5 AUC-8 AUC-9 INV-CORE-1 INV-CORE-2 INV-CORE-3",
        "Model of IDs, live content and outcomes, assuming the indicated writer and owner updates.",
    ),
    "editions": (
        prove_editions, 7, "ED-6 ED-8 ED-25 INV-CORE-8 INV-CORE-10",
        "Compiled supply guards and a model of mint, transfer, burn and seal accounting.",
    ),
    "royalties": (
        prove_royalties, 9, "AUC-7 PROP-STR-1",
        "Model of mul512 and mulDiv for every uint256 price and rate from 0 to 100000.",
    ),
    "splits": (
        prove_splits, 6, "ECO-13 PROP-ECO-1 PROP-ECO-2 INV-ECO-5",
        "Compiled entitlement expression and sums over 1 to 64 payees with canonical shares.",
    ),
    "ledger": (
        prove_ledger, 7,
        "ECO-13 ECO-14 INV-ECO-1 INV-ECO-2 INV-ECO-12 PROP-ECO-3 PROP-ECO-7",
        "Accounting model for fixed shares, exact movements and representable cumulative receipts.",
    ),
    "windows": (
        prove_windows, 10, "ECO-45 INV-ECO-6",
        "Compiled credit roll and modeled writes with ordered uint48 times and variable periods.",
    ),
    "escrow": (
        prove_escrow, 7, "ECO-27 ECO-40 INV-ECO-6 INV-ECO-13 PROP-ECO-5",
        "Accounting model for a single asset, exact movements and distinct recovery destinations.",
    ),
}

# The specification also cites some Halmos checks directly. Record those along
# with these additional links. Only the separate Halmos run can report a pass.
LINKS = {
    "check_BurnAndReuse": "AUC-5 AUC-8 AUC-9 INV-CORE-1 INV-CORE-2 INV-CORE-3",
    "check_BurnKeepsTheMintCount": "ED-6 ED-8 INV-CORE-8 INV-CORE-10",
    "check_DepositFromAnyCredit": "ECO-45 INV-ECO-6",
    "check_ExpiryFromAnyCredit": "ECO-45 INV-ECO-6",
}


def rule_index():
    index = {}
    checks = set()
    for path in (ROOT / "test/symbolic").glob("*.sol"):
        checks.update(re.findall(r"\bfunction (check_\w+)\(", path.read_text("utf-8")))
    catalogue = (ROOT / rules.INVARIANTS).read_text("utf-8")
    rows = rules.parse_rows(catalogue, rules.INVARIANTS, rules.INV_ROW)
    rows += rules.parse_rows(catalogue, rules.INVARIANTS, rules.PROP_ROW)
    for page in sorted((ROOT / rules.SPEC_DIR).glob("*.md")):
        rows += rules.parse_rows(page.read_text("utf-8"), page.relative_to(ROOT).as_posix(),
                                 rules.RULE_ROW)
    for row in rows:
        names = set(re.findall(r"\bcheck_\w+", " ".join(row.cells)))
        index[row.rule] = {"source": f"{row.page}:{row.line}", "groups": [],
                           "halmos_declared": sorted(checks & names)}
    for rule, line in rules.parse_stated(catalogue):
        index.setdefault(rule, {"source": f"{rules.INVARIANTS}:{line}", "groups": [],
                                "halmos_declared": []})
    for label, (_, _, related, _) in GROUPS.items():
        for rule in related.split():
            if rule not in index:
                raise ValueError(f"Group {label} cites unknown rule {rule}")
            index[rule]["groups"].append(label)
    for name, related in LINKS.items():
        if name not in checks:
            raise ValueError(f"Missing Halmos check {name}")
        for rule in related.split():
            if rule not in index:
                raise ValueError(f"Halmos check {name} cites unknown rule {rule}")
            names = index[rule]["halmos_declared"]
            if name not in names:
                names.append(name)
    return index


def run(queries):
    trees = compile_sources()
    sources = verify_sources(trees)
    index = rule_index()
    results = {}
    if not GROUPS:
        raise ValueError("No proof groups")
    for group, (method, count, _, scope) in GROUPS.items():
        proofs = Proofs()
        method(proofs.prove, trees)
        if not proofs.passed or len(proofs.passed) != count:
            raise ValueError(f"{group} ran {len(proofs.passed)} of {count} obligations")
        results[group] = {"scope": scope, "passed": proofs.passed}
        for filename, query in proofs.queries.items():
            queries[f"{group}/{filename}"] = query
        print(f"{group} passed {count} obligations")
    return {"z3": z3.get_full_version(), "cvc5": cvc5.__version__,
            "model_sources": sources, "groups": results, "rules": index}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, help="Write the proof results and rule index")
    parser.add_argument("--queries", type=Path, help="Write each SMT-LIB query for replay")
    parser.add_argument("--record-sources", action="store_true",
                        help="Record the digests of the checkout's source files and prove nothing")
    args = parser.parse_args()
    if args.record_sources and (args.report or args.queries):
        parser.error("--record-sources runs no proofs, so it writes no report and no queries")
    if args.queries and args.queries.exists():
        parser.error("choose a new directory for --queries")
    if args.report and (args.report.is_dir() or holds(args.queries, args.report)):
        parser.error("--report needs a file outside the query directory")
    try:
        if args.record_sources:
            # Written here, so that no shell redirect chooses the encoding.
            digests, _ = source_files(compile_sources())
            text = json.dumps(digests, indent=2) + "\n"
            MANIFEST.write_text(text, encoding="utf-8", newline="\n")
            print(f"Recorded {len(digests)} source digests in {MANIFEST}")
        else:
            write_results(args)
    except (OSError, ValueError, subprocess.SubprocessError, z3.Z3Exception, RuntimeError) as error:
        parser.exit(1, f"Proof run failed: {error}\n")


def holds(directory, path):
    """Say whether `path` is `directory` or lies under it, links followed. Neither needs to exist."""
    if directory is None:
        return False
    directory, path = (Path(os.path.normcase(os.path.realpath(item))) for item in (directory, path))
    return path == directory or directory in path.parents


def write_results(args):
    queries = {}
    report = run(queries)
    if args.queries:
        args.queries.mkdir(parents=True, exist_ok=False)
        for name, query in queries.items():
            path = args.queries / name
            path.parent.mkdir(exist_ok=True)
            path.write_text(query, encoding="utf-8")
    if args.report:
        args.report.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
