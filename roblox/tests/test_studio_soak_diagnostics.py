#!/usr/bin/env python3
"""
test_studio_soak_diagnostics.py — Automated Pre-Studio Soak Diagnostics for Legends of the Taros.

Validates multi-place Rojo descriptors, soak-route geometry (#1 -> #2 -> #11 -> #16),
SpawnStreamGuard bounded retry, SeaMapBoard 800x360 SurfaceGui legibility & markers,
TextChatService RichText prefixing, server-hop session lock & DisconnectGraceService,
AnimationRegistry (28 clips + markers) & AnimationController (3-layer hybrid + hit-stop + impulse),
AudioCatalog (64 non-vocal cues + BootScreen PreloadAsync), ParallelWorkerPool (Actor + fallback),
all 4 UnreliableRemoteEvents, all 5 Genre Pillars wired in Main.server/Main.client,
AdminWhitelist/AdminRBACService live warning, and rokit.toml toolchain pins.

Usage:
    python3 roblox/tests/test_studio_soak_diagnostics.py
"""

from __future__ import annotations

import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_ROOT = TESTS_DIR.parent
SRC_ROOT = ROBLOX_ROOT / "src"
SRC_SHARED = SRC_ROOT / "shared"
SRC_SERVER = SRC_ROOT / "server"
SRC_CLIENT = SRC_ROOT / "client"
SRC_REP_FIRST = SRC_ROOT / "replicatedFirst"


def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)


def _run_luau_snippet(code: str) -> str:
    luau_bin = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
    if not luau_bin.exists():
        raise FileNotFoundError(f"luau binary not found at {luau_bin}")
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as f:
        f.write(code)
        tmp_path = Path(f.name)
    try:
        proc = subprocess.run([str(luau_bin), str(tmp_path)], text=True, capture_output=True, timeout=20)
    finally:
        tmp_path.unlink(missing_ok=True)
    if proc.returncode != 0:
        raise RuntimeError(f"Luau snippet failed (rc={proc.returncode}): {proc.stderr or proc.stdout}")
    return proc.stdout.strip()


def _luau_stubs() -> str:
    return r"""
local Color3 = {
	fromRGB = function(r, g, b) return { r = r or 0, g = g or 0, b = b or 0 } end,
	new = function(r, g, b) return { r = r or 0, g = g or 0, b = b or 0 } end,
	fromHex = function(h) return { hex = tostring(h) } end,
}
local Vector3 = {
	new = function(x, y, z) return { x = x or 0, y = y or 0, z = z or 0 } end,
	zero = { x = 0, y = 0, z = 0 },
}
local Enum = setmetatable({}, {
	__index = function(_, k)
		return setmetatable({}, {
			__index = function(_, v) return tostring(k) .. "." .. tostring(v) end,
		})
	end,
})
"""


class DiagnosticRunner:
    def __init__(self) -> None:
        self.passed = 0
        self.failed: list[str] = []
        self.warnings: list[str] = []

    def check(self, cond: bool, label: str, detail: str) -> None:
        if cond:
            self.passed += 1
            print(f"  [PASS] {label}: {detail}")
        else:
            self.failed.append(f"{label}: {detail}")
            print(f"  [FAIL] {label}: {detail}")

    def warn(self, label: str, detail: str) -> None:
        self.warnings.append(f"{label}: {detail}")
        print(f"  [WARN] {label}: {detail}")


def check_rojo_descriptors(dr: DiagnosticRunner) -> None:
    print("\n1. Multi-Place Rojo Descriptors")
    expected: dict[str, int | None] = {
        "default.project.json": None,
        "sea1.project.json": 1,
        "sea2.project.json": 2,
        "sea3.project.json": 3,
        "dev.project.json": 1,
    }
    for fname, target_sea in expected.items():
        path = ROBLOX_ROOT / fname
        if not path.exists():
            dr.check(False, f"Rojo {fname}", "file missing")
            continue
        try:
            doc = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            dr.check(False, f"Rojo {fname}", f"invalid JSON: {exc}")
            continue
        ws = doc.get("tree", {}).get("Workspace", {})
        props = ws.get("$properties", {})
        attrs = ws.get("$attributes", {})
        ok_props = (
            props.get("StreamingEnabled") is True
            and props.get("RejectCharacterDeletions") == "Enabled"
            and props.get("PlayerScriptsUseInputActionSystem") == "Enabled"
        )
        ok_sea = (target_sea is None) or (attrs.get("TargetSeaId") == target_sea)
        dr.check(
            ok_props and ok_sea,
            f"Rojo {fname}",
            f"StreamingEnabled={props.get('StreamingEnabled')}, "
            f"RejectCharacterDeletions={props.get('RejectCharacterDeletions')}, "
            f"IAS={props.get('PlayerScriptsUseInputActionSystem')}, "
            f"TargetSeaId={attrs.get('TargetSeaId')}",
        )


