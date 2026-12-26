#!/usr/bin/env python3
"""
Automated Roblox Studio Runtime-Safety, Static Analysis & Regression Sandbox Audit.
Verifies every .luau file under roblox/src/ for real Roblox Studio crashes, cross-file
contract mismatches, security regressions, and First Sea guardrails.

Usage:
    python3 roblox/tests/sandbox_runtime_audit.py
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Set, Tuple

def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)

REPO_ROOT = Path(__file__).resolve().parents[2]
ROBLOX_ROOT = REPO_ROOT / "roblox"
SRC_ROOT = ROBLOX_ROOT / "src"
LUAC_BIN = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")
DEFAULT_PROJECT_JSON = ROBLOX_ROOT / "default.project.json"

CHECKS_PASSED = 0
CHECKS_TOTAL = 0
FAILURES: List[Tuple[str, str]] = []
WARNINGS: List[Tuple[str, str]] = []


def record(name: str, ok: bool, detail: str = "") -> None:
    global CHECKS_PASSED, CHECKS_TOTAL
    CHECKS_TOTAL += 1
    if ok:
        CHECKS_PASSED += 1
        print(f"  [PASS] {name}" + (f" — {detail}" if detail else ""))
    else:
        FAILURES.append((name, detail))
        print(f"  [FAIL] {name}" + (f" — {detail}" if detail else ""))


def warn(name: str, detail: str) -> None:
    WARNINGS.append((name, detail))
    print(f"  [WARN] {name} — {detail}")


def strip_luau_comments(source: str) -> List[str]:
    """Return lines with single-line and block Luau comments stripped (preserving line numbers)."""
    out_chars: List[str] = []
    i = 0
    n = len(source)
    in_str: str | None = None
    while i < n:
        ch = source[i]
        if in_str is not None:
            out_chars.append(ch)
            if ch == "\\" and i + 1 < n:
                out_chars.append(source[i + 1])
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        # Long comment --[=*[ ... ]=*]
        if ch == "-" and i + 1 < n and source[i + 1] == "-":
            m = re.match(r"--\[(=*)\[", source[i:])
            if m:
                eq = m.group(1)
                close_pat = f"]{eq}]"
                end = source.find(close_pat, i + len(m.group(0)))
                if end == -1:
                    chunk = source[i:]
                    out_chars.append("".join("\n" if c == "\n" else " " for c in chunk))
                    break
                end_pos = end + len(close_pat)
                chunk = source[i:end_pos]
                out_chars.append("".join("\n" if c == "\n" else " " for c in chunk))
                i = end_pos
                continue
            else:
                nl = source.find("\n", i)
                if nl == -1:
                    out_chars.append(" " * (n - i))
                    break
                out_chars.append(" " * (nl - i))
                i = nl
                continue
        if ch in ('"', "'"):
            in_str = ch
            out_chars.append(ch)
            i += 1
            continue
        out_chars.append(ch)
        i += 1
    return "".join(out_chars).splitlines()


def get_luau_files() -> List[Path]:
    return sorted(SRC_ROOT.rglob("*.luau"))


# ---------------------------------------------------------------------------
# 1. Full Luau Compilation Gate
# ---------------------------------------------------------------------------
def check_luau_compile(files: List[Path]) -> None:
    print("\n=== 1. Full Luau Compilation Gate ===")
    if not LUAC_BIN.exists():
        record("luau-compile binary present", False, f"Missing {LUAC_BIN}")
        return
    errors: List[str] = []
    for f in files:
        res = subprocess.run(
            [str(LUAC_BIN), "--binary", str(f)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
        )
        if res.returncode != 0:
            rel = f.relative_to(REPO_ROOT)
            errors.append(f"{rel}: {res.stderr.strip()}")
    record(
        f"Compile all {len(files)} .luau files via luau-compile --binary",
        len(errors) == 0,
        f"{len(files) - len(errors)}/{len(files)} OK" if not errors else "; ".join(errors[:5]),
    )


# ---------------------------------------------------------------------------
# 2. Roblox Studio Runtime Crash Traps
# ---------------------------------------------------------------------------
def check_runtime_crash_traps(files: List[Path], stripped: Dict[Path, List[str]]) -> None:
    print("\n=== 2. Roblox Studio Runtime Crash Traps ===")

    # 2a. Zero runtime Lighting.Technology assignments
    lighting_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\b[Ll]ighting\.Technology\s*=", line):
                lighting_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero runtime Lighting.Technology assignments",
        len(lighting_hits) == 0,
        "0 hits" if not lighting_hits else "; ".join(lighting_hits),
    )

    # 2b. Zero Enum.Material.Rock / Mud / Ground / Water on BaseParts (only allowed inside terrain:Fill*)
    bad_mat_hits: List[str] = []
    for f in files:
        lines = stripped[f]
        for idx, line in enumerate(lines, 1):
            if re.search(r"Enum\.Material\.(Rock|Mud|Ground|Water)\b", line):
                window = " ".join(lines[max(0, idx - 4) : min(len(lines), idx + 1)])
                is_terrain_fill = bool(re.search(r"[Tt]errain\s*:\s*Fill(Block|Ball|Cylinder|Wedge|Region)\s*\(", window))
                is_fill_arg = bool(re.search(r"Fill(Block|Ball|Cylinder|Wedge|Region)\s*\([^)]*Enum\.Material\.(Rock|Mud|Ground|Water)", window))
                if not (is_terrain_fill or is_fill_arg):
                    bad_mat_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero Enum.Material.Rock/Mud/Ground/Water on BaseParts (terrain:Fill* only)",
        len(bad_mat_hits) == 0,
        "0 illegal hits" if not bad_mat_hits else "; ".join(bad_mat_hits[:5]),
    )

    # 2b-bis. Zero Use2022Materials / Use2022MaterialsXml writes (removed v726 / RobloxScriptSecurity)
    mat2022_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\bUse2022Materials(Xml)?\b", line):
                mat2022_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    if DEFAULT_PROJECT_JSON.exists() and "Use2022Materials" in DEFAULT_PROJECT_JSON.read_text(encoding="utf-8"):
        mat2022_hits.append("default.project.json: Use2022Materials")
    record(
        "Zero Use2022Materials / Use2022MaterialsXml writes",
        len(mat2022_hits) == 0,
        "0 hits" if not mat2022_hits else "; ".join(mat2022_hits[:5]),
    )

    # 2b-ter. Zero PluginSecurity MaterialVariant map writes at runtime
    mv_map_hits: List[str] = []
    for f in files:
        lines = stripped[f]
        for idx, line in enumerate(lines, 1):
            if re.search(r"\.(ColorMap|NormalMap|RoughnessMap|MetalnessMap|ColorMapContent|NormalMapContent|RoughnessMapContent|MetalnessMapContent)\s*=", line):
                # Allow pcall-guarded Texture.ColorMapContent micro-grain overlay (not MaterialVariant)
                ctx = "\n".join(lines[max(0, idx - 10) : idx])
                if "ColorMapContent" in line and 'Instance.new("Texture")' in ctx and "pcall(" in ctx:
                    continue
                mv_map_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero runtime PluginSecurity MaterialVariant map writes",
        len(mv_map_hits) == 0,
        "0 MaterialVariant map writes (Texture overlay pcall-guarded)" if not mv_map_hits else "; ".join(mv_map_hits[:5]),
    )

    # 2b-quater. Zero invalid ProximityPrompt.KeyboardCode property accesses (must be KeyboardKeyCode)
    kb_code_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\.KeyboardCode\b", line):
                kb_code_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero invalid ProximityPrompt.KeyboardCode accesses (use KeyboardKeyCode)",
        len(kb_code_hits) == 0,
        "0 hits" if not kb_code_hits else f"{len(kb_code_hits)} hits: " + "; ".join(kb_code_hits[:5]),
    )

    # 2c. Zero UIStroke instances missing ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    missing_stroke_mode: List[str] = []
    for f in files:
        lines = stripped[f]
        for idx, line in enumerate(lines, 1):
            m = re.search(r"(\b[A-Za-z_][A-Za-z0-9_]*)\s*=\s*Instance\.new\(\s*[\"']UIStroke[\"']", line)
            if m:
                var = m.group(1)
                # Look forward up to 15 lines for var.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                window = "\n".join(lines[idx - 1 : min(len(lines), idx + 15)])
                if not re.search(rf"\b{re.escape(var)}\.ApplyStrokeMode\s*=\s*Enum\.ApplyStrokeMode\.Border\b", window):
                    missing_stroke_mode.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {var}")
            elif re.search(r"Instance\.new\(\s*[\"']UIStroke[\"']", line):
                # Inline/unnamed UIStroke
                window = "\n".join(lines[idx - 1 : min(len(lines), idx + 12)])
                if "ApplyStrokeMode" not in window:
                    missing_stroke_mode.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: (unnamed)")
    record(
        "Zero UIStroke missing ApplyStrokeMode = Border",
        len(missing_stroke_mode) == 0,
        "All UIStrokes set Border" if not missing_stroke_mode else "; ".join(missing_stroke_mode[:5]),
    )

    # 2c-bis. Zero glowing text (TextStrokeTransparency < 1)
    glow_text_hits: List[str] = []
    glow_pat = re.compile(
        r"\bTextStrokeTransparency\s*(?<!=)=(?!=)\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+))(?![A-Za-z0-9_.])"
    )
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            for m in glow_pat.finditer(line):
                if float(m.group(1)) < 1.0:
                    glow_text_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero glowing text (TextStrokeTransparency < 1)",
        len(glow_text_hits) == 0,
        "0 hits (all TextStrokeTransparency >= 1)"
        if not glow_text_hits
        else f"{len(glow_text_hits)} hits: " + "; ".join(glow_text_hits[:6]),
    )

    # 2d. Zero os.clock() < graceUntil mixed-clock bugs
    mixed_clock_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"os\.clock\(\)\s*[<>]=?\s*\w*grace\w*", line, re.IGNORECASE):
                mixed_clock_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
            elif re.search(r"\w*grace\w*\s*[<>]=?\s*os\.clock\(\)", line, re.IGNORECASE):
                mixed_clock_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero os.clock() vs graceUntil mixed-clock bugs",
        len(mixed_clock_hits) == 0,
        "0 hits" if not mixed_clock_hits else "; ".join(mixed_clock_hits),
    )

    # 2e. Zero undefined player.Character leaks inside client modals/scripts
    client_char_leaks: List[str] = []
    for f in files:
        if "src/client/" not in f.as_posix():
            continue
        text = "\n".join(stripped[f])
        lines = stripped[f]
        has_file_player = bool(re.search(r"\blocal\s+player\b", text))
        for idx, line in enumerate(lines, 1):
            if re.search(r"\bplayer\.Character\b", line):
                # Check if `player` is declared as a local or param inside file/nearby scope
                if not has_file_player:
                    # Check 25 lines up for function(..., player, ...) or local player
                    ctx = "\n".join(lines[max(0, idx - 30) : idx])
                    if not re.search(r"(function\s*[\w.:]*\([^)]*\bplayer\b|\blocal\s+player\b)", ctx):
                        client_char_leaks.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero undefined player.Character leaks in client scripts",
        len(client_char_leaks) == 0,
        "0 hits" if not client_char_leaks else "; ".join(client_char_leaks),
    )

    # 2f. Zero StreamingEnabled: true regression in default.project.json
    streaming_ok = False
    streaming_detail = ""
    if DEFAULT_PROJECT_JSON.exists():
        data = json.loads(DEFAULT_PROJECT_JSON.read_text(encoding="utf-8"))
        val = (
            data.get("tree", {})
            .get("Workspace", {})
            .get("$properties", {})
            .get("StreamingEnabled", None)
        )
        streaming_ok = val is False
        streaming_detail = f"StreamingEnabled={val}"
    else:
        streaming_detail = "default.project.json missing"
    record("StreamingEnabled is false in default.project.json", streaming_ok, streaming_detail)

    # 2g. Single TarosCharacterHighlight policy (zero duplicate highlight stacking)
    legacy_hl_names = ("TarosHakiHighlight", "TarosBusoStage5Rim", "ZoanHighlight")
    dup_hl_hits: List[str] = []
    canonical_hl_count = 0
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if "TarosCharacterHighlight" in line:
                canonical_hl_count += 1
            for legacy in legacy_hl_names:
                if re.search(rf"\.Name\s*=\s*[\"']{legacy}[\"']", line) or re.search(rf"FindFirstChild\(\s*[\"']{legacy}[\"']", line):
                    # Allow explicit cleanup Destroy() lines referencing legacy names
                    ctx = "\n".join(stripped[f][max(0, idx - 1) : min(len(stripped[f]), idx + 3)])
                    if "Destroy" in ctx and f'"{legacy}"' in line and ".Name =" not in line:
                        continue
                    dup_hl_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Single TarosCharacterHighlight policy (0 legacy duplicate highlights)",
        len(dup_hl_hits) == 0 and canonical_hl_count > 0,
        f"{canonical_hl_count} refs to TarosCharacterHighlight, 0 legacy creates"
        if not dup_hl_hits
        else "; ".join(dup_hl_hits[:5]),
    )

    # 2h. Zero deprecated TeleportService methods (must use TeleportAsync only)
    deprecated_tp_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"TeleportService\s*:\s*(Teleport|TeleportPartyAsync|TeleportToPlaceAsync)\s*\(", line):
                deprecated_tp_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero deprecated TeleportService calls (TeleportAsync only)",
        len(deprecated_tp_hits) == 0,
        "0 deprecated calls" if not deprecated_tp_hits else "; ".join(deprecated_tp_hits[:5]),
    )

    # 2i. Zero runtime Players.BanningEnabled writes & zero deprecated AnalyticsService:Fire* calls
    ban_prop_hits: List[str] = []
    deprecated_analytics_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\bBanningEnabled\s*=", line):
                ban_prop_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
            if re.search(r"AnalyticsService\s*:\s*Fire\w*\s*\(", line):
                deprecated_analytics_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero Players.BanningEnabled writes & deprecated AnalyticsService:Fire* calls",
        len(ban_prop_hits) == 0 and len(deprecated_analytics_hits) == 0,
        "0 BanningEnabled writes, 0 deprecated Fire* calls"
        if (not ban_prop_hits and not deprecated_analytics_hits)
        else "; ".join((ban_prop_hits + deprecated_analytics_hits)[:5]),
    )

    # 2j. RBAC Creator/Admin Self-Ban Guard + PlayerDataService processedReceipts/uiTheme sanitization
    rbac_path = SRC_ROOT / "server" / "AdminRBACService.luau"
    pds_path = SRC_ROOT / "server" / "PlayerDataService.luau"
    rbac_ok = False
    pds_ok = False
    detail_2j: List[str] = []
    if rbac_path.exists():
        rt = rbac_path.read_text(encoding="utf-8")
        has_guard = "isProtectedFromBan" in rt and "game.CreatorId" in rt
        guard_pos = rt.find("isProtectedFromBan(uid)")
        ban_pos = rt.find(":BanAsync(")
        rbac_ok = has_guard and guard_pos != -1 and ban_pos != -1 and guard_pos < ban_pos
        detail_2j.append(f"rbacGuard={rbac_ok}")
    else:
        detail_2j.append("AdminRBACService missing")
    if pds_path.exists():
        pt = pds_path.read_text(encoding="utf-8")
        pds_ok = (
            "processedReceipts: { [string]: boolean }" in pt
            and "def.processedReceipts[rid] = true" in pt
            and "ProfileSchema_v2.sanitizeUiTheme" in pt
        )
        detail_2j.append(f"pdsReceiptsAndTheme={pds_ok}")
    else:
        detail_2j.append("PlayerDataService missing")
    record(
        "RBAC Creator Self-Ban Guard & PlayerDataService processedReceipts/uiTheme",
        rbac_ok and pds_ok,
        ", ".join(detail_2j),
    )

    # 2k. Checkpoint 2: MasteryConfig, CombatStyleRegistry (6 Tier-1 Verits-only), LagCompService, Acoustic + HapticEffect
    mc_ok = (SRC_ROOT / "shared" / "MasteryConfig.luau").exists()
    lc_ok = (SRC_ROOT / "server" / "LagCompService.luau").exists()
    cs_path = SRC_ROOT / "shared" / "CombatStyleRegistry.luau"
    cs_ok = False
    vfx_ok = False
    cs_detail = "missing"
    if cs_path.exists():
        cst = cs_path.read_text(encoding="utf-8")
        tier1_blocks = re.findall(r"tier\s*=\s*1,[^}]+", cst)
        tarot_zero = sum(1 for b in tier1_blocks if re.search(r"tarotPrice\s*=\s*0\b", b))
        cs_ok = len(tier1_blocks) == 6 and tarot_zero == 6
        cs_detail = f"tier1={len(tier1_blocks)}/6 tarotZero={tarot_zero}/6"
    vfx_path = SRC_ROOT / "client" / "VfxController.luau"
    if vfx_path.exists():
        vt = vfx_path.read_text(encoding="utf-8")
        vfx_ok = "AcousticSimulationEnabled" in vt and "HapticEffect" in vt and "AudioEmitter" in vt
    record(
        "Checkpoint 2 (MasteryConfig, 6 Verits-only Tier-1 Styles, LagComp, SpatialAudio/Haptic)",
        mc_ok and lc_ok and cs_ok and vfx_ok,
        f"mc={mc_ok}, lc={lc_ok}, {cs_detail}, vfx={vfx_ok}",
    )

    # 2l. Checkpoint 2B: 63-Island Quest Atlas, #2 Consolidated Pathway & Apothecary Sanctum, Alchemy & Drop Resolver
    cp2b_paths = [
        SRC_ROOT / "shared" / "QuestAndAlchemyTypes.luau",
        SRC_ROOT / "shared" / "PathwaySanctumConfig.luau",
        SRC_ROOT / "shared" / "PotionRegistry.luau",
        SRC_ROOT / "shared" / "QuestGiverAtlas.luau",
        SRC_ROOT / "server" / "QuestService.luau",
        SRC_ROOT / "server" / "PathwayDivinerService.luau",
        SRC_ROOT / "server" / "PotionAlchemyService.luau",
        SRC_ROOT / "server" / "PotionDropResolver.luau",
        SRC_ROOT / "client" / "QuestAndApothecaryUI.luau",
    ]
    missing_2b = [p.name for p in cp2b_paths if not p.exists()]
    cfg_ok = False
    atlas_ok = False
    wb_ok = False
    cfg_path = SRC_ROOT / "shared" / "PathwaySanctumConfig.luau"
    if cfg_path.exists():
        ct = cfg_path.read_text(encoding="utf-8")
        cfg_ok = "PATHWAY_INITIATION_COST_VERITS = 5000" in ct
    atlas_path = SRC_ROOT / "shared" / "QuestGiverAtlas.luau"
    if atlas_path.exists():
        at = atlas_path.read_text(encoding="utf-8")
        atlas_ok = "assertEveryIslandAcrossAllSeasHasQuestGiver" in at and "63" in at
    wb_path = SRC_ROOT / "server" / "WorldBuilder.luau"
    if wb_path.exists():
        wbt = wb_path.read_text(encoding="utf-8")
        wb_ok = (
            'station = "PathwayGacha"' not in wbt
            and '"ApothecaryCauldron"' in wbt
            and '"PathwaySanctum"' in wbt
            and "Grand Chronicler Forsythe" in wbt
        )
    record(
        "Checkpoint 2B (9 files, 5000 V| Init, 63-Island Atlas, #0 clean & #2 Sanctum)",
        len(missing_2b) == 0 and cfg_ok and atlas_ok and wb_ok,
        f"missing={missing_2b}, init5000={cfg_ok}, atlas63={atlas_ok}, worldBuilder={wb_ok}",
    )

    # 2m. Checkpoint 2C: Developer Arsenal (Shinmei Fruit, Pathway #31, Seq 0 RBAC Lock & Pool Isolation)
    cp2c_paths = [
        SRC_ROOT / "shared" / "DevArsenalConfig.luau",
        SRC_ROOT / "server" / "AdminWhitelist.luau",
        SRC_ROOT / "server" / "DeveloperArsenalService.luau",
    ]
    missing_2c = [p.name for p in cp2c_paths if not p.exists()]
    rbac_txt = (SRC_ROOT / "server" / "AdminRBACService.luau").read_text(encoding="utf-8") if (SRC_ROOT / "server" / "AdminRBACService.luau").exists() else ""
    dev_txt = (SRC_ROOT / "server" / "DeveloperArsenalService.luau").read_text(encoding="utf-8") if (SRC_ROOT / "server" / "DeveloperArsenalService.luau").exists() else ""
    trd_txt = (SRC_ROOT / "server" / "TradingService.luau").read_text(encoding="utf-8") if (SRC_ROOT / "server" / "TradingService.luau").exists() else ""
    pds_txt = (SRC_ROOT / "server" / "PlayerDataService.luau").read_text(encoding="utf-8") if (SRC_ROOT / "server" / "PlayerDataService.luau").exists() else ""
    hooks_ok = (
        "isAuthorizedDeveloper" in rbac_txt
        and "canEvictTarget" in rbac_txt
        and "applyDeveloperTrueStun" in dev_txt
        and "cancelActiveTradeFor" in trd_txt
        and "ProfileDevStrip" in pds_txt
    )
    pool_leak_hits: List[str] = []
    for pf in files:
        if pf.name.startswith("Fruits_") or pf.name.startswith("Pathways_") or pf.name in ("WildFruitTreeService.luau", "QuestGiverAtlas.luau"):
            txt = "\n".join(stripped[pf])
            if "DevFruit_Shinmei" in txt or "DevPathway_GrayFogPillar" in txt:
                pool_leak_hits.append(pf.name)
    record(
        "Checkpoint 2C (DevArsenalConfig, AdminWhitelist, RBAC locks, zero public pool leak)",
        len(missing_2c) == 0 and hooks_ok and len(pool_leak_hits) == 0,
        f"missing={missing_2c}, hooks={hooks_ok}, poolLeaks={pool_leak_hits}",
    )

    # 2n. Checkpoint 3: 8 Equal-Odds Races, Tri-Tag Resonance, 135-stud Presence Suppression, 12 Sealed Relics & 6 Boss Archetypes
    cp3_paths = [
        SRC_ROOT / "shared" / "RaceRegistry.luau",
        SRC_ROOT / "shared" / "SealedRelicRegistry.luau",
        SRC_ROOT / "shared" / "SealedArtifactRegistry.luau",
        SRC_ROOT / "shared" / "BossArchetypeConfig.luau",
        SRC_ROOT / "server" / "PresenceSuppressionService.luau",
    ]
    missing_3 = [p.name for p in cp3_paths if not p.exists()]
    race_txt = (SRC_ROOT / "shared" / "RaceRegistry.luau").read_text(encoding="utf-8") if cp3_paths[0].exists() else ""
    rel_txt = (SRC_ROOT / "shared" / "SealedRelicRegistry.luau").read_text(encoding="utf-8") if cp3_paths[1].exists() else ""
    art_alias_txt = (SRC_ROOT / "shared" / "SealedArtifactRegistry.luau").read_text(encoding="utf-8") if cp3_paths[2].exists() else ""
    boss_txt = (SRC_ROOT / "shared" / "BossArchetypeConfig.luau").read_text(encoding="utf-8") if cp3_paths[3].exists() else ""
    sup_txt = (SRC_ROOT / "server" / "PresenceSuppressionService.luau").read_text(encoding="utf-8") if cp3_paths[4].exists() else ""
    rem_txt = (SRC_ROOT / "shared" / "Remotes.luau").read_text(encoding="utf-8") if (SRC_ROOT / "shared" / "Remotes.luau").exists() else ""
    race_ok = "REROLL_TAROT_COST = 150" in race_txt and len(re.findall(r'families\s*=\s*\{', race_txt)) == 8
    boss_drop_cnt = len(re.findall(r'sourceType\s*=\s*"Boss(?:Drop|OrBazaar)"', rel_txt))
    bazaar_cnt = len(re.findall(r'sourceType\s*=\s*"BossOrBazaar"', rel_txt))
    art_ok = (boss_drop_cnt == 12 and bazaar_cnt == 2 and "SealedRelicRegistry" in art_alias_txt)
    boss_arch_cnt = len(re.findall(r'titleBadge\s*=\s*"\[', boss_txt))
    boss_isl_cnt = len(re.findall(r'^\s*\[\d+\]\s*=\s*"[A-Za-z]+"', boss_txt, re.MULTILINE))
    boss_ok = (boss_arch_cnt == 6 and boss_isl_cnt == 20)
    sup_ok = "SUPPRESSION_RANGE = 135" in sup_txt and "areAllies" in sup_txt and "areMutualAllies" in sup_txt
    rem_ok = '"RaceArtifactAction"' in rem_txt
    record(
        "Checkpoint 3 (8 Races/150T, 12 Relics 12/2 + Alias, 6 Boss Archetypes #1-#20, 135-stud Suppression, RaceArtifactAction)",
        len(missing_3) == 0 and race_ok and art_ok and boss_ok and sup_ok and rem_ok,
        f"missing={missing_3}, raceOk={race_ok}, relics={boss_drop_cnt}/{bazaar_cnt}, boss={boss_arch_cnt}/{boss_isl_cnt}, sup={sup_ok}, remote={rem_ok}",
    )

    # 2o. Checkpoint 3B: 60 Boss Accessories, 12 Sealed Relics (Pity 8), ItemEffectCatalog, EquipmentStatAggregator Caps, Tooltip UI, 0.5x Potion Rates & ItemAction
    cp3b_paths = [
        SRC_ROOT / "shared" / "BossAccessoryRegistry.luau",
        SRC_ROOT / "shared" / "SealedRelicRegistry.luau",
        SRC_ROOT / "shared" / "ItemEffectCatalog.luau",
        SRC_ROOT / "shared" / "EquipmentStatAggregator.luau",
        SRC_ROOT / "client" / "ItemTooltipComponent.luau",
        SRC_ROOT / "shared" / "PotionRegistry.luau",
    ]
    missing_3b = [p.name for p in cp3b_paths if not p.exists()]
    bacc_txt = cp3b_paths[0].read_text(encoding="utf-8") if cp3b_paths[0].exists() else ""
    cat_txt = cp3b_paths[2].read_text(encoding="utf-8") if cp3b_paths[2].exists() else ""
    agg_txt = cp3b_paths[3].read_text(encoding="utf-8") if cp3b_paths[3].exists() else ""
    tip_txt = cp3b_paths[4].read_text(encoding="utf-8") if cp3b_paths[4].exists() else ""
    pot_txt = cp3b_paths[5].read_text(encoding="utf-8") if cp3b_paths[5].exists() else ""
    s1_cnt = len(re.findall(r'def\(\d+,\s*"acc_[^"]+",\s*"[^"]+",\s*1,', bacc_txt))
    s2_cnt = len(re.findall(r'def\(\d+,\s*"acc_[^"]+",\s*"[^"]+",\s*2,', bacc_txt))
    s3_cnt = len(re.findall(r'def\(\d+,\s*"acc_[^"]+",\s*"[^"]+",\s*3,', bacc_txt))
    bacc_ok = (s1_cnt == 26 and s2_cnt == 17 and s3_cnt == 17)
    rel_pity_ok = len(re.findall(r'hardPityKills\s*=\s*8\b', rel_txt)) == 12
    agg_ok = (
        "GLOBAL_COOLDOWN_REDUCTION_CAP = 0.28" in agg_txt
        and "GLOBAL_DAMAGE_RESISTANCE_CAP = 0.45" in agg_txt
        and "GLOBAL_BONUS_INSTINCT_DODGES_CAP = 5" in agg_txt
    )
    tip_ok = "TextStrokeTransparency = 1" in tip_txt and "Enum.ApplyStrokeMode.Border" in tip_txt
    pot_ok = "bossDropBaseRate = 0.225" in pot_txt and "BOSS_CONSOLATION_CHAR_CHANCE = 0.50" in pot_txt
    cat_ok = "validateCompleteness" in cat_txt and "BossAccessories = 60" in cat_txt and "Slot3Weapons = 40" in cat_txt
    item_rem_ok = '"ItemAction"' in rem_txt
    record(
        "Checkpoint 3B (60 BossAcc 26+17+17, 12 Relics Pity 8, Catalog, Aggregator Caps, Tooltip UI, 0.5x Potions, ItemAction)",
        len(missing_3b) == 0 and bacc_ok and rel_pity_ok and agg_ok and tip_ok and pot_ok and cat_ok and item_rem_ok,
        f"missing={missing_3b}, acc={s1_cnt}+{s2_cnt}+{s3_cnt}, relPity={rel_pity_ok}, agg={agg_ok}, tip={tip_ok}, pot={pot_ok}, cat={cat_ok}, rem={item_rem_ok}",
    )

    # 2p. Checkpoint 4: Niche Naval Architecture (14 vessels 9+5 / 5 unarmed + 9 armed, 7 turrets, 3 ammo, 5 weather cells, Gerstner 6-pt + #16 waterfall, EditableMesh fallback, NavalTurretHUD, Remotes)
    cp4_paths = [
        SRC_ROOT / "shared" / "NavalTypes.luau",
        SRC_ROOT / "shared" / "NavalVesselRegistry.luau",
        SRC_ROOT / "shared" / "SeaWeatherConfig.luau",
        SRC_ROOT / "shared" / "GerstnerWaveField.luau",
        SRC_ROOT / "shared" / "ProceduralShipBuilder.luau",
        SRC_ROOT / "client" / "NavalTurretHUD.luau",
        SRC_ROOT / "server" / "BoatBuilder.luau",
    ]
    missing_4 = [p.name for p in cp4_paths if not p.exists()]
    nv_txt = cp4_paths[1].read_text(encoding="utf-8") if cp4_paths[1].exists() else ""
    sw_txt = cp4_paths[2].read_text(encoding="utf-8") if cp4_paths[2].exists() else ""
    gw_txt = cp4_paths[3].read_text(encoding="utf-8") if cp4_paths[3].exists() else ""
    psb_txt = cp4_paths[4].read_text(encoding="utf-8") if cp4_paths[4].exists() else ""
    nhud_txt = cp4_paths[5].read_text(encoding="utf-8") if cp4_paths[5].exists() else ""
    bb_txt = cp4_paths[6].read_text(encoding="utf-8") if cp4_paths[6].exists() else ""
    v_ids = re.findall(r'\bid\s*=\s*"(Ship_[^"]+)"', nv_txt)
    unarmed_cnt = len(re.findall(r'isArmed\s*=\s*false', nv_txt))
    armed_cnt = len(re.findall(r'isArmed\s*=\s*true', nv_txt))
    turret_ok = all(k in nv_txt for k in ("GatlingRivet", "OperaCulverin", "SwivelCarbine", "TwinAutocannon", "TeslaRailLance", "ArmillaryMortar", "HarpoonBallista"))
    ammo_ok = all(k in nv_txt for k in ('"Iron"', '"Chain"', '"Grape"'))
    weather_ok = all(k in sw_txt for k in ("Calm", "BacklundSquall", "SaltFogVeil", "StormChoirTempest", "AstralMaelstrom"))
    gw_ok = "--!native" in gw_txt and "sample6PointHull" in gw_txt and "evaluateWaterfallSpline" in gw_txt
    psb_ok = "CreateEditableMesh" in psb_txt and "MAX_EDITABLE_TRIS = 6500" in psb_txt and "TextStrokeTransparency = 1" in psb_txt
    nhud_ok = "InputContext" in nhud_txt and "PreRender" in nhud_txt and "TextStrokeTransparency = 1" in nhud_txt
    bb_clean = "TextStrokeTransparency = 0.4" not in bb_txt
    cp4_rem_ok = '"NavalAction"' in rem_txt and '"WeatherSync"' in rem_txt
    record(
        "Checkpoint 4 (14 Vessels 5U/9A, 7 Turrets, 3 Ammo, 5 Weather, Gerstner 6pt+#16, EditableMesh, NavalTurretHUD, Remotes)",
        len(missing_4) == 0 and len(v_ids) == 14 and unarmed_cnt == 5 and armed_cnt == 9
        and turret_ok and ammo_ok and weather_ok and gw_ok and psb_ok and nhud_ok and bb_clean and cp4_rem_ok,
        f"missing={missing_4}, ships={len(v_ids)}({unarmed_cnt}U/{armed_cnt}A), tur={turret_ok}, ammo={ammo_ok}, w={weather_ok}, gw={gw_ok}, psb={psb_ok}, hud={nhud_ok}, bb={bb_clean}, rem={cp4_rem_ok}",
    )

    # 2q. Checkpoint 5: Secret Orders (5k V|, 30 members, ship tint, auto-ally), 15m PvP Mercy Shield + 10% Aura Contracts, #0 DPS Dummy & 8-Tab Discovery Codex
    cp5_paths = [
        SRC_ROOT / "shared" / "SecretOrderConfig.luau",
        SRC_ROOT / "shared" / "DiscoveryCodexConfig.luau",
        SRC_ROOT / "server" / "SocialCodexService.luau",
        SRC_ROOT / "client" / "SocialAndCodexUI.luau",
    ]
    missing_5 = [p.name for p in cp5_paths if not p.exists()]
    soc_cfg_txt = cp5_paths[0].read_text(encoding="utf-8") if cp5_paths[0].exists() else ""
    cdx_cfg_txt = cp5_paths[1].read_text(encoding="utf-8") if cp5_paths[1].exists() else ""
    soc_srv_txt = cp5_paths[2].read_text(encoding="utf-8") if cp5_paths[2].exists() else ""
    soc_ui_txt = cp5_paths[3].read_text(encoding="utf-8") if cp5_paths[3].exists() else ""
    ord_ok = (
        "CREATION_FEE_VERITS = 5000" in soc_cfg_txt
        and "MAX_MEMBERS = 30" in soc_cfg_txt
        and "PVP_MERCY_SHIELD_SEC = 900" in soc_cfg_txt
        and "BOUNTY_AURA_BONUS_PCT = 0.10" in soc_cfg_txt
    )
    cdx_ok = all(t in cdx_cfg_txt for t in ('"Islands"', '"Bosses"', '"Accessories"', '"Relics"', '"Fruits"', '"Pathways"', '"Ships"', '"Titles"')) and "codex_100" in cdx_cfg_txt
    srv_ok = "applyHeraldryTintToShip" in soc_srv_txt and "spawnTrainingDummy" in soc_srv_txt and "damageDummyInRadius" in soc_srv_txt and "onPvpKill" in soc_srv_txt
    ui_ok = "TextStrokeTransparency = 1" in soc_ui_txt and "Enum.ApplyStrokeMode.Border" in soc_ui_txt
    cp5_rem_ok = '"SocialCodexAction"' in rem_txt and '"SocialCodexSync"' in rem_txt
    record(
        "Checkpoint 5 (Secret Orders 5kV|/30, 15m Mercy + 10% Aura Bounty, #0 DPS Dummy, 8-Tab Codex, SocialCodexAction)",
        len(missing_5) == 0 and ord_ok and cdx_ok and srv_ok and ui_ok and cp5_rem_ok,
        f"missing={missing_5}, ord={ord_ok}, cdx={cdx_ok}, srv={srv_ok}, ui={ui_ok}, rem={cp5_rem_ok}",
    )

    # 2r. Checkpoint 6: 156-Title Registry (#001-#153 + 3 Admin), Live Feature Unlocks, EditableMesh Zoan/VFX Fallback & 5 PBR Overlays
    title_reg_txt = (SRC_ROOT / "shared" / "TitleRegistry.luau").read_text(encoding="utf-8")
    title_srv_txt = (SRC_ROOT / "server" / "TitleService.luau").read_text(encoding="utf-8")
    zoan_txt = (SRC_ROOT / "server" / "ZoanRigBuilder.luau").read_text(encoding="utf-8")
    vfx_txt = (SRC_ROOT / "client" / "VfxController.luau").read_text(encoding="utf-8")
    pbr_init_txt = (SRC_ROOT / "client" / "PbrMaterialInit.client.luau").read_text(encoding="utf-8")
    title_ids = re.findall(r'id\s*=\s*"(t\d+|t_admin_\w+)"', title_reg_txt)
    titles_ok = len(title_ids) == 156 and '"t106"' in title_reg_txt and '"t145"' in title_reg_txt
    hooks_ok = "checkFeatureUnlocks" in title_srv_txt and "t145" in title_srv_txt
    zoan_em_ok = "CreateEditableMesh" in zoan_txt and "createSculptedOverlayPart" in zoan_txt
    vfx_em_ok = "CreateEditableMesh" in vfx_txt and "hasEditableRingMesh" in vfx_txt
    pbr5_ok = all(t in pbr_init_txt for t in ("PbrHeroTimber", "PbrHeroStone", "PbrHeroMetal", "PbrHeroBrass", "PbrHeroCanvas"))
    record(
        "Checkpoint 6 (156 Titles, Feature Unlock Hooks, EditableMesh Zoan/VFX Fallback, 5 PBR Micro-Grain Overlays)",
        titles_ok and hooks_ok and zoan_em_ok and vfx_em_ok and pbr5_ok,
        f"titles={len(title_ids)}, hooks={hooks_ok}, zoanEM={zoan_em_ok}, vfxEM={vfx_em_ok}, pbr5={pbr5_ok}",
    )


# ---------------------------------------------------------------------------
# 3. Cross-File Contract & Security Regression Checks
# ---------------------------------------------------------------------------
def build_module_index(files: List[Path]) -> Dict[str, Path]:
    """Map canonical dotted paths like 'shared.StatConfig' to file paths."""
    idx: Dict[str, Path] = {}
    for f in files:
        rel = f.relative_to(SRC_ROOT).with_suffix("")
        dotted = ".".join(rel.parts)
        idx[dotted] = f
    return idx


def resolve_require_expr(expr: str, source_file: Path, mod_index: Dict[str, Path]) -> Tuple[Path | None, str]:
    """Best-effort resolver for Roblox Luau require(...) expressions."""
    e = expr.strip()

    # Pattern 1: normalize :WaitForChild("Foo") / :FindFirstChild("Foo") -> .Foo
    def extract_chain(s: str) -> List[str]:
        parts: List[str] = []
        norm = re.sub(r":(?:WaitForChild|FindFirstChild)\(\s*[\"']([^\"']+)[\"']\s*\)", r".\1", s)
        norm = re.sub(r"\s+", "", norm)
        for seg in norm.split("."):
            if seg:
                parts.append(seg)
        return parts

    parts = extract_chain(e)
    if not parts:
        return None, e

    # Handle script.Parent... directly
    # In Roblox, a Script/ModuleScript's `script.Parent` IS its containing folder (`source_file.parent`).
    if parts[0] == "script":
        cur = source_file.parent
        i = 1
        if i < len(parts) and parts[i] == "Parent":
            i += 1
            while i < len(parts) and parts[i] == "Parent":
                cur = cur.parent
                i += 1
        target_rel = parts[i:]
        if not target_rel:
            return None, e
        try:
            rel_base = cur.relative_to(SRC_ROOT)
            dotted = ".".join(list(rel_base.parts) + target_rel)
            return mod_index.get(dotted), dotted
        except ValueError:
            return None, e

    # Strip known service/alias roots
    if parts[0] == "ReplicatedStorage" and len(parts) >= 2 and parts[1] == "Shared":
        dotted = ".".join(["shared"] + parts[2:])
        return mod_index.get(dotted), dotted
    if parts[0] == "ServerScriptService" and len(parts) >= 2 and parts[1] == "Server":
        dotted = ".".join(["server"] + parts[2:])
        return mod_index.get(dotted), dotted
    if parts[0] == "StarterPlayer" and "Client" in parts:
        ci = parts.index("Client")
        dotted = ".".join(["client"] + parts[ci + 1 :])
        return mod_index.get(dotted), dotted
    if parts[0] == "Shared":
        dotted = ".".join(["shared"] + parts[1:])
        return mod_index.get(dotted), dotted
    if parts[0] == "Server":
        dotted = ".".join(["server"] + parts[1:])
        return mod_index.get(dotted), dotted
    if parts[0] == "Client":
        dotted = ".".join(["client"] + parts[1:])
        return mod_index.get(dotted), dotted

    # Fallback: alias variable like `Shared.X` or `FruitsFolder.X`
    if len(parts) >= 2:
        for prefix in ("shared", "server", "client", "shared.Fruits", "shared.Pathways"):
            dotted = f"{prefix}." + ".".join(parts[1:])
            if dotted in mod_index:
                return mod_index[dotted], dotted
        # Last segment fallback if unique
        last = parts[-1]
        matches = [p for k, p in mod_index.items() if k.endswith(f".{last}")]
        if len(matches) == 1:
            return matches[0], str(matches[0].relative_to(SRC_ROOT))

    return None, e


def check_requires_and_cycles(files: List[Path], stripped: Dict[Path, List[str]]) -> None:
    print("\n=== 3. Cross-File Contract & Security Regression Checks ===")
    mod_index = build_module_index(files)
    graph: Dict[Path, Set[Path]] = {f: set() for f in files}
    unresolved: List[str] = []
    total_requires = 0

    for f in files:
        # Also harvest simple variable aliases like `local Shared = ReplicatedStorage:WaitForChild("Shared")`
        aliases: Dict[str, str] = {}
        for line in stripped[f]:
            am = re.match(r"\s*local\s+(\w+)\s*=\s*(.+)$", line)
            if am:
                var, rhs = am.group(1), am.group(2).strip()
                if any(k in rhs for k in ("Shared", "Server", "Client", "script.Parent", "Fruits", "Pathways")):
                    if "require(" not in rhs and not rhs.startswith("script.Parent"):
                        aliases[var] = rhs

        for idx, line in enumerate(stripped[f], 1):
            for m in re.finditer(r"\brequire\(\s*([^()]+(?:\([^()]*\)[^()]*)*)\)", line):
                expr = m.group(1).strip()
                # Skip type/comment artifacts or dynamic `require(child)`
                if re.match(r"^[a-zA-Z_][a-zA-Z0-9_]*$", expr):
                    continue
                total_requires += 1
                # Expand leading alias if present (never expand `script`)
                expanded = expr
                lead = re.match(r"^(\w+)", expr)
                if lead and lead.group(1) != "script" and lead.group(1) in aliases:
                    expanded = aliases[lead.group(1)] + expr[len(lead.group(1)) :]
                target, label = resolve_require_expr(expanded, f, mod_index)
                if target is None:
                    unresolved.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: require({expr}) -> {label}")
                else:
                    graph[f].add(target)

    record(
        f"All {total_requires} require(...) calls resolve to real modules",
        len(unresolved) == 0,
        f"{total_requires}/{total_requires} resolved" if not unresolved else "; ".join(unresolved[:5]),
    )

    # DFS cycle detection
    cycles: List[str] = []
    color: Dict[Path, int] = {f: 0 for f in files}  # 0=white, 1=gray, 2=black
    stack: List[Path] = []

    def dfs(node: Path) -> None:
        color[node] = 1
        stack.append(node)
        for nxt in sorted(graph[node]):
            if color[nxt] == 1:
                ci = stack.index(nxt)
                cyc = " -> ".join(p.name for p in stack[ci:] + [nxt])
                cycles.append(cyc)
            elif color[nxt] == 0:
                dfs(nxt)
        stack.pop()
        color[node] = 2

    for f in files:
        if color[f] == 0:
            dfs(f)

    record(
        "Zero circular require() dependency cycles",
        len(cycles) == 0,
        "0 cycles" if not cycles else "; ".join(cycles[:3]),
    )


def check_remotes(files: List[Path], stripped: Dict[Path, List[str]]) -> None:
    remotes_file = SRC_ROOT / "shared" / "Remotes.luau"
    text = "\n".join(stripped[remotes_file])
    m = re.search(r"local\s+EVENT_NAMES\s*=\s*\{(.*?)\}", text, re.DOTALL)
    if not m:
        record("Remotes.luau EVENT_NAMES parsed", False, "Could not locate EVENT_NAMES table")
        return
    declared: Set[str] = set(re.findall(r"[\"']([A-Za-z0-9_]+)[\"']", m.group(1)))
    missing: List[str] = []
    refs_count = 0
    for f in files:
        if f == remotes_file:
            continue
        for idx, line in enumerate(stripped[f], 1):
            for rm in re.finditer(r"Remotes\.getEvent\(\s*[\"']([^\"']+)[\"']\s*\)", line):
                name = rm.group(1)
                refs_count += 1
                if name not in declared:
                    missing.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {name}")
    record(
        f"All {refs_count} Remotes.getEvent() calls exist in Remotes.luau",
        len(missing) == 0,
        f"{len(declared)} declared, 0 missing" if not missing else "; ".join(missing),
    )


def check_service_contracts(stripped: Dict[Path, List[str]]) -> None:
    # TradingService.luau: guards loadFailed before atomic swap & uses Invite/AcceptInvite
    trading = SRC_ROOT / "server" / "TradingService.luau"
    t_text = "\n".join(stripped[trading])
    has_load_failed = "loadFailed" in t_text
    has_invite = bool(re.search(r"[\"']Invite[\"']", t_text))
    has_accept_invite = bool(re.search(r"[\"']AcceptInvite[\"']", t_text))
    record(
        "TradingService guards loadFailed & uses Invite/AcceptInvite",
        has_load_failed and has_invite and has_accept_invite,
        f"loadFailed={has_load_failed}, Invite={has_invite}, AcceptInvite={has_accept_invite}",
    )

    # AllyService.luau: mutual Allies + stacking +6% self / +3% diminished radiated Duo-Pathway Synergy (zero non-ally buff)
    ally = SRC_ROOT / "server" / "AllyService.luau"
    pathway_reg = SRC_ROOT / "shared" / "Pathways" / "PathwayRegistry.luau"
    a_text = "\n".join(stripped[ally])
    pr_text = "\n".join(stripped[pathway_reg])
    has_mutual = bool(re.search(r"areAllies", a_text))
    has_self_006 = bool(re.search(r"PARTY_DUO_SELF_BONUS\s*=\s*0\.06\b", pr_text))
    has_rad_003 = bool(re.search(r"PARTY_DUO_RADIATED_BONUS\s*=\s*0\.03\b", pr_text))
    has_compute_fn = "computeDuoResonance" in a_text
    has_ally_gate = bool(re.search(r"if\s+ally\s*~=\s*player.*?AllyService\.areAllies\(player,\s*ally\)", a_text))
    record(
        "AllyService enforces mutual Allies & stacking +6%/+3% Duo-Pathway Synergy",
        has_mutual and has_self_006 and has_rad_003 and has_compute_fn and has_ally_gate,
        f"mutual={has_mutual}, self006={has_self_006}, rad003={has_rad_003}, computeDuo={has_compute_fn}, allyGate={has_ally_gate}",
    )

    # Main.server.luau contracts
    main_srv = SRC_ROOT / "server" / "Main.server.luau"
    m_text = "\n".join(stripped[main_srv])
    m_lines = stripped[main_srv]

    has_gun_mult = "derived.gunMult" in m_text
    record(
        "Main.server uses derived.gunMult for Guns",
        has_gun_mult,
        "Found derived.gunMult" if has_gun_mult else "Missing derived.gunMult",
    )

    has_last_stand_gate = bool(
        re.search(r"last_stand.*?(?:hpRatio\s*>\s*0\.20?\b|<=\s*0\.20?\b)", m_text)
        or (re.search(r"last_stand", m_text) and re.search(r"hpRatio\s*>\s*0\.20?\s*then\s*\n\s*passiveBonus\s*=\s*0", m_text))
    )
    record(
        "Main.server enforces <= 0.20 HP gate on last_stand",
        has_last_stand_gate,
        "Found last_stand strictly gated on HP <= 0.20" if has_last_stand_gate else "Missing <= 0.20 gate near last_stand",
    )

    # Check currency deducted AFTER setActivePathway succeeds (delegated to PathwayDivinerService.luau)
    deduct_after_ok = False
    pds_div = SRC_ROOT / "server" / "PathwayDivinerService.luau"
    div_lines = stripped[pds_div] if pds_div in stripped else m_lines
    for idx, line in enumerate(div_lines):
        if "setActivePathway" in line:
            window_before = "\n".join(div_lines[max(0, idx - 6) : idx])
            window_after = "\n".join(div_lines[idx : min(len(div_lines), idx + 20)])
            if re.search(r"(verits|tarots)\s*-=", window_after, re.IGNORECASE) or re.search(
                r"spend(Verits|Tarots)", window_after, re.IGNORECASE
            ):
                if not re.search(r"spend(Verits|Tarots)", window_before, re.IGNORECASE):
                    deduct_after_ok = True
                    break
    record(
        "PathwayDivinerService deducts currency AFTER setActivePathway succeeds",
        deduct_after_ok,
        "Verified post-success deduction" if deduct_after_ok else "Could not confirm post-success deduction",
    )

    # Spatial culling on CombatFeedback
    has_cf_cull = bool(
        re.search(r"CombatFeedback", m_text)
        and re.search(r"(Magnitude\s*<=?\s*\d+|fireCombatFeedbackNearby|fireNearby)", m_text)
    )
    record(
        "Main.server uses spatial culling on CombatFeedback",
        has_cf_cull,
        "Found nearby/magnitude-culled CombatFeedback dispatch" if has_cf_cull else "Missing spatial culling on CombatFeedback",
    )


def check_first_sea_guardrails(files: List[Path], stripped: Dict[Path, List[str]]) -> None:
    print("\n=== 4. Strict First Sea Guardrails ===")

    # 4a. Zero "Carrots" outside legacy migration fallback in PlayerDataService.luau
    carrot_hits: List[str] = []
    for f in files:
        if f.name == "PlayerDataService.luau":
            continue
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\"Carrots\"|'Carrots'|\bCarrots\b", line):
                carrot_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        'Zero "Carrots" outside PlayerDataService.luau legacy fallback',
        len(carrot_hits) == 0,
        "0 hits" if not carrot_hits else "; ".join(carrot_hits[:5]),
    )

    # 4b. Zero Raids in code
    raid_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\b(Raid|Raids|StartRaid|RaidService|RaidBoss)\b", line):
                raid_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero Raids references in src/",
        len(raid_hits) == 0,
        "0 hits" if not raid_hits else "; ".join(raid_hits[:5]),
    )

    # 4c. Zero creatures/animals spawned (excluding Zoan fruit/form names & UI strings)
    creature_hits: List[str] = []
    for f in files:
        if "Fruits_" in f.name or "DevilFruit" in f.name or f.name in ("TitleRegistry.luau", "Pathways_01_10.luau", "Pathways_11_20.luau", "Pathways_21_30.luau", "WeaponsCatalog.luau", "AccessoriesAndPassives.luau"):
            continue
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\b(SpawnAnimal|SpawnCreature|SeaBeast|WildlifeService|WolfNpc|PetSystem)\b", line):
                creature_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero creature/animal spawners in src/",
        len(creature_hits) == 0,
        "0 hits" if not creature_hits else "; ".join(creature_hits[:5]),
    )

    # 4d. Zero human voice tracks
    voice_hits: List[str] = []
    for f in files:
        for idx, line in enumerate(stripped[f], 1):
            if re.search(r"\b(VoiceTrack|VocalSound|SpeechAudio|HumanVoice|DialogueVoice)\b", line, re.IGNORECASE):
                voice_hits.append(f"{f.relative_to(ROBLOX_ROOT)}:{idx}: {line.strip()}")
    record(
        "Zero human voice tracks in src/",
        len(voice_hits) == 0,
        "0 hits" if not voice_hits else "; ".join(voice_hits[:5]),
    )

    # 4e. Zero git edits outside allowed dirs & zero edits to protected files
    git_res = subprocess.run(
        ["git", "-c", "core.quotepath=false", "status", "--porcelain", "-uall"],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
    )
    allowed_prefixes = ("roblox/", ".agent/skills/", ".agents/")
    forbidden_exact = {
        "roblox/src/shared/AccessoriesAndPassives.luau",
        "vercel.json",
    }
    forbidden_prefixes = (
        "site/",
        "lotm_vertical_slice/",
    )
    outside_edits: List[str] = []
    if git_res.returncode == 0:
        for raw_line in git_res.stdout.splitlines():
            if len(raw_line) < 4:
                continue
            path_expr = raw_line[3:]
            candidates = (
                [p.strip().strip('"') for p in path_expr.split(" -> ", 1)]
                if " -> " in path_expr
                else [path_expr.strip().strip('"')]
            )
            for path_part in candidates:
                norm_path = path_part.replace("\\", "/")
                is_forbidden = (
                    norm_path in forbidden_exact
                    or Path(norm_path).name == "AccessoriesAndPassives.luau"
                    or any(norm_path.startswith(fp) for fp in forbidden_prefixes)
                )
                is_allowed = any(norm_path.startswith(ap) for ap in allowed_prefixes)
                if is_forbidden or not is_allowed:
                    outside_edits.append(norm_path)
    else:
        outside_edits.append(f"git status failed (rc={git_res.returncode})")
    record(
        "Zero git edits outside roblox/, .agent/skills/, and .agents/ (and zero protected file edits)",
        len(outside_edits) == 0,
        "All changes strictly inside allowed paths (roblox/ excl. AccessoriesAndPassives.luau, .agent/skills/, .agents/)"
        if not outside_edits
        else "; ".join(outside_edits[:5]),
    )


def main() -> int:
    print("=" * 72)
    print("LEGENDS OF THE TAROS — SANDBOX RUNTIME-SAFETY & REGRESSION AUDIT")
    print("=" * 72)

    files = get_luau_files()
    stripped: Dict[Path, List[str]] = {
        f: strip_luau_comments(f.read_text(encoding="utf-8")) for f in files
    }

    check_luau_compile(files)
    check_runtime_crash_traps(files, stripped)
    check_requires_and_cycles(files, stripped)
    check_remotes(files, stripped)
    check_service_contracts(stripped)
    check_first_sea_guardrails(files, stripped)

    print("\n" + "=" * 72)
    print(f"SUMMARY: {CHECKS_PASSED}/{CHECKS_TOTAL} checks passed ({len(FAILURES)} failed)")
    if FAILURES:
        print("\nFAILURES:")
        for name, detail in FAILURES:
            print(f"  - {name}: {detail}")
    print("=" * 72)
    return 0 if not FAILURES else 1


if __name__ == "__main__":
    sys.exit(main())
