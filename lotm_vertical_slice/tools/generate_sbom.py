#!/usr/bin/env python3
"""Generate a machine-readable third-party SBOM/attribution JSON from LICENSES.json manifests (§4.24)."""

from __future__ import annotations

import glob
import json
import os
from datetime import datetime, timezone


def main() -> int:
    project_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    tp_root = os.path.join(project_dir, "assets", "third_party")
    manifests = sorted(glob.glob(os.path.join(tp_root, "**", "LICENSES.json"), recursive=True))
    packages: list[dict[str, object]] = []

    for mp in manifests:
        data = json.load(open(mp, encoding="utf-8"))
        entries = data if isinstance(data, list) else data.get("assets", [])
        rel_dir = os.path.relpath(os.path.dirname(mp), project_dir).replace(os.sep, "/")
        if isinstance(entries, dict):
            iter_entries = [{"file": k, **(v if isinstance(v, dict) else {})} for k, v in entries.items()]
        else:
            iter_entries = entries
        for item in iter_entries:
            if not isinstance(item, dict):
                continue
            fname = str(item.get("file", item.get("filename", "")))
            packages.append({
                "path": f"{rel_dir}/{fname}" if fname else rel_dir,
                "license": str(item.get("license", item.get("spdx", "UNKNOWN"))),
                "author": str(item.get("author", item.get("creator", "Unknown"))),
                "source": str(item.get("source", item.get("url", ""))),
                "sha256": str(item.get("sha256", "")),
            })

    out_path = os.path.join(project_dir, "docs", "legal", "third-party-sbom.json")
    sbom = {
        "schemaVersion": 1,
        "format": "taros-third-party-sbom",
        "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "assetCount": len(packages),
        "assets": packages,
    }
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(sbom, f, indent=2)
        f.write("\n")
    print(f"Generated {out_path} ({len(packages)} third-party asset records)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