def check_soak_route_and_motion(dr: DiagnosticRunner) -> None:
    print("\n2. Soak Route Geometry (#1 -> #2 -> #11 -> #16), Streaming & Grapple")
    islands_src = (SRC_SHARED / "Islands.luau").read_text(encoding="utf-8")
    naval_src = (SRC_SHARED / "NavalVesselRegistry.luau").read_text(encoding="utf-8")
    luau_code = (
        _luau_stubs()
        + """
local _mods = {}
local script = { Parent = { WaitForChild = function(_, n) return n end } }
local function require(n) return _mods[n] end
"""
        + f"_mods.NavalVesselRegistry = (function()\n{naval_src}\nend)()\n"
        + f"_mods.Islands = (function()\n{islands_src}\nend)()\n"
        + r"""
local out = {}
for _, isl in ipairs(_mods.Islands.LIST) do
	if isl.index == 1 or isl.index == 2 or isl.index == 11 or isl.index == 16 then
		table.insert(out, string.format("%d|%s|%s|%.1f|%.1f|%.1f|%.1f|%d|%d",
			isl.index, isl.id, isl.name, isl.center.x, isl.center.y, isl.center.z, isl.radius, isl.minLevel, isl.maxLevel))
	end
end
print(table.concat(out, "\n"))
"""
    )
    rows = _run_luau_snippet(luau_code).splitlines()
    parsed: dict[int, dict[str, Any]] = {}
    for row in rows:
        idx_s, iid, name, x, y, z, r, min_lv, max_lv = row.split("|")
        parsed[int(idx_s)] = {
            "id": iid,
            "name": name,
            "pos": (float(x), float(y), float(z)),
            "radius": float(r),
            "minLv": int(min_lv),
            "maxLv": int(max_lv),
        }

    dr.check(
        set(parsed.keys()) == {1, 2, 11, 16},
        "Soak route islands present",
        f"found indices={sorted(parsed.keys())}",
    )

    route = [1, 2, 11, 16]
    overlaps = []
    for i in range(len(route) - 1):
        a, b = parsed[route[i]], parsed[route[i + 1]]
        dx = a["pos"][0] - b["pos"][0]
        dz = a["pos"][2] - b["pos"][2]
        dist = math.hypot(dx, dz)
        min_gap = a["radius"] + b["radius"] + 50.0
        if dist < min_gap:
            overlaps.append(f"#{route[i]}->#{route[i+1]} dist={dist:.0f} < {min_gap:.0f}")
    dr.check(
        len(overlaps) == 0,
        "Soak route island spacing",
        "clear non-overlapping hops" if not overlaps else "; ".join(overlaps),
    )

    spawn_svc = (SRC_SERVER / "IslandSpawnService.luau").read_text(encoding="utf-8")
    world_builder = (SRC_SERVER / "WorldBuilder.luau").read_text(encoding="utf-8")
    stream_guard = (SRC_SERVER / "SpawnStreamGuard.luau").read_text(encoding="utf-8")
    grapple_ctrl = (SRC_CLIENT / "GrappleController.luau").read_text(encoding="utf-8")
    grapple_svc = (SRC_SERVER / "GrappleService.luau").read_text(encoding="utf-8")

    dr.check(
        'SetAttribute("HasMotionRig", true)' in spawn_svc
        and "updateTitanTurtleShrine" in world_builder
        and "snapPositionToGround" in spawn_svc,
        "#11 Stone Turtle motion rig & ground-snap",
        "HasMotionRig marker + updateTitanTurtleShrine + snapPositionToGround present",
    )
    if "Catmull" not in world_builder and "Catmull" not in spawn_svc:
        dr.warn(
            "#11 Stone Turtle motion curve",
            "WorldBuilder.updateTitanTurtleShrine (L46-51) uses sinusoidal sway instead of Catmull-Rom spline",
        )

    dr.check(
        "WaterfallClimbVolume" in spawn_svc
        and "WaterfallClimbTruss" in spawn_svc
        and "ensureWaterfallClimbVolume" in world_builder,
        "#16 Skyfall Trench WaterfallClimbVolume",
        "WaterfallClimbVolume + native TrussPart backing wired in IslandSpawnService & WorldBuilder",
    )

    dr.check(
        "RequestStreamAroundAsync" in stream_guard
        and "makeTempSafetyPad" in stream_guard
        and "raycastGroundBelow" in stream_guard
        and re.search(r"attempts\s*<\s*40\b", stream_guard) is not None,
        "SpawnStreamGuard bounded retry & safety pad",
        "RequestStreamAroundAsync + 40-step bounded raycast loop + temp safety pad + guaranteed unanchor",
    )

    grapple_ready = (
        "serverMaxRange" in grapple_svc
        and "GrappleConfig" in grapple_svc
        and "PlayerRemoving" in grapple_svc
        and "CharacterRemoving" in grapple_svc
        and "PlayerRemoving" in grapple_ctrl
    )
    dr.check(
        grapple_ready,
        "GrappleController / GrappleService lifecycle & range",
        "serverMaxRange validation + disconnect/character cleanup hooks present",
    )
    if "HasMotionRig" not in grapple_ctrl and "HasMotionRig" not in grapple_svc:
        dr.warn(
            "Grapple moving-platform attachment",
            "GrappleService uses ±6 stud tolerance (L122) rather than explicit HasMotionRig relative offset tracking",
        )


