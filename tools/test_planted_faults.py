"""Unit tests for planted_faults.py, which sits beside this file.

They keep the fault list in step with the source: every fault replaces text that occurs once,
changes it, and names a proof that exists. They run no solver.

Run with `python tools/test_planted_faults.py` or, from the repository root,
`python -m tools.test_planted_faults`.
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import re
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

_SPEC = importlib.util.spec_from_file_location(
    "planted_faults", Path(__file__).with_name("planted_faults.py")
)
pf = importlib.util.module_from_spec(_SPEC)
sys.modules["planted_faults"] = pf  # NamedTuple resolves annotations through sys.modules
_SPEC.loader.exec_module(pf)


class FaultListTest(unittest.TestCase):
    def test_every_fault_replaces_text_that_occurs_once(self) -> None:
        for suite, (_, _, faults) in pf.SUITES.items():
            for name, fault in faults.items():
                with self.subTest(suite=suite, fault=name):
                    text = pf.source_text(pf.ROOT, fault.path)
                    self.assertEqual(text.count(fault.old), 1)
                    self.assertNotEqual(fault.old, fault.new)

    def test_every_fault_names_a_proof_of_its_contract(self) -> None:
        for suite, (contract, path, faults) in pf.SUITES.items():
            text = pf.source_text(pf.ROOT, path)
            self.assertIn(f"contract {contract} ", text)
            proofs = set(re.findall(r"function (check_\w+)\(", text))
            for name, fault in faults.items():
                with self.subTest(suite=suite, fault=name):
                    self.assertIn(fault.check, proofs)

    def test_every_proof_has_a_fault(self) -> None:
        for suite, (_, path, faults) in pf.SUITES.items():
            proofs = set(re.findall(r"function (check_\w+)\(", pf.source_text(pf.ROOT, path)))
            with self.subTest(suite=suite):
                self.assertEqual(proofs, {fault.check for fault in faults.values()})


class VerdictTest(unittest.TestCase):
    def test_a_failed_proof_is_caught(self) -> None:
        self.assertEqual(pf.verdict("[FAIL] check_X() (paths: 3)"), "CAUGHT")

    def test_a_passed_proof_is_missed(self) -> None:
        self.assertEqual(pf.verdict("[PASS] check_X() (paths: 3)"), "MISSED")

    def test_neither_is_broken(self) -> None:
        self.assertEqual(pf.verdict("Error: Compiler run failed"), "BROKEN")
        self.assertEqual(pf.verdict("[TIMEOUT] check_X()"), "BROKEN")


class RunTest(unittest.TestCase):
    def _run(self, output: str, old: str = "a = 1;") -> tuple[str, str, list[str]]:
        """Runs one fault in a scratch root with Halmos replaced; returns the verdict, the
        file afterwards and what Halmos saw in the file."""
        seen: list[str] = []
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            target = root / "T.sol"
            target.write_bytes(b"a = 1;\r\nb = 2;\r\n")

            def halmos(*_args: object, **_kwargs: object) -> mock.Mock:
                seen.append(target.read_text(encoding="utf-8"))
                return mock.Mock(stdout=output, stderr="")

            fault = pf.Fault("T.sol", "check_X", old, "a = 9;")
            with mock.patch.object(pf.subprocess, "run", side_effect=halmos):
                with contextlib.redirect_stdout(io.StringIO()):
                    result = pf.run_fault(root, "C", "name", fault)
            return result, target.read_bytes().decode("utf-8"), seen

    def test_the_fault_is_planted_for_the_run_and_the_file_restored(self) -> None:
        result, after, seen = self._run("[FAIL] check_X()")
        self.assertEqual(result, "CAUGHT")
        self.assertEqual(seen, ["a = 9;\nb = 2;\n"])
        self.assertEqual(after, "a = 1;\r\nb = 2;\r\n")

    def test_text_that_does_not_occur_once_runs_nothing(self) -> None:
        result, after, seen = self._run("[FAIL] check_X()", old="c = 3;")
        self.assertEqual(result, "BROKEN")
        self.assertEqual(seen, [])
        self.assertEqual(after, "a = 1;\r\nb = 2;\r\n")

    def test_the_exit_status_is_zero_only_when_every_fault_is_caught(self) -> None:
        for verdict, status in (("CAUGHT", 0), ("MISSED", 1), ("BROKEN", 1)):
            with self.subTest(verdict=verdict):
                with mock.patch.object(pf, "run_fault", return_value=verdict):
                    with contextlib.redirect_stdout(io.StringIO()):
                        self.assertEqual(pf.main(["editions", "seal-twice"]), status)

    def test_list_prints_the_names(self) -> None:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(pf.main(["token", "--list"]), 0)
        self.assertEqual(out.getvalue().split(), list(pf.TOKEN))


if __name__ == "__main__":
    unittest.main()
