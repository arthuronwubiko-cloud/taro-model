#!/usr/bin/env python3
"""Audit lotm_vertical_slice asset footprint by category and top-N largest files (U12 / §4.21)."""

from __future__ import annotations

import argparse
import os
from collections import defaultdict


def main() -> int:
    parser = argparse.ArgumentParser(description="Report Godot project asset footprint by extension and top largest files.")
    parser.add_argument("--top", type=int, default=20, help="Number of largest files to list")
    args = parser.parse_args()

    project_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    by_ext: dict[str, int] = defaultdict(int)
    counts: dict[str, int] = defaultdict(int)
    files: list[tuple[int, str]] = []
    total_bytes = 0

    for root, dirs, filenames in os.walk(project_dir):
        dirs[:] = [d for d in dirs if d not in {".godot", "tests", "tools", "docs", "builds"}]
        for fn in filenames:
            if fn.endswith(".uid") or fn.endswith(".import"):
                continue
            full = os.path.join(root, fn)
            sz = os.path.getsize(full)
            ext = os.path.splitext(fn)[1].lower() or "(no-ext)"
            by_ext[ext] += sz
            counts[ext] += 1
            total_bytes += sz
            files.append((sz, os.path.relpath(full, project_dir)))

    print(f"=== Asset Footprint Audit (total={total_bytes / (1024 * 1024):.1f} MiB across {len(files)} runtime files) ===")
    for ext, b in sorted(by_ext.items(), key=lambda kv: kv[1], reverse=True)[:12]:
        print(f"  {ext:10s} {counts[ext]:5d} files  {b / (1024 * 1024):7.2f} MiB")
    print(f"\nTop {args.top} largest runtime files:")
    for sz, rel in sorted(files, reverse=True)[:args.top]:
        print(f"  {sz / (1024 * 1024):6.2f} MiB  {rel}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