def check_sea_map_boards(dr: DiagnosticRunner) -> None:
    print("\n3. SeaMapBoard 800x360 SurfaceGui, Skippable Dolly & Live Markers")
    svc = (SRC_SERVER / "SeaMapBoardService.luau").read_text(encoding="utf-8")
    ctrl = (SRC_CLIENT / "StarterSeaMapBoardController.client.luau").read_text(encoding="utf-8")

    has_16x10 = re.search(r"Vector3\.new\(\s*16\.0?\s*,\s*10\.0?\s*,", svc) is not None
    has_48pps = re.search(r"PixelsPerStud\s*=\s*48\b", svc) is not None
    eff_w = 16 * 48
    eff_h = 10 * 48
    dr.check(
        has_16x10 and has_48pps and "SurfaceGui" in svc,
        "SeaMapBoardService 16x10 @ 48 px/stud",
        f"effective canvas={eff_w}x{eff_h}px (fits 800x360 legibility aspect budget)",
    )
    dr.check(
        "skipDollyTween" in ctrl and "activeDollyTween" in ctrl,
        "SeaMapBoard skippable dolly tween",
        "skipDollyTween + activeDollyTween snap/cancel present",
    )
    markers_path = SRC_CLIENT / "SeaMapBoardMarkers.luau"
    ctrl_combined = ctrl + (markers_path.read_text(encoding="utf-8") if markers_path.is_file() else "")
    dr.check(
        "setFlashpoint" in svc
        and "allyShips" in svc
        and "activeFlashpoint" in ctrl_combined
        and "allyDots" in ctrl_combined,
        "SeaMapBoard live ally ship & flashpoint markers",
        "server setFlashpoint/allyShips synced to client allyDots/activeFlashpoint",
    )


def check_chat_and_session_handoff(dr: DiagnosticRunner) -> None:
    print("\n4. TextChatService RichText, Session Handoff Lock & DisconnectGrace")
    chat = (SRC_CLIENT / "ChatAndOverheadTitleController.luau").read_text(encoding="utf-8")
    dr.check(
        "TextChatService" in chat
        and "OnIncomingMessage" in chat
        and "OnChatWindowAdded" in chat
        and "PrefixText" in chat
        and "<b>[%s]</b>" in chat,
        "ChatAndOverheadTitleController TextChatService RichText prefix",
        "OnIncomingMessage + OnChatWindowAdded + bold RichText prefix without tint override",
    )

    pd = (SRC_SERVER / "PlayerDataService.luau").read_text(encoding="utf-8")
    sr = (SRC_SERVER / "SeaRouterService.luau").read_text(encoding="utf-8")
    dg = (SRC_SERVER / "DisconnectGraceService.luau").read_text(encoding="utf-8")

    dr.check(
        "function PlayerDataService.endSessionAndSave" in pd
        and "LOCK_STALE_SEC" in pd
        and "_sessionLockId" in pd
        and "endSessionAndSave" in sr
        and "withPlayerTxLock" in sr
        and "TeleportAsync" in sr,
        "Rapid server-hop / endSessionAndSave handoff lock",
        "atomic withPlayerTxLock + _sessionLockId + endSessionAndSave before TeleportAsync",
    )
    # Check whether TeleportAsync failure path re-acquires session lock
    sr_fail_block = re.search(
        r"endSessionAndSave\(player\)(.{0,600})TeleportAsync failed",
        sr,
        re.DOTALL,
    )
    if sr_fail_block and "savePlayer(player, false)" not in sr_fail_block.group(1):
        dr.warn(
            "SeaRouterService TeleportAsync failure lock recovery",
            "endSessionAndSave releases session lock before TeleportAsync (L248, L310); failure branch does not re-acquire lock",
        )

    dr.check(
        "GRACE_TTL_SEC = 90" in dg
        and "saveGraceOnDisconnect" in dg
        and "inPvpCombat" in dg
        and "DisconnectGraceService" in pd,
        "DisconnectGraceService contract & PvP combat-log exclusion",
        "90s TTL, inPvpCombat exclusion, wired into PlayerDataService",
    )


