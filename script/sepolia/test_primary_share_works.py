"""Check the Sepolia share fixtures without compiling or contacting a chain."""

import hashlib
import json
import pathlib
import unittest


WORKS = pathlib.Path(__file__).parent / "works"
HISTORICAL_SHA256 = {
    "r13-stream.json": "a4bc2430117afa9bbb567d03d9605dfeb549f66639a699fe34f51dbd2aca2b28",
    "r13-independent.json": "3fdb1eb92e3e15f94d6f9b726d87e3e97d4d7c3973d284d4aef24014bfd6c310",
}


class PrimaryShareWorksTest(unittest.TestCase):
    def test_historical_fixtures_remain_byte_identical_and_untagged(self):
        for name, expected in HISTORICAL_SHA256.items():
            with self.subTest(name=name):
                raw = (WORKS / name).read_bytes()
                self.assertEqual(hashlib.sha256(raw).hexdigest(), expected)
                self.assertTrue(all("primaryNetworkShare" not in work for work in json.loads(raw)["works"]))

    def test_new_fixtures_have_distinct_media_and_intended_signed_shares(self):
        for name, expected in (
            ("r14-stream.json", [None, 25_000, 70_000, 100_000]),
            ("r14-independent.json", [None, 10_000, 70_000, 100_000]),
        ):
            with self.subTest(name=name):
                works = json.loads((WORKS / name).read_text(encoding="utf-8"))["works"]
                self.assertEqual([work.get("primaryNetworkShare") for work in works], expected)
                self.assertTrue(all(work["edition"] for work in works))
                media = [work["media"] for work in works]
                self.assertEqual(len(media), len(set(media)))
                self.assertTrue(all((WORKS.parent.parent.parent / path).is_file() for path in media))


if __name__ == "__main__":
    unittest.main()
