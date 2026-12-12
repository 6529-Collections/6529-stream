"""Negative controls for the prover and the links to the contracts."""

import copy
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import z3

from tools.formal.__main__ import GROUPS, main, rule_index, run
from tools.formal.proof import Proofs
from tools.formal.source import (
    ESCROW, LEDGER, MANIFEST, MATH, ROOT, SPLITS, STREAM, compile_sources, compiler,
    compiler_settings, declarations, fingerprint, frame, read_manifest, verify_sources,
)
from tools.formal.splits import prove_splits, translate


class ProofTests(unittest.TestCase):
    def setUp(self):
        self.x = z3.Int("x")
        self.proofs = Proofs()

    def test_contradiction_cannot_prove_a_claim(self):
        with self.assertRaisesRegex(ValueError, "premises expected sat"):
            self.proofs.prove("empty", [self.x > 0, self.x < 0], self.x == 0)
        self.assertEqual(self.proofs.passed, [])

    def test_false_claim_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "negation expected unsat"):
            self.proofs.prove("false", [self.x > 0], self.x < 0)

    def test_timeout_is_not_a_pass(self):
        with patch("z3.Solver.check", side_effect=[z3.sat, z3.unknown]), \
                patch("z3.Solver.reason_unknown", return_value="timeout"):
            with self.assertRaisesRegex(ValueError, "timeout"):
                self.proofs.prove("slow", [self.x >= 0], self.x + 1 > 0)

    def test_second_solver_must_agree(self):
        for answers in (["unsat"], ["unknown"], [], ["sat", "sat"]):
            with self.subTest(answers=answers), patch("tools.formal.proof.replay", return_value=answers):
                with self.assertRaisesRegex(ValueError, "cvc5 returned"):
                    self.proofs.prove("disagreement", [self.x > 0], self.x > -1)

    def test_duplicate_is_rejected(self):
        self.proofs.prove("once", [self.x > 0], self.x > -1)
        with self.assertRaisesRegex(ValueError, "duplicate"):
            self.proofs.prove("once", [self.x > 0], self.x > -1)

    def test_query_pair_replays(self):
        self.proofs.prove("increment", [self.x >= 0], self.x + 1 > 0)
        self.assertEqual(len(self.proofs.queries), 2)
        for filename, text in self.proofs.queries.items():
            solver = z3.Solver()
            solver.from_string(text)
            self.assertEqual(solver.check(), z3.unsat if "negation" in filename else z3.sat)