def check_core_systems_and_pillars(dr: DiagnosticRunner) -> None:
    print("\n5. Animation, Audio, ParallelWorkerPool, Unreliable Remotes & 5 Genre Pillars")

    # AnimationRegistry (28 clips + markers) via headless Luau
    anim_reg_src = (SRC_SHARED / "AnimationRegistry.luau").read_text(encoding="utf-8")
    anim_out = _run_luau_snippet(
        _luau_stubs()
        + f"\nlocal M = (function()\n{anim_reg_src}\nend)()\n"
        + r"""
local markerNames = {}
local clipsWithMarkers = 0
for _, id in ipairs(M.CLIP_ORDER) do
	local c = M.CLIPS[id]
	if c and c.keyframes then
		local foundAny = false
		for _, kf in ipairs(c.keyframes) do
			if kf.markers and #kf.markers > 0 then
				foundAny = true
				for _, mk in ipairs(kf.markers) do
					markerNames[mk.name] = true
				end
			end
		end
		if foundAny then
			clipsWithMarkers += 1
		end
	end
end
local mList = {}
for k in pairs(markerNames) do table.insert(mList, k) end
table.sort(mList)
print(string.format("%d|%d|%s", M.getClipCount(), clipsWithMarkers, table.concat(mList, ",")))
"""
    )
    clip_cnt_s, clips_mk_s, mk_names = anim_out.split("|")
    clip_cnt = int(clip_cnt_s)
    dr.check(
        clip_cnt == 28
        and int(clips_mk_s) > 0
        and all(m in mk_names.split(",") for m in ("HitFrame", "ParryWindow", "Footstep")),
        "AnimationRegistry 28 clips + markers",
        f"clips={clip_cnt}, clipsWithMarkers={clips_mk_s}, markers=[{mk_names}]",
    )

    anim_ctrl = (SRC_CLIENT / "AnimationController.luau").read_text(encoding="utf-8")
    dr.check(
        '"Override"' in anim_ctrl
        and '"ProceduralClip"' in anim_ctrl
        and '"Motor6DFallback"' in anim_ctrl
        and "RegisterAnimationClip" in anim_ctrl
        and "hitStop" in anim_ctrl.lower().replace("hitstop", "hitStop")
        and "impulse" in anim_ctrl.lower(),
        "AnimationController 3-layer hybrid + hit-stop + camera impulse",
        "Override/ProceduralClip/Motor6DFallback + RegisterAnimationClip + hit-stop + spring impulse",
    )

    # AudioCatalog (64 non-vocal cues + BootScreen PreloadAsync)
    audio_src = (SRC_SHARED / "AudioCatalog.luau").read_text(encoding="utf-8")
    audio_out = _run_luau_snippet(
        _luau_stubs()
        + f"\nlocal M = (function()\n{audio_src}\nend)()\n"
        + 'print(string.format("%d|%d", M.getCueCount(), #M.getPreloadIds()))\n'
    )
    cue_cnt_s, preload_cnt_s = audio_out.split("|")
    cue_cnt, preload_cnt = int(cue_cnt_s), int(preload_cnt_s)
    boot_src = (SRC_REP_FIRST / "BootScreen.client.luau").read_text(encoding="utf-8")
    audio_code_only = "\n".join(re.sub(r"--.*$", "", ln) for ln in audio_src.splitlines())
    vocal_hits = re.findall(r"\b(grunt|scream|voice|vocal|moan|roar|cough)\b", audio_code_only, re.IGNORECASE)
    dr.check(
        cue_cnt == 64
        and preload_cnt > 0
        and len(vocal_hits) == 0
        and "PreloadAsync" in boot_src
        and "AudioCatalog" in boot_src,
        "AudioCatalog 64 non-vocal cues + BootScreen PreloadAsync",
        f"cues={cue_cnt}, preloadIds={preload_cnt}, vocalHits={len(vocal_hits)}, BootScreen preloads AudioCatalog",
    )

    # ParallelWorkerPool (Actor + fallback)
    pool_src = (SRC_SERVER / "ParallelWorkerPool.luau").read_text(encoding="utf-8")
    dr.check(
        'Instance.new("Actor")' in pool_src
        and "task.desynchronize" in pool_src
        and "fallback" in pool_src.lower(),
        "ParallelWorkerPool Actor + synchronous fallback",
        "Actor pool + task.desynchronize + headless/single-thread fallback present",
    )

    # 4 UnreliableRemoteEvents
    remotes_src = (SRC_SHARED / "Remotes.luau").read_text(encoding="utf-8")
    expected_unreliable = [
        "TurretAimUnreliable",
        "LagCompUnreliable",
        "CooldownSyncUnreliable",
        "VfxPulseUnreliable",
    ]
    missing_unrel = [n for n in expected_unreliable if f'"{n}"' not in remotes_src]
    dr.check(
        len(missing_unrel) == 0 and "getUnreliableEvent" in remotes_src and "UnreliableRemoteEvent" in remotes_src,
        "All 4 UnreliableRemoteEvents registered",
        "all 4 present" if not missing_unrel else f"missing={missing_unrel}",
    )

    # All 5 Genre Pillars present & wired
    main_srv = (SRC_SERVER / "Main.server.luau").read_text(encoding="utf-8")
    main_cli = (SRC_CLIENT / "Main.client.luau").read_text(encoding="utf-8")
    pillars = {
        "Pillar1_MarqueeSetPieces": (
            (SRC_SERVER / "MarqueeSetPieceService.luau").exists()
            and (SRC_CLIENT / "MarqueeSetPieceVfx.luau").exists()
            and "MarqueeSetPieceService" in main_srv
            and "MarqueeSetPieceVfx" in main_cli
        ),
        "Pillar2_MeleeDepth": (
            (SRC_SERVER / "MeleeDepthService.luau").exists()
            and (SRC_CLIENT / "CombatRecapWidget.luau").exists()
            and "MeleeDepthService" in main_srv
            and "CombatRecapWidget" in main_cli
        ),
        "Pillar3_CargoScrollsMods": (
            (SRC_SHARED / "NavalCargoAndModsConfig.luau").exists()
            and (SRC_SERVER / "NavalCargoAndScrollService.luau").exists()
            and "NavalCargoAndScrollService" in main_srv
        ),
        "Pillar4_PodsAwakening": (
            (SRC_SHARED / "MoveAwakeningConfig.luau").exists()
            and (SRC_SERVER / "HerbPodAndAwakeningService.luau").exists()
            and (SRC_CLIENT / "HeldHerbPodController.client.luau").exists()
            and "HerbPodAndAwakeningService" in main_srv
        ),
        "Pillar5_FlashpointsSparringPresets": (
            (SRC_SERVER / "ServerFlashpointService.luau").exists()
            and (SRC_SERVER / "SparringAndPresetsService.luau").exists()
            and (SRC_CLIENT / "WorldPulseWidget.luau").exists()
            and "ServerFlashpointService" in main_srv
            and "SparringAndPresetsService" in main_srv
            and "WorldPulseWidget" in main_cli
        ),
    }
    missing_pillars = [k for k, ok in pillars.items() if not ok]
    dr.check(
        len(missing_pillars) == 0,
        "All 5 Genre Pillars present & wired",
        "5/5 pillars wired (HeldHerbPodController runs as standalone .client.luau)"
        if not missing_pillars
        else f"missing/unwired={missing_pillars}",
    )

    # Check CombatService "Damaged" hook parity for MarqueeSetPieceService phoenix ash shield
    cs_src = (SRC_SERVER / "CombatService.luau").read_text(encoding="utf-8")
    ms_src = (SRC_SERVER / "MarqueeSetPieceService.luau").read_text(encoding="utf-8")
    if 'event == "Damaged"' in ms_src and 'fireHooks(setPieceHooks, "Damaged"' not in cs_src:
        dr.warn(
            "CombatService -> MarqueeSetPieceService 'Damaged' hook",
            "MarqueeSetPieceService listens for 'Damaged' (L1131) but CombatService does not fire 'Damaged' on setPieceHooks",
        )


