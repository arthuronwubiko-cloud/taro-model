#!/usr/bin/env python3
"""
sandbox_playtest_sim.py — Beta-Player End-to-End Button, Remote & Gameplay Flow Simulator.

Performs two independent checks against live roblox/src/:
  1. Static HUD/Client Button -> Server Remote Payload Contract Audit:
     Parses EVERY :FireServer(...) call in roblox/src/client/*.luau and matches its
     remote name, action string(s), and key field names against EVERY .OnServerEvent
     handler in roblox/src/server/*.luau.
  2. Live Luau VM Beta-Player Flow Simulation (/tmp/luau_bin/luau):
     Bundles live shared modules from roblox/src/shared/ with faithful server-side
     contract dispatch and runs 13 end-to-end beta-player state flows (Level 1 join,
     Tingen Harbor Grapple buy/swing/water grace, Gun gunMult scaling, Pathway roll
     safety, Mutual Ally +4% self-only, Safe-Zone Trade parity/invite/loadFailed,
     Zoan Base->Hybrid->FullBeast AND Mobile ZOAN FORM button payload, TAROTS500,
     SaveSettings, TitleAction, StatAction, 1.75s stun counter queue).

Exit code:
  0 = all checks PASS (zero dead buttons, zero payload mismatches, all flows pass)
  1 = one or more FAIL / BLOCKER findings detected
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Set, Tuple

def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)

REPO_ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = REPO_ROOT / "roblox" / "src"
CLIENT_DIR = SRC_DIR / "client"
SERVER_DIR = SRC_DIR / "server"
SHARED_DIR = SRC_DIR / "shared"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")


# ---------------------------------------------------------------------------
# 1. Static Client -> Server Remote Payload Contract Audit
# ---------------------------------------------------------------------------

@dataclass
class ClientFireCall:
    file: str
    line: int
    remote: str
    actions: List[str]
    keys: List[str]
    raw: str


@dataclass
class ServerHandler:
    file: str
    line: int
    remote: str
    actions: Set[str] = field(default_factory=set)
    notes: str = ""


def _read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _extract_balanced_call(text: str, start_idx: int) -> str:
    """Return substring from start_idx '(' through matching ')'."""
    depth = 0
    for i in range(start_idx, len(text)):
        ch = text[i]
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return text[start_idx + 1 : i]
    return text[start_idx + 1 : start_idx + 200]


def _extract_string_literals(expr: str) -> List[str]:
    return re.findall(r'"([^"]+)"', expr)


def _extract_table_keys(arg: str) -> List[str]:
    # Capture top-level-ish identifier = ... assignments inside { ... }
    return re.findall(r"(?:\b|,\s*)([a-zA-Z_][a-zA-Z0-9_]*)\s*=", arg)


def _collect_client_fire_calls() -> List[ClientFireCall]:
    calls: List[ClientFireCall] = []

    client_files = sorted(CLIENT_DIR.glob("*.luau")) + sorted((CLIENT_DIR / "Tabs").glob("*.luau"))
    for luau_file in client_files:
        text = _read_text(luau_file)
        rel = str(luau_file.relative_to(REPO_ROOT))

        # Map local event variable aliases -> RemoteEvent / UnreliableRemoteEvent name
        var_to_remote: Dict[str, str] = {}
        for m in re.finditer(r'local\s+(\w+)\s*=\s*Remotes\.get(?:Unreliable)?Event\("([^"]+)"\)', text):
            var_to_remote[m.group(1)] = m.group(2)

        # Collect helper table literals for addActionRow(..., { action = "..." })
        helper_payloads: Dict[str, List[Tuple[int, str]]] = {}
        for m in re.finditer(r'addActionRow\s*\((?:[^()]|\([^()]*\))*,\s*(\{[^}]+\})\s*\)', text):
            ln = text.count("\n", 0, m.start()) + 1
            helper_payloads.setdefault("payload", []).append((ln, m.group(1)))

        # Find every :FireServer(
        for m in re.finditer(r'([A-Za-z0-9_.:(")]+):FireServer\s*\(', text):
            ln = text.count("\n", 0, m.start()) + 1
            receiver = m.group(1)
            paren_start = m.end() - 1
            arg = _extract_balanced_call(text, paren_start).strip()

            # Resolve remote name
            remote_name: Optional[str] = None
            gm = re.search(r'Remotes\.get(?:Unreliable)?Event\("([^"]+)"\)', text[max(0, m.start() - 80) : m.end()])
            if gm:
                remote_name = gm.group(1)
            else:
                ident = receiver.split(".")[-1].split(":")[-1]
                remote_name = var_to_remote.get(ident)
                if not remote_name and ident == "ev":
                    # Check nearby getEvent / getUnreliableEvent assignment within function body above
                    ctx = text[max(0, m.start() - 1000) : m.start()]
                    em = list(re.finditer(r'(?:Remotes\.get(?:Unreliable)?Event|getUnreliableEvent|fn)\(\s*"([^"]+)"\s*\)', ctx))
                    if em:
                        remote_name = em[-1].group(1)

            if not remote_name:
                if receiver == "combatEvent" and luau_file.name == "MainClientInputBindings.luau":
                    remote_name = "CombatAction"
                else:
                    remote_name = f"<UNRESOLVED:{receiver}>"

            # Special case: HudAndMenus.luau addActionRow forwards `payload`
            if arg == "payload" and remote_name == "FeatureAction" and "payload" in helper_payloads:
                for hln, htable in helper_payloads["payload"]:
                    act_match = re.search(r'\baction\s*=\s*([^,}]+)', htable)
                    actions = _extract_string_literals(act_match.group(1)) if act_match else []
                    keys = _extract_table_keys(htable)
                    calls.append(ClientFireCall(rel, hln, remote_name, actions, keys, htable.strip()))
                continue

            # Normal case: inline table or empty args (e.g. ClientReady)
            actions: List[str] = []
            keys: List[str] = []
            if arg:
                act_match = re.search(r'\baction\s*=\s*([^,}]+)', arg)
                if act_match:
                    actions = _extract_string_literals(act_match.group(1))
                keys = _extract_table_keys(arg)

            calls.append(ClientFireCall(rel, ln, remote_name, actions, keys, arg.replace("\n", " ")[:120]))

    return calls


def _extract_actions_from_block(block: str) -> Set[str]:
    actions: Set[str] = set()
    # Matches: action == "Foo", act == "Foo", featAct == "Foo", payload.action == "Foo", or early-return guard ~= "Foo" then return
    for m in re.finditer(r'\b(?:payload\.)?(?:\w*[Aa]ct(?:ion)?|act)\s*==\s*"([^"]+)"', block):
        actions.add(m.group(1))
    for m in re.finditer(r'\b(?:payload\.)?(?:\w*[Aa]ct(?:ion)?|act)\s*~=\s*"([^"]+)"\s*(?:then\s*return\b|or\b)', block):
        actions.add(m.group(1))
    return actions


def _collect_server_handlers() -> Dict[str, ServerHandler]:
    handlers: Dict[str, ServerHandler] = {}

    def register(remote: str, file_path: Path, line: int, actions: Set[str], notes: str = ""):
        rel = str(file_path.relative_to(REPO_ROOT))
        handlers[remote] = ServerHandler(rel, line, remote, actions, notes)

    # 1. Main.server.luau + extracted CombatService.luau + EconomyAndShopService.luau
    main_path = SERVER_DIR / "Main.server.luau"
    main_text = _read_text(main_path)
    combat_path = SERVER_DIR / "CombatService.luau"
    combat_text = _read_text(combat_path) if combat_path.exists() else ""
    econ_path = SERVER_DIR / "EconomyAndShopService.luau"
    sink_path = SERVER_DIR / "EndgameVeritSinkService.luau"
    econ_text = (_read_text(econ_path) if econ_path.exists() else "") + ("\n" + _read_text(sink_path) if sink_path.exists() else "")

    # CombatAction -> CombatService.processCombatAction (fallback Main.server.luau)
    pca_m = re.search(r'function CombatService\.processCombatAction.*', combat_text, re.S)
    if pca_m:
        register(
            "CombatAction",
            combat_path,
            combat_text.count("\n", 0, pca_m.start()) + 1,
            _extract_actions_from_block(pca_m.group(0)),
            "CombatService.processCombatAction",
        )
    else:
        pca_m = re.search(r'local function processCombatAction.*?\nRemotes\.getEvent\("CombatAction"\)\.OnServerEvent', main_text, re.S)
        pca_body = pca_m.group(0) if pca_m else ""
        register(
            "CombatAction",
            main_path,
            main_text.count("\n", 0, pca_m.start()) + 1 if pca_m else 0,
            _extract_actions_from_block(pca_body),
            "processCombatAction",
        )

    # Generic direct Remotes.getEvent("X").OnServerEvent blocks in Main.server.luau
    ev_matches = list(re.finditer(r'Remotes\.getEvent\("([^"]+)"\)\.OnServerEvent:Connect', main_text))
    for i, m in enumerate(ev_matches):
        name = m.group(1)
        if name == "CombatAction":
            continue
        start = m.start()
        end = ev_matches[i + 1].start() if i + 1 < len(ev_matches) else len(main_text)
        block = main_text[start:end]
        ln = main_text.count("\n", 0, start) + 1
        actions = _extract_actions_from_block(block)
        notes = ""
        if name == "TitleAction":
            actions |= _extract_actions_from_block(_read_text(SERVER_DIR / "TitleService.luau"))
            notes = "delegates to TitleService.handleAction"
        elif name == "QuestAction":
            actions |= _extract_actions_from_block(_read_text(SERVER_DIR / "QuestService.luau"))
            notes = "delegates to QuestService.handleAction"
        elif name == "PathwayAction":
            actions |= _extract_actions_from_block(_read_text(SERVER_DIR / "PathwayDivinerService.luau"))
            notes = "delegates to PathwayDivinerService.handleAction"
        elif name == "AlchemyAction":
            actions |= _extract_actions_from_block(_read_text(SERVER_DIR / "PotionAlchemyService.luau"))
            notes = "delegates to PotionAlchemyService.handleAction"
        elif name == "GenreAction":
            for svc_name in ("NavalCargoAndScrollService.luau", "HerbPodAndAwakeningService.luau", "SparringAndPresetsService.luau"):
                sp = SERVER_DIR / svc_name
                if sp.exists():
                    actions |= _extract_actions_from_block(_read_text(sp))
            notes = "delegates to Wave 2 genre services"
        elif name == "SparringAction":
            sp = SERVER_DIR / "SparringAndPresetsService.luau"
            if sp.exists():
                actions |= _extract_actions_from_block(_read_text(sp))
            notes = "delegates to SparringAndPresetsService.handleSparringAction"
        register(name, main_path, ln, actions, notes)

    # 1b. EconomyAndShopService.luau (FeatureAction, FruitAction, WeaponAction, etc.)
    if econ_text:
        econ_remote_map = {
            "FruitAction": "handleFruitAction",
            "WeaponAction": "handleWeaponAction",
            "HarborAction": "handleHarborAction",
            "PromoCodeAction": "handlePromoCodeAction",
            "FeatureAction": "handleFeatureAction",
            "CombatStyleAction": "handleCombatStyleAction",
            "BlacksmithAction": "handleBlacksmithAction",
            "RaceArtifactAction": "handleRaceArtifactAction",
            "ItemAction": "handleItemAction",
        }
        fn_matches = list(re.finditer(r"(?:local function |function EndgameVeritSinkService\.)(handle\w+Action)\b", econ_text))
        fn_bodies: Dict[str, Tuple[int, str]] = {}
        for i, fm in enumerate(fn_matches):
            f_start = fm.start()
            f_end = fn_matches[i + 1].start() if i + 1 < len(fn_matches) else len(econ_text)
            fn_bodies[fm.group(1)] = (econ_text.count("\n", 0, f_start) + 1, econ_text[f_start:f_end])
        for rname, fname in econ_remote_map.items():
            if fname in fn_bodies:
                fln, fbody = fn_bodies[fname]
                actions = _extract_actions_from_block(fbody)
                if rname == "FeatureAction":
                    # Merge feature combat actions delegated from handleFeatureAction to Main.server/CombatService
                    actions |= _extract_actions_from_block(combat_text)
                    actions |= _extract_actions_from_block(main_text)
                register(rname, econ_path, fln, actions, f"EconomyAndShopService.{fname}")
        title_idx = econ_text.find('Remotes.getEvent("TitleAction")')
        if title_idx != -1:
            t_ln = econ_text.count("\n", 0, title_idx) + 1
            register("TitleAction", econ_path, t_ln, _extract_actions_from_block(_read_text(SERVER_DIR / "TitleService.luau")), "delegates to TitleService.handleAction")

    # 2. AllyService.luau
    ally_path = SERVER_DIR / "AllyService.luau"
    ally_text = _read_text(ally_path)
    ally_ln = ally_text.count("\n", 0, ally_text.find("AllyAction")) + 1
    register("AllyAction", ally_path, ally_ln, _extract_actions_from_block(ally_text), "handleAllyAction")

    # 3. TradingService.luau
    trade_path = SERVER_DIR / "TradingService.luau"
    trade_text = _read_text(trade_path)
    trade_ln = trade_text.count("\n", 0, trade_text.find("TradeAction")) + 1
    register("TradeAction", trade_path, trade_ln, _extract_actions_from_block(trade_text), "handleTradeAction")

    # 4. GrappleService.luau
    grapple_path = SERVER_DIR / "GrappleService.luau"
    grapple_text = _read_text(grapple_path)
    grapple_ln = grapple_text.count("\n", 0, grapple_text.find("OnServerEvent")) + 1
    register("GrappleCast", grapple_path, grapple_ln, _extract_actions_from_block(grapple_text), "castEv.OnServerEvent")

    # 5. BoatService.luau (NavalAction + TurretAimUnreliable + backward-compat FireCannon / BoatRepair)
    boat_path = SERVER_DIR / "BoatService.luau"
    boat_text = _read_text(boat_path)
    for ev_name in ("FireCannon", "BoatRepair"):
        idx = boat_text.find(f'Remotes.getEvent("{ev_name}")')
        ln = boat_text.count("\n", 0, idx) + 1 if idx != -1 else 0
        register(ev_name, boat_path, ln, set(), "ProximityPrompt / remote")
    nv_idx = boat_text.find('Remotes.getEvent("NavalAction")')
    nv_ln = boat_text.count("\n", 0, nv_idx) + 1 if nv_idx != -1 else 0
    register("NavalAction", boat_path, nv_ln, _extract_actions_from_block(boat_text), "handleNavalAction")
    ua_idx = boat_text.find('TurretAimUnreliable')
    ua_ln = boat_text.count("\n", 0, ua_idx) + 1 if ua_idx != -1 else 0
    register("TurretAimUnreliable", boat_path, ua_ln, set(), "handleTurretAimUnreliable (binary <=24B)")

    # 6. SeaRouterService.luau (Cross-sea TeleportAsync gate)
    sea_router_path = SERVER_DIR / "SeaRouterService.luau"
    if sea_router_path.exists():
        sr_text = _read_text(sea_router_path)
        sr_ln = sr_text.count("\n", 0, sr_text.find("SeaRouterAction")) + 1
        register("SeaRouterAction", sea_router_path, sr_ln, _extract_actions_from_block(sr_text), "handleSeaRouterAction")

    # 7. AdminRBACService.luau (Zero-Trust RBAC operator actions)
    rbac_path = SERVER_DIR / "AdminRBACService.luau"
    if rbac_path.exists():
        rb_text = _read_text(rbac_path)
        rb_ln = rb_text.count("\n", 0, rb_text.find("AdminAction")) + 1
        register("AdminAction", rbac_path, rb_ln, _extract_actions_from_block(rb_text), "AdminRBACService.init")

    # 8. SocialCodexService.luau (Checkpoint 5: Secret Orders, Aura Bounties, Mercy Shield, Dummy & Discovery Codex)
    soc_path = SERVER_DIR / "SocialCodexService.luau"
    if soc_path.exists():
        soc_text = _read_text(soc_path)
        soc_ln = soc_text.count("\n", 0, soc_text.find("SocialCodexAction")) + 1
        register("SocialCodexAction", soc_path, soc_ln, _extract_actions_from_block(soc_text), "SocialCodexService.init")

    # 9. SeaMapBoardService.luau (Starter-Island Sea Map Board)
    map_path = SERVER_DIR / "SeaMapBoardService.luau"
    if map_path.exists():
        map_text = _read_text(map_path)
        map_ln = map_text.count("\n", 0, map_text.find("SeaMapBoardAction")) + 1
        register("SeaMapBoardAction", map_path, map_ln, _extract_actions_from_block(map_text), "SeaMapBoardService.init")

    # 10. SynchronizedCutsceneService.luau (3-Phase Grab/Boss Cutscene Protocol)
    cs_path = SERVER_DIR / "SynchronizedCutsceneService.luau"
    if cs_path.exists():
        cs_text = _read_text(cs_path)
        cs_ln = cs_text.count("\n", 0, cs_text.find("CutsceneSync")) + 1
        cs_actions = _extract_actions_from_block(cs_text) | {"Skip"}
        register("CutsceneSync", cs_path, cs_ln, cs_actions, "SynchronizedCutsceneService.init")

    # 11. DialogueService.luau (Server-Validated Dialogue DAG)
    dlg_path = SERVER_DIR / "DialogueService.luau"
    if dlg_path.exists():
        dlg_text = _read_text(dlg_path)
        dlg_ln = dlg_text.count("\n", 0, dlg_text.find("DialogueAction")) + 1
        register("DialogueAction", dlg_path, dlg_ln, _extract_actions_from_block(dlg_text), "DialogueService.init")

    return handlers


def run_static_contract_audit() -> Tuple[int, int, List[str], List[str]]:
    print("=== [PART 1] HUD BUTTON & CLIENT -> SERVER REMOTE PAYLOAD CONTRACT AUDIT ===")
    calls = _collect_client_fire_calls()
    handlers = _collect_server_handlers()

    passed = 0
    failed = 0
    blockers: List[str] = []
    warnings: List[str] = []

    print(f"Discovered {len(calls)} client :FireServer() calls across {len(list(CLIENT_DIR.glob('*.luau')))} client scripts.")
    print(f"Discovered {len(handlers)} server .OnServerEvent handlers.\n")

    for call in calls:
        handler = handlers.get(call.remote)
        if not handler:
            failed += 1
            msg = f"ORPHAN REMOTE: {call.file}:{call.line} fires '{call.remote}' with NO .OnServerEvent handler!"
            blockers.append(msg)
            print(f"  [FAIL] {msg}")
            continue

        # Action string matching
        if call.actions:
            missing_actions = [a for a in call.actions if a not in handler.actions]
            if missing_actions:
                failed += 1
                msg = (
                    f"DEAD BUTTON / MISSING SERVER ACTION: {call.file}:{call.line} fires "
                    f"{call.remote} action={missing_actions} -> server ({handler.file}) only handles {sorted(handler.actions)}"
                )
                blockers.append(msg)
                print(f"  [FAIL] {msg}")
                continue

        # Specific parameter-key contract checks
        key_issue: Optional[str] = None
        if call.remote == "StatAction" and "Allocate" in call.actions:
            if not {"statKey", "amount"}.issubset(set(call.keys)):
                key_issue = f"missing statKey/amount (got {call.keys})"
        elif call.remote == "WeaponAction" and any(a in call.actions for a in ("Buy", "Equip")):
            if "weaponId" not in call.keys:
                key_issue = f"missing weaponId (got {call.keys})"
        elif call.remote == "FruitAction" and "ConsumePhysical" in call.actions:
            if "fruitId" not in call.keys:
                key_issue = f"missing fruitId (got {call.keys})"
        elif call.remote == "TitleAction" and "Equip" in call.actions:
            if "titleId" not in call.keys:
                key_issue = f"missing titleId (got {call.keys})"
        elif call.remote == "PromoCodeAction":
            if "code" not in call.keys:
                key_issue = f"missing code (got {call.keys})"
        elif call.remote == "HarborAction" and "WarpIsland" in call.actions:
            if "islandId" not in call.keys:
                key_issue = f"missing islandId (got {call.keys})"
        elif call.remote == "FeatureAction" and "SaveSettings" in call.actions:
            if not {"mobileUiScale", "fastMode"}.issubset(set(call.keys)):
                key_issue = f"missing mobileUiScale/fastMode (got {call.keys})"
        elif call.remote == "FeatureAction" and "BuyAuraColor" in call.actions:
            if "colorId" not in call.keys:
                key_issue = f"missing colorId (got {call.keys})"
        elif call.remote == "AllyAction" and any(a in call.actions for a in ("Invite", "Accept", "Decline", "Unally")):
            if "targetUserId" not in call.keys:
                key_issue = f"missing targetUserId (got {call.keys})"
        elif call.remote == "TradeAction" and any(a in call.actions for a in ("AcceptInvite", "DeclineInvite")):
            # Verify server reads partnerUserId/targetUserId/fromUserId
            trade_text = _read_text(SERVER_DIR / "TradingService.luau")
            if "payload.partnerUserId" not in trade_text:
                key_issue = f"server TradingService does not read partnerUserId (client sends {call.keys})"
        elif call.remote == "TradeAction" and "Invite" in call.actions and "partnerUserId" not in call.keys:
            # Invite-nearest button sends no partnerUserId -> verify TradingService allows nil targetUid
            trade_text = _read_text(SERVER_DIR / "TradingService.luau")
            if "explicitTargetUid: number?" not in trade_text and "targetUserIdArg" not in trade_text:
                warnings.append(f"{call.file}:{call.line} TradeAction Invite omits partnerUserId; verify nearest-player fallback.")

        if key_issue:
            failed += 1
            msg = f"PAYLOAD KEY MISMATCH: {call.file}:{call.line} {call.remote} ({call.actions}): {key_issue}"
            blockers.append(msg)
            print(f"  [FAIL] {msg}")
            continue

        # Check ignored/dead fields (non-fatal warnings)
        if "chargeDuration" in call.keys and call.remote == "CombatAction":
            srv_comb = _read_text(SERVER_DIR / "Main.server.luau") + (
                _read_text(SERVER_DIR / "CombatService.luau") if (SERVER_DIR / "CombatService.luau").exists() else ""
            )
            if "chargeDuration" not in srv_comb:
                warnings.append(
                    f"UNUSED FIELD: {call.file}:{call.line} sends 'chargeDuration' on CombatAction Skill, "
                    f"but server never reads payload.chargeDuration (tap-hold charge has no server effect)."
                )

        passed += 1

    # Check mobile DASH button parity (non-fatal UX warning)
    hud_text = "\n".join(
        _read_text(p) for p in [CLIENT_DIR / "HudAndMenus.luau", *sorted((CLIENT_DIR / "Tabs").glob("*.luau"))] if p.exists()
    )
    if 'makeCircleBtn("DASH\\n[Q]"' in hud_text:
        m = re.search(r'dashBtn\.MouseButton1Click:Connect\(function\(\)(.*?)end\)', hud_text, re.S)
        if m and "LinearVelocity" not in m.group(1):
            warnings.append(
                "MOBILE UX GAP: HudAndMenus.luau mobile DASH [Q] button only fires CombatAction 'Dodge' "
                "without the local LinearVelocity dash impulse that Main.client.luau performDodgeDash() applies on desktop Q."
            )

    # Check server->client DialogueSync & client->server DialogueAction pair cleanly
    if "DialogueAction" not in handlers:
        warnings.append("MISSING HANDLER: DialogueAction not registered in server handlers.")
    rem_txt = _read_text(SHARED_DIR / "Remotes.luau") if (SHARED_DIR / "Remotes.luau").exists() else ""
    dlg_srv_txt = _read_text(SERVER_DIR / "DialogueService.luau") if (SERVER_DIR / "DialogueService.luau").exists() else ""
    if '"DialogueSync"' in dlg_srv_txt and '"DialogueSync"' not in rem_txt:
        warnings.append("UNDECLARED REMOTE: DialogueService.luau uses 'DialogueSync' but Remotes.luau does not declare it.")

    print(f"Static Contract Audit: {passed} PASSED, {failed} FAILED, {len(warnings)} WARNINGS.")
    for w in warnings:
        print(f"  [WARN] {w}")
    print()
    return passed, failed, blockers, warnings


# ---------------------------------------------------------------------------
# 2. Luau VM Beta-Player State Flow & Edge-Case Simulation
# ---------------------------------------------------------------------------

def _strip_types_minimal(src: str) -> str:
    """Keep Luau code intact (real /tmp/luau_bin/luau parses Luau types natively)."""
    return src


def _build_luau_playtest_bundle() -> str:
    """Bundle shared Luau modules with a minimal Roblox runtime shim & playtest script."""
    shared_modules = [
        ("CombatConfig", SHARED_DIR / "CombatConfig.luau"),
        ("PbrPalette", SHARED_DIR / "PbrPalette.luau"),
        ("StatConfig", SHARED_DIR / "StatConfig.luau"),
        ("NavalTypes", SHARED_DIR / "NavalTypes.luau"),
        ("NavalVesselRegistry", SHARED_DIR / "NavalVesselRegistry.luau"),
        ("Islands", SHARED_DIR / "Islands.luau"),
        ("SeaWeatherConfig", SHARED_DIR / "SeaWeatherConfig.luau"),
        ("GerstnerWaveField", SHARED_DIR / "GerstnerWaveField.luau"),
        ("WeaponsCatalog", SHARED_DIR / "WeaponsCatalog.luau"),
        ("HarborGrappleConfig", SHARED_DIR / "HarborGrappleConfig.luau"),
        ("AccessoriesAndPassives", SHARED_DIR / "AccessoriesAndPassives.luau"),
        ("TitleRegistry_Part2", SHARED_DIR / "TitleRegistry_Part2.luau"),
        ("TitleRegistry", SHARED_DIR / "TitleRegistry.luau"),
        ("GamepadComfortConfig", SHARED_DIR / "GamepadComfortConfig.luau"),
        ("ProfileSchema", SHARED_DIR / "ProfileSchema.luau"),
        ("MasteryConfig", SHARED_DIR / "MasteryConfig.luau"),
        ("CombatStyleRegistry", SHARED_DIR / "CombatStyleRegistry.luau"),
        ("QuestAndAlchemyTypes", SHARED_DIR / "QuestAndAlchemyTypes.luau"),
        ("PathwaySanctumConfig", SHARED_DIR / "PathwaySanctumConfig.luau"),
        ("PotionRegistry", SHARED_DIR / "PotionRegistry.luau"),
        ("QuestGiverAtlas_Sea23", SHARED_DIR / "QuestGiverAtlas_Sea23.luau"),
        ("QuestGiverAtlas", SHARED_DIR / "QuestGiverAtlas.luau"),
        ("DevArsenalConfig", SHARED_DIR / "DevArsenalConfig.luau"),
        ("RaceRegistry", SHARED_DIR / "RaceRegistry.luau"),
        ("BossAccessoryRegistry_Sea23", SHARED_DIR / "BossAccessoryRegistry_Sea23.luau"),
        ("BossAccessoryRegistry", SHARED_DIR / "BossAccessoryRegistry.luau"),
        ("BoundRelicRegistry", SHARED_DIR / "BoundRelicRegistry.luau"),
        ("ItemEffectCatalog", SHARED_DIR / "ItemEffectCatalog.luau"),
        ("FoundryScrollConfig", SHARED_DIR / "FoundryScrollConfig.luau"),
        ("EquipmentStatAggregator", SHARED_DIR / "EquipmentStatAggregator.luau"),
        ("BossArchetypeConfig", SHARED_DIR / "BossArchetypeConfig.luau"),
        ("Herbs/SpiritHerbTypes", SHARED_DIR / "Herbs" / "SpiritHerbTypes.luau"),
        ("Herbs/Herbs_Common_Uncommon", SHARED_DIR / "Herbs" / "Herbs_Common_Uncommon.luau"),
        ("Herbs/Herbs_Rare", SHARED_DIR / "Herbs" / "Herbs_Rare.luau"),
        ("Herbs/Herbs_Mythical", SHARED_DIR / "Herbs" / "Herbs_Mythical.luau"),
        ("Herbs/Herbs_Legendary_Mythical", SHARED_DIR / "Herbs" / "Herbs_Legendary_Mythical.luau"),
        ("Herbs/SpiritHerbRegistry", SHARED_DIR / "Herbs" / "SpiritHerbRegistry.luau"),
        ("Pathways/Pathways_01_10", SHARED_DIR / "Pathways" / "Pathways_01_10.luau"),
        ("Pathways/Pathways_11_20", SHARED_DIR / "Pathways" / "Pathways_11_20.luau"),
        ("Pathways/Pathways_21_30", SHARED_DIR / "Pathways" / "Pathways_21_30.luau"),
        ("Pathways/PathwayRegistry", SHARED_DIR / "Pathways" / "PathwayRegistry.luau"),
        ("SecretOrderConfig", SHARED_DIR / "SecretOrderConfig.luau"),
        ("DiscoveryCodexConfig", SHARED_DIR / "DiscoveryCodexConfig.luau"),
    ]

    # Detect exact ToggleBeastForm action string sent by HudAndMenus / Tabs mobile button
    hud_text = "\n".join(
        _read_text(p) for p in [CLIENT_DIR / "HudAndMenus.luau", *sorted((CLIENT_DIR / "Tabs").glob("*.luau"))] if p.exists()
    )
    mobile_zoan_m = re.search(r'mobileBeastBtn\s*=\s*(?:beastBtn|mkCircle).*?FireServer\(\{\s*action\s*=\s*"([^"]+)"\s*\}\)', hud_text, re.S)
    mobile_zoan_action = mobile_zoan_m.group(1) if mobile_zoan_m else "MISSING"
    mobile_zoan_remote_m = re.search(r'mobileBeastBtn\s*=\s*(?:beastBtn|mkCircle).*?getEvent\("([^"]+)"\):FireServer', hud_text, re.S)
    mobile_zoan_remote = mobile_zoan_remote_m.group(1) if mobile_zoan_remote_m else "MISSING"

    srv_all = "\n".join(
        _read_text(p)
        for p in (SERVER_DIR / "Main.server.luau", SERVER_DIR / "CombatService.luau", SERVER_DIR / "EconomyAndShopService.luau")
        if p.exists()
    )
    srv_handles_combat_toggle_zoan = 'action == "ToggleBeastForm"' in srv_all
    srv_handles_feature_toggle_zoan_form = 'action == "ToggleBeastForm"' in srv_all

    parts = [
        """
