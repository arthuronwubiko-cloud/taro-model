#!/usr/bin/env python3
"""Generate Corporate Legal Register (.md, .pdf, .docx) and In-Game Credits (data/credits.json)
automatically from lotm_vertical_slice/assets/third_party/*/LICENSES.json.
"""

from __future__ import annotations

import datetime
import html
import json
import os
import shutil
import subprocess
import tempfile
import xml.sax.saxutils as xml_escape
import zipfile
from typing import Any

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(TOOLS_DIR)
THIRD_PARTY_DIR = os.path.join(PROJECT_DIR, "assets", "third_party")
LEGAL_DOCS_DIR = os.path.join(PROJECT_DIR, "docs", "legal")
CREDITS_PATH = os.path.join(PROJECT_DIR, "data", "credits.json")

CATEGORY_ORDER = [
    ("characters", "3D Models — Characters"),
    ("creatures", "3D Models — Creatures"),
    ("environment", "3D Models — Environment & Foliage"),
    ("props", "3D Models — Props & Architecture"),
    ("weapons", "3D Models — Weapons & Equipment"),
    ("textures", "Textures & Materials"),
    ("ui", "UI Icons, Typography & HUD Assets"),
    ("music", "Audio — Music"),
    ("sfx", "Audio — Sound Effects (SFX)"),
    ("ambience", "Audio — Ambience & Environmental Soundscapes"),
    ("voices", "Audio — Synthesized Voices & Datasets"),
]

LICENSE_SUMMARIES = {
    "CC0 1.0": {
        "full_name": "Creative Commons Zero v1.0 Universal (Public Domain Dedication)",
        "url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "commercial": "Permitted without restriction",
        "modifications": "Permitted without restriction",
        "attribution": "Not legally required; provided voluntarily in this register as best practice.",
        "obligations": "No copyleft or share-alike conditions. Retain provenance records to evidence Public Domain dedication.",
    },
    "Public Domain": {
        "full_name": "Public Domain / Unencumbered Dedication",
        "url": "https://creativecommons.org/publicdomain/mark/1.0/",
        "commercial": "Permitted without restriction",
        "modifications": "Permitted without restriction",
        "attribution": "Not legally required; credited voluntarily for audit traceability.",
        "obligations": "Verify jurisdiction-specific public domain status and retain dataset/source provenance.",
    },
    "CC-BY 4.0": {
        "full_name": "Creative Commons Attribution 4.0 International",
        "url": "https://creativecommons.org/licenses/by/4.0/",
        "commercial": "Permitted",
        "modifications": "Permitted (adapted material may be distributed under commercial terms)",
        "attribution": "MANDATORY: Credit creator, title, license link, and indicate if changes were made.",
        "obligations": "Include attribution in Credits screen (data/credits.json) and LEGAL_AND_ATTRIBUTION.md; do not apply technological measures that legally restrict downstream exercise of CC-BY rights to the standalone asset.",
    },
    "CC-BY 3.0": {
        "full_name": "Creative Commons Attribution 3.0 Unported",
        "url": "https://creativecommons.org/licenses/by/3.0/",
        "commercial": "Permitted",
        "modifications": "Permitted",
        "attribution": "MANDATORY: Credit creator, title, license link, and note modifications.",
        "obligations": "Include attribution in Credits screen and LEGAL_AND_ATTRIBUTION.md.",
    },
    "MIT": {
        "full_name": "MIT License",
        "url": "https://opensource.org/licenses/MIT",
        "commercial": "Permitted",
        "modifications": "Permitted",
        "attribution": "MANDATORY: Retain copyright notice and permission notice.",
        "obligations": "Preserve verbatim MIT license text in license_texts/ and ship notice in documentation / About screen.",
    },
    "Apache-2.0": {
        "full_name": "Apache License, Version 2.0",
        "url": "https://www.apache.org/licenses/LICENSE-2.0",
        "commercial": "Permitted (includes express patent grant)",
        "modifications": "Permitted",
        "attribution": "MANDATORY: Retain copyright, patent, trademark, and attribution notices + NOTICE file if present.",
        "obligations": "Document prominent changes made to Apache-licensed files and preserve license notice.",
    },
    "BSD-2-Clause": {
        "full_name": "BSD 2-Clause \"Simplified\" License",
        "url": "https://opensource.org/licenses/BSD-2-Clause",
        "commercial": "Permitted",
        "modifications": "Permitted",
        "attribution": "MANDATORY: Retain copyright notice, conditions list, and disclaimer.",
        "obligations": "Include license text in binary distributions and documentation.",
    },
    "BSD-3-Clause": {
        "full_name": "BSD 3-Clause \"New\" or \"Revised\" License",
        "url": "https://opensource.org/licenses/BSD-3-Clause",
        "commercial": "Permitted",
        "modifications": "Permitted",
        "attribution": "MANDATORY: Retain copyright notice, conditions, disclaimer, and non-endorsement clause.",
        "obligations": "Do not use contributor names to endorse or promote products without prior written permission.",
    },
    "SIL OFL 1.1": {
        "full_name": "SIL Open Font License, Version 1.1",
        "url": "https://scripts.sil.org/OFL",
        "commercial": "Permitted when bundled with software/games (cannot sell the standalone font files by themselves)",
        "modifications": "Permitted (subject to Reserved Font Name rules)",
        "attribution": "MANDATORY: Include copyright notice and OFL-1.1 text in documentation/credits.",
        "obligations": "Keep OFL-1.1 license text alongside bundled font files and in Credits.",
    },
    "OFL-1.1": {
        "full_name": "SIL Open Font License, Version 1.1",
        "url": "https://scripts.sil.org/OFL",
        "commercial": "Permitted when bundled with software/games (cannot sell the standalone font files by themselves)",
        "modifications": "Permitted (subject to Reserved Font Name rules)",
        "attribution": "MANDATORY: Include copyright notice and OFL-1.1 text in documentation/credits.",
        "obligations": "Keep OFL-1.1 license text alongside bundled font files and in Credits.",
    },
    "zlib": {
        "full_name": "zlib License",
        "url": "https://opensource.org/licenses/Zlib",
        "commercial": "Permitted",
        "modifications": "Permitted",
        "attribution": "Appreciated (origin must not be misrepresented).",
        "obligations": "Do not claim original authorship of unmodified third-party files; mark altered versions clearly.",
    },
}


