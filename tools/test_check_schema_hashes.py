"""Unit tests for check_schema_hashes.py, which sits beside this file.

Run with `python tools/test_check_schema_hashes.py` or, from the repository root,
`python -m tools.test_check_schema_hashes`.
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

_SPEC = importlib.util.spec_from_file_location(
    "check_schema_hashes", Path(__file__).with_name("check_schema_hashes.py")
)
cs = importlib.util.module_from_spec(_SPEC)
sys.modules["check_schema_hashes"] = cs
_SPEC.loader.exec_module(cs)

REPO = Path(__file__).resolve().parents[1]
CITATION_ID = "urn:example:schema:citation:v1"
CATALOGUE_ID = "urn:example:schema:catalogue:v1"


class Tree:
    """A throwaway repository: the real keccak module, schemas and pages as given."""

    def __init__(self, test: unittest.TestCase) -> None:
        tmp = tempfile.TemporaryDirectory()
        test.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / "foundry.toml").write_text("", encoding="utf-8")
        keccak = self.root / "tools" / "content" / "keccak.py"
        keccak.parent.mkdir(parents=True)
        keccak.write_bytes((REPO / "tools" / "content" / "keccak.py").read_bytes())
        (self.root / "docs" / "spec" / "schemas").mkdir(parents=True)
        self.schema("citation.v1", CITATION_ID)
        self.schema("catalogue.v1", CATALOGUE_ID)

    def schema(self, name: str, schema_id: object) -> None:
        doc = {"$schema": "https://json-schema.org/draft/2020-12/schema", "$id": schema_id}
        if schema_id is None:
            del doc["$id"]
        path = self.root / "docs" / "spec" / "schemas" / f"{name}.schema.json"
        path.write_text(json.dumps(doc), encoding="utf-8")

    def page(self, rel: str, text: str) -> None:
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def hash_of(self, schema_id: str) -> str:
        return "0x" + cs._load_keccak(self.root)(schema_id.encode("utf-8")).hex()

    def run(self) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = cs.run(self.root)
        return code, out.getvalue(), err.getvalue()


class SchemaHashesTest(unittest.TestCase):
    def test_keccak_is_ethereums(self) -> None:
        """The hash is Keccak-256 as Solidity computes it, not SHA3-256."""
        tree = Tree(self)
        self.assertEqual(
            tree.hash_of(""), "0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470"
        )

    def test_matching_hashes_pass(self) -> None:
        tree = Tree(self)
        tree.page(
            "docs/spec/statements.md",
            f"| `CITATION` | [`citation.v1`](schemas/citation.v1.schema.json): "
            f"`{tree.hash_of(CITATION_ID)}` |\n"
            f"| `CATALOGUE` | [`catalogue.v1`](schemas/catalogue.v1.schema.json):"
            f"`{tree.hash_of(CATALOGUE_ID).upper().replace('0X', '0x')}` |\n",
        )
        tree.page(
            "docs/integrators/reading.md",
            f"See [the schema](../spec/schemas/citation.v1.schema.json#top): "
            f"`{tree.hash_of(CITATION_ID)}`.\n",
        )
        code, out, err = tree.run()
        self.assertEqual((code, err), (0, ""))
        self.assertIn("3 stated hash(es) match the `$id` of 2 schema(s)", out)

    def test_renamed_id_leaves_a_stale_hash(self) -> None:
        tree = Tree(self)
        stale = tree.hash_of(CITATION_ID)
        tree.page(
            "docs/spec/statements.md",
            f"intro\n\n[`citation.v1`](schemas/citation.v1.schema.json): `{stale}`\n",
        )
        self.assertEqual(tree.run()[0], 0)
        tree.schema("citation.v1", "urn:renamed:schema:citation:v1")
        code, _, err = tree.run()
        self.assertEqual(code, 1)
        self.assertIn("docs/spec/statements.md:3: states " + stale, err)
        self.assertIn("(urn:renamed:schema:citation:v1) is " + tree.hash_of("urn:renamed:schema:citation:v1"), err)

    def test_hash_of_another_schema_fails(self) -> None:
        tree = Tree(self)
        tree.page(
            "docs/spec/statements.md",
            f"[`citation.v1`](schemas/citation.v1.schema.json): `{tree.hash_of(CATALOGUE_ID)}`\n",
        )
        self.assertEqual(tree.run()[0], 1)

    def test_link_to_a_missing_schema_fails(self) -> None:
        tree = Tree(self)
        tree.page(
            "docs/spec/statements.md",
            f"[`gone.v1`](schemas/gone.v1.schema.json): `{tree.hash_of(CITATION_ID)}`\n",
        )
        code, _, err = tree.run()
        self.assertEqual(code, 1)
        self.assertIn("schemas/gone.v1.schema.json is not a schema file with an `$id`", err)

    def test_schema_without_id_and_duplicate_id_fail(self) -> None:
        tree = Tree(self)
        tree.schema("citation.v1", None)
        code, _, err = tree.run()
        self.assertEqual(code, 1)
        self.assertIn("citation.v1.schema.json: no string `$id`", err)
        tree.schema("citation.v1", CATALOGUE_ID)
        code, _, err = tree.run()
        self.assertEqual(code, 1)
        self.assertIn("is also the `$id` of docs/spec/schemas/catalogue.v1.schema.json", err)

    def test_unlinked_hashes_and_decision_records_are_not_read(self) -> None:
        tree = Tree(self)
        wrong = "0x" + "12" * 32
        tree.page("docs/spec/kinds.md", f"| `CITATION` | `{wrong}` | [`citation.v1`](schemas/citation.v1.schema.json) |\n")
        tree.page("docs/adr/0006-old.md", f"[`citation.v1`](../spec/schemas/citation.v1.schema.json): `{wrong}`\n")
        code, out, _ = tree.run()
        self.assertEqual(code, 0)
        self.assertIn("0 stated hash(es)", out)

    def test_missing_schema_directory_fails(self) -> None:
        """A root with the keccak module but no schema directory is refused, not passed."""
        tree = Tree(self)
        for path in (tree.root / "docs" / "spec" / "schemas").iterdir():
            path.unlink()
        (tree.root / "docs" / "spec" / "schemas").rmdir()
        code, out, err = tree.run()
        self.assertEqual((code, out), (1, ""))
        self.assertIn("error: docs/spec/schemas/ is not a directory", err)
        self.assertNotIn("error: docs/ is not", err)

    def test_missing_docs_directory_fails(self) -> None:
        tree = Tree(self)
        for path in (tree.root / "docs" / "spec" / "schemas").iterdir():
            path.unlink()
        (tree.root / "docs" / "spec" / "schemas").rmdir()
        (tree.root / "docs" / "spec").rmdir()
        (tree.root / "docs").rmdir()
        code, out, err = tree.run()
        self.assertEqual((code, out), (1, ""))
        self.assertIn("error: docs/spec/schemas/ is not a directory", err)
        self.assertIn("error: docs/ is not a directory", err)

    def test_readme_is_read(self) -> None:
        tree = Tree(self)
        tree.page("README.md", f"[s](docs/spec/schemas/citation.v1.schema.json): `{'0x' + '12' * 32}`\n")
        self.assertEqual(tree.run()[0], 1)


if __name__ == "__main__":
    unittest.main()