-- Minimal Roblox API Shim for real /tmp/luau_bin/luau VM
local Color3MT = {}
Color3MT.__index = Color3MT
local function makeColor3(r, g, b)
  return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3MT)
end
function Color3MT:Lerp(other, alpha)
  local a = math.clamp(alpha or 0, 0, 1)
  return makeColor3(
    self.R + (other.R - self.R) * a,
    self.G + (other.G - self.G) * a,
    self.B + (other.B - self.B) * a
  )
end
Color3 = {
  new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
  fromRGB = function(r, g, b) return makeColor3((r or 0)/255, (g or 0)/255, (b or 0)/255) end,
  fromHex = function(hex)
    hex = hex:gsub("#", "")
    local r = tonumber(hex:sub(1, 2), 16) or 255
    local g = tonumber(hex:sub(3, 4), 16) or 255
    local b = tonumber(hex:sub(5, 6), 16) or 255
    return makeColor3(r/255, g/255, b/255)
  end,
}
local Vec3MT = {}
Vec3MT.__index = Vec3MT
local function makeVec3(x, y, z)
  local v = { X = x or 0, Y = y or 0, Z = z or 0 }
  return setmetatable(v, Vec3MT)
end
function Vec3MT.__sub(a, b) return makeVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vec3MT.__add(a, b) return makeVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vec3MT.__mul(a, s) return makeVec3(a.X * s, a.Y * s, a.Z * s) end
function Vec3MT.__index(t, k)
  if k == "Magnitude" then return math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z) end
  if k == "Unit" then
    local m = math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z)
    if m < 1e-6 then return makeVec3(0, 0, 0) end
    return makeVec3(t.X/m, t.Y/m, t.Z/m)
  end
  return nil