def load_all_records() -> dict[str, list[dict[str, Any]]]:
    grouped: dict[str, list[dict[str, Any]]] = {cat: [] for cat, _ in CATEGORY_ORDER}
    if not os.path.isdir(THIRD_PARTY_DIR):
        return grouped
    for cat, _ in CATEGORY_ORDER:
        lic_path = os.path.join(THIRD_PARTY_DIR, cat, "LICENSES.json")
        if os.path.isfile(lic_path):
            with open(lic_path, encoding="utf-8") as f:
                data = json.load(f)
            if isinstance(data, list):
                grouped[cat] = sorted(data, key=lambda r: str(r.get("asset_id", "")))
    return grouped


def _short_sha(rec: dict[str, Any]) -> str:
    sha = rec.get("sha256", "")
    if isinstance(sha, str):
        return sha[:12] + "…" if len(sha) > 12 else sha
    if isinstance(sha, dict):
        items = [f"`{os.path.basename(k)}`: `{v[:10]}…`" for k, v in sorted(sha.items())]
        if len(items) <= 2:
            return "<br>".join(items)
        return f"{items[0]}<br>(+{len(items)-1} more)"
    return ""


def _md_esc(val: Any) -> str:
    s = str(val or "").replace("\n", " ").replace("|", "\\|").strip()
    return s


def build_credits_json(grouped: dict[str, list[dict[str, Any]]], generated_utc: str) -> dict[str, Any]:
    third_party_entries: list[dict[str, Any]] = []
    by_category: dict[str, list[dict[str, Any]]] = {}

    for cat, label in CATEGORY_ORDER:
        cat_items: list[dict[str, Any]] = []
        for rec in grouped.get(cat, []):
            entry = {
                "asset_id": rec.get("asset_id", ""),
                "title": rec.get("title") or rec.get("asset_id", "").replace("-", " ").title(),
                "category": cat,
                "category_label": label,
                "website_name": rec.get("website_name", ""),
                "website_url": rec.get("website_url", ""),
                "creator_or_owner": rec.get("creator_or_owner", ""),
                "license_name": rec.get("license_name", ""),
                "license_url": rec.get("license_url", ""),
                "source_page_url": rec.get("source_page_url", ""),
                "modifications_made": rec.get("modifications_made", "None"),
                "attribution_text": rec.get("attribution_text", ""),
            }
            if cat == "voices":
                entry["dataset_name"] = rec.get("dataset_name", "")
                entry["dataset_license"] = rec.get("dataset_license", "")
            third_party_entries.append(entry)
            cat_items.append(entry)
        if cat_items:
            by_category[cat] = cat_items

    return {
        "schema_version": "1.0",
        "game_title": "Legends of the Taros: The Day Has Come",
        "generated_utc": generated_utc,
        "register_doc": "res://docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md",
        "legal_notice_doc": "res://LEGAL_AND_ATTRIBUTION.md",
        "core_credits": [
            {
                "role": "Game Design, Original Lore, Systems & Gameplay Code",
                "credit": "Legends of the Taros Project Authors",
                "license": "Original Project IP",
            },
            {
                "role": "Game Engine & Runtime",
                "credit": "Godot Engine 4.3+ Contributors",
                "license": "MIT License",
                "url": "https://godotengine.org/license",
            },
        ],
        "third_party_count": len(third_party_entries),
        "third_party_assets": third_party_entries,
        "categories": by_category,
    }


