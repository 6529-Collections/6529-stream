#!/usr/bin/env python3
"""Check the schema hashes the documentation states against the schemas' `$id` values.

A convention document names its schema by `keccak256` of the schema's `$id` (DCL-1), and the
pages quote those hashes. A schema whose `$id` is renamed leaves every quoted hash stale, and
nothing else fails. This checker recomputes them.

Rules, for every Markdown file under docs/ (docs/adr/ excluded: decision records are history
and are not rewritten), plus README.md:
  1. every schema file under docs/spec/schemas/ (`*.schema.json`) is a JSON object with a
     non-empty string `$id`, and no two schemas share one;
  2. a 32-byte hex value in a code span that follows a link to a schema file, with nothing
     between them but a colon and spaces,

         [`citation.v1`](schemas/citation.v1.schema.json): `0x4630…`

     is the keccak-256 of the UTF-8 bytes of that schema's `$id`. The link must name a schema
     file that exists.

A hash stated away from a link to its schema is not checked: state it right after the link.

Run from anywhere:

  python tools/check_schema_hashes.py            # check
  python tools/check_schema_hashes.py --list     # also print each schema's `$id` and hash

Exits 0 when every stated hash matches, 1 otherwise. Standard library only. Keccak-256 comes
from tools/content/keccak.py.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import re
import sys
from pathlib import Path

SCHEMA_DIR = "docs/spec/schemas"
EXCLUDED = ("docs/adr/",)

# An inline link to a schema file, then a colon, then a 32-byte hex value in a code span.
STATED = re.compile(
    r"\]\(\s*<?(?P<target>[^()<>\s]*\.schema\.json)(?:#[^()<>\s]*)?>?\s*\)"
    r"[ \t]*:[ \t]*`(?P<hash>0x[0-9a-fA-F]{64})`"
)


def _load_keccak(root: Path):
    path = root / "tools" / "content" / "keccak.py"
    spec = importlib.util.spec_from_file_location("_schema_hashes_keccak", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.keccak256


def find_root(start: Path) -> Path:
    for candidate in (start, *start.parents):
        if (candidate / "foundry.toml").is_file():
            return candidate
    raise SystemExit(f"error: no foundry.toml above {start}")


def schema_hashes(root: Path) -> tuple[dict[str, tuple[str, str]], list[str]]:
    """Each schema file's `($id, keccak256($id))`, keyed by its path from the root, and the
    problems found reading them (rule 1)."""
    keccak256 = _load_keccak(root)
    hashes: dict[str, tuple[str, str]] = {}
    problems: list[str] = []
    seen: dict[str, str] = {}
    for path in sorted((root / SCHEMA_DIR).glob("*.schema.json")):
        rel = path.relative_to(root).as_posix()
        try:
            doc = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as error:
            problems.append(f"{rel}: not readable as JSON ({error})")
            continue
        schema_id = doc.get("$id") if isinstance(doc, dict) else None
        if not isinstance(schema_id, str) or not schema_id:
            problems.append(f"{rel}: no string `$id`")
            continue
        if schema_id in seen:
            problems.append(f"{rel}: `$id` {schema_id} is also the `$id` of {seen[schema_id]}")
        seen.setdefault(schema_id, rel)
        hashes[rel] = (schema_id, "0x" + keccak256(schema_id.encode("utf-8")).hex())
    return hashes, problems


def pages(root: Path) -> list[Path]:
    found = sorted((root / "docs").rglob("*.md"))
    readme = root / "README.md"
    if readme.is_file():
        found.append(readme)
    return [
        p for p in found if not p.relative_to(root).as_posix().startswith(EXCLUDED)
    ]


def check_page(root: Path, page: Path, hashes: dict[str, tuple[str, str]]) -> tuple[int, list[str]]:
    """The number of hashes the page states (rule 2) and the problems among them."""
    rel = page.relative_to(root).as_posix()
    text = page.read_text(encoding="utf-8")
    problems: list[str] = []
    count = 0
    for match in STATED.finditer(text):
        count += 1
        line = text.count("\n", 0, match.start()) + 1
        target = (page.parent / match["target"]).resolve()
        try:
            key = target.relative_to(root.resolve()).as_posix()
        except ValueError:
            key = match["target"]
        if key not in hashes:
            problems.append(f"{rel}:{line}: {match['target']} is not a schema file with an `$id`")
            continue
        schema_id, expected = hashes[key]
        stated = match["hash"].lower()
        if stated != expected:
            problems.append(
                f"{rel}:{line}: states {stated} for {key}; "
                f"keccak256 of its `$id` ({schema_id}) is {expected}"
            )
    return count, problems


def run(root: Path, show: bool = False) -> int:
    # A tree without its schemas or its pages is not a tree with nothing to check.
    missing = [rel for rel in (SCHEMA_DIR, "docs") if not (root / rel).is_dir()]
    if missing:
        for rel in missing:
            print(f"error: {rel}/ is not a directory under {root}", file=sys.stderr)
        print(f"schema hashes: {len(missing)} problem(s)", file=sys.stderr)
        return 1
    hashes, problems = schema_hashes(root)
    if show:
        for rel, (schema_id, digest) in hashes.items():
            print(f"{digest}  {schema_id}  ({rel})")
    stated = 0
    for page in pages(root):
        count, found = check_page(root, page, hashes)
        stated += count
        problems += found
    for problem in problems:
        print(f"error: {problem}", file=sys.stderr)
    if problems:
        print(f"schema hashes: {len(problems)} problem(s)", file=sys.stderr)
        return 1
    print(f"schema hashes: {stated} stated hash(es) match the `$id` of {len(hashes)} schema(s)")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--root", type=Path, help="repository root (default: found from here)")
    parser.add_argument("--list", action="store_true", help="print each schema's $id and hash")
    args = parser.parse_args(argv)
    root = args.root or find_root(Path(__file__).resolve().parent)
    return run(root, args.list)


if __name__ == "__main__":
    sys.exit(main())