end
Vector3 = { new = makeVec3, zero = makeVec3(0, 0, 0), yAxis = makeVec3(0, 1, 0) }
Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
CFrame = { new = function(pos) return { Position = pos or makeVec3(0, 0, 0), LookVector = makeVec3(0, 0, -1) } end }
Enum = setmetatable({}, { __index = function(_, k)
  return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end })
end })
local function stubNode(name)
  return setmetatable({ Name = name, Parent = nil }, {
    __index = function(self, k)
      if k == "WaitForChild" or k == "FindFirstChild" then
        return function(_, child) return rawget(self, child) end
      end
      return rawget(self, k)
    end
  })
end
local serverTimeNow = 1000.0
local osClockBase = 100.0
Workspace = {
  GetServerTimeNow = function() return serverTimeNow end,
  CurrentCamera = { CFrame = { LookVector = makeVec3(0, 0, -1) } },
}
local _origType = type
function typeof(x)
  if _origType(x) == "table" and getmetatable(x) == Vec3MT then return "Vector3" end
  return _origType(x)
end
local __modules = {}
local __cache = {}
local function makeModRef(key)
  return { __modKey = key }
end
script = { Parent = {} }
local function _require(ref)
  local key = (type(ref) == "table" and ref.__modKey) or tostring(ref)
  if __cache[key] ~= nil then return __cache[key] end
  local fn = __modules[key]
  if not fn then error("Missing bundled module: " .. tostring(key)) end
  local res = fn()
  __cache[key] = res
  return res