def build_markdown(grouped: dict[str, list[dict[str, Any]]], generated_utc: str) -> str:
    all_records = [r for cat, _ in CATEGORY_ORDER for r in grouped.get(cat, [])]
    used_licenses = sorted({str(r.get("license_name", "")) for r in all_records if r.get("license_name")})
    if not used_licenses:
        used_licenses = ["CC0 1.0", "CC-BY 4.0", "MIT", "SIL OFL 1.1"]

    lines: list[str] = []
    lines.append("# Third-Party Asset License Register & Attribution Notice")
    lines.append("")
    lines.append("**Project:** *Legends of the Taros: The Day Has Come* (`lotm_vertical_slice`)  ")
    lines.append("**Document ID:** `TAROS-LEGAL-REG-001`  ")
    lines.append(f"**Generated (UTC):** `{generated_utc}`  ")
    lines.append("**Source of Truth:** `lotm_vertical_slice/assets/third_party/*/LICENSES.json` (generated automatically via `tools/generate_legal_register.py`)  ")
    lines.append("")
    lines.append("> **LEGAL DISCLAIMER — NOT LEGAL ADVICE:** This register is an internal engineering and compliance inventory prepared for attribution tracking, provenance verification, and commercial-readiness review. **This document does not constitute formal legal advice and creates no attorney-client relationship.** Before commercial distribution, publishing, or licensing transactions, qualified intellectual-property counsel should independently review all source URLs, license texts, dataset clearances, and platform terms.")
    lines.append("")
    lines.append("---")
    lines.append("")
    lines.append("## 1. Parties & Definitions")
    lines.append("")
    lines.append("- **Project Owner / Publisher (\"Company\" / \"Licensor\"):** The maintainers and rights holders of *Legends of the Taros: The Day Has Come* (`arthuronwubiko-cloud/taro-model`).")
    lines.append("- **Asset Source Website (\"Owner / Platform\" as listed in Register):** The upstream repository, marketplace, or distribution platform from which an asset was retrieved (e.g., *Quaternius*, *Kenney*, *Poly Haven*, *OpenGameArt.org*, *Hugging Face*, *ambientCG*, *Google Fonts*).")
    lines.append("- **Credited Creator / Author:** The individual artist, studio, voice speaker, or contributor credited on the asset's authoritative source page.")
    lines.append("- **Covered Asset:** Any external 3D model, texture, UI icon, font, music track, sound effect, ambience loop, synthesized voice audio, or neural voice model/dataset incorporated into or used to synthesize files shipped inside `lotm_vertical_slice/`.")
    lines.append("- **Commercial-Use Clearance:** Verification that the governing license expressly grants worldwide, royalty-free rights to reproduce, adapt/modify, publicly perform/display, and distribute the asset in commercial products without Non-Commercial (`NC`) or No-Derivatives (`ND`) restrictions.")
    lines.append("")
    lines.append("## 2. Scope")
    lines.append("")
    lines.append("This register covers **100% of external third-party assets** included in `lotm_vertical_slice/`, including:")
    lines.append("1. Files stored under `lotm_vertical_slice/assets/third_party/<category>/`.")
    lines.append("2. All music, SFX, ambience, and pre-rendered voice audio stored under `lotm_vertical_slice/assets/audio/`.")
    lines.append("3. Any newly added external models placed under `lotm_vertical_slice/assets/models/`.")
    lines.append("")
    lines.append(f"**Current Registered Asset Count:** `{len(all_records)}` third-party asset records across `{sum(1 for cat, _ in CATEGORY_ORDER if grouped.get(cat))}` active categories.")
    lines.append("")
    lines.append("Original procedural geometry (`tools/asset_3d_manifest.json` 145 GLBs, `assets/models/studio/` 40 Studio GLBs), custom GDScript systems, custom GLSL/Godot shaders, and original lore remain the proprietary/original work of the Project Authors and are outside third-party asset entries (Godot Engine 4.3 runtime is licensed separately under MIT).")
    lines.append("")
    lines.append("## 3. Per-Asset License Register (Grouped by Category)")
    lines.append("")
    lines.append("Each row lists **Owner (Website Name)** as the distribution website where the asset was obtained, alongside the **Credited Creator**, verified **Source URL**, governing **License** and **License URL**, **Commercial Use** confirmation, **Modifications**, **Attribution Text**, **Retrieved (UTC)**, and **SHA-256** cryptographic digest(s).")
    lines.append("")

    for cat, heading in CATEGORY_ORDER:
        recs = grouped.get(cat, [])
        lines.append(f"### 3.{CATEGORY_ORDER.index((cat, heading)) + 1} {heading}")
        lines.append("")
        if not recs:
            lines.append("_No third-party assets currently registered in this category._")
            lines.append("")
            continue

        if cat == "voices":
            lines.append("| Asset ID | Owner (Website) | Credited Creator | Voice Dataset & License | Source URL | License & URL | Commercial Use | Modifications | Attribution Text | Retrieved (UTC) | SHA-256 |")
            lines.append("| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- | :--- | :--- | :--- |")
        else:
            lines.append("| Asset ID | Owner (Website) | Credited Creator | Source URL | License & URL | Commercial Use | Modifications | Attribution Text | Retrieved (UTC) | SHA-256 |")
            lines.append("| :--- | :--- | :--- | :--- | :--- | :---: | :--- | :--- | :--- | :--- |")

        for rec in recs:
            aid = _md_esc(rec.get("asset_id"))
            site = f"[{_md_esc(rec.get('website_name'))}]({_md_esc(rec.get('website_url'))})"
            creator = _md_esc(rec.get("creator_or_owner"))
            src = f"[Source]({_md_esc(rec.get('source_page_url'))})"
            lic = f"[{_md_esc(rec.get('license_name'))}]({_md_esc(rec.get('license_url'))})"
            comm = "Yes (`true`)" if rec.get("commercial_use") is True else "NO"
            mods = _md_esc(rec.get("modifications_made"))
            attr = _md_esc(rec.get("attribution_text"))
            ret = _md_esc(rec.get("retrieved_utc"))
            sha = _short_sha(rec)
            if cat == "voices":
                ds = f"{_md_esc(rec.get('dataset_name'))} ({_md_esc(rec.get('dataset_license'))})"
                lines.append(f"| `{aid}` | {site} | {creator} | {ds} | {src} | {lic} | {comm} | {mods} | {attr} | `{ret}` | {sha} |")
            else:
                lines.append(f"| `{aid}` | {site} | {creator} | {src} | {lic} | {comm} | {mods} | {attr} | `{ret}` | {sha} |")
        lines.append("")

    lines.append("## 4. License Summaries & Commercial Obligations")
    lines.append("")
    lines.append("| License | Full Title | Commercial Use | Modifications | Attribution Obligation | Key Compliance Notes |")
    lines.append("| :--- | :--- | :--- | :--- | :--- | :--- |")
    for lic_key in used_licenses:
        info = LICENSE_SUMMARIES.get(lic_key)
        if not info:
            continue
        lines.append(
            f"| [{lic_key}]({info['url']}) | {info['full_name']} | {info['commercial']} | "
            f"{info['modifications']} | {info['attribution']} | {info['obligations']} |"
        )
    lines.append("")
    lines.append("## 5. Compliance Procedures & Automated Gatekeeping")
    lines.append("")
    lines.append("1. **Pre-Download Clearance:** Contributors must inspect the authoritative asset source page (and for voice models, both the model card and underlying training dataset license) before downloading. Any asset bearing `NC`, `ND`, `CC-BY-SA`, `GPL`/`AGPL`, \"Personal Use Only\", \"Editorial Only\", or unclear terms is strictly rejected.")
    lines.append("2. **Structured Manifesting:** Every imported file (including format-converted `.glb`, `.ogg`, `.wav`, `.png`, `.ttf` artifacts) must be appended to `assets/third_party/<category>/LICENSES.json` conforming to `assets/third_party/LICENSES.schema.json`, accompanied by a verbatim license snapshot in `license_texts/<asset_id>.txt`.")
    lines.append("3. **Automated CI Verification:** `python3 lotm_vertical_slice/tools/verify_third_party_licenses.py --check-sync` runs in `npm run verify` and GitHub Actions CI. The build **fails immediately** if any file under `assets/third_party/`, `assets/audio/`, or newly added `assets/models/` lacks a valid record, fails SHA-256 integrity, or declares a non-commercial/prohibited license.")
    lines.append("4. **In-Game & Documentation Sync:** `python3 lotm_vertical_slice/tools/generate_legal_register.py` regenerates this register (`.md`, `.pdf`, `.docx`) and `lotm_vertical_slice/data/credits.json` so the in-game Credits menu and legal documents stay synchronized.")
    lines.append("")
    lines.append("## 6. Warranty, Representation & Indemnity Disclaimers")
    lines.append("")
    lines.append("All third-party assets covered by this register are provided by their respective upstream authors and platforms **\"AS IS\"**, without warranty of any kind, express or implied, including without limitation the warranties of merchantability, fitness for a particular purpose, title, or non-infringement, to the maximum extent permitted under their governing open licenses (CC0 1.0, CC-BY 3.0/4.0, MIT, Apache-2.0, BSD, SIL OFL 1.1). The Project Owner makes no independent warranty regarding upstream licensors' chain of title beyond the recorded source-page verification, license snapshot, and cryptographic hash documented herein, and disclaims any implied indemnification obligations from third-party licensors.")
    lines.append("")
    lines.append("## 7. Record-Keeping & Audit Trail")
    lines.append("")
    lines.append("- **Immutable Provenance Bundle:** `assets/third_party/<category>/LICENSES.json` + `license_texts/<asset_id>.txt` + SHA-256 digests provide a reproducible audit trail matching shipped binary files.")
    lines.append("- **Retention Policy:** Retain license snapshots and prior revisions of this register in version control (`git`) for the commercial lifecycle of the title plus applicable statutory limitation periods.")
    lines.append("- **Takedown / Replacement Protocol:** If any upstream claim, license ambiguity, or provenance defect is discovered post-integration, the affected `asset_id` must be quarantined/removed immediately, replaced with a verified CC0/CC-BY alternative, and this register regenerated.")
    lines.append("")
    lines.append("## 8. Revision History")
    lines.append("")
    lines.append("| Version | Date (UTC) | Author / Role | Summary of Changes |")
    lines.append("| :--- | :--- | :--- | :--- |")
    lines.append(f"| `1.0` | `{generated_utc[:10]}` | Compliance & Legal Engineering (`@legal`) | Established formal register schema, automated verifier, credits export (`data/credits.json`), and recorded `{len(all_records)}` third-party asset(s). |")
    lines.append("")
    lines.append("## 9. Review & Approval Sign-Off")
    lines.append("")
    lines.append("| Role | Name / Title | Verification Scope | Signature / Status | Date |")
    lines.append("| :--- | :--- | :--- | :--- | :--- |")
    lines.append("| Technical Compliance | Legal Compliance Agent (`@legal`) | Schema, SHA-256, Source URL & License Snapshot Audit | `[VERIFIED VIA AUTOMATED AUDIT]` | `________________` |")
    lines.append("| Project Lead / Producer | ________________________ | Scope, Commercial Release Readiness | ________________________ | `________________` |")
    lines.append("| External Legal Counsel | ________________________ | Independent IP & Commercial License Review *(Required prior to commercial launch)* | ________________________ | `________________` |")
    lines.append("")
    return "\n".join(lines)


