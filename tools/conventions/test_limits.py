"""The reference tools one step below, at and one step above their numeric limits: the age and
date of a custody attestation (DCL-21), the clock, block and validity of a control proof and the
width of its token ID (DCL-24, DCL-1), the receipts of a stored file (DCL-4), the size of a
convention document (DCL-1) and the size of a declarations document (DCL-3)."""

import json
import unittest
from argparse import Namespace
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory

from tools.conventions import cli, testdata
from tools.conventions.schema import validate
from tools.conventions.test_control_proof import Fixture, STREAM, VENUE, issue_challenge
from tools.conventions.test_custody import AS_OF, DAY, att, declarations, evaluate_custody
from tools.conventions.test_floor import DECL_FILE, run, with_doc


def pad_declarations(doc: dict, target: int) -> None:
    """Grow a declarations document to `target` canonical bytes, within every field's own limit."""
    for number in range(8, 14):
        first = doc["citations"][0]
        work = dict(first["work"], tokenId=str(number))
        doc["citations"].append(dict(first, work=work, note="a" * 3200))
    size = len(testdata.canonical(doc))
    doc["conservation"]["display"]["instructions"] += "x" * (target - size)


class ConventionLimits(unittest.TestCase):
    def validate_file(self, schema: str, data: bytes, canonical: bool) -> tuple[int, dict]:
        """`validate SCHEMA FILE [--canonical]` over `data`: the exit code and the printed result."""
        with TemporaryDirectory() as folder:
            path = Path(folder) / "document.json"
            path.write_bytes(data)
            args = Namespace(file=path, schema=schema, canonical=canonical)
            with redirect_stdout(StringIO()) as messages:
                status = cli.cmd_validate(args)
        return status, json.loads(messages.getvalue())

    def test_document_size(self) -> None:
        """DCL-1: a convention document is at most 65,536 bytes. `validate` accepts a canonical
        catalogue of 65,535 or 65,536 bytes and refuses one of 65,537 with a message that names
        the size, the bound and the rule."""
        entries = [dict(catalogueNumber=str(i), title="T", date="2026", note="a" * 4000)
                   for i in range(17)]
        doc = dict(v=1, artistId="1", updatedAt=1, entries=entries)
        for size in (65535, 65536, 65537):
            entries[-1]["note"] = ""
            gap = size - len(testdata.canonical(doc))
            self.assertTrue(0 < gap <= 4096)
            entries[-1]["note"] = "c" * gap
            data = testdata.canonical(doc)
            self.assertEqual(len(data), size)
            indented = json.dumps(doc, indent=2).encode("utf-8")
            self.assertGreater(len(indented), 65536)
            for canonical, written in ((True, data), (False, data), (False, indented)):
                with self.subTest(size=size, canonical=canonical, indented=written is indented):
                    status, result = self.validate_file("catalogue", written, canonical)
                    if size <= 65536:
                        self.assertEqual((status, result), (0, {"valid": True, "errors": []}))
                    else:
                        self.assertEqual(status, 1)
                        self.assertEqual(result["errors"], [
                            "/: 65537 bytes in canonical form; a catalogue document is at most "
                            "65536 bytes (DCL-1)"])  # fmt: skip

    def test_declarations_document_size(self) -> None:
        """DCL-3: a declarations document is at most 24,575 bytes, the tighter bound. `validate`
        accepts 24,575 canonical bytes and refuses 24,576."""
        for size in (24574, 24575, 24576):
            doc = testdata.example("declarations.json")
            pad_declarations(doc, size)
            data = testdata.canonical(doc)
            self.assertEqual(len(data), size)
            status, result = self.validate_file("declarations", data, True)
            with self.subTest(size=size):
                if size <= 24575:
                    self.assertEqual((status, result), (0, {"valid": True, "errors": []}))
                else:
                    self.assertEqual(status, 1)
                    self.assertEqual(result["errors"], [
                        "/: 24576 bytes in canonical form; a declarations document is at most "
                        "24575 bytes (DCL-3)"])  # fmt: skip

    def test_custody(self) -> None:
        for i in (-1, 0, 1):
            entry = evaluate_custody(None, [att()], AS_OF + 365 * DAY + i)["entries"][0]
            self.assertEqual(entry["stale"], i > 0)
            signed = att(message={"asOf": AS_OF + 3600 + i}, recordedAt=AS_OF)
            result = evaluate_custody(declarations(), [signed], AS_OF)
            self.assertEqual(len(result["discarded"]), int(i > 0))

    def test_clock_and_block(self) -> None:
        m = Fixture().doc["message"]
        for i in (-1, 0, 1):
            self.assertEqual(Fixture().verify(now=m["issuedAt"] - 60 + i).accepted, i >= 0)
            self.assertEqual(Fixture().verify(now=m["expiresAt"] + i).accepted, i <= 0)
            self.assertEqual(Fixture().verify(head_block=100 + 64 + i).accepted, i <= 0)
            block = {"number": 100, "timestamp": m["issuedAt"] + i}
            self.assertEqual(Fixture().verify(block=block).accepted, i >= 0)

    def test_challenge_validity_and_id(self) -> None:
        for i in (-1, 0, 1):
            kwargs = dict(venue=VENUE, chain_id=1, token=STREAM, token_id=42,
                          holder=testdata.ANVIL_1, signer=testdata.ANVIL_0, now=0)
            if i > 0:
                with self.assertRaises(ValueError):
                    issue_challenge(**kwargs, validity_seconds=600 + i)
            else:
                out = issue_challenge(**kwargs, validity_seconds=600 + i)
                self.assertEqual(out["message"]["expiresAt"], 600 + i)
            doc = Fixture().doc
            doc["message"]["tokenId"] = str(2**256 - 1 + i)
            errors = validate(doc, "control-proof")
            self.assertEqual(bool(errors), i > 0, errors)

    def test_distinct_receipts(self) -> None:
        def adjust(doc: dict) -> None:
            entries = doc["conservation"]["storage"]["files"][0]["receipts"]
            if count == 1:
                entries.pop()
            if count == 3:
                entries.append(dict(entries[0], provider="third bundler"))
            self.assertEqual(len(entries), count)

        for count in (1, 2, 3):
            result = run(with_doc(testdata.still_floor_input(), adjust))
            self.assertEqual(result["ok"], count >= 2, result["refusals"])
            self.assertEqual("fewer than two receipts" in str(result["refusals"]), count < 2)

    def test_declaration_size(self) -> None:
        base = testdata.still_floor_input()
        def pad(doc: dict) -> None:
            pad_declarations(doc, target)

        for target in (24574, 24575, 24576):
            inp = with_doc(base, pad)
            self.assertEqual(len(inp["contents"][DECL_FILE]), target)
            result = run(inp)
            self.assertEqual(result["ok"], target <= 24575, str(result["refusals"])[:250])
            self.assertEqual("longer than 24575" in str(result["refusals"]), target > 24575)