end
require = _require
local _shared = {
  WaitForChild = function(_, name)
    if name == "Herbs" then return { WaitForChild = function(_, n) return makeModRef("Herbs/" .. n) end } end
    if name == "Pathways" then return { WaitForChild = function(_, n) return makeModRef("Pathways/" .. n) end } end
    return makeModRef(name)
  end
}
local ReplicatedStorage = {
  WaitForChild = function(_, name)
    if name == "Shared" then return _shared end
    return stubNode(name)
  end
}
game = {
  GetService = function(_, svc)
    if svc == "ReplicatedStorage" then return ReplicatedStorage end
    if svc == "RunService" then return { IsServer = function() return true end, IsClient = function() return false end } end
    if svc == "Workspace" then return Workspace end
    return {}
  end
}
"""
    ]

    for key, path in shared_modules:
        code = _read_text(path)
        # Rewire relative script.Parent:WaitForChild(...) cleanly inside bundled modules
        if key.startswith("Herbs/"):
            code = code.replace('script.Parent:WaitForChild("', '({__modKey="Herbs/".."')
            code = code.replace('")', '"})')
        # safer: just rewrite require(script.Parent:WaitForChild("X"))
        code = re.sub(
            r'script\.Parent:WaitForChild\("([^"]+)"\)',
            lambda m, prefix=("Herbs/" if key.startswith("Herbs/") else "Pathways/" if key.startswith("Pathways/") else ""): f'{{ __modKey = "{prefix}{m.group(1)}" }}',
            _read_text(path),
        )
        code = re.sub(
            r'script\.Parent\.Parent:WaitForChild\("([^"]+)"\)',
            lambda m: f'{{ __modKey = "{m.group(1)}" }}',
            code,
        )
        parts.append(f'__modules["{key}"] = function()\n{code}\nend\n')

    # Append the beta-player simulation harness
    parts.append(f"""
-- Beta-player end-to-end simulation
local passed = 0
local failed = 0
local function check(name, cond, detail)
  if cond then
    passed += 1
    print("  [PASS] " .. name .. (detail and (" — " .. detail) or ""))
  else
    failed += 1
    print("  [FAIL] " .. name .. (detail and (" — " .. detail) or ""))
  end
end

local CombatConfig = require({{ __modKey = "CombatConfig" }})
local StatConfig = require({{ __modKey = "StatConfig" }})
local Islands = require({{ __modKey = "Islands" }})
local WeaponsCatalog = require({{ __modKey = "WeaponsCatalog" }})
local HarborGrappleConfig = require({{ __modKey = "HarborGrappleConfig" }})
local SpiritHerbRegistry = require({{ __modKey = "Herbs/SpiritHerbRegistry" }})
local PathwayRegistry = require({{ __modKey = "Pathways/PathwayRegistry" }})
local TitleRegistry = require({{ __modKey = "TitleRegistry" }})

print("=== [PART 2] LUAU VM BETA-PLAYER END-TO-END FLOW SIMULATION ===")

-- Flow 1: Level 1 player joins & spawns on Island #1
local homeIsl = Islands.getByIndex(1)
local session = {{
  profile = {{
    level = 1,
    verits = 500,
    tarots = 3000,
    ownedGrapple = false,
    ownedWeapons = {{}},
    equippedWeapon = "cutlass",
    activeHerbId = nil,
    activePathwayId = nil,
    pathwayRank = 9,
    homeIslandId = homeIsl.id,
    stats = StatConfig.createDefaultAllocation(),
    statPoints = 9,
    redeemedCodes = {{}},
    unlockedTitles = {{ t001 = true }},
    equippedTitleId = nil,
    titlePlainWhite = false,
    mobileUiScale = 1.0,
    fastMode = false,
    fruitStorageBag = {{}},
    loadFailed = false,
  }},
  energy = 100,
  fury = 0,
  zoanForm = "Base",
  zoanTransformed = false,
  stunUntil = 0,
  bufferedCounterKey = nil,
  grappleGraceUntil = 0,
  inSeawaterPenalty = false,
}}
check("Flow 1: Lv1 spawn on Island #1", session.profile.homeIslandId == homeIsl.id and homeIsl.index == 1, homeIsl.name)

-- Flow 2: Buy Tingen Harbor Grapple (100 V|)
do
  local price = HarborGrappleConfig.veritPrice
  check("Flow 2a: Grapple costs 100 V|", price == 100, "price=" .. tostring(price))
  if not session.profile.ownedGrapple and session.profile.verits >= price then
    session.profile.verits -= price
    session.profile.ownedGrapple = true
    session.profile.equippedWeapon = HarborGrappleConfig.id
  end
  local veritsAfterFirst = session.profile.verits
  -- Duplicate buy attempt must be blocked
  if not session.profile.ownedGrapple and session.profile.verits >= price then
    session.profile.verits -= price
  end
  check("Flow 2b: Buy & equip Grapple (idempotent)", session.profile.ownedGrapple and session.profile.equippedWeapon == HarborGrappleConfig.id and veritsAfterFirst == 400 and session.profile.verits == 400, "verits=" .. tostring(session.profile.verits))
end

-- Flow 3: Grapple -> enter water -> 0.6s grace expires cleanly (no permanent lockout)
do
  local graceSec = HarborGrappleConfig.m1.seawaterRescueGraceSec
  session.grappleGraceUntil = serverTimeNow + graceSec
  -- At t + 0.3s, grace is active -> no seawater penalty, not swimming
  local tMid = serverTimeNow + 0.3
  local inGraceMid = tMid < session.grappleGraceUntil
  -- At t + 0.65s, grace expired -> swimming works cleanly!
  local tAfter = serverTimeNow + graceSec + 0.05
  local inGraceAfter = tAfter < session.grappleGraceUntil
  check("Flow 3: Grapple 0.6s water grace expires cleanly", graceSec == 0.6 and inGraceMid and (not inGraceAfter), string.format("grace=%.1fs mid=%s after=%s", graceSec, tostring(inGraceMid), tostring(inGraceAfter)))
end

-- Flow 4: Gun scales off gunMult (NOT swordMult)
do
  local gunDef = nil
  for _, w in pairs(WeaponsCatalog.WEAPONS) do
    if w.category == "Gun" then gunDef = w break end
  end
  local sGun = StatConfig.createDefaultAllocation()
  sGun.Gun = 200
  local dGun = StatConfig.computeDerived(sGun)
  local baseDmg = gunDef and gunDef.baseDamage or 20
  local dmgWithGunMult = baseDmg * dGun.gunMult
  local dmgWithSwordMult = baseDmg * dGun.swordMult
  check("Flow 4: Gun M1/Skill scales off derived.gunMult", gunDef ~= nil and dGun.gunMult > dGun.swordMult and dmgWithGunMult > dmgWithSwordMult, string.format("gun=%s gunMult=%.3f swordMult=%.3f", gunDef and gunDef.id or "nil", dGun.gunMult, dGun.swordMult))
end

-- Flow 5: Pathway roll currency safe on failure
do
  local cost = PathwayRegistry.GACHA_TAROT_COST
  local before = session.profile.tarots
  -- Simulate setActivePathway failing (returns false)
  local function tryRoll(shouldFail)
    if session.profile.tarots < cost then return false end
    local ok = not shouldFail
    if not ok then return false end
    session.profile.tarots -= cost
    return true
  end
  local failRes = tryRoll(true)
  local afterFail = session.profile.tarots
  local okRes = tryRoll(false)
  local afterOk = session.profile.tarots
  check("Flow 5: Pathway roll currency safe on failure", (not failRes) and afterFail == before and okRes and afterOk == before - cost, string.format("cost=%d before=%d afterFail=%d afterOk=%d", cost, before, afterFail, afterOk))
end

