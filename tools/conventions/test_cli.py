"""The command line over the committed examples: validate (DCL-1), canonical (DCL-1), floor
(DCL-5), fact-sheet (DCL-26), control-proof digest (DCL-23) and verify (DCL-24), custody digest
(DCL-19) and check (DCL-21, DCL-22). Exit codes: 0 ok, 1 refused, 2 bad input."""

from __future__ import annotations

import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path
from typing import Any
from unittest import mock

from tools.conventions import cli, eip712, testdata
from tools.conventions.testdata import EXAMPLES


def run(*argv: str) -> tuple[int, str, str]:
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = cli.main(list(argv))
    return code, out.getvalue(), err.getvalue()


def run_bytes(*argv: str) -> tuple[int, bytes]:
    """The exit code and the bytes the command writes to standard output."""
    out = io.BytesIO()
    with contextlib.redirect_stdout(io.TextIOWrapper(out, encoding="utf-8", newline="")) as wrapper:
        code = cli.main(list(argv))
        wrapper.flush()
    return code, out.getvalue()


class CliTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def write(self, name: str, value: Any) -> str:
        path = self.dir / name
        data = value if isinstance(value, bytes) else json.dumps(value).encode("utf-8")
        path.write_bytes(data)
        return str(path)

    def test_validate_every_example(self) -> None:
        for name, schema_name in testdata.EXAMPLE_SCHEMAS.items():
            with self.subTest(name):
                code, out, _ = run("validate", schema_name, str(EXAMPLES / name))
                self.assertEqual(code, 0, out)

    def test_validate_refusals(self) -> None:
        code, out, _ = run("validate", "declarations", self.write("bad.json", {"v": 1}))
        self.assertEqual(code, 1)
        self.assertIn("contentHash", out)
        code, out, _ = run("validate", "--canonical", "declarations", str(EXAMPLES / "declarations.json"))
        self.assertEqual(code, 1)
        self.assertIn("canonical", out)
        canonical = self.write("c.json", testdata.canonical(testdata.example("declarations.json")))
        self.assertEqual(run("validate", "--canonical", "declarations", canonical)[0], 0)

    def test_canonical(self) -> None:
        out = io.BytesIO()
        with contextlib.redirect_stdout(io.TextIOWrapper(out, encoding="utf-8")) as wrapper:
            code = cli.main(["canonical", str(EXAMPLES / "fact-sheet.json")])
            wrapper.flush()
        self.assertEqual(code, 0)
        self.assertEqual(out.getvalue(), testdata.canonical(testdata.example("fact-sheet.json")))

    def test_grade_and_card_commands_are_gone(self) -> None:
        """O1, O2: there is no grade and no promise card; argparse refuses both names (exit 2)."""
        for name in ("grade", "card"):
            with self.subTest(name), self.assertRaises(SystemExit) as caught:
                run(name, str(EXAMPLES / "fact-sheet.json"))
            self.assertEqual(caught.exception.code, 2)

    def test_digests(self) -> None:
        code, out, _ = run("control-proof", "digest", str(EXAMPLES / "control-proof.json"))
        self.assertEqual((code, out.strip()), (0, "0x30131e8926649b07f8edabe55dcc60473c397a998eee6a47a9fdd16c6317b7a7"))
        code, out, _ = run("custody", "digest", str(EXAMPLES / "custody-attestation.json"))
        self.assertEqual((code, out.strip()), (0, "0x6baa5fab8796d1ba91748da78a4a9f20a2a4118c3b1914c7483f703a0b20ee13"))

    def test_floor(self) -> None:
        inp = testdata.still_floor_input()
        decl = inp["contents"].pop(testdata.DECL_FILE)
        self.write("decl.json", decl)
        inp["contents"] = {testdata.DECL_FILE: {"file": "decl.json"}}
        fetched = {}
        for n, (uri, value) in enumerate(inp["observed"]["fetched"].items()):
            if isinstance(value, bytes):  # a stored copy: the bytes, as a file
                self.write(f"copy{n}.bin", value)
                fetched[uri] = {"file": f"copy{n}.bin"}
            else:
                fetched[uri] = {"sha256": value}
        inp["observed"]["fetched"] = fetched
        code, out, _ = run("floor", self.write("floor.json", inp))
        self.assertEqual(code, 0, out)
        self.assertTrue(json.loads(out)["ok"])
        hashes_only = dict(inp, observed=dict(inp["observed"], fetched={u: {"sha256": "0x" + "00" * 32} for u in fetched}))
        code, out, _ = run("floor", self.write("floor3.json", hashes_only))
        self.assertEqual(code, 1)  # stored receipts need the bytes
        self.assertTrue(any("needs the fetched bytes" in r for r in json.loads(out)["refusals"]))

    def test_a_printed_floor_result_serves_the_sheet_of_its_own_item_only(self) -> None:
        """DCL-33: `floor` prints the item hash its input names (`package.itemHash`). `fact-sheet`
        takes the printed result as `floor` for the work of that item, and shows every fact unmet
        for a result that names another item or none."""
        sheet_item = testdata.example("fact-sheet.json")["work"]["itemHash"]
        inp = testdata.still_floor_input()
        inp["contents"] = {k: {"hex": "0x" + v.hex()} for k, v in inp["contents"].items()}
        inp["observed"]["fetched"] = {
            uri: {"hex": "0x" + v.hex()} if isinstance(v, bytes) else {"sha256": v}
            for uri, v in inp["observed"]["fetched"].items()
        }
        expected = {sheet_item: None, "0x" + "b2" * 32: "another item", None: "does not name the item"}
        for item_hash, why in expected.items():
            with self.subTest(item=item_hash):
                package = dict(inp["package"]) if item_hash is None else dict(inp["package"], itemHash=item_hash)
                code, out, _ = run("floor", self.write("floor.json", dict(inp, package=package)))
                self.assertEqual((code, json.loads(out)["itemHash"]), (0, item_hash))
                inputs = dict(testdata.example_sheet_inputs(), floor=json.loads(out))
                code, data = run_bytes("fact-sheet", "--notes", self.write("sheet.json", inputs))
                self.assertEqual(code, 0)
                built = json.loads(data)
                if why is None:
                    self.assertEqual(built["sheet"], testdata.example("fact-sheet.json"))
                    self.assertNotIn("conservationFloor", built["notes"])
                else:
                    self.assertEqual(set(built["sheet"]["conservationFloor"].values()), {"unmet"})
                    self.assertIn(why, built["notes"]["conservationFloor"])

    def test_fact_sheet(self) -> None:
        code, data = run_bytes("fact-sheet", self.write("sheet.json", testdata.example_sheet_inputs()))
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(data), testdata.example("fact-sheet.json"))
        code, data = run_bytes("fact-sheet", "--notes", self.write("sheet.json", testdata.example_sheet_inputs()))
        self.assertEqual(set(json.loads(data)), {"sheet", "notes"})

    def test_fact_sheet_prints_the_canonical_bytes(self) -> None:
        """DCL-1: the sheet the command writes is in RFC 8785 canonical form byte for byte, with
        no newline after it. Saved as written, it passes `validate fact-sheet FILE --canonical`."""
        code, data = run_bytes("fact-sheet", self.write("in.json", testdata.example_sheet_inputs()))
        self.assertEqual(code, 0)
        self.assertEqual(data, testdata.canonical(testdata.example("fact-sheet.json")))
        code, out, _ = run("validate", "fact-sheet", self.write("sheet.json", data), "--canonical")
        self.assertEqual((code, json.loads(out)), (0, {"valid": True, "errors": []}))

    def test_fact_sheet_refuses_a_sheet_over_the_size_bound(self) -> None:
        """DCL-1: each `roles` row adds an entry to the sheet, and nothing else bounds their
        number. `fact-sheet` writes no sheet over 65,536 canonical bytes, in either form: it is
        the document `validate fact-sheet FILE --canonical` would refuse."""
        inputs = testdata.example_sheet_inputs()
        inputs["roles"] = inputs["roles"] + [inputs["roles"][0]] * 800
        path = self.write("big.json", inputs)
        for form in ((), ("--notes",)):
            with self.subTest(form=form):
                code, out, err = run("fact-sheet", *form, path)
                self.assertEqual((code, out), (2, ""))
                self.assertIn("a fact-sheet document is at most 65536 bytes (DCL-1)", err)

    def test_fact_sheet_notes_is_a_wrapper_and_not_a_sheet(self) -> None:
        """`--notes` prints `{sheet, notes}` indented for a person to read. The wrapper is not a
        fact-sheet.v1 document; its `sheet` member is the sheet the plain command writes."""
        path = self.write("in.json", testdata.example_sheet_inputs())
        code, data = run_bytes("fact-sheet", "--notes", path)
        self.assertEqual(code, 0)
        self.assertIn(b'\n  "sheet"', data)
        self.assertEqual(testdata.canonical(json.loads(data)["sheet"]), run_bytes("fact-sheet", path)[1])

    def test_control_proof_verify(self) -> None:
        ctx = {"venue": "https://gallery.example", "chainId": 11155111, "now": 1794787260,
               "challenges": [{"v": 1, "message": testdata.example("control-proof.json")["message"]}],
               "officialTokens": {"0x02617dbdc0b0521124cb4c2a3ef602977e29bd91": "stream"},
               "block": {"number": 1, "timestamp": 1794787250}, "headBlock": 1,
               "ownership": {"ownerOf": testdata.ANVIL_1}, "consolidation": {"isConsolidated": False}}
        with mock.patch.object(eip712, "cast_ecdsa_verifier", return_value=True):
            code, out, _ = run("control-proof", "verify", str(EXAMPLES / "control-proof.json"), "--context", self.write("ctx.json", ctx))
        self.assertEqual((code, json.loads(out)["step"]), (1, "DCL-25"))  # no established consolidation
        ctx["consolidation"]["isConsolidated"] = True
        with mock.patch.object(eip712, "cast_ecdsa_verifier", return_value=True):
            code, out, _ = run("control-proof", "verify", str(EXAMPLES / "control-proof.json"), "--context", self.write("ctx.json", ctx))
        self.assertEqual((code, json.loads(out)["accepted"]), (0, True))
        ctx["venue"] = "https://other.example"
        code, out, _ = run("control-proof", "verify", str(EXAMPLES / "control-proof.json"), "--context", self.write("ctx.json", ctx))
        self.assertEqual((code, json.loads(out)["step"]), (1, "DCL-24.2"))

    def test_custody_check(self) -> None:
        work = {"chainId": 11155111, "contract": "0x02617dbdc0b0521124cb4c2a3ef602977e29bd91", "tokenId": "42"}
        spec = {"work": work, "declarations": str(EXAMPLES / "declarations.json"), "now": 1794787200,
                "attestations": [{"document": str(EXAMPLES / "custody-attestation.json"), "recordedAt": 1794700900,
                                  "posterRole": "OWNER", "poster": testdata.ANVIL_1, "signatureValid": True}]}  # fmt: skip
        code, out, _ = run("custody", "check", self.write("custody.json", spec))
        self.assertEqual(code, 0)
        self.assertTrue(json.loads(out)["entries"][0]["recognized"])
        other = dict(spec, work=dict(work, tokenId="43"))  # DCL-20: an attestation about another work
        code, out, _ = run("custody", "check", self.write("custody2.json", other))
        self.assertEqual(code, 0)
        result = json.loads(out)
        self.assertEqual(len(result["discarded"]), 1)
        self.assertEqual([e["status"] for e in result["entries"]], ["NONE"])
        code, _, err = run("custody", "check", self.write("custody3.json", {k: v for k, v in spec.items() if k != "work"}))
        self.assertEqual(code, 2)
        self.assertIn("work", err)

    def test_bad_input_exits_2(self) -> None:
        self.assertEqual(run("fact-sheet", str(self.dir / "missing.json"))[0], 2)
        self.assertEqual(run("fact-sheet", self.write("x.json", b"{"))[0], 2)
        self.assertEqual(run("fact-sheet", self.write("y.json", {"reads": {}}))[0], 2)
        self.assertEqual(run("validate", "nope", str(EXAMPLES / "citation.json"))[0], 2)

    def test_non_object_json_input_exits_2(self) -> None:
        """An input file holding JSON that is not an object is bad input: exit 2 with a message,
        not a traceback."""
        for value in ([], 7, "x", None):
            path = self.write("v.json", value)
            for argv in (("floor", path), ("fact-sheet", path), ("custody", "check", path),
                         ("custody", "digest", path), ("control-proof", "digest", path),
                         ("control-proof", "verify", path, "--context", path)):  # fmt: skip
                with self.subTest(value=value, command=argv[0]):
                    code, _, err = run(*argv)
                    self.assertEqual(code, 2)
                    self.assertIn("must hold a JSON object", err)


if __name__ == "__main__":
    unittest.main()
