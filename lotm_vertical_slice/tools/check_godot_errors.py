#!/usr/bin/env python3
"""Gate Godot headless import and test logs against fatal script errors and engine ERROR regressions.

Usage:
  python3 -B lotm_vertical_slice/tools/check_godot_errors.py \
    --log import.log --log test.log \
    --baseline lotm_vertical_slice/tests/error_baseline.json \
    --require-summary
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from collections import Counter

FATAL_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("SCRIPT ERROR", re.compile(r"SCRIPT ERROR:")),
    ("SHADER ERROR", re.compile(r"SHADER ERROR:")),
    ("Parse Error", re.compile(r"Parse Error:")),
    ("Failed to load script", re.compile(r"Failed to load script")),
    ("Fatal error", re.compile(r"Fatal error")),
    ("Test [FAIL]", re.compile(r"^\s*\[FAIL\]\s+")),
    ("Test FAIL:", re.compile(r"^FAIL:")),
    ("Non-zero failed summary", re.compile(r"^===\s+\d+\s+passed,\s+([1-9]\d*)\s+failed\s+===$")),
]

PASS_SUMMARY_RE = re.compile(r"^===\s+(\d+)\s+passed,\s+0\s+failed\s+===$")


def parse_logs(log_paths: list[str]) -> tuple[list[str], Counter[str], dict[str, str], int | None]:
    fatal_hits: list[str] = []
    error_counts: Counter[str] = Counter()
    first_locations: dict[str, str] = {}
    passed_summary_count: int | None = None

    for path in log_paths:
        if not os.path.isfile(path):
            fatal_hits.append(f"Missing log file: {path}")
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()

        for idx, raw_line in enumerate(lines):
            line = raw_line.rstrip("\r")
            for label, pat in FATAL_PATTERNS:
                if pat.search(line):
                    fatal_hits.append(f"{path}:{idx + 1} [{label}] {line.strip()}")

            m_sum = PASS_SUMMARY_RE.match(line.strip())
            if m_sum:
                passed_summary_count = int(m_sum.group(1))

            if line.startswith("ERROR:"):
                msg = line.strip()
                error_counts[msg] += 1
                if msg not in first_locations and idx + 1 < len(lines):
                    next_line = lines[idx + 1].strip()
                    if next_line.startswith("at:"):
                        first_locations[msg] = next_line

    return fatal_hits, error_counts, first_locations, passed_summary_count


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Verify Godot logs against fatal errors and engine ERROR baseline.")
    parser.add_argument("--log", action="append", required=True, dest="logs", help="Path to a Godot log file.")
    parser.add_argument("--baseline", default="", help="Path to JSON allowlist baseline.")
    parser.add_argument("--strict", action="store_true", help="Fail if any ERROR: line is present (ignore baseline).")
    parser.add_argument("--require-summary", action="store_true", help="Require '=== N passed, 0 failed ===' with N > 0.")
    args = parser.parse_args(argv)

    fatal_hits, error_counts, first_locations, passed_count = parse_logs(args.logs)

    if args.require_summary:
        if passed_count is None or passed_count <= 0:
            fatal_hits.append("Missing valid passing summary line '=== N passed, 0 failed ===' (N > 0)")

    allowed: dict[str, int] = {}
    max_total = 0
    if not args.strict and args.baseline:
        if not os.path.isfile(args.baseline):
            print(f"ERROR GATE FAILED: baseline file not found: {args.baseline}", file=sys.stderr)
            return 1
        with open(args.baseline, encoding="utf-8") as f:
            baseline_data = json.load(f)
        allowed = {str(k): int(v) for k, v in baseline_data.get("allowed", {}).items()}
        max_total = int(baseline_data.get("max_total", sum(allowed.values())))

    gate_failures: list[str] = list(fatal_hits)
    total_errors = sum(error_counts.values())

    for msg, count in sorted(error_counts.items(), key=lambda kv: (-kv[1], kv[0])):
        loc = f" ({first_locations[msg]})" if msg in first_locations else ""
        if args.strict:
            gate_failures.append(f"Strict mode forbids engine ERROR: {msg} (count={count}){loc}")
        elif msg not in allowed:
            gate_failures.append(f"Unlisted engine ERROR: {msg} (count={count}){loc}")
        elif count > allowed[msg]:
            gate_failures.append(
                f"Engine ERROR regression: {msg} observed={count} > baseline={allowed[msg]}{loc}"
            )

    if not args.strict and args.baseline and total_errors > max_total:
        gate_failures.append(f"Total engine ERROR lines ({total_errors}) exceed baseline max_total ({max_total})")

    print("Godot Log Error Gate Summary:")
    print(f"  Logs checked: {', '.join(args.logs)}")
    if passed_count is not None:
        print(f"  Test summary: {passed_count} passed, 0 failed")
    print(f"  Total engine ERROR lines: {total_errors}" + (f" (baseline max_total={max_total})" if args.baseline and not args.strict else ""))

    if error_counts:
        for msg, count in sorted(error_counts.items(), key=lambda kv: (-kv[1], kv[0])):
            base = allowed.get(msg, 0)
            status = "OK" if (not args.strict and msg in allowed and count <= base) else "FAIL"
            print(f"    [{status}] count={count:4d} (max={base:4d}) {msg}")
            if status == "OK" and count < base:
                print(f"           note: dropped from {base} -> {count}; baseline can be tightened")

    if gate_failures:
        print("\nGODOT ERROR GATE FAILED:", file=sys.stderr)
        for failure in gate_failures:
            print(f"  ✗ {failure}", file=sys.stderr)
        return 1

    print("GODOT ERROR GATE PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