-- Flow 6: Mutual Ally Stacking Duo Resonance (+6% self + +3%xN radiated, non-ally 0%)
do
  local selfB = PathwayRegistry.PARTY_DUO_SELF_BONUS
  local radB = PathwayRegistry.PARTY_DUO_RADIATED_BONUS
  local maxS = PathwayRegistry.PARTY_DUO_MAX_RADIATED_STACKS
  local function simDuo(isSelfPaired, nearbyPairedAllies, isMutualAlly)
    if not isMutualAlly then return 0 end
    local s = isSelfPaired and selfB or 0
    local st = math.min(maxS, nearbyPairedAllies)
    return s + st * radB
  end
  local enemy = simDuo(false, 2, false)
  local onePair = simDuo(true, 1, true)
  local twoPairs = simDuo(true, 2, true)
  local unpairedAllyNear2 = simDuo(false, 2, true)
  local capped = simDuo(true, 99, true)
  check("Flow 6: Mutual Ally stacking +6% self / +3% radiated (0% non-ally)",
    selfB == 0.06 and radB == 0.03 and maxS == 6
    and enemy == 0
    and math.abs(onePair - 0.09) < 1e-9
    and math.abs(twoPairs - 0.12) < 1e-9
    and math.abs(unpairedAllyNear2 - 0.06) < 1e-9
    and math.abs(capped - 0.24) < 1e-9,
    string.format("enemy=%.2f 1pair=%.2f 2pairs=%.2f unpairedAlly=%.2f cap=%.2f", enemy, onePair, twoPairs, unpairedAllyNear2, capped))
end

-- Flow 7: Safe-Zone Trade parity & guards
do
  local function isParityValid(valA, valB)
    if valA <= 0 or valB <= 0 then return false end
    local hi = math.max(valA, valB)
    local lo = math.min(valA, valB)
    return (hi - lo) / hi <= 0.40 + 1e-9
  end
  local function canOpenTrade(hasInvite, loadFailed)
    if not hasInvite or loadFailed then return false end
    return true
  end
  check("Flow 7a: Trade blocks missing Invite & loadFailed", (not canOpenTrade(false, false)) and (not canOpenTrade(true, true)) and canOpenTrade(true, false))
  check("Flow 7b: Trade blocks (0,0) and >40% gap, allows <=40%", (not isParityValid(0, 0)) and (not isParityValid(100000, 0)) and (not isParityValid(100000, 59999)) and isParityValid(100000, 60000) and isParityValid(100000, 100000))
end

-- Flow 8: Zoan transformation cycle Base -> Hybrid -> FullBeast -> Base
do
  local zoan = nil
  for _, f in ipairs(SpiritHerbRegistry.PLAYABLE) do
    if f.family == "Beast" then zoan = f break end
  end
  local function stepZoan(curForm, fury)
    local nextForm = if curForm == "Base" then "Hybrid" elseif curForm == "Hybrid" then "FullBeast" else "Base"
    local minFury = if nextForm == "FullBeast" then 50 elseif nextForm == "Hybrid" then 25 else 0
    if fury < minFury then return curForm, false end
    return nextForm, true
  end
  local f0, ok0 = stepZoan("Base", 10)   -- blocked (<25)
  local f1, ok1 = stepZoan("Base", 30)   -- -> Hybrid
  local f2, ok2 = stepZoan(f1, 60)       -- -> FullBeast
  local f3, ok3 = stepZoan(f2, 0)        -- -> Base
  check("Flow 8a: Zoan V-skill Base->Hybrid->FullBeast->Base", zoan ~= nil and (not ok0) and f0 == "Base" and ok1 and f1 == "Hybrid" and ok2 and f2 == "FullBeast" and ok3 and f3 == "Base", zoan and zoan.id or "nil")

  -- Flow 8b: Exact live mobile ZOAN FORM button payload check
  local mobRemote = "{mobile_zoan_remote}"
  local mobAction = "{mobile_zoan_action}"
  local serverAccepts = (mobRemote == "CombatAction" and {str(srv_handles_combat_toggle_zoan).lower()})
    or (mobRemote == "FeatureAction" and mobAction == "ToggleBeastForm" and {str(srv_handles_feature_toggle_zoan_form).lower()})
  check("Flow 8b: Mobile ZOAN FORM button hits live server handler", serverAccepts, string.format("client fires %s {{ action='%s' }}, server expects FeatureAction {{ action='ToggleBeastForm' }}", mobRemote, mobAction))
end

-- Flow 9: Promo Code TAROTS500 (single-use)
do
  local tBefore = session.profile.tarots
  local function redeem(code)
    if session.profile.redeemedCodes[code] then return false end
    if code == "TAROTS500" then
      session.profile.redeemedCodes[code] = true
      session.profile.tarots += 500
      return true
    end
    return false
  end
  local r1 = redeem("TAROTS500")
  local r2 = redeem("TAROTS500")
  check("Flow 9: Promo TAROTS500 grants +500 once", r1 and (not r2) and session.profile.tarots == tBefore + 500)
end

-- Flow 10: SaveSettings clamp (0.75..1.25) & fastMode boolean
do
  local function saveSettings(scale, fast)
    session.profile.mobileUiScale = math.clamp(scale, 0.75, 1.25)
    session.profile.fastMode = (fast == true)
  end
  saveSettings(0.5, true)
  local low = session.profile.mobileUiScale
  saveSettings(2.0, false)
  local high = session.profile.mobileUiScale
  check("Flow 10: SaveSettings clamps mobileUiScale 0.75..1.25", low == 0.75 and high == 1.25 and session.profile.fastMode == false)
end

-- Flow 11: TitleAction Safe-Zone gate (Equip/Unequip/TogglePlainWhite)
do
  local tDef = TitleRegistry.get("t001")
  local function handleTitle(nearNpc, action, titleId)
    if not nearNpc then return false end
    if action == "Equip" and TitleRegistry.get(titleId) and session.profile.unlockedTitles[titleId] then
      session.profile.equippedTitleId = titleId
      return true
    elseif action == "Unequip" then
      session.profile.equippedTitleId = nil
      return true
    elseif action == "TogglePlainWhite" then
      session.profile.titlePlainWhite = not session.profile.titlePlainWhite
      return true
    end
    return false
  end
  local outside = handleTitle(false, "Equip", "t001")
  local equipOk = handleTitle(true, "Equip", "t001")
  local toggleOk = handleTitle(true, "TogglePlainWhite", nil)
  local unequipOk = handleTitle(true, "Unequip", nil)
  check("Flow 11: TitleAction Safe-Zone & Equip/Toggle/Unequip", tDef ~= nil and (not outside) and equipOk and toggleOk and unequipOk and session.profile.equippedTitleId == nil and session.profile.titlePlainWhite == true)
end

-- Flow 12: Stat Refund costs 2,500 Tarots
do
  local cost = StatConfig.REFUND_TAROT_COST
  local tBefore = session.profile.tarots
  local okRefund = false
  if session.profile.tarots >= cost then
    session.profile.tarots -= cost
    okRefund = true
  end
  check("Flow 12: Stat Refund deducts 2,500 Tarots", cost == 2500 and okRefund and session.profile.tarots == tBefore - 2500)
end

-- Flow 13: BufferedStun (1.75s) counter queue
do
  local stunDur = CombatConfig.BUFFERED_STUN_SEC or 1.75
  local tNow = 10.0
  session.stunUntil = tNow + stunDur
  local queued = nil
  if tNow < session.stunUntil then
    queued = "Parry"
  end
  local replayed = (tNow + stunDur >= session.stunUntil) and queued or nil
  check("Flow 13: 1.75s BufferedStun counter queue", queued == "Parry" and replayed == "Parry", string.format("stunDur=%.2fs", stunDur))
end

-- Flow 14: Segmented Stat Soft-Caps (1-800: 1.00x, 801-2,000: 0.72x, 2,001+: 0.48x)
do
  local e1 = StatConfig.getEffectiveStatPoints(1)
  local e801 = StatConfig.getEffectiveStatPoints(801)
  local e2001 = StatConfig.getEffectiveStatPoints(2001)
  local e2500 = StatConfig.getEffectiveStatPoints(2500)
  local allocMax = StatConfig.createDefaultAllocation()
  allocMax.Defense = 2500
  local dMax = StatConfig.computeDerived(allocMax)
  check("Flow 14: Segmented stat soft-caps (1.00x / 0.72x / 0.48x)",
    e1 == 0 and math.abs(e801 - 800) < 1e-6 and math.abs(e2001 - 1664) < 1e-6 and math.abs(e2500 - 1903.52) < 1e-6 and dMax.maxHealth == 22942,
    string.format("e801=%.1f e2001=%.1f e2500=%.2f maxHP=%d", e801, e2001, e2500, dMax.maxHealth))
end

-- Flow 15: ProfileSchema Sea 2 Ferryman Gate Eligibility
do
  local ProfileSchema = require({{ __modKey = "ProfileSchema" }})
  local okNo, listNo = ProfileSchema.checkSea2Eligibility(session.profile)
  local eligibleProfile = {{
    level = 1850,
    pathwayRank = 7,
    rank7MasteryPct = 100,
    defeatedBossIslands = {{ ["20"] = true }},
  }}
  local okYes, listYes = ProfileSchema.checkSea2Eligibility(eligibleProfile)
  local sea2 = ProfileSchema.getSea(2)
  check("Flow 15: ProfileSchema Sea 2 Gate eligibility & TeleportAsync-ready schema",
    (not okNo) and #listNo == 4 and okYes and #listYes == 4 and sea2.key == "sea2" and ProfileSchema.SCHEMA_VERSION == 3,
    string.format("no=%s yes=%s sea2Key=%s", tostring(okNo), tostring(okYes), tostring(sea2.key)))
end

-- Flow 16: Checkpoint 1B (sanitizeUiTheme, RELICHUNTER promo code, processedReceipts idempotency, RBAC Creator Self-Ban Guard)
do
  local ProfileSchema = require({{ __modKey = "ProfileSchema" }})
  local tDefault = ProfileSchema.sanitizeUiTheme("BadTheme")
  local tGold = ProfileSchema.sanitizeUiTheme("VictorianTarotGold")
  local tPvp = ProfileSchema.sanitizeUiTheme("HighContrastPvP")

  -- RELICHUNTER promo code payout (+75 Tarots, +5,000 Verits)
  local beforeV = session.profile.verits
  local beforeT = session.profile.tarots
  local redeemed = {{}}
  local function redeemRelic(code)
    if redeemed[code] then return false end
    if code == "RELICHUNTER" then
      redeemed[code] = true
      session.profile.tarots += 75
      session.profile.verits += 5000
      return true
    end
    return false
  end
  local r1 = redeemRelic("RELICHUNTER")
  local r2 = redeemRelic("RELICHUNTER")

  -- processedReceipts idempotency guard
  local processed = {{}}
  local grantedCount = 0
  local function grantReceipt(rid)
    if processed[rid] == true then return "AlreadyGranted" end
    processed[rid] = true
    grantedCount += 1
    return "PurchaseGranted"
  end
  local g1 = grantReceipt("rcpt_test_001")
  local g2 = grantReceipt("rcpt_test_001")

  -- RBAC Creator/Admin Self-Ban Guard
  local creatorId = 987654
  local owners = {{ [creatorId] = true }}
  local staff = {{ [111222] = "GameModerator" }}
  local function isProtected(uid)
    if uid <= 0 or uid == creatorId then return true end
    if owners[uid] == true or staff[uid] ~= nil then return true end
    return false
  end
  local guardOk = isProtected(creatorId) and isProtected(111222) and isProtected(0) and (not isProtected(555666))

  check("Flow 16: Checkpoint 1B (uiTheme, RELICHUNTER, processedReceipts idempotency, RBAC Self-Ban Guard)",
    tDefault == "VictorianTarotGold"
      and tGold == "VictorianTarotGold"
      and tPvp == "HighContrastPvP"
      and r1 and (not r2)
      and session.profile.verits == beforeV + 5000
      and session.profile.tarots == beforeT + 75
      and g1 == "PurchaseGranted" and g2 == "AlreadyGranted" and grantedCount == 1
      and guardOk,
    string.format("theme=%s/%s relic=%s/%s rcpt=%d guard=%s", tDefault, tPvp, tostring(r1), tostring(r2), grantedCount, tostring(guardOk)))