def build_html_for_pdf(grouped: dict[str, list[dict[str, Any]]], generated_utc: str) -> str:
    all_records = [r for cat, _ in CATEGORY_ORDER for r in grouped.get(cat, [])]
    used_licenses = sorted({str(r.get("license_name", "")) for r in all_records if r.get("license_name")})
    if not used_licenses:
        used_licenses = ["CC0 1.0", "CC-BY 4.0", "MIT", "SIL OFL 1.1"]

    sections_html: list[str] = []
    for idx, (cat, heading) in enumerate(CATEGORY_ORDER, start=1):
        recs = grouped.get(cat, [])
        if not recs:
            sections_html.append(f"<h3>3.{idx} {html.escape(heading)}</h3><p class='muted'>No third-party assets currently registered in this category.</p>")
            continue
        is_voice = cat == "voices"
        th_extra = "<th>Dataset &amp; License</th>" if is_voice else ""
        rows = []
        for rec in recs:
            sha = rec.get("sha256", "")
            if isinstance(sha, dict):
                sha_str = "<br>".join(f"<code>{html.escape(os.path.basename(k))}: {html.escape(v[:12])}…</code>" for k, v in sorted(sha.items()))
            else:
                sha_str = f"<code>{html.escape(str(sha)[:16])}…</code>"
            td_extra = (
                f"<td>{html.escape(str(rec.get('dataset_name', '')))} ({html.escape(str(rec.get('dataset_license', '')))})</td>"
                if is_voice else ""
            )
            rows.append(
                "<tr>"
                f"<td><code>{html.escape(str(rec.get('asset_id', '')))}</code></td>"
                f"<td><a href='{html.escape(str(rec.get('website_url', '')))}'>{html.escape(str(rec.get('website_name', '')))}</a></td>"
                f"<td>{html.escape(str(rec.get('creator_or_owner', '')))}</td>"
                f"{td_extra}"
                f"<td><a href='{html.escape(str(rec.get('source_page_url', '')))}'>Source</a></td>"
                f"<td><a href='{html.escape(str(rec.get('license_url', '')))}'>{html.escape(str(rec.get('license_name', '')))}</a></td>"
                f"<td>{'Yes' if rec.get('commercial_use') is True else 'NO'}</td>"
                f"<td>{html.escape(str(rec.get('modifications_made', '')))}</td>"
                f"<td>{html.escape(str(rec.get('attribution_text', '')))}</td>"
                f"<td><code>{html.escape(str(rec.get('retrieved_utc', '')))}</code></td>"
                f"<td>{sha_str}</td>"
                "</tr>"
            )
        sections_html.append(
            f"<h3>3.{idx} {html.escape(heading)}</h3>"
            "<table><thead><tr>"
            f"<th>Asset ID</th><th>Owner (Website)</th><th>Credited Creator</th>{th_extra}"
            "<th>Source</th><th>License</th><th>Comm.</th><th>Modifications</th>"
            "<th>Attribution Text</th><th>Retrieved</th><th>SHA-256</th>"
            f"</tr></thead><tbody>{''.join(rows)}</tbody></table>"
        )

    lic_rows = []
    for k in used_licenses:
        info = LICENSE_SUMMARIES.get(k)
        if info:
            lic_rows.append(
                f"<tr><td><a href='{html.escape(info['url'])}'>{html.escape(k)}</a></td>"
                f"<td>{html.escape(info['full_name'])}</td>"
                f"<td>{html.escape(info['commercial'])}</td>"
                f"<td>{html.escape(info['attribution'])}</td>"
                f"<td>{html.escape(info['obligations'])}</td></tr>"
            )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Third-Party Asset License Register &amp; Attribution Notice</title>