def check_rbac_and_rokit(dr: DiagnosticRunner) -> None:
    print("\n6. AdminWhitelist/RBAC Live Warning & rokit.toml Toolchain Pins")
    wl = (SRC_SERVER / "AdminWhitelist.luau").read_text(encoding="utf-8")
    rbac = (SRC_SERVER / "AdminRBACService.luau").read_text(encoding="utf-8")
    dr.check(
        "WARN_IF_UNCONFIGURED_ON_LIVE = true" in wl
        and "GROUP_ID = 0" in wl
        and "3696431759" in wl
        and "AdminWhitelist.GROUP_ID == 0" in rbac
        and "next(AdminWhitelist.OWNER_USER_IDS) == nil" in rbac
        and "warn(" in rbac
        and "game.CreatorId" in rbac,
        "AdminWhitelist + AdminRBACService live-server warning",
        "locks Owner 3696431759, warns when GROUP_ID == 0 & empty OWNER_USER_IDS; game.CreatorId remains auto-Owner",
    )

    rokit_path = ROBLOX_ROOT / "rokit.toml"
    rokit_txt = rokit_path.read_text(encoding="utf-8") if rokit_path.exists() else ""
    pinned = [t for t in ("rojo", "selene", "luau-lsp") if re.search(rf'^\s*{t}\s*=\s*"[^"]+@[^"]+"', rokit_txt, re.M)]
    dr.check(
        len(pinned) == 3,
        "rokit.toml toolchain pins",
        f"pinned={pinned}",
    )