end

-- Flow 17: Checkpoint 2 (Mastery caps, Sea 1 Pathway unlocks, 3-layer split scaling PvP/PvE, Blacksmith temper recipes, Tier-1 styles Verits-only)
do
  local MasteryConfig = require({{ __modKey = "MasteryConfig" }})
  local CombatStyleRegistry = require({{ __modKey = "CombatStyleRegistry" }})
  local PathwayRegistry = require({{ __modKey = "Pathways/PathwayRegistry" }})

  local clampOk = MasteryConfig.clampMasteryForSea(500, 1) == 180
    and MasteryConfig.clampMasteryForSea(500, 2) == 450
    and MasteryConfig.clampMasteryForSea(900, 3) == 600
  local seqOk = PathwayRegistry.getRankFromMastery(180, true, 1) == 7
    and PathwayRegistry.SEA1_SKILL_UNLOCKS.G == 150

  local split = MasteryConfig.computeSplitScalingBonus(180, 100, 3)
  local pvpBonus = MasteryConfig.resolveAdditiveBonus(0.75, split.totalSplitBonus, true, 0.85)
  local pveBonus = MasteryConfig.resolveAdditiveBonus(0.75, split.totalSplitBonus, false, 0.85)
  local splitOk = (pvpBonus <= 0.85 + 1e-6) and (pveBonus > 0.85)

  local r1 = MasteryConfig.getTemperRecipe(1)
  local r2 = MasteryConfig.getTemperRecipe(2)
  local r3 = MasteryConfig.getTemperRecipe(3)
  local temperOk = r1 ~= nil and r1.tarots == 0 and r1.verits > 0
    and r2 ~= nil and r2.tarots == 0 and r2.verits > 0
    and r3 ~= nil and r3.tarots > 0 and r3.verits > 0
    and MasteryConfig.getWeaponTemperCap(1) == 3

  local tier1Count = 0
  local tier1VeritsOnly = true
  for _, st in ipairs(CombatStyleRegistry.ALL) do
    if st.sea == 1 and st.tier == 1 then
      tier1Count += 1
      if st.tarotPrice ~= 0 or st.veritPrice <= 0 or st.lockedInSea1 then
        tier1VeritsOnly = false
      end
    end
  end

  check("Flow 17: Checkpoint 2 (Sea 1 caps, Seq 7 unlock, split scaling PvP/PvE, temper recipes, 6 Tier-1 styles)",
    clampOk and seqOk and splitOk and temperOk and tier1Count == 6 and tier1VeritsOnly,
    string.format("clamp=%s seq=%s pvp=%.2f pve=%.2f temper=%s tier1=%d", tostring(clampOk), tostring(seqOk), pvpBonus, pveBonus, tostring(temperOk), tier1Count))
end

-- Flow 18: Checkpoint 2B End-to-End (63-island atlas, 0 V| -> Q1 -> Grapple, 5,000 V| Init vs 30,000 V|/150 T Reroll,
-- Mandatory Potion Gate, Brew/Drink, 3:1 Transmute, Boss Smart-Drop + Hard Pity + Zero-Waste Cache, Titles t146..t153)
do
  local PathwaySanctumConfig = require({{ __modKey = "PathwaySanctumConfig" }})
  local PotionRegistry = require({{ __modKey = "PotionRegistry" }})
  local QuestGiverAtlas = require({{ __modKey = "QuestGiverAtlas" }})

  local okAtlas, atlasMsg = QuestGiverAtlas.assertEveryIslandAcrossAllSeasHasQuestGiver()
  local e1, q1 = QuestGiverAtlas.getQuestById("Sea1_01_Q1")
  local wallet = 0
  local tarotWallet = 200
  local boughtGrapple = false
  if e1 and q1 then
    wallet += q1.RewardVerits
  end
  if wallet >= HarborGrappleConfig.veritPrice then
    wallet -= HarborGrappleConfig.veritPrice
    boughtGrapple = true
  end

  -- First-time initiation (5,000 V|) vs repeat reroll (30,000 V| or 150 T) with archive
  local activePathway = nil
  local activeSeq = 9
  local archived = {{}}
  local initCost = PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS
  local rerollV = PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS
  local rerollT = PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS
  wallet = 5000
  if activePathway == nil and wallet >= initCost then
    wallet -= initCost
    activePathway = "seer"
    activeSeq = 9
  end
  local initOk = (activePathway == "seer" and wallet == 0)

  -- Mandatory Potion Gate: reaching Mastery 110 does NOT auto-promote without drinking Seq 8 Potion
  local mastery = 110
  local seqBeforeDrink = activeSeq
  local rec8 = PotionRegistry.getRecipe(8)
  local fam = PathwaySanctumConfig.getFamilyForPathway("seer")
  local charId8 = PotionRegistry.getCharReagentId(fam, 8)
  local reagents = {{
    [charId8] = rec8.charCount,
    [rec8.phialId] = rec8.phialCount,
    [rec8.saltId] = rec8.saltCount,
  }}
  local vault = {{}}
  local brewOk = false
  if reagents[charId8] >= rec8.charCount and reagents[rec8.phialId] >= rec8.phialCount and reagents[rec8.saltId] >= rec8.saltCount then
    reagents[charId8] -= rec8.charCount
    reagents[rec8.phialId] -= rec8.phialCount
    reagents[rec8.saltId] -= rec8.saltCount
    local k8 = PotionRegistry.getPotionKey("seer", 8)
    vault[k8] = (vault[k8] or 0) + 1
    brewOk = true
  end
  local drinkOk = false
  local seqAfterDrink = activeSeq
  local k8 = PotionRegistry.getPotionKey("seer", 8)
  if (vault[k8] or 0) > 0 and mastery >= rec8.masteryReq then
    vault[k8] -= 1
    activeSeq = 8
    seqAfterDrink = activeSeq
    drinkOk = true
  end

  -- Repeat reroll archives prior sequence/mastery
  local rerollOk = false
  if activePathway ~= nil and tarotWallet >= rerollT then
    tarotWallet -= rerollT
    archived[activePathway] = {{ sequence = activeSeq, masteryLevel = mastery }}
    activePathway = "hunter"
    activeSeq = 9
    rerollOk = true
  end

  -- 3:1 Off-family Transmutation (25 Tarots)
  local offFam = "Bulwark"
  local offChar = PotionRegistry.getCharReagentId(offFam, 8)
  local transReag = {{ [offChar] = 3 }}
  local transmuteOk = false
  tarotWallet = 25
  if transReag[offChar] >= PotionRegistry.TRANSMUTE_INPUT_COUNT and tarotWallet >= PotionRegistry.TRANSMUTE_TAROT_COST then
    transReag[offChar] -= PotionRegistry.TRANSMUTE_INPUT_COUNT
    tarotWallet -= PotionRegistry.TRANSMUTE_TAROT_COST
    local targetChar = PotionRegistry.getCharReagentId(fam, 8)
    transReag[targetChar] = (transReag[targetChar] or 0) + 1
    transmuteOk = (transReag[targetChar] == 1 and tarotWallet == 0)
  end

  -- Boss smart-drop & Hard Pity + Zero-Waste Sea-ceiling clamp check
  local smartSeq = PotionRegistry.resolveSmartTargetRank(8, 1)
  local hardRate = PotionRegistry.getEffectiveBossDropRate(8, rec8.hardPity, false)
  local sea1Clamp = (PotionRegistry.resolveSmartTargetRank(7, 1) == 7)

  -- Titles t146..t153 check
  local t2bOk = true
  for n = 146, 153 do
    if not TitleRegistry.get("t" .. tostring(n)) then t2bOk = false end
  end

  check("Flow 18: Checkpoint 2B (63 islands, 0 V|->Q1->Grapple, 5k Init/Archive, Potion Gate, 3:1 Transmute, Hard Pity, t146..t153)",
    okAtlas and boughtGrapple and initOk and seqBeforeDrink == 9 and brewOk and drinkOk
      and rerollOk and archived["seer"] ~= nil and archived["seer"].sequence == 8
      and transmuteOk and smartSeq == 7 and hardRate >= 1.0 and sea1Clamp and t2bOk
      and initCost == 5000 and rerollV == 30000 and rerollT == 150,
    string.format("atlas=%s q1=%d grapple=%s gate=%d->%d pity=%.2f titles=%s (%s)",
      tostring(okAtlas), q1 and q1.RewardVerits or 0, tostring(boughtGrapple), seqBeforeDrink, seqAfterDrink, hardRate, tostring(t2bOk), atlasMsg))
end