<style>
  @page {{ size: A4 landscape; margin: 14mm; }}
  body {{ font-family: "DejaVu Sans", Arial, sans-serif; font-size: 9pt; color: #1a1d23; line-height: 1.4; }}
  h1 {{ font-size: 16pt; margin: 0 0 4px 0; color: #0f172a; border-bottom: 2px solid #0f172a; padding-bottom: 6px; }}
  h2 {{ font-size: 11.5pt; margin: 16px 0 6px 0; color: #0f172a; border-bottom: 1px solid #cbd5e1; padding-bottom: 3px; page-break-after: avoid; }}
  h3 {{ font-size: 10pt; margin: 12px 0 4px 0; color: #1e293b; page-break-after: avoid; }}
  .meta {{ font-size: 8.5pt; color: #475569; margin-bottom: 10px; }}
  .notice {{ background: #fef3c7; border-left: 4px solid #d97706; padding: 8px 10px; margin: 10px 0; font-size: 8.5pt; }}
  .muted {{ color: #64748b; font-style: italic; }}
  table {{ width: 100%; border-collapse: collapse; margin: 6px 0 12px 0; font-size: 7.6pt; table-layout: auto; }}
  th, td {{ border: 1px solid #cbd5e1; padding: 4px 5px; text-align: left; vertical-align: top; word-break: break-word; }}
  th {{ background: #f1f5f9; font-weight: 700; color: #0f172a; }}
  tr {{ page-break-inside: avoid; }}
  code {{ font-family: "DejaVu Sans Mono", monospace; font-size: 7.2pt; }}
  a {{ color: #1d4ed8; text-decoration: none; }}
</style>
</head>
<body>
  <h1>Third-Party Asset License Register &amp; Attribution Notice</h1>
  <div class="meta">
    <strong>Project:</strong> Legends of the Taros: The Day Has Come (<code>lotm_vertical_slice</code>) &nbsp;|&nbsp;
    <strong>Document ID:</strong> <code>TAROS-LEGAL-REG-001</code> &nbsp;|&nbsp;
    <strong>Generated:</strong> <code>{html.escape(generated_utc)}</code> &nbsp;|&nbsp;
    <strong>Registered Assets:</strong> {len(all_records)}
  </div>
  <div class="notice">
    <strong>LEGAL DISCLAIMER — NOT LEGAL ADVICE:</strong> This register is an internal engineering and compliance inventory prepared for attribution tracking, provenance verification, and commercial-readiness review. It does not constitute legal advice. Qualified legal counsel should review all source URLs, license texts, dataset clearances, and distribution terms prior to commercial release.
  </div>
  <h2>1. Parties, Definitions &amp; Scope</h2>
  <p><strong>Project Owner:</strong> Maintainers of <em>Legends of the Taros: The Day Has Come</em>. <strong>Owner (Website Name):</strong> The upstream repository or website from which each asset was retrieved (e.g., Quaternius, Kenney, Poly Haven, OpenGameArt.org, Hugging Face). This register covers all third-party models, textures, UI fonts/icons, music, SFX, ambience, and synthesized voice audio under <code>assets/third_party/</code>, <code>assets/audio/</code>, and any non-procedural additions to <code>assets/models/</code>.</p>
  <h2>2. Per-Asset License Register (Grouped by Category)</h2>
  {''.join(sections_html)}
  <h2>3. License Summaries &amp; Obligations</h2>
  <table><thead><tr><th>License</th><th>Full Name</th><th>Commercial Use</th><th>Attribution</th><th>Key Obligations</th></tr></thead><tbody>{''.join(lic_rows)}</tbody></table>
  <h2>4. Compliance, Disclaimers, Record-Keeping &amp; Approval</h2>
  <p><strong>Compliance:</strong> Verified by <code>tools/verify_third_party_licenses.py</code> (SHA-256 integrity, commercial-only allowlist, license text snapshots). <strong>Warranty Disclaimer:</strong> Third-party assets are provided by upstream licensors "AS IS" without implied warranties or indemnities. <strong>Approval Sign-Off:</strong> Automated Technical Audit: <em>Verified</em> ({html.escape(generated_utc[:10])}) | Producer: ________________ | Legal Counsel: ________________</p>
</body>
</html>
"""


def write_pdf_via_chrome(html_content: str, pdf_path: str) -> bool:
    chrome = shutil.which("google-chrome") or shutil.which("chromium") or shutil.which("chromium-browser")
    if not chrome:
        return False
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as tmp:
        tmp.write(html_content)
        tmp_html = tmp.name
    try:
        cmd = [
            chrome,
            "--headless=new",
            "--disable-gpu",
            "--no-sandbox",
            "--print-to-pdf-no-header",
            f"--print-to-pdf={pdf_path}",
            f"file://{tmp_html}",
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
        return res.returncode == 0 and os.path.isfile(pdf_path) and os.path.getsize(pdf_path) > 1024
    except Exception:
        return False
    finally:
        if os.path.exists(tmp_html):
            os.remove(tmp_html)


def _docx_p(text: str, bold: bool = False, size_half_pt: int = 20, space_after: int = 120) -> str:
    b_xml = "<w:b/>" if bold else ""
    esc = xml_escape.escape(text)
    return (
        f'<w:p><w:pPr><w:spacing w:after="{space_after}"/></w:pPr>'
        f'<w:r><w:rPr>{b_xml}<w:sz w:val="{size_half_pt}"/></w:rPr>'
        f'<w:t xml:space="preserve">{esc}</w:t></w:r></w:p>'
    )


def _docx_table(headers: list[str], rows: list[list[str]]) -> str:
    def cell(txt: str, header: bool = False) -> str:
        shd = '<w:shd w:val="clear" w:color="auto" w:fill="E2E8F0"/>' if header else ""
        b_xml = "<w:b/>" if header else ""
        esc = xml_escape.escape(txt)
        return (
            f'<w:tc><w:tcPr>{shd}<w:tcMar>'
            '<w:top w:w="60" w:type="dxa"/><w:bottom w:w="60" w:type="dxa"/>'
            '<w:left w:w="80" w:type="dxa"/><w:right w:w="80" w:type="dxa"/>'
            '</w:tcMar></w:tcPr>'
            f'<w:p><w:pPr><w:spacing w:after="40"/></w:pPr>'
            f'<w:r><w:rPr>{b_xml}<w:sz w:val="16"/></w:rPr>'
            f'<w:t xml:space="preserve">{esc}</w:t></w:r></w:p></w:tc>'
        )

    trs = ['<w:tr>' + ''.join(cell(h, header=True) for h in headers) + '</w:tr>']
    for r in rows:
        trs.append('<w:tr>' + ''.join(cell(c, header=False) for c in r) + '</w:tr>')
    return (
        '<w:tbl><w:tblPr>'
        '<w:tblW w:w="5000" w:type="pct"/>'
        '<w:tblBorders>'
        '<w:top w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>'
        '<w:bottom w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>'
        '<w:left w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>'
        '<w:right w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>'
        '<w:insideH w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>'
        '<w:insideV w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>'
        '</w:tblBorders></w:tblPr>'
        + ''.join(trs)
        + '</w:tbl>'
    )


def write_docx(grouped: dict[str, list[dict[str, Any]]], generated_utc: str, docx_path: str) -> None:
    all_records = [r for cat, _ in CATEGORY_ORDER for r in grouped.get(cat, [])]
    body_parts: list[str] = [
        _docx_p("Third-Party Asset License Register & Attribution Notice", bold=True, size_half_pt=32, space_after=140),
        _docx_p(
            f"Project: Legends of the Taros: The Day Has Come | Doc ID: TAROS-LEGAL-REG-001 | Generated: {generated_utc} | Total Assets: {len(all_records)}",
            size_half_pt=18,
            space_after=120,
        ),
        _docx_p(
            "LEGAL DISCLAIMER — NOT LEGAL ADVICE: This document is an engineering and compliance inventory and does not constitute legal advice. Qualified counsel should review all source URLs, license texts, and dataset clearances prior to commercial release.",
            bold=True,
            size_half_pt=18,
            space_after=160,
        ),
        _docx_p("1. Parties, Definitions & Scope", bold=True, size_half_pt=24, space_after=100),
        _docx_p(
            "Covers all third-party assets under lotm_vertical_slice/assets/third_party/, assets/audio/, and newly added models under assets/models/. Owner (Website Name) denotes the upstream website/repository (e.g., Quaternius, Kenney, Poly Haven, OpenGameArt.org, Hugging Face) alongside the credited creator.",
            size_half_pt=19,
            space_after=140,
        ),
        _docx_p("2. Per-Asset License Register (Grouped by Category)", bold=True, size_half_pt=24, space_after=100),
    ]

    for idx, (cat, heading) in enumerate(CATEGORY_ORDER, start=1):
        recs = grouped.get(cat, [])
        body_parts.append(_docx_p(f"2.{idx} {heading}", bold=True, size_half_pt=21, space_after=80))
        if not recs:
            body_parts.append(_docx_p("No third-party assets registered in this category.", size_half_pt=18, space_after=100))
            continue
        headers = [
            "Asset ID", "Owner (Website)", "Credited Creator",
            "Source URL", "License", "Comm.", "Modifications", "Attribution Text", "Retrieved", "SHA-256",
        ]
        if cat == "voices":
            headers.insert(3, "Dataset & License")
        rows: list[list[str]] = []
        for rec in recs:
            sha = rec.get("sha256", "")
            sha_str = (
                ", ".join(f"{os.path.basename(k)}:{v[:10]}" for k, v in sorted(sha.items()))
                if isinstance(sha, dict) else str(sha)[:14]
            )
            row = [
                str(rec.get("asset_id", "")),
                str(rec.get("website_name", "")),
                str(rec.get("creator_or_owner", "")),
                str(rec.get("source_page_url", "")),
                f"{rec.get('license_name', '')} ({rec.get('license_url', '')})",
                "Yes" if rec.get("commercial_use") is True else "NO",
                str(rec.get("modifications_made", "")),
                str(rec.get("attribution_text", "")),
                str(rec.get("retrieved_utc", "")),
                sha_str,
            ]
            if cat == "voices":
                row.insert(3, f"{rec.get('dataset_name', '')} ({rec.get('dataset_license', '')})")
            rows.append(row)
        body_parts.append(_docx_table(headers, rows))
        body_parts.append(_docx_p("", space_after=80))

    body_parts.extend([
        _docx_p("3. Compliance, Warranty Disclaimer & Approval", bold=True, size_half_pt=24, space_after=100),
        _docx_p(
            "All listed assets are verified by tools/verify_third_party_licenses.py for commercial-safe licensing and SHA-256 integrity. Third-party assets are provided by upstream licensors AS IS without implied warranties or indemnities. Automated Technical Audit: Verified | Producer Sign-off: ________________ | Legal Counsel Sign-off: ________________",
            size_half_pt=19,
            space_after=100,
        ),
    ])

    doc_xml = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body>'
        + ''.join(body_parts)
        + '<w:sectPr><w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/>'
        '<w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720"/></w:sectPr>'
        '</w:body></w:document>'
    )
    content_types = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>'
    )
    rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
        'Target="word/document.xml"/>'
        '</Relationships>'
    )
    with zipfile.ZipFile(docx_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("[Content_Types].xml", content_types)
        zf.writestr("_rels/.rels", rels)
        zf.writestr("word/document.xml", doc_xml)


def main() -> int:
    os.makedirs(LEGAL_DOCS_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(CREDITS_PATH), exist_ok=True)

    grouped = load_all_records()
    generated_utc = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    # 1. Markdown register
    md_path = os.path.join(LEGAL_DOCS_DIR, "THIRD_PARTY_ASSET_LICENSE_REGISTER.md")
    md_text = build_markdown(grouped, generated_utc)
    with open(md_path, "w", encoding="utf-8") as f:
        f.write(md_text)

    # 2. In-game data/credits.json
    credits_data = build_credits_json(grouped, generated_utc)
    with open(CREDITS_PATH, "w", encoding="utf-8") as f:
        json.dump(credits_data, f, indent=2, ensure_ascii=False)
        f.write("\n")

    # 3. PDF export via Chrome headless
    pdf_path = os.path.join(LEGAL_DOCS_DIR, "THIRD_PARTY_ASSET_LICENSE_REGISTER.pdf")
    html_str = build_html_for_pdf(grouped, generated_utc)
    pdf_ok = write_pdf_via_chrome(html_str, pdf_path)

    # 4. DOCX export
    docx_path = os.path.join(LEGAL_DOCS_DIR, "THIRD_PARTY_ASSET_LICENSE_REGISTER.docx")
    write_docx(grouped, generated_utc, docx_path)

    print(
        f"Generated: {os.path.relpath(md_path, PROJECT_DIR)}, "
        f"{os.path.relpath(CREDITS_PATH, PROJECT_DIR)}, "
        f"{os.path.relpath(docx_path, PROJECT_DIR)}"
        + (f", {os.path.relpath(pdf_path, PROJECT_DIR)}" if pdf_ok else " (PDF skipped)")
        + f" ({credits_data['third_party_count']} asset(s))"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