class InputTests(unittest.TestCase):
    def test_missing_or_malformed_manifest(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "sources.json"
            for contents in (None, b"{", b"\xff", b"null", b"[]", b'{"works":1}', b'{"works":"bad"}'):
                with self.subTest(contents=contents):
                    if contents is not None:
                        path.write_bytes(contents)
                    with self.assertRaisesRegex(ValueError, "sources.json"):
                        read_manifest(path)

    def test_missing_or_malformed_compiler_settings(self):
        good = ('[profile.default]\nsolc_version = "0.8.37"\nevm_version = "prague"\n'
                'remappings = ["a/=b/"]\n')
        self.assertEqual(compiler_settings(good)["solc_version"], "0.8.37")
        for text, field in [
            ("", "profile.default"), ("profile = 1\n", "profile.default"),
            ("[profile]\ndefault = 1\n", "profile.default"),
            (good.replace('solc_version = "0.8.37"\n', ""), "solc_version"),
            (good.replace('"0.8.37"', "8"), "solc_version"),
            (good.replace('evm_version = "prague"\n', ""), "evm_version"),
            (good.replace('remappings = ["a/=b/"]\n', ""), "remappings"),
            (good.replace('["a/=b/"]', '"a/=b/"'), "remappings"),
            (good.replace('["a/=b/"]', "[1]"), "remappings"),
            ("[profile.default", "not valid TOML"),
        ]:
            with self.subTest(text=text):
                with self.assertRaisesRegex(ValueError, f"foundry.toml.*{field}"):
                    compiler_settings(text)

    def test_cli_keeps_the_report_out_of_the_query_directory(self):
        with tempfile.TemporaryDirectory() as directory:
            queries = Path(directory) / "queries"
            for report in (queries, queries / "report.json", queries / "splits" / "01.smt2",
                           Path(directory) / "QUERIES" / ".." / "queries" / "x.json"):
                with self.subTest(report=report), \
                        patch("sys.argv", ["proofs", "--queries", str(queries), "--report", str(report)]), \
                        patch("tools.formal.__main__.write_results") as write, \
                        patch("sys.stderr", new_callable=io.StringIO) as log:
                    with self.assertRaises(SystemExit) as failure:
                        main()
                    self.assertEqual(failure.exception.code, 2)
                    self.assertIn("outside the query directory", log.getvalue())
                    write.assert_not_called()
            with patch("sys.argv", ["proofs", "--queries", str(queries),
                                    "--report", str(Path(directory) / "queries.json")]), \
                    patch("tools.formal.__main__.write_results") as write:
                main()
                write.assert_called_once()

    def test_cli_follows_links_into_the_query_directory(self):
        with tempfile.TemporaryDirectory() as directory:
            real = Path(directory) / "real"
            real.mkdir()
            link = Path(directory) / "link"
            try:
                link.symlink_to(real, target_is_directory=True)
            except OSError:
                self.skipTest("this system does not allow symbolic links")
            for queries, report in [(link / "queries", real / "queries" / "splits" / "01.smt2"),
                                    (real / "queries", link / "queries" / "report.json")]:
                with self.subTest(queries=queries), \
                        patch("sys.argv", ["proofs", "--queries", str(queries), "--report", str(report)]), \
                        patch("tools.formal.__main__.write_results") as write, \
                        patch("sys.stderr", new_callable=io.StringIO) as log:
                    with self.assertRaises(SystemExit) as failure:
                        main()
                    self.assertEqual(failure.exception.code, 2)
                    self.assertIn("outside the query directory", log.getvalue())
                    write.assert_not_called()

    def test_cli_reports_failures_without_tracebacks(self):
        for error in (FileNotFoundError("run forge build"), ValueError("model changed"),
                      OSError("cannot write report")):
            with self.subTest(error=error), patch("sys.argv", ["proofs"]), \
                    patch("tools.formal.__main__.write_results", side_effect=error), \
                    patch("sys.stderr", new_callable=io.StringIO) as log:
                with self.assertRaises(SystemExit) as failure:
                    main()
                self.assertEqual(failure.exception.code, 1)
                self.assertIn(str(error), log.getvalue())
                self.assertNotIn("Traceback", log.getvalue())


class CompilerTests(unittest.TestCase):
    def test_install_locations(self):
        for system, root in [("linux", ".svm"), ("linux", ".local/share/svm"),
                             ("linux", "custom/svm"), ("win32", "AppData/svm"),
                             ("darwin", "Library/Application Support/svm")]:
            with self.subTest(root=root), tempfile.TemporaryDirectory() as directory:
                home = Path(directory)
                env = {"APPDATA": str(home / "AppData"), "XDG_DATA_HOME": str(home / "custom")}
                path = home / root / "1.2.3/solc-1.2.3"
                path.parent.mkdir(parents=True)
                path.touch()
                with patch("sys.platform", system), patch("pathlib.Path.home", return_value=home), \
                        patch.dict("os.environ", env):
                    self.assertEqual(compiler("1.2.3"), path)
                    with self.assertRaisesRegex(FileNotFoundError, "forge build.*2.3.4"):
                        compiler("2.3.4")


class SourceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.trees = compile_sources()

    def test_new_function_in_a_model_file_stops_run(self):
        # No model names this function, and no proof changes. Only the file digest sees it.
        read = Path.read_bytes

        def edited(path):
            added = b"function reopen(uint256 tokenId) external {}\n" if path == ROOT / STREAM else b""
            return read(path) + added

        with patch("pathlib.Path.read_bytes", edited):
            with self.assertRaisesRegex(ValueError, r"Review these models.*StreamBase\.sol \(works"):
                verify_sources(self.trees)
        self.assertEqual(fingerprint(b"a\r\nb\n"), fingerprint(b"a\nb\n"))
        self.assertNotEqual(fingerprint(b"a\nb\n"), fingerprint(b"a\nb\n\n"))

    def test_frame_follows_inheritance_and_imports(self):
        works = frame(self.trees, "works")
        # The token contracts that inherit StreamBase, and the base that keeps the owners.
        for path in (STREAM, "src/core/Stream6529.sol", "src/independent/IndependentStream6529.sol",
                     "lib/openzeppelin-contracts/contracts/token/ERC721/ERC721.sol"):
            self.assertIn(path, works)
        self.assertFalse({LEDGER, ESCROW} & works)
        self.assertLessEqual({LEDGER, SPLITS, MATH}, frame(self.trees, "ledger"))
        self.assertIn("src/core/StreamDirectory6529.sol", frame(self.trees, "escrow"))

    def test_file_entering_or_leaving_the_frame_stops_run(self):
        recorded = verify_sources(self.trees)["files"]
        dropped = {path: value for path, value in recorded.items() if path != STREAM}
        stale = dict(recorded, **{"src/Removed.sol": "0" * 64})
        for manifest, detail in ((dropped, r"StreamBase\.sol \(works"),
                                 (stale, r"Removed\.sol \(no model depends on it now\)")):
            with self.subTest(detail=detail):
                with patch("tools.formal.source.read_manifest", return_value=manifest):
                    with self.assertRaisesRegex(ValueError, detail):
                        verify_sources(self.trees)

    def test_cli_records_the_digests(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "sources.json"
            with patch("sys.argv", ["proofs", "--record-sources"]):
                with patch("tools.formal.__main__.MANIFEST", path):
                    with patch("sys.stdout", new_callable=io.StringIO) as out:
                        main()
            self.assertIn("Recorded", out.getvalue())
            self.assertEqual(read_manifest(path), verify_sources(self.trees)["files"])
            written = path.read_bytes()
            self.assertEqual(written, MANIFEST.read_bytes().replace(b"\r\n", b"\n"))
            self.assertTrue(written.isascii() and written.endswith(b"}\n"))
        for extra in (["--report", "formal.json"], ["--queries", "formal-queries"]):
            argv = ["proofs", "--record-sources", *extra]
            with self.subTest(extra=extra), patch("sys.argv", argv):
                with patch("sys.stderr", new_callable=io.StringIO) as log:
                    with self.assertRaises(SystemExit) as refusal:
                        main()
                self.assertEqual(refusal.exception.code, 2)
                self.assertIn("--record-sources runs no proofs", log.getvalue())

    def test_missing_group_and_skipped_obligations(self):
        with patch.dict(GROUPS, clear=True):
            with self.assertRaisesRegex(ValueError, "No proof groups"):
                run({})
            GROUPS["empty"] = (lambda prove, trees: None, 1, "ECO-13", "empty")
            with self.assertRaisesRegex(ValueError, "ran 0 of 1"):
                run({})

    def test_only_supported_syntax_can_pass(self):
        tree = copy.deepcopy(self.trees[SPLITS])
        function, = declarations(tree, "entitlement")
        expr = function["body"]["statements"][0]["expression"]
        expr["operator"] = "**"
        with self.assertRaisesRegex(ValueError, "Unsupported operator"):
            translate(tree, *z3.Ints("x s"))

    def test_wrong_arithmetic_fails_even_without_digest(self):
        tree = copy.deepcopy(self.trees[SPLITS])
        function, = declarations(tree, "entitlement")
        expr = function["body"]["statements"][0]["expression"]
        # Drop the remainder term in a private copy of the syntax tree.
        function["body"]["statements"][0]["expression"] = expr["leftExpression"]
        with self.assertRaisesRegex(ValueError, "exact floor negation expected unsat, got sat"):
            prove_splits(Proofs().prove, {SPLITS: tree})

    def test_unknown_rule_names_the_group(self):
        with patch.dict(GROUPS, {"example": (None, 1, "MISSING", "example")}):
            with self.assertRaisesRegex(ValueError, "example cites unknown rule MISSING"):
                rule_index()

    def test_related_rules(self):
        index = rule_index()
        self.assertIn("splits", index["PROP-ECO-2"]["groups"])
        self.assertIn("check_BurnAndReuse", index["AUC-5"]["halmos_declared"])
        # A stated invariant without a table row still appears. No current
        # proof here covers the two auction statements in the catalogue.
        for rule in ("INV-AUC-7", "INV-AUC-13"):
            self.assertEqual(index[rule]["groups"], [])


if __name__ == "__main__":
    unittest.main()