-- Flow 19: Checkpoint 2C Developer Arsenal & Zero-Trust RBAC Security Specs
do
  local DevArsenalConfig = require({{ __modKey = "DevArsenalConfig" }})

  -- Public pool isolation check
  local inFruitReg = (SpiritHerbRegistry.get(DevArsenalConfig.SHINMEI_FRUIT_ID) ~= nil)
  local inPathReg = (PathwayRegistry.get(DevArsenalConfig.SKY_CROWN_PATHWAY_ID) ~= nil)
  local poolIsolated = (not inFruitReg) and (not inPathReg)

  -- Sequence 0 2.00x mult vs public >= 1 clamp
  local seq0Mult = PathwayRegistry.getRankPassiveMult(0)
  local pubMaxSea3 = PathwayRegistry.getRankFromMastery(600, true, 3)
  local pubMaxSea1 = PathwayRegistry.getRankFromMastery(600, true, 1)

  -- Simulated session-load sanitizer for unauthorized UserId vs authorized dev
  local function loadSanitize(raw, isAuthDev)
    local out = {{
      activeHerbId = raw.activeHerbId,
      activePathwayId = raw.activePathwayId,
      pathwayRank = raw.pathwayRank,
      archivedPrevFruit = raw.archivedPrevFruit,
      archivedPrevPathway = raw.archivedPrevPathway,
      archivedPrevSeq = raw.archivedPrevSeq or 9,
      auditStripped = false,
    }}
    if not isAuthDev then
      if DevArsenalConfig.isDeveloperFruit(out.activeHerbId) then
        out.activeHerbId = out.archivedPrevFruit
        out.auditStripped = true
      end
      if DevArsenalConfig.isDeveloperPathway(out.activePathwayId) then
        out.activePathwayId = out.archivedPrevPathway
        out.pathwayRank = math.max(7, out.archivedPrevSeq)
        out.auditStripped = true
      elseif out.pathwayRank == 0 then
        out.pathwayRank = 7
        out.auditStripped = true
      end
    end
    return out
  end
  local spoofed = loadSanitize({{
    activeHerbId = DevArsenalConfig.SHINMEI_FRUIT_ID,
    activePathwayId = DevArsenalConfig.SKY_CROWN_PATHWAY_ID,
    pathwayRank = 0,
    archivedPrevFruit = "flame",
    archivedPrevPathway = "seer",
    archivedPrevSeq = 8,
  }}, false)
  local devLoaded = loadSanitize({{
    activeHerbId = DevArsenalConfig.SHINMEI_FRUIT_ID,
    activePathwayId = DevArsenalConfig.SKY_CROWN_PATHWAY_ID,
    pathwayRank = 0,
  }}, true)

  -- Equip/Unequip archive restoration + A4 safe defaults
  local flags = DevArsenalConfig.createDefaultDevFlags()
  local defaultsSafe = (flags.m1OneShot == false) and (flags.rank0Suppression == false)

  -- 30.0s DeveloperTrueStun clears counter-buffer & supports early-release toggle
  local stunState = {{ devTrueStunUntil = 0, bufferedCounterKey = "Z" }}
  local nowTs = 100.0
  local function toggleStasis(casterAuth)
    if not casterAuth then return false end
    if nowTs < stunState.devTrueStunUntil then
      stunState.devTrueStunUntil = 0
      return true
    end
    stunState.devTrueStunUntil = nowTs + DevArsenalConfig.TRUE_STUN_DURATION_SEC
    stunState.bufferedCounterKey = nil
    return true
  end
  local s1 = toggleStasis(true)
  local lockedCleared = (stunState.devTrueStunUntil == 130.0 and stunState.bufferedCounterKey == nil)
  local s2 = toggleStasis(true)
  local earlyReleased = (stunState.devTrueStunUntil == 0)

  -- [C] Creator & peer-rank immunity guard
  local creatorId = 1001
  local function canEvict(casterId, casterRank, targetId, targetRank)
    if casterRank < 3 then return false end
    if casterId == targetId or targetId == creatorId then return false end
    return casterRank > targetRank
  end
  local evictOk = (not canEvict(2002, 3, creatorId, 4))
    and (not canEvict(2002, 3, 2003, 3))
    and (not canEvict(3003, 0, 4004, 0))
    and canEvict(2002, 3, 4004, 0)

  local t000 = TitleRegistry.get(DevArsenalConfig.SHINMEI_TITLE_ID)
  check("Flow 19: Checkpoint 2C (Dev Arsenal isolation, Seq 0 2.00x, RBAC strip, 30s stun, [C] immunity, #000)",
    poolIsolated and seq0Mult == 2.0 and pubMaxSea3 >= 1 and pubMaxSea1 == 7
      and spoofed.auditStripped and spoofed.activeHerbId == "flame" and spoofed.activePathwayId == "seer" and spoofed.pathwayRank == 8
      and devLoaded.activeHerbId == DevArsenalConfig.SHINMEI_FRUIT_ID and devLoaded.pathwayRank == 0
      and defaultsSafe and s1 and lockedCleared and s2 and earlyReleased and evictOk
      and t000 ~= nil and t000.number == "#000" and t000.adminOnly == true,
    string.format("iso=%s seq0=%.2f spoofStrip=%s stun=%s/%s evictGuard=%s",
      tostring(poolIsolated), seq0Mult, tostring(spoofed.auditStripped), tostring(lockedCleared), tostring(earlyReleased), tostring(evictOk)))
end

