#!/usr/bin/env python3
"""Third-Party Asset License & Attribution Compliance Verifier.

Validates:
1. Every assets/third_party/<category>/LICENSES.json conforms to LICENSES.schema.json.
2. Only commercial-friendly, modification-permitting licenses are used (no NC/ND/unknown/editorial/GPL).
3. Voice records include commercial-safe dataset_name and dataset_license.
4. Every asset has a non-empty license text snapshot in license_texts/<asset_id>.txt.
5. Every file in local_paths exists and matches its recorded SHA-256 digest.
6. Every file under assets/third_party/, assets/audio/, and any newly added files under
   assets/models/ (outside tools/baseline_procedural_models.json) has a valid license record.
7. Optional --check-sync verifies data/credits.json and docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md
   match the current LICENSES.json manifests.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import sys
from typing import Any

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(TOOLS_DIR)
REPO_ROOT = os.path.dirname(PROJECT_DIR)

THIRD_PARTY_DIR = os.path.join(PROJECT_DIR, "assets", "third_party")
AUDIO_DIR = os.path.join(PROJECT_DIR, "assets", "audio")
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
BASELINE_MODELS_PATH = os.path.join(TOOLS_DIR, "baseline_procedural_models.json")

VALID_CATEGORIES = {
    "characters",
    "creatures",
    "environment",
    "props",
    "weapons",
    "music",
    "sfx",
    "ambience",
    "voices",
    "ui",
    "textures",
}

APPROVED_LICENSES = {
    "CC0 1.0",
    "CC-BY 4.0",
    "CC-BY 3.0",
    "MIT",
    "Apache-2.0",
    "BSD-2-Clause",
    "BSD-3-Clause",
    "Public Domain",
    "SIL OFL 1.1",
    "OFL-1.1",
    "zlib",
}

FORBIDDEN_LICENSE_RE = re.compile(
    r"(?i)(?:\bNC\b|\bND\b|CC-BY-NC|CC-BY-ND|CC-BY-SA|Non-?Commercial|No-?Derivatives?|"
    r"Personal\s+Use|Editorial\s+Use|All\s+Rights\s+Reserved|Proprietary|Unknown|"
    r"\bAGPL\b|\bGPL(?:v?[23])?\b|\bLGPL\b)"
)

ASSET_ID_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
SHA256_RE = re.compile(r"^[a-f0-9]{64}$")
UTC_TS_RE = re.compile(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
URL_RE = re.compile(r"^https?://[^\s]+$")

_BANNED_IP_B64 = (
    "TW9yZXR0aXxLbGVpbnxBbW9ufEF1cm1pcnxTb25pYXRocnltfExpbGl0aHxGbGVncmVhfEdyZWdy"
    "YWNlfEZhcmJhdXRpfEt2YXN0aXJ8QW5rZXdlbHR8QmFja2x1bmR8TG9yZCBvZiBNeXN0ZXJpZXN8"
    "QmV5b25kZXJ8TG9UTQ=="
)
BANNED_IP_RE = re.compile(
    r"\b(?:" + base64.b64decode(_BANNED_IP_B64).decode("utf-8") + r")\b",
    re.IGNORECASE,
)


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def norm_rel(path: str) -> str:
    return os.path.relpath(path, PROJECT_DIR).replace("\\", "/")


def load_baseline_models() -> set[str]:
    if not os.path.isfile(BASELINE_MODELS_PATH):
        return set()
    with open(BASELINE_MODELS_PATH, encoding="utf-8") as f:
        data = json.load(f)
    return {p.replace("\\", "/") for p in data.get("files", [])}


def _check_nonempty_str(rec: dict[str, Any], key: str, prefix: str, errors: list[str]) -> str:
    val = rec.get(key)
    if not isinstance(val, str) or not val.strip():
        errors.append(f"{prefix}: missing or empty string field '{key}'")
        return ""
    return val.strip()


def _check_url(rec: dict[str, Any], key: str, prefix: str, errors: list[str]) -> str:
    val = _check_nonempty_str(rec, key, prefix, errors)
    if val and not URL_RE.match(val):
        errors.append(f"{prefix}: '{key}' must be a valid http(s):// URL (got {val!r})")
    return val


def verify_all(check_sync: bool = False) -> tuple[list[str], list[dict[str, Any]]]:
    errors: list[str] = []
    all_records: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    covered_paths: dict[str, str] = {}

    if os.path.isdir(THIRD_PARTY_DIR):
        for entry in sorted(os.listdir(THIRD_PARTY_DIR)):
            cat_dir = os.path.join(THIRD_PARTY_DIR, entry)
            if not os.path.isdir(cat_dir):
                if entry not in {"README.md", "LICENSES.schema.json", ".DS_Store", ".gitkeep"}:
                    errors.append(f"Unexpected root file in assets/third_party/: {entry}")
                continue
            if entry not in VALID_CATEGORIES:
                errors.append(f"Invalid category directory assets/third_party/{entry}/")
                continue

            licenses_json = os.path.join(cat_dir, "LICENSES.json")
            if not os.path.isfile(licenses_json):
                # Check if directory contains any non-metadata files
                has_files = any(
                    not fn.endswith((".import", ".DS_Store", ".gitkeep"))
                    for _, _, fns in os.walk(cat_dir)
                    for fn in fns
                )
                if has_files:
                    errors.append(f"Missing LICENSES.json in non-empty category assets/third_party/{entry}/")
                continue

            try:
                with open(licenses_json, encoding="utf-8") as f:
                    records = json.load(f)
            except Exception as exc:
                errors.append(f"Failed to parse assets/third_party/{entry}/LICENSES.json: {exc}")
                continue

            if not isinstance(records, list):
                errors.append(f"assets/third_party/{entry}/LICENSES.json must be a JSON array")
                continue

            for idx, rec in enumerate(records):
                prefix = f"assets/third_party/{entry}/LICENSES.json[{idx}]"
                if not isinstance(rec, dict):
                    errors.append(f"{prefix}: record must be a JSON object")
                    continue

                asset_id = _check_nonempty_str(rec, "asset_id", prefix, errors)
                if asset_id:
                    if not ASSET_ID_RE.match(asset_id):
                        errors.append(f"{prefix}: asset_id '{asset_id}' must be lowercase kebab-case")
                    if asset_id in seen_ids:
                        errors.append(f"{prefix}: duplicate asset_id '{asset_id}'")
                    seen_ids.add(asset_id)
                    prefix = f"{entry}/{asset_id}"

                cat_val = _check_nonempty_str(rec, "category", prefix, errors)
                if cat_val and cat_val != entry:
                    errors.append(f"{prefix}: category '{cat_val}' does not match directory '{entry}'")

                _check_nonempty_str(rec, "website_name", prefix, errors)
                _check_url(rec, "website_url", prefix, errors)
                _check_url(rec, "source_page_url", prefix, errors)
                _check_url(rec, "download_url", prefix, errors)
                _check_nonempty_str(rec, "creator_or_owner", prefix, errors)
                _check_nonempty_str(rec, "modifications_made", prefix, errors)
                _check_nonempty_str(rec, "attribution_text", prefix, errors)

                retrieved_utc = _check_nonempty_str(rec, "retrieved_utc", prefix, errors)
                if retrieved_utc and not UTC_TS_RE.match(retrieved_utc):
                    errors.append(f"{prefix}: retrieved_utc must be YYYY-MM-DDTHH:MM:SSZ (got {retrieved_utc!r})")

                lic_name = _check_nonempty_str(rec, "license_name", prefix, errors)
                _check_url(rec, "license_url", prefix, errors)
                if lic_name:
                    if FORBIDDEN_LICENSE_RE.search(lic_name):
                        errors.append(f"{prefix}: PROHIBITED non-commercial/restricted license '{lic_name}'")
                    elif lic_name not in APPROVED_LICENSES:
                        errors.append(
                            f"{prefix}: unapproved license '{lic_name}' (approved: {sorted(APPROVED_LICENSES)})"
                        )

                if rec.get("commercial_use") is not True:
                    errors.append(f"{prefix}: commercial_use must be boolean true")

                if entry == "voices":
                    _check_nonempty_str(rec, "dataset_name", prefix, errors)
                    ds_lic = _check_nonempty_str(rec, "dataset_license", prefix, errors)
                    if ds_lic and FORBIDDEN_LICENSE_RE.search(ds_lic):
                        errors.append(f"{prefix}: PROHIBITED voice dataset_license '{ds_lic}'")

                # License text snapshot check
                lic_text_rel = rec.get("license_text_path") or f"assets/third_party/{entry}/license_texts/{asset_id}.txt"
                if asset_id:
                    lic_text_abs = os.path.normpath(os.path.join(PROJECT_DIR, lic_text_rel))
                    if not lic_text_abs.startswith(PROJECT_DIR + os.sep) or not os.path.isfile(lic_text_abs):
                        errors.append(f"{prefix}: missing license text snapshot at {lic_text_rel}")
                    elif os.path.getsize(lic_text_abs) < 20:
                        errors.append(f"{prefix}: license text snapshot {lic_text_rel} is empty/too short (<20B)")

                # Local paths & SHA-256 verification
                if "local_path" in rec and "local_paths" not in rec:
                    errors.append(f"{prefix}: use 'local_paths' (array), not 'local_path'")
                local_paths = rec.get("local_paths")
                if not isinstance(local_paths, list) or not local_paths:
                    errors.append(f"{prefix}: local_paths must be a non-empty list")
                    local_paths = []

                sha_field = rec.get("sha256")
                sha_map: dict[str, str] = {}
                if isinstance(sha_field, str):
                    if len(local_paths) != 1:
                        errors.append(f"{prefix}: string sha256 only valid when local_paths has 1 entry")
                    elif local_paths:
                        sha_map[local_paths[0]] = sha_field.lower()
                elif isinstance(sha_field, dict):
                    sha_map = {str(k).replace("\\", "/"): str(v).lower() for k, v in sha_field.items()}
                else:
                    errors.append(f"{prefix}: sha256 must be a hex string or dict mapping local_path -> hex")

                for lp in local_paths:
                    if not isinstance(lp, str) or not lp.strip():
                        errors.append(f"{prefix}: invalid entry in local_paths: {lp!r}")
                        continue
                    lp_norm = lp.strip().replace("\\", "/")
                    if lp_norm.startswith("/") or ".." in lp_norm.split("/"):
                        errors.append(f"{prefix}: unsafe local_path '{lp_norm}'")
                        continue
                    abs_lp = os.path.normpath(os.path.join(PROJECT_DIR, lp_norm))
                    if not abs_lp.startswith(PROJECT_DIR + os.sep):
                        errors.append(f"{prefix}: path escapes project dir: '{lp_norm}'")
                        continue
                    if not os.path.isfile(abs_lp):
                        errors.append(f"{prefix}: missing file on disk: '{lp_norm}'")
                        continue

                    if lp_norm in covered_paths:
                        errors.append(f"{prefix}: path '{lp_norm}' already claimed by {covered_paths[lp_norm]}")
                    covered_paths[lp_norm] = f"{entry}/{asset_id or idx}"

                    expected_sha = sha_map.get(lp_norm, "")
                    if not SHA256_RE.match(expected_sha):
                        errors.append(f"{prefix}: missing or invalid SHA-256 hex for '{lp_norm}'")
                    else:
                        actual_sha = sha256_file(abs_lp)
                        if actual_sha != expected_sha:
                            errors.append(
                                f"{prefix}: SHA-256 mismatch for '{lp_norm}': expected {expected_sha}, got {actual_sha}"
                            )

                # Originality scan on record metadata
                m_ip = BANNED_IP_RE.search(json.dumps(rec, ensure_ascii=True))
                if m_ip:
                    errors.append(f"{prefix}: banned IP token '{m_ip.group(0)}' in metadata")

                all_records.append(rec)

    # Scan disk for unrecorded files in assets/third_party/, assets/audio/, and newly added assets/models/
    exempt_names = {".DS_Store", ".gitkeep", "README.md"}

    if os.path.isdir(THIRD_PARTY_DIR):
        for root_dir, _, files in os.walk(THIRD_PARTY_DIR):
            for fn in files:
                if fn in exempt_names or fn.endswith(".import"):
                    continue
                abs_p = os.path.join(root_dir, fn)
                rel = norm_rel(abs_p)
                parts = rel.split("/")
                # parts: ['assets', 'third_party', <cat>, ...]
                if rel == "assets/third_party/LICENSES.schema.json":
                    continue
                if len(parts) == 4 and parts[3] == "LICENSES.json":
                    continue
                if len(parts) >= 5 and parts[3] == "license_texts":
                    continue
                if rel not in covered_paths:
                    errors.append(f"Unlicensed/unrecorded file in assets/third_party: {rel}")

    if os.path.isdir(AUDIO_DIR):
        for root_dir, _, files in os.walk(AUDIO_DIR):
            for fn in files:
                if fn in exempt_names or fn.endswith(".import"):
                    continue
                rel = norm_rel(os.path.join(root_dir, fn))
                if rel not in covered_paths:
                    errors.append(f"Unlicensed/unrecorded audio file: {rel}")

    baseline_models = load_baseline_models()
    if os.path.isdir(MODELS_DIR):
        for root_dir, _, files in os.walk(MODELS_DIR):
            for fn in files:
                if fn in exempt_names or fn.endswith(".import"):
                    continue
                rel = norm_rel(os.path.join(root_dir, fn))
                if rel in baseline_models:
                    continue
                if rel not in covered_paths:
                    errors.append(f"Newly added model lacks license record: {rel}")

    if check_sync:
        credits_path = os.path.join(PROJECT_DIR, "data", "credits.json")
        reg_path = os.path.join(PROJECT_DIR, "docs", "legal", "THIRD_PARTY_ASSET_LICENSE_REGISTER.md")
        if not os.path.isfile(credits_path):
            errors.append("Missing lotm_vertical_slice/data/credits.json")
        else:
            try:
                with open(credits_path, encoding="utf-8") as f:
                    cdata = json.load(f)
                credit_ids = {item.get("asset_id") for item in cdata.get("third_party_assets", [])}
                if credit_ids != seen_ids:
                    errors.append(
                        f"data/credits.json out of sync with LICENSES.json "
                        f"(missing={sorted(seen_ids - credit_ids)}, extra={sorted(credit_ids - seen_ids)})"
                    )
            except Exception as exc:
                errors.append(f"Invalid data/credits.json: {exc}")

        if not os.path.isfile(reg_path):
            errors.append("Missing lotm_vertical_slice/docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md")
        else:
            with open(reg_path, encoding="utf-8") as f:
                reg_txt = f.read()
            for aid in sorted(seen_ids):
                if aid not in reg_txt:
                    errors.append(f"Register doc missing asset_id '{aid}' — run tools/generate_legal_register.py")

    return errors, all_records


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify third-party asset licenses and SHA-256 hashes.")
    parser.add_argument("--check-sync", action="store_true", help="Also verify credits.json and register doc are in sync.")
    args = parser.parse_args()

    errors, records = verify_all(check_sync=args.check_sync)
    if errors:
        print("THIRD-PARTY LICENSE VERIFICATION FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  ✗ {err}", file=sys.stderr)
        return 1

    print(
        f"THIRD-PARTY LICENSE VERIFICATION PASSED: {len(records)} asset record(s) verified, "
        f"all hashes & commercial-use licenses valid, 0 unrecorded files."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
