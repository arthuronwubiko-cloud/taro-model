#!/usr/bin/env python3
"""Unit tests for the Godot engine-ERROR and fatal-log gate (tools/check_godot_errors.py)."""

from __future__ import annotations

import json
import os
import sys
import tempfile
import unittest

TESTS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(TESTS_DIR)
TOOLS_DIR = os.path.join(PROJECT_DIR, "tools")
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import check_godot_errors as gate  # noqa: E402


class CheckGodotErrorsTests(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.baseline_path = os.path.join(self._tmp.name, "baseline.json")
        with open(self.baseline_path, "w", encoding="utf-8") as f:
            json.dump(
                {
                    "max_total": 3,
                    "allowed": {
                        'ERROR: Parameter "m" is null.': 2,
                        'ERROR: Condition "!is_inside_tree()" is true.': 1,
                    },
                },
                f,
            )

    def tearDown(self) -> None:
        self._tmp.cleanup()

    def _write_log(self, name: str, content: str) -> str:
        path = os.path.join(self._tmp.name, name)
        with open(path, "w", encoding="utf-8") as f:
            f.write(content)
        return path

    def test_passes_within_baseline_and_valid_summary(self) -> None:
        log = self._write_log(
            "ok.log",
            'ERROR: Parameter "m" is null.\n'
            'ERROR: Parameter "m" is null.\n'
            "=== 12 passed, 0 failed ===\n",
        )
        rc = gate.main(["--log", log, "--baseline", self.baseline_path, "--require-summary"])
        self.assertEqual(rc, 0)

    def test_fails_on_unlisted_engine_error(self) -> None:
        log = self._write_log(
            "unlisted.log",
            "ERROR: Brand new engine regression.\n=== 12 passed, 0 failed ===\n",
        )
        rc = gate.main(["--log", log, "--baseline", self.baseline_path, "--require-summary"])
        self.assertEqual(rc, 1)

    def test_fails_on_baseline_count_regression(self) -> None:
        log = self._write_log(
            "regression.log",
            'ERROR: Condition "!is_inside_tree()" is true.\n'
            'ERROR: Condition "!is_inside_tree()" is true.\n'
            "=== 12 passed, 0 failed ===\n",
        )
        rc = gate.main(["--log", log, "--baseline", self.baseline_path, "--require-summary"])
        self.assertEqual(rc, 1)

    def test_fails_on_fatal_script_or_shader_error(self) -> None:
        for fatal in [
            "SCRIPT ERROR: Invalid access",
            "SHADER ERROR: Unknown identifier",
            "Parse Error: Unexpected token",
            "Failed to load script res://foo.gd",
            "  [FAIL] suite::test_x (1ms, 0/1 assertions passed)",
        ]:
            log = self._write_log("fatal.log", f"{fatal}\n=== 12 passed, 0 failed ===\n")
            rc = gate.main(["--log", log, "--baseline", self.baseline_path, "--require-summary"])
            self.assertEqual(rc, 1, f"expected gate failure on: {fatal}")

    def test_strict_mode_forbids_allowlisted_errors(self) -> None:
        log = self._write_log(
            "allowlisted.log",
            'ERROR: Parameter "m" is null.\n=== 12 passed, 0 failed ===\n',
        )
        rc = gate.main(["--log", log, "--baseline", self.baseline_path, "--strict"])
        self.assertEqual(rc, 1)

    def test_require_summary_rejects_missing_or_zero_tests(self) -> None:
        empty_log = self._write_log("no_summary.log", "Everything quiet\n")
        self.assertEqual(gate.main(["--log", empty_log, "--require-summary"]), 1)

        zero_log = self._write_log("zero.log", "=== 0 passed, 0 failed ===\n")
        self.assertEqual(gate.main(["--log", zero_log, "--require-summary"]), 1)


if __name__ == "__main__":
    unittest.main()