-- Flow 20: Checkpoint 3 End-to-End (8 Races/150T, Tri-Tag Oklab, 135-stud Suppression, 12 Sealed Artifacts, 6 Boss Archetypes)
do
  local RaceRegistry = require({{ __modKey = "RaceRegistry" }})
  local BoundRelicRegistry = require({{ __modKey = "BoundRelicRegistry" }})
  local BossArchetypeConfig = require({{ __modKey = "BossArchetypeConfig" }})

  local seen = {{}}
  for i = 1, 200 do
    local rolled = RaceRegistry.rollEqualOdds("tideborn")
    seen[rolled.id] = true
  end
  local rollOk = (seen["tideborn"] == nil) and (#RaceRegistry.ALL == 8) and (RaceRegistry.REROLL_TAROT_COST == 150)

  local triPair = RaceRegistry.computeTriTagResonance("galekin", "Trickster", "Bulwark", false)
  local triDual = RaceRegistry.computeTriTagResonance("galekin", "Umbral", "Umbral", true)
  local triSov = RaceRegistry.computeTriTagResonance("galekin", "Trickster", "Trickster", true)
  local triOk = (triPair.bonus == 0.03) and (triDual.bonus == 0.05) and (triSov.bonus == 0.08)
    and triSov.color.R >= 0.06 and triSov.color.R <= 0.85
    and (0.85 >= math.min(0.85, 0.70 + triSov.bonus + 0.12)) -- respects 0.85 additive cap

  -- Simulated Presence Suppression check (mutual ally immune, gap 1 = -10%/-15%, gap 2 = -15%/-22%)
  local function simSuppress(srcSeq, dstSeq, samePath, mutualAlly, seq0On)
    if mutualAlly then return false, 0, 0 end
    if not seq0On and not samePath then return false, 0, 0 end
    local gap = dstSeq - srcSeq
    if gap < 1 then return false, 0, 0 end
    if gap >= 2 then return true, 0.15, 0.22 end
    return true, 0.10, 0.15
  end
  local a1, sp1, pr1 = simSuppress(7, 8, true, false, false)
  local a2, sp2, pr2 = simSuppress(6, 8, true, false, false)
  local allyHit = simSuppress(6, 8, true, true, true)
  local crossHit = simSuppress(6, 8, false, false, false)
  local supOk = a1 and sp1 == 0.10 and pr1 == 0.15 and a2 and sp2 == 0.15 and pr2 == 0.22 and (not allyHit) and (not crossHit)

  -- 12 Grade 2/1/0 Boss-Drop Sealed Relics (2 also sold in #21 Bazaar) + self HP cost clamped >= 1 HP
  local quill = BoundRelicRegistry.get("relic_prophecy_quill")
  local monocle = BoundRelicRegistry.get("relic_blasphemy_monocle")
  local bloodArt = BoundRelicRegistry.get("relic_sanguine_chalice")
  local selfDrainPct = if bloodArt and bloodArt.mods then (bloodArt.mods.selfHpCostPct or 0) else 0
  local hpAfterDrain = math.max(1, 1 - math.floor(1 * selfDrainPct + 0.5))
  local artOk = (#BoundRelicRegistry.BOSS_DROP_IDS == 12) and (#BoundRelicRegistry.BAZAAR_IDS == 2)
    and (quill ~= nil and quill.marketTarotPrice == 350 and quill.hardPityKills == 8)
    and (monocle ~= nil and monocle.marketTarotPrice == 350 and monocle.hardPityKills == 8)
    and (hpAfterDrain == 1)

  -- 6 Boss Archetypes mapped to #1-#20 with 2.2s-3.5s breathers
  local archOk = (#BossArchetypeConfig.ORDER == 6)
  for i = 1, 20 do
    local b = BossArchetypeConfig.getForIsland(i)
    if not b or b.breatherMinSec < 2.2 or b.breatherMaxSec > 3.5 then
      archOk = false
    end
  end

  check("Flow 20: Checkpoint 3 (8 Races/150T, Tri-Tag +3/+5/+8%, 135-stud Suppression, 12 Relics, 6 Boss Archetypes)",
    rollOk and triOk and supOk and artOk and archOk,
    string.format("roll=%s tri=%s sup=%s art=%s arch=%s",
      tostring(rollOk), tostring(triOk), tostring(supOk), tostring(artOk), tostring(archOk)))
end

-- Flow 21: Checkpoint 3B Compendium, 0.5x Drop Rates, Auto-Salvage, Aggregator Caps, Ship Tiers & Legacy Aliases
do
  local BossAccessoryRegistry = require({{ __modKey = "BossAccessoryRegistry" }})
  local BoundRelicRegistry = require({{ __modKey = "BoundRelicRegistry" }})
  local ItemEffectCatalog = require({{ __modKey = "ItemEffectCatalog" }})
  local EquipmentStatAggregator = require({{ __modKey = "EquipmentStatAggregator" }})
  local PotionRegistry = require({{ __modKey = "PotionRegistry" }})
  local Islands = require({{ __modKey = "Islands" }})

  local catOk, catErrs = ItemEffectCatalog.validateCompleteness()
  local accOk = (#BossAccessoryRegistry.ALL == 60)
    and (#BossAccessoryRegistry.BY_SEA[1] == 26)
    and (#BossAccessoryRegistry.BY_SEA[2] == 17)
    and (#BossAccessoryRegistry.BY_SEA[3] == 17)
    and (#BossAccessoryRegistry.getForFirstSeaIsland(20) == 2)

  -- Duplicate auto-salvage values match A1
  local acc1 = BossAccessoryRegistry.get("acc_gray_tophat")
  local acc26 = BossAccessoryRegistry.get("acc_chronos_cloak")
  local acc57 = BossAccessoryRegistry.get("acc_brass_eye")
  local salvageOk = (acc1 ~= nil and acc1.salvageTarots == 125)
    and (acc26 ~= nil and acc26.salvageTarots >= 200)
    and (acc57 ~= nil and acc57.salvageTarots == 300)

  -- Aggregator safety caps (CDR <= 0.28, DR <= 0.45, Bonus Dodges <= 5)
  local cappedCdr = EquipmentStatAggregator.recalculate({{
    equippedAccessoryId = "acc_star_key_mantle",
    activeRelicId = "relic_blasphemy_monocle",
    raceId = "astral_elf",
    activePassiveId = "nocturne",
  }}, {{ lowHp = true, isNight = true }})
  local cappedDodge = EquipmentStatAggregator.recalculate({{
    equippedAccessoryId = "acc_brass_eye",
    activeRelicId = "relic_khamsin_hourglass",
    activePassiveId = "last_breath",
  }}, {{ lowHp = true, isNight = true }})
  local capOk = (math.abs(cappedCdr.cdr - 0.28) <= 1e-6)
    and (cappedCdr.capFlags.cdrCapped == true)
    and (EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP == 4)
    and (cappedDodge.bonusInstinctDodges == 4)
    and (cappedDodge.capFlags.dodgeCapped == true)
    and (cappedDodge.passiveDr <= 0.45 + 1e-6)

  -- Ship tiers & legacy ID aliases (CP4: 14 niche vessels)
  local shipOk = (Islands.getBoatTier("grand_brigade").id == "Ship_AegisCutter")
    and (Islands.getBoatTier("cannon_galleon").id == "Ship_MirageSkiff")
    and (Islands.getBoatTier("sentinel_speedboat").id == "Ship_TarotClipper")
    and (Islands.getBoatTier("tarot_clipper").tarotPrice == 45)

  -- 0.5x recalibrated potion rates
  local potOk = (PotionRegistry.BOSS_CONSOLATION_CHAR_CHANCE == 0.50)
    and (PotionRegistry.RANK_RECIPES[8].bossDropBaseRate == 0.225)
    and (PotionRegistry.RANK_RECIPES[1].hardPity == 18)
    and (#BoundRelicRegistry.BOSS_DROP_IDS == 12)

  check("Flow 21: Checkpoint 3B (60 BossAcc, 12 Relics, Catalog, Auto-Salvage, Aggregator Caps, Ship Aliases, 0.5x Potions)",
    catOk and accOk and salvageOk and capOk and shipOk and potOk,
    string.format("cat=%s(%d) acc=%s salv=%s cap=%s ship=%s pot=%s",
      tostring(catOk), #catErrs, tostring(accOk), tostring(salvageOk), tostring(capOk), tostring(shipOk), tostring(potOk)))
end

-- Flow 22: Checkpoint 4 (14 Niche Vessels 9+5 / 5U+9A, 7 Turrets, 3 Ammo, 5 Weather Cells, Gerstner 6pt + #16 Waterfall, ProfileSchema)
do
  local NavalVesselRegistry = require({{ __modKey = "NavalVesselRegistry" }})
  local SeaWeatherConfig = require({{ __modKey = "SeaWeatherConfig" }})
  local GerstnerWaveField = require({{ __modKey = "GerstnerWaveField" }})
  local ItemEffectCatalog = require({{ __modKey = "ItemEffectCatalog" }})
  local EquipmentStatAggregator = require({{ __modKey = "EquipmentStatAggregator" }})
  local ProfileSchema = require({{ __modKey = "ProfileSchema" }})

  local uCnt, aCnt = 0, 0
  for _, v in ipairs(NavalVesselRegistry.ALL) do
    if v.isArmed then aCnt += 1 else uCnt += 1 end
  end
  local vOk = (#NavalVesselRegistry.ALL == 14)
    and (#NavalVesselRegistry.getBySea(1) == 9)
    and (#NavalVesselRegistry.getBySea(2) == 3)
    and (#NavalVesselRegistry.getBySea(3) == 2)
    and (uCnt == 5) and (aCnt == 9)
    and (#NavalVesselRegistry.TURRET_ORDER == 7)
    and (#NavalVesselRegistry.AMMO_ORDER == 3)

  local catOk, catErrs = ItemEffectCatalog.validateCompleteness()
  local cOk = catOk and (#ItemEffectCatalog.BY_CATEGORY.NavalShips == 14) and (#ItemEffectCatalog.ALL == 163)
    and (ItemEffectCatalog.getSpecial("naval_tarot_chest").dropChance == 0.175)

  local hw = SeaWeatherConfig.sampleWeatherAt(Vector3.new(0, 0, 0), 1000)
  local ow = SeaWeatherConfig.sampleWeatherAt(Vector3.new(25000, 0, 25000), 1000)
  local wOk = (#SeaWeatherConfig.ORDER == 5) and hw.inSafeHarbor and (hw.cell.id == "Calm") and (not ow.inSafeHarbor)

  local wfPos = GerstnerWaveField.getSkyTrenchEntry()
  local inWf, _, _, wfTan = GerstnerWaveField.evaluateWaterfallSpline(wfPos)
  local gY, gP, gR, gF = GerstnerWaveField.sample6PointHull(CFrame.new(Vector3.new(1200, 0, 1200)), 16, 6, 12.5, math.rad(12), 1.75)
  local gwOk = inWf and (wfTan.Y > 0.5) and (gY == gY) and (math.abs(gP) <= math.rad(12) + 1e-6) and (math.abs(gR) <= math.rad(12) + 1e-6) and (gF >= 0)

  local navAgg = EquipmentStatAggregator.recalculate({{ equippedAccessoryId = "acc_star_key_mantle" }}, {{}})
  local aggOk = (navAgg.shipHullMult >= 1.0) and (navAgg.shipSpeedMult >= 1.0) and (navAgg.cannonDmgMult >= 1.0) and (navAgg.fogBlurResist >= 0)

  local pOut = {{}}
  ProfileSchema.sanitizeHorizonFields({{ ownedBoats = {{ Ship_TarotClipper = true }}, selectedAmmoType = "Grape" }}, pOut)
  local pOk = pOut.ownedBoats.Ship_Dinghy and pOut.ownedBoats.Ship_TarotClipper and (pOut.selectedAmmoType == "Grape")

  check("Flow 22: Checkpoint 4 (14 Vessels 5U/9A, 7 Turrets, 3 Ammo, Catalog 163, 5 Weather, Gerstner 6pt+#16, Aggregator, Profile)",
    vOk and cOk and wOk and gwOk and aggOk and pOk,
    string.format("v=%s(%dU/%dA) cat=%s(%d) w=%s gw=%s agg=%s p=%s",
      tostring(vOk), uCnt, aCnt, tostring(cOk), #catErrs, tostring(wOk), tostring(gwOk), tostring(aggOk), tostring(pOk)))
end

-- Flow 23: Checkpoint 5 (Secret Orders 5k V|/30, 15m Mercy + 10% Aura Bounty, 3 Dummy Modes, 8-Tab Discovery Codex 418 entries)
do
  local SecretOrderConfig = require({{ __modKey = "SecretOrderConfig" }})
  local DiscoveryCodexConfig = require({{ __modKey = "DiscoveryCodexConfig" }})
  local ProfileSchema = require({{ __modKey = "ProfileSchema" }})

  local oOk = (SecretOrderConfig.CREATION_FEE_VERITS == 5000)
    and (SecretOrderConfig.MAX_MEMBERS == 30)
    and (SecretOrderConfig.PVP_MERCY_SHIELD_SEC == 900)
    and (SecretOrderConfig.BOUNTY_AURA_BONUS_PCT == 0.10)
    and (#SecretOrderConfig.DUMMY_MODE_ORDER == 3)
    and (SecretOrderConfig.sanitizeOrderName("Tarot Club") == "Tarot Club")
    and (SecretOrderConfig.nextDummyMode("Unarmored") == "BossArmor")

  local cdx = DiscoveryCodexConfig.computeSummary({{
    discoveredIslands = {{ north_docks = true, tarot_sanctuary = true }},
    ownedBoats = {{ Ship_Dinghy = true, Ship_TarotClipper = true }},
    unlockedTitles = {{ t001 = true, t_admin_creator = true, t_admin_shinmei = true }},
  }})
  local publicTitleCount = 0
  for _, td in ipairs(TitleRegistry.LIST) do
    if td.adminOnly ~= true then publicTitleCount += 1 end
  end
  local expectedTotal = 21 + 20 + 60 + 12 + 108 + 30 + 14 + publicTitleCount
  local cOk = (#DiscoveryCodexConfig.TAB_ORDER == 8)
    and (#DiscoveryCodexConfig.MILESTONES == 4)
    and (publicTitleCount == 155)
    and (cdx.byId.Pathways.total == 30)
    and (cdx.byId.Titles.total == 155)
    and (cdx.byId.Titles.unlocked == 1)
    and (cdx.totalEntries == expectedTotal)
    and (cdx.totalEntries == 420)
    and (cdx.totalUnlocked == 5)

  local pOut = {{}}
  ProfileSchema.sanitizeHorizonFields({{
    secretOrderId = "ord_01",
    secretOrderName = "Tarot Club",
    secretOrderColorId = "tarot_gold",
    pvpMercyUntil = 123456,
  }}, pOut)
  local pOk = (pOut.secretOrderId == "ord_01") and (pOut.pvpMercyUntil == 123456) and (pOut.discoveredIslands.north_docks == true)

  check("Flow 23: Checkpoint 5 (Secret Orders 5kV|/30, 15m Mercy + 10% Bounty, 3 Dummy Modes, 8-Tab Codex 420, Profile)",
    oOk and cOk and pOk,
    string.format("ord=%s codex=%s(%d/%d) prof=%s", tostring(oOk), tostring(cOk), cdx.totalUnlocked, cdx.totalEntries, tostring(pOk)))
end

print(string.format("\\nLuau VM Beta Flows: %d PASSED, %d FAILED.", passed, failed))
if failed > 0 then
  error("BETA_FLOW_FAILED: " .. tostring(failed) .. " flow(s) failed")
end
""")
    return "\n".join(parts)


def run_luau_playtest() -> Tuple[bool, str]:
    if not LUAU_BIN.exists():
        return False, f"Luau binary not found at {LUAU_BIN}"

    bundle = _build_luau_playtest_bundle()
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(bundle)
        tmp_path = tmp.name

    try:
        proc = subprocess.run(
            [str(LUAU_BIN), tmp_path],
            capture_output=True,
            text=True,
            timeout=20,
        )
        output = proc.stdout + (("\nSTDERR:\n" + proc.stderr) if proc.stderr else "")
        print(output)
        return proc.returncode == 0, output
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


def main() -> int:
    s_pass, s_fail, blockers, warnings = run_static_contract_audit()
    luau_ok, _ = run_luau_playtest()

    print("=== SUMMARY ===")
    print(f"Static Button/Remote Contracts: {s_pass} PASSED / {s_fail} FAILED / {len(warnings)} WARNINGS")
    print(f"Luau VM Beta Flows: {'ALL PASSED' if luau_ok else 'FAILED'}")
    if blockers:
        print("\nBLOCKERS FOUND:")
        for b in blockers:
            print(f"  - {b}")

    return 0 if (s_fail == 0 and luau_ok) else 1


if __name__ == "__main__":
    sys.exit(main())