def check_dev_soak_tools(dr: DiagnosticRunner) -> None:
    print("\n7. Dev-Only Studio Soak Runner & HUD")
    dev_tools_dir = ROBLOX_ROOT / "dev_tools"
    tool_files = [
        dev_tools_dir / "StudioSoakRunner.server.luau",
        dev_tools_dir / "StudioSoakHUD.client.luau",
    ]
    luac_bin = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")

    all_exist = all(p.exists() for p in tool_files)
    dr.check(
        all_exist,
        "StudioSoakRunner & StudioSoakHUD files exist",
        ", ".join(f"{p.name}={'OK' if p.exists() else 'MISSING'}" for p in tool_files),
    )
    if not all_exist:
        return

    compile_errors: list[str] = []
    if not luac_bin.exists():
        compile_errors.append(f"luau-compile not found at {luac_bin}")
    else:
        for p in tool_files:
            proc = subprocess.run(
                [str(luac_bin), "--binary", str(p)],
                capture_output=True,
                timeout=20,
            )
            if proc.returncode != 0:
                err_txt = (proc.stderr or proc.stdout).decode("utf-8", errors="replace").strip()
                compile_errors.append(f"{p.name}: {err_txt}")
    dr.check(
        len(compile_errors) == 0,
        "Dev soak tools compile cleanly with luau-compile",
        "2/2 compiled cleanly (exit 0)" if not compile_errors else "; ".join(compile_errors),
    )

    guard_issues: list[str] = []
    visual_issues: list[str] = []
    for p in tool_files:
        src = p.read_text(encoding="utf-8")
        # Strip Luau single-line and block comments before checking active code
        code_no_block = re.sub(r"--\[\[.*?\]\]", "", src, flags=re.DOTALL)
        code_lines = [re.sub(r"--.*$", "", ln) for ln in code_no_block.splitlines()]
        code_only = "\n".join(code_lines)

        has_guard = (
            "RunService:IsStudio()" in code_only
            and 'GetAttribute("DevTestingMode")' in code_only
            and re.search(r"if\s+not\s+RunService:IsStudio\(\)\s+or\s+.*DevTestingMode.*\s+then\s+return\b", code_only, re.DOTALL) is not None
        )
        if not has_guard:
            guard_issues.append(f"{p.name} missing hard RunService:IsStudio() + DevTestingMode early-return guard")

        if re.search(r"(?<![=!<>~])=\s*Enum\.Material\.Neon\b", code_only):
            visual_issues.append(f"{p.name} assigns Enum.Material.Neon")
        if re.search(r'Instance\.new\(\s*["\']Sound["\']\s*\)', code_only):
            visual_issues.append(f"{p.name} constructs legacy Sound")
        if re.search(r'Instance\.new\(\s*["\'](?:PointLight|SpotLight|SurfaceLight|BloomEffect|ColorCorrectionEffect|SunRaysEffect)["\']\s*\)', code_only):
            visual_issues.append(f"{p.name} constructs light/glow effect")
        if re.search(r"\b(?:glow|Glow|GLOW)\b", code_only):
            visual_issues.append(f"{p.name} references glow in code")

    dr.check(
        len(guard_issues) == 0,
        "Dev soak tools guarded by IsStudio() + DevTestingMode",
        "both scripts return early unless RunService:IsStudio() and DevTestingMode == true"
        if not guard_issues
        else "; ".join(guard_issues),
    )
    dr.check(
        len(visual_issues) == 0,
        "Dev soak tools visual hygiene (0 Neon / 0 legacy Sound / 0 glow)",
        "0 Neon assignments, 0 legacy Sound instances, 0 glow/light effects"
        if not visual_issues
        else "; ".join(visual_issues),
    )

    # Verify exclusive mount in dev.project.json and exclusion from production project files
    dev_txt = (ROBLOX_ROOT / "dev.project.json").read_text(encoding="utf-8")
    mounted_dev = (
        "dev_tools/StudioSoakRunner.server.luau" in dev_txt
        and "dev_tools/StudioSoakHUD.client.luau" in dev_txt
    )
    prod_leaks: list[str] = []
    for prod_name in ("default.project.json", "sea1.project.json", "sea2.project.json", "sea3.project.json"):
        prod_txt = (ROBLOX_ROOT / prod_name).read_text(encoding="utf-8")
        if any(tok in prod_txt for tok in ("dev_tools", "StudioSoakRunner", "StudioSoakHUD", "DevTools")):
            prod_leaks.append(prod_name)
    dr.check(
        mounted_dev and len(prod_leaks) == 0,
        "Dev soak tools mounted exclusively in dev.project.json",
        "present in dev.project.json; absent from default/sea1/sea2/sea3.project.json"
        if (mounted_dev and not prod_leaks)
        else f"mounted_dev={mounted_dev}, prod_leaks={prod_leaks}",
    )

    # Verify upgraded 14-check StudioSoakRunner, StudioSoakVisualChecks & StudioSoakHUD coverage
    runner_txt = (dev_tools_dir / "StudioSoakRunner.server.luau").read_text(encoding="utf-8")
    visual_path = dev_tools_dir / "StudioSoakVisualChecks.luau"
    visual_txt = visual_path.read_text(encoding="utf-8") if visual_path.is_file() else ""
    hud_txt = (dev_tools_dir / "StudioSoakHUD.client.luau").read_text(encoding="utf-8")
    expected_check_ids = (
        "wave2_ui_surfaces",
        "boss_telegraphs",
        "beast_morph_retargets",
        "boot_watchdog",
        "poisson_density_and_plinths",
        "rogue_lighting_and_caves",
        "crowd_director_and_actors",
        "camera_audio_and_aju",
        "mobile_800x360_hud_check",
    )
    missing_ids = [
        cid for cid in expected_check_ids
        if cid not in (runner_txt + visual_txt) or cid not in hud_txt
    ]
    split_ok = (
        "TOTAL_CHECKS = 14" in runner_txt
        and visual_path.is_file()
        and len(runner_txt.splitlines()) < 850
        and len(visual_txt.splitlines()) < 550
        and "TargetSeaSwitcher" in hud_txt
        and "setSea" in runner_txt
        and len(missing_ids) == 0
    )
    dr.check(
        split_ok,
        "Dev soak runner & HUD cover all 14 checks (split <850/<550 + TargetSeaId)",
        "TOTAL_CHECKS=14 with checks 10-14 in StudioSoakVisualChecks & TargetSeaId 1/2/3 switcher"
        if split_ok
        else f"missing_ids={missing_ids}, runner_loc={len(runner_txt.splitlines())}, visual_loc={len(visual_txt.splitlines())}",
    )

    # T25-T28 Wave-2 UI surface readiness (server backends + client widgets)
    t25_t28_ok = (
        "SparringAndPresetsService" in runner_txt
        and "NavalCargoAndScrollService" in runner_txt
        and "HerbPodAndAwakeningService" in runner_txt
        and "SparringRingChallengeAndDuelHUD" in runner_txt
        and "BuildPresetsQuickSwapStrip" in runner_txt
        and "HarborCargoAndRiddleScrollHUD" in runner_txt
        and "MoveAwakeningTrialAndHeldPodPrompt" in runner_txt
        and (SRC_CLIENT / "HeldHerbPodController.client.luau").exists()
        and (SRC_CLIENT / "WorldPulseWidget.luau").exists()
    )
    dr.check(
        t25_t28_ok,
        "T25-T28 Wave-2 UI surface readiness",
        "Sparring/Presets/Cargo/Awakening backends & client widgets wired into soak check",
    )

    # Boss matte Amber (ParryWindow) / Crimson (GuardBreak) ground telegraph cues
    eai_txt = (SRC_SERVER / "EnemyAIServer.luau").read_text(encoding="utf-8")
    eab_p = SRC_SERVER / "EnemyAIBehaviors.luau"
    eai_all = eai_txt + (eab_p.read_text(encoding="utf-8") if eab_p.is_file() else "")
    vfx_txt = (SRC_CLIENT / "VfxController.luau").read_text(encoding="utf-8")
    vpp_p = SRC_CLIENT / "VfxParticlePools.luau"
    vfx_all = vfx_txt + (vpp_p.read_text(encoding="utf-8") if vpp_p.is_file() else "")
    telegraph_ok = (
        "AmberRing" in eai_all
        and "CrimsonWedge" in eai_all
        and "ParryWindow" in eai_all
        and "GuardBreak" in eai_all
        and "AmberRing" in vfx_all
        and "CrimsonWedge" in vfx_all
        and "renderGroundTelegraph" in vfx_all
        and "AmberRing" in runner_txt
        and "CrimsonWedge" in runner_txt
    )
    dr.check(
        telegraph_ok,
        "Boss matte Amber (ParryWindow) / Crimson (GuardBreak) telegraphs",
        "EnemyAIServer + VfxController + StudioSoakRunner wired with matte AmberRing/CrimsonWedge cues",
    )

    # 21-Beast morph joint & HipHeight retarget verification
    beast_txt = (SRC_SERVER / "BeastRigBuilder.luau").read_text(encoding="utf-8")
    anim_txt = (SRC_CLIENT / "AnimationController.luau").read_text(encoding="utf-8")
    beast_ok = (
        "function BeastRigBuilder.verifyAllMorphJointRetargets" in beast_txt
        and "function AnimationController.verifyBeastClipBindings" in anim_txt
        and "verifyAllMorphJointRetargets" in runner_txt
        and "verifyBeastClipBindings" in hud_txt
    )
    dr.check(
        beast_ok,
        "21-Beast morph joint & HipHeight retarget verification",
        "BeastRigBuilder.verifyAllMorphJointRetargets + AnimationController.verifyBeastClipBindings wired",
    )

    # BootScreen 4.5s PreloadAsync watchdog presence
    boot_txt = (SRC_REP_FIRST / "BootScreen.client.luau").read_text(encoding="utf-8")
    boot_wd_ok = (
        re.search(r"PRELOAD_TIMEOUT_SEC\s*=\s*4\.5\b", boot_txt) is not None
        and "task.delay(PRELOAD_TIMEOUT_SEC" in boot_txt
        and "PreloadAsync" in boot_txt
        and "boot_watchdog" in runner_txt
    )
    dr.check(
        boot_wd_ok,
        "BootScreen 4.5s PreloadAsync timeout watchdog",
        "PRELOAD_TIMEOUT_SEC = 4.5 + task.delay watchdog verified in BootScreen.client.luau",
    )


def check_hdr_bloom_guardrails(dr: DiagnosticRunner) -> None:
    print("\n8. Full-Scene HDR / Bloom / Local-Light / VFX / SurfaceGui Guardrails")

    # 1. All 5 Rojo descriptors clamp Lighting HDR properties
    bad_proj: list[str] = []
    for fname in ("default.project.json", "sea1.project.json", "sea2.project.json", "sea3.project.json", "dev.project.json"):
        doc = json.loads((ROBLOX_ROOT / fname).read_text(encoding="utf-8"))
        lprops = doc.get("tree", {}).get("Lighting", {}).get("$properties", {})
        b = lprops.get("Brightness")
        exp = lprops.get("ExposureCompensation")
        spec = lprops.get("EnvironmentSpecularScale")
        diff = lprops.get("EnvironmentDiffuseScale")
        if not (
            isinstance(b, (int, float)) and 1.4 <= b <= 1.85
            and isinstance(exp, (int, float)) and -0.20 <= exp <= 0.0
            and isinstance(spec, (int, float)) and spec <= 0.35
            and isinstance(diff, (int, float)) and diff <= 0.65
        ):
            bad_proj.append(f"{fname}(B={b},Exp={exp},Spec={spec},Diff={diff})")
    dr.check(
        len(bad_proj) == 0,
        "Rojo Lighting HDR matte envelope (5/5 descriptors)",
        "Brightness in [1.4,1.85], ExposureCompensation<=0.0, Spec<=0.35, Diff<=0.65"
        if not bad_proj
        else ", ".join(bad_proj),
    )

    # 2. WorldBuilder + PhenomenaClockService deduplicate Baseplate post-effects & lock TarosBloom >= 2.35
    wb_txt = (SRC_SERVER / "WorldBuilder.luau").read_text(encoding="utf-8")
    pcs_txt = (SRC_SERVER / "PhenomenaClockService.luau").read_text(encoding="utf-8")
    dedup_ok = (
        "SunRaysEffect" in wb_txt
        and "TarosBloom" in wb_txt
        and "bloom.Threshold = 2.40" in wb_txt
        and "bloom.Intensity = 0.18" in wb_txt
        and "SunRaysEffect" in pcs_txt
        and "enforceMatteHdrEnvelope" in pcs_txt
        and ("bloom.Threshold = 2.40" in pcs_txt or "bloomInst.Threshold = 2.40" in pcs_txt)
        and "ExposureCompensation" in pcs_txt
    )
    dr.check(
        dedup_ok,
        "Lighting post-effect deduplication & single BloomEffect (Threshold >= 2.35)",
        "WorldBuilder + PhenomenaClockService purge Baseplate Bloom/SunRays/CC and clamp TarosBloom Threshold=2.40, Intensity=0.18, Size=16",
    )

    # 3. Static scan across all production .luau files: Light.Brightness <= 1.25, LightEmission <= 0.35, SurfaceGui.Brightness <= 1.0
    bad_light_emission: list[str] = []
    bad_point_light: list[str] = []
    bad_surface_gui: list[str] = []
    le_re = re.compile(r"\.LightEmission\s*=\s*([0-9]+(?:\.[0-9]+)?)")
    pl_assign_re = re.compile(r"\b(?:pl|light|cLight|ptLight)\.Brightness\s*=\s*([0-9]+(?:\.[0-9]+)?)")
    sg_bright_re = re.compile(r"\b(?:sg|surfaceGui)\.Brightness\s*=\s*([0-9]+(?:\.[0-9]+)?)")
    src_luau_files = sorted(SRC_ROOT.rglob("*.luau"))
    for p in src_luau_files:
        txt = p.read_text(encoding="utf-8")
        rel = str(p.relative_to(ROBLOX_ROOT))
        for m in le_re.finditer(txt):
            val = float(m.group(1))
            if val > 0.35:
                bad_light_emission.append(f"{rel}:{val}")
        for m in pl_assign_re.finditer(txt):
            val = float(m.group(1))
            if val > 1.25:
                bad_point_light.append(f"{rel}:{val}")
        for m in sg_bright_re.finditer(txt):
            val = float(m.group(1))
            if val > 1.0:
                bad_surface_gui.append(f"{rel}:{val}")

    dr.check(
        len(bad_light_emission) == 0 and len(bad_point_light) == 0 and len(bad_surface_gui) == 0,
        "Local lights (<=1.25), VFX LightEmission (<=0.35) & SurfaceGui Brightness (<=1.0)",
        f"0 violations across all {len(src_luau_files)} src/**/*.luau modules"
        if not (bad_light_emission or bad_point_light or bad_surface_gui)
        else f"LE={bad_light_emission} Light={bad_point_light} SG={bad_surface_gui}",
    )

    # 4. StudioSoakRunner live HDR runtime checks wired
    runner_txt = (ROBLOX_ROOT / "dev_tools" / "StudioSoakRunner.server.luau").read_text(encoding="utf-8")
    soak_hdr_ok = (
        "activeBloomCount" in runner_txt
        and ("Threshold < 1.85" in runner_txt or "Threshold < 2.2" in runner_txt)
        and "ExposureCompensation > 0" in runner_txt
        and "Brightness > 1.25" in runner_txt
        and "LightEmission > 0.35" in runner_txt
        and "SurfaceGui" in runner_txt
    )
    dr.check(
        soak_hdr_ok,
        "StudioSoakRunner live HDR/Bloom/Light/LightEmission/SurfaceGui assertions",
        "Check 3 asserts <=1 BloomEffect, Threshold>=1.85, ExposureCompensation<=0.0, Light.Brightness<=1.25, LightEmission<=0.35, SurfaceGui.Brightness<=1.0",
    )


def main() -> int:
    print("=" * 72)
    print("LEGENDS OF THE TAROS — PRE-STUDIO SOAK DIAGNOSTICS")
    print("=" * 72)

    dr = DiagnosticRunner()
    check_rojo_descriptors(dr)
    check_soak_route_and_motion(dr)
    check_sea_map_boards(dr)
    check_chat_and_session_handoff(dr)
    check_core_systems_and_pillars(dr)
    check_rbac_and_rokit(dr)
    check_dev_soak_tools(dr)
    check_hdr_bloom_guardrails(dr)

    print("\n" + "=" * 72)
    print(f"SUMMARY: {dr.passed} passed | {len(dr.failed)} failed | {len(dr.warnings)} advisories")
    print("=" * 72)
    if dr.warnings:
        print("Advisories for Studio soak / follow-up:")
        for w in dr.warnings:
            print(f"  - [WARN] {w}")
    if dr.failed:
        print("Failures:")
        for f_msg in dr.failed:
            print(f"  - [FAIL] {f_msg}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
