#!/usr/bin/env python3
"""
test_economy_montecarlo.py — Deterministic 10,000-Player Economy Monte-Carlo Simulation.

Loads live prices, payouts, XP curves, MobScalingFormula killXp, ships, weapons,
cargo crates, riddle scrolls, and ship mods directly from Luau source modules via
headless Luau (portable `_resolve_bin`), then runs a deterministic 10,000-player
Monte-Carlo simulation from Lv 1 -> Lv 1,850 across First Sea islands #1-#20:
  - Standard Quester (5,000 players)
  - Cargo Runner     (2,500 players)
  - Boss Bounty      (2,500 players)

Matches live server payout rules:
  - Strict quest-only Verits (`EnemyAIServer.luau:363-364`: 0 Verits from raw kills).
  - Live `EnemyAIServer.luau:1168,1244` killXp (`0.22 * questXpMob` per mob, `0.30 * questXpBoss` per boss).
  - Live `QuestService.luau:169-172` quest payouts (`RewardVerits`, `RewardTarots`, `RewardEXP`).
  - Live `NavalCargoAndModsConfig.computeCargoPayout` formulas.

Verifies:
  1. Zero NaN, inf, or negative Verits/Tarots balances across all 10,000 runs.
  2. Healthy Verits and Tarots faucet-to-sink ratios.
  3. Early affordability of #1 Harbor Grapple (100 V|) and #2 Initiation (5,000 V|).
  4. Affordable First Sea boat progression (entry, mid-tier armed, flagship).
  5. No insurmountable mid-game (#8-#15) dry-grind wall (flags real XP-vs-quest gaps).

Usage:
    python3 roblox/tests/test_economy_montecarlo.py
"""

from __future__ import annotations

import json
import math
import os
import random
import shutil
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_ROOT = TESTS_DIR.parent
SRC_SHARED = ROBLOX_ROOT / "src" / "shared"


def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)


def _percentile(sorted_vals: list[float], pct: float) -> float:
    if not sorted_vals:
        return 0.0
    if len(sorted_vals) == 1:
        return sorted_vals[0]
    k = (len(sorted_vals) - 1) * (pct / 100.0)
    f = math.floor(k)
    c = math.ceil(k)
    if f == c:
        return sorted_vals[int(k)]
    return sorted_vals[f] * (c - k) + sorted_vals[c] * (k - f)


def _fmt_p(vals: list[float], fmt: str = ",.0f") -> str:
    s = sorted(vals)
    return (
        f"p10={format(_percentile(s, 10), fmt)} | "
        f"p50={format(_percentile(s, 50), fmt)} | "
        f"p90={format(_percentile(s, 90), fmt)}"
    )


def extract_live_economy_data() -> dict[str, Any]:
    luau_bin = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
    if not luau_bin.exists():
        raise FileNotFoundError(
            f"luau binary not found (checked LUAU_BIN, PATH, /tmp/luau_bin/luau -> {luau_bin})"
        )

    files = {
        "StatConfig": SRC_SHARED / "StatConfig.luau",
        "MobScalingFormula": SRC_SHARED / "MobScalingFormula.luau",
        "PathwaySanctumConfig": SRC_SHARED / "PathwaySanctumConfig.luau",
        "NavalVesselRegistry": SRC_SHARED / "NavalVesselRegistry.luau",
        "NavalCargoAndModsConfig": SRC_SHARED / "NavalCargoAndModsConfig.luau",
        "WeaponsCatalog": SRC_SHARED / "WeaponsCatalog.luau",
        "QuestGiverAtlas": SRC_SHARED / "QuestGiverAtlas.luau",
        "Islands": SRC_SHARED / "Islands.luau",
        "HarborGrappleConfig": SRC_SHARED / "HarborGrappleConfig.luau",
    }
    sources = {name: path.read_text(encoding="utf-8") for name, path in files.items()}

    parts: list[str] = [
        r"""
local function mkColor(r, g, b) return { r = r or 0, g = g or 0, b = b or 0 } end
local Color3 = { fromRGB = mkColor, new = mkColor, fromHex = function(h) return { hex = tostring(h) } end }
local Vector3 = { new = function(x, y, z) return { x = x or 0, y = y or 0, z = z or 0 } end, zero = { x = 0, y = 0, z = 0 } }
local Enum = setmetatable({}, {
	__index = function(_, k)
		return setmetatable({}, { __index = function(_, v) return tostring(k) .. "." .. tostring(v) end })
	end,
})
local _modules = {}
local script = { Parent = { WaitForChild = function(_, name) return name end } }
local function require(name)
	if _modules[name] ~= nil then return _modules[name] end
	error("Missing stub module: " .. tostring(name))
end
local function jsonEscape(s)
	s = tostring(s)
	s = string.gsub(s, "\\", "\\\\")
	s = string.gsub(s, '"', '\\"')
	s = string.gsub(s, "\n", "\\n")
	s = string.gsub(s, "\r", "\\r")
	s = string.gsub(s, "\t", "\\t")
	return s
end
local function isArray(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
		if k > n then n = k end
	end
	return n == #t
end
local function toJson(v)
	local tv = type(v)
	if tv == "nil" then return "null"
	elseif tv == "boolean" then return if v then "true" else "false"
	elseif tv == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return string.format("%.10g", v)
	elseif tv == "string" then return '"' .. jsonEscape(v) .. '"'
	elseif tv == "table" then
		if isArray(v) then
			local out = {}
			for i = 1, #v do out[i] = toJson(v[i]) end
			return "[" .. table.concat(out, ",") .. "]"
		else
			local out = {}
			for k, val in pairs(v) do
				if type(val) ~= "function" then
					table.insert(out, '"' .. jsonEscape(k) .. '":' .. toJson(val))
				end
			end
			table.sort(out)
			return "{" .. table.concat(out, ",") .. "}"
		end
	end
	return "null"
end
"""
    ]

    for name in (
        "StatConfig",
        "MobScalingFormula",
        "PathwaySanctumConfig",
        "NavalVesselRegistry",
        "NavalCargoAndModsConfig",
        "WeaponsCatalog",
        "QuestGiverAtlas",
        "Islands",
        "HarborGrappleConfig",
    ):
        parts.append(f"_modules[{json.dumps(name)}] = (function()\n{sources[name]}\nend)()\n")

    parts.append(
        r"""
local StatConfig = _modules.StatConfig
local MobScalingFormula = _modules.MobScalingFormula
local PathwaySanctumConfig = _modules.PathwaySanctumConfig
local NavalVesselRegistry = _modules.NavalVesselRegistry
local NavalCargoAndModsConfig = _modules.NavalCargoAndModsConfig
local WeaponsCatalog = _modules.WeaponsCatalog
local QuestGiverAtlas = _modules.QuestGiverAtlas
local Islands = _modules.Islands
local HarborGrappleConfig = _modules.HarborGrappleConfig

local xpByLevel = {}
for lv = 1, StatConfig.MAX_LEVEL do
	xpByLevel[lv] = StatConfig.getXpForNextLevel(lv)
end

local sea1Islands = {}
for _, isl in ipairs(Islands.LIST) do
	if isl.index >= 1 and isl.index <= 20 then
		local tier = MobScalingFormula.getIslandCombatTier(isl.index, isl.minLevel, isl.maxLevel)
		local mobKillXp = math.max(25, math.floor(tier.questXpMob * 0.22))
		local bossKillXp = math.max(90, math.floor(tier.questXpBoss * 0.30))
		local qa = QuestGiverAtlas.getByFirstSeaIndex(isl.index)
		local quests = {}
		if qa and qa.Quests then
			for _, q in ipairs(qa.Quests) do
				local isBoss = (q.Category == "BossWarrant")
				local totalKillXp = if isBoss then bossKillXp else (mobKillXp * (q.RequiredKills or 1))
				table.insert(quests, {
					id = q.QuestId,
					tier = q.TierIndex,
					category = q.Category,
					reqLv = q.RequiredLevel,
					kills = q.RequiredKills,
					verits = q.RewardVerits,
					tarots = q.RewardTarots or 0,
					xp = q.RewardEXP,
					killXp = totalKillXp,
				})
			end
		end
		table.insert(sea1Islands, {
			index = isl.index,
			id = isl.id,
			name = isl.name,
			minLevel = isl.minLevel,
			maxLevel = isl.maxLevel,
			quests = quests,
		})
	end
end

local sea1Boats = {}
for _, v in ipairs(NavalVesselRegistry.ALL) do
	if v.seaId == 1 then
		table.insert(sea1Boats, {
			id = v.id,
			name = v.name,
			veritPrice = v.veritPrice or 0,
			tarotPrice = v.tarotPrice or 0,
			isArmed = v.isArmed == true,
		})
	end
end

local weapons = {}
for _, wid in ipairs(WeaponsCatalog.ORDER) do
	local w = WeaponsCatalog.WEAPONS[wid]
	if w then
		table.insert(weapons, {
			id = w.id,
			sellerIsland = w.sellerIsland or 0,
			veritPrice = w.veritPrice or 0,
			tarotPrice = w.tarotPrice or 0,
		})
	end
end

local cargoCrates = {}
for _, cid in ipairs(NavalCargoAndModsConfig.CARGO_CRATE_ORDER) do
	local c = NavalCargoAndModsConfig.CARGO_CRATES[cid]
	table.insert(cargoCrates, {
		id = c.id,
		buyPriceVerits = c.buyPriceVerits,
		minHopMult = c.minHopMult,
		maxHopMult = c.maxHopMult,
		bonusTarotsBase = c.bonusTarotsBase,
		bonusTarotsPerHop = c.bonusTarotsPerHop,
	})
end

local shipMods = {}
for _, mid in ipairs(NavalCargoAndModsConfig.SHIP_MOD_ORDER) do
	local m = NavalCargoAndModsConfig.SHIP_MODS[mid]
	table.insert(shipMods, { id = m.modId, costVerits = m.costVerits, costTarots = m.costTarots })
end

local riddles = {}
for _, r in ipairs(NavalCargoAndModsConfig.RIDDLE_SCROLLS) do
	table.insert(riddles, { verits = r.reward.verits, tarots = r.reward.tarots })
end

print(toJson({
	maxLevel = StatConfig.MAX_LEVEL,
	statRefundTarotCost = StatConfig.REFUND_TAROT_COST,
	pathwayInitiationVerits = PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS,
	pathwayRerollVerits = PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS,
	pathwayRerollTarots = PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS,
	airStepTeacherVerits = PathwaySanctumConfig.AIR_STEP_TEACHER_COST_VERITS,
	harborGrappleVerits = HarborGrappleConfig.veritPrice,
	xpByLevel = xpByLevel,
	sea1Islands = sea1Islands,
	sea1Boats = sea1Boats,
	weapons = weapons,
	cargoCrates = cargoCrates,
	shipMods = shipMods,
	riddles = riddles,
}))
"""
    )

    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as f:
        f.write("\n".join(parts))
        tmp_path = Path(f.name)
    try:
        proc = subprocess.run([str(luau_bin), str(tmp_path)], text=True, capture_output=True, timeout=30)
    finally:
        tmp_path.unlink(missing_ok=True)
    if proc.returncode != 0:
        raise RuntimeError(f"Headless Luau extraction failed (rc={proc.returncode}):\n{proc.stderr}\n{proc.stdout}")
    return json.loads(proc.stdout.strip())


def run_simulation(data: dict[str, Any], num_players: int = 10_000) -> dict[str, Any]:
    """Fast deterministic 10,000-player Monte-Carlo simulation using precomputed tuples."""
    rng = random.Random(20261226)
    max_level = int(data["maxLevel"])
    # Cumulative XP prefix sums: cum_xp[lv - 1] = total XP needed to be at level `lv`.
    xp_by_lv = [int(x) for x in data["xpByLevel"]]
    cum_xp = [0] * (max_level + 1)
    acc = 0
    for lv in range(1, max_level):
        acc += xp_by_lv[lv - 1]
        cum_xp[lv] = acc
    cum_xp[max_level] = acc

    import bisect

    islands_raw = sorted(data["sea1Islands"], key=lambda x: x["index"])
    island_specs: list[tuple[int, int, list[tuple[int, float, float, float]], list[tuple[int, float, float, float]], list[tuple[float, float]]]] = []
    # (idx, target_lv, mob_tuples, boss_tuples, weapon_tuples)
    weapons_by_island: dict[int, list[tuple[float, float]]] = {}
    for w in data["weapons"]:
        if w["veritPrice"] > 0:
            weapons_by_island.setdefault(int(w["sellerIsland"]), []).append((float(w["veritPrice"]), float(w.get("tarotPrice", 0))))
    for lst in weapons_by_island.values():
        lst.sort()

    for isl in islands_raw:
        idx = int(isl["index"])
        target_lv = max_level if idx == 20 else min(max_level, int(isl["maxLevel"]))
        mobs = sorted(
            [(int(q["reqLv"]), float(q["verits"]), float(q["tarots"]), float(q["xp"] + q["killXp"])) for q in isl["quests"] if q["category"] == "MobSweep"],
            key=lambda t: t[0],
        )
        bosses = sorted(
            [(int(q["reqLv"]), float(q["verits"]), float(q["tarots"]), float(q["xp"] + q["killXp"])) for q in isl["quests"] if q["category"] == "BossWarrant"],
            key=lambda t: t[0],
        )
        island_specs.append((idx, target_lv, mobs, bosses, weapons_by_island.get(idx, [])))

    sea1_boats = sorted(data["sea1Boats"], key=lambda x: x["veritPrice"])
    paid_boats = [b for b in sea1_boats if b["veritPrice"] > 0]
    armed_boats = [b for b in paid_boats if b["isArmed"]]

    grapple_cost = float(data["harborGrappleVerits"])
    init_cost = float(data["pathwayInitiationVerits"])
    airstep_cost = float(data["airStepTeacherVerits"])
    reroll_v = float(data["pathwayRerollVerits"])
    reroll_t = float(data["pathwayRerollTarots"])
    refund_t = float(data["statRefundTarotCost"])
    entry_boat_cost = float(paid_boats[0]["veritPrice"])
    mid_boat_cost = float(armed_boats[0]["veritPrice"]) if armed_boats else entry_boat_cost
    flag_boat_cost = float(max(b["veritPrice"] for b in paid_boats))

    crates = [
        (float(c["buyPriceVerits"]), float(c["minHopMult"]), float(c["maxHopMult"]), float(c["bonusTarotsBase"]), float(c["bonusTarotsPerHop"]))
        for c in data["cargoCrates"]
    ]
    mods = [(float(m["costVerits"]), float(m["costTarots"])) for m in data["shipMods"]]
    riddles = [(float(r["verits"]), float(r["tarots"])) for r in data["riddles"]]
    n_riddles = len(riddles)
    n_mods = len(mods)

    archetypes = ["Standard"] * 5000 + ["CargoRunner"] * 2500 + ["BossBounty"] * 2500
    rng.shuffle(archetypes)

    invalid_balance_count = 0
    per_arch: dict[str, dict[str, list[float]]] = {
        a: {
            "final_v": [], "final_t": [], "ratio_v": [], "ratio_t": [], "quests_total": [],
            "q_grapple": [], "q_init": [], "q_airstep": [],
            "q_entry_boat": [], "q_mid_boat": [], "q_flagship": [],
        }
        for a in ("Standard", "CargoRunner", "BossBounty")
    }
    isl_act_sum = [0.0] * 21
    isl_lv_sum = [0.0] * 21

    rr = rng.random
    ri = rng.randint
    ru = rng.uniform
    floor = math.floor

    for arch in archetypes:
        is_cargo = arch == "CargoRunner"
        is_boss = arch == "BossBounty"
        boss_prob = 0.60 if is_boss else (0.22 if is_cargo else 0.30)
        cargo_prob = 0.30 if is_cargo else 0.0
        riddle_prob = 0.04 if is_cargo else 0.015

        lv = 1
        total_xp = 0.0
        verits = 0.0
        tarots = 0.0
        earned_v = 0.0
        spent_v = 0.0
        earned_t = 0.0
        spent_t = 0.0

        has_grapple = False
        has_init = False
        has_airstep = False
        boat_tier = 0
        weapons_bought = 0
        mods_bought = 0
        rerolls_done = 0
        refunds_done = 0

        q_count = 0
        q_grapple = -1
        q_init = -1
        q_airstep = -1
        q_entry = -1
        q_mid = -1
        q_flag = -1

        for idx, target_lv, mobs, bosses, w_list in island_specs:
            lv_start = lv
            target_xp = cum_xp[target_lv - 1]
            isl_actions = 0
            n_mobs = len(mobs)
            n_boss = len(bosses)
            top_mob = mobs[n_mobs - 1]
            riddle_v, riddle_t = riddles[min(n_riddles - 1, (idx - 1) * n_riddles // 20)]
            w_len = len(w_list)

            # Determine active quest tiers efficiently inside the loop
            while total_xp < target_xp and isl_actions < 2000:
                isl_actions += 1
                q_count += 1

                # Select highest unlocked mob tier
                cur_mob = mobs[0]
                for k in range(n_mobs - 1, -1, -1):
                    if lv >= mobs[k][0]:
                        cur_mob = mobs[k]
                        break

                did_cargo = False
                if cargo_prob > 0.0 and idx >= 2 and rr() < cargo_prob:
                    # Highest affordable cargo crate
                    chosen_c = None
                    for c in crates:
                        if verits >= c[0]:
                            chosen_c = c
                    if chosen_c is not None:
                        buy_v, min_m, max_m, base_t, per_h_t = chosen_c
                        verits -= buy_v
                        spent_v += buy_v
                        hops = ri(2, 4)
                        intact = ru(0.65, 1.0)
                        alpha = (hops - 2) * 0.5
                        mult = min_m + (max_m - min_m) * alpha
                        if mult < 2.2: mult = 2.2
                        elif mult > 3.0: mult = 3.0
                        hp_f = 0.5 + 0.5 * intact
                        gv = float(floor(buy_v * mult * hp_f + 0.5))
                        bt = float(floor((base_t + per_h_t * hops) * hp_f + 0.5))
                        verits += gv
                        earned_v += gv
                        tarots += bt
                        earned_t += bt
                        total_xp += cur_mob[3] * ru(0.55, 0.85)
                        did_cargo = True

                if not did_cargo:
                    use_boss = (n_boss > 0 and lv >= bosses[0][0] and rr() < boss_prob)
                    if use_boss:
                        q = bosses[0] if n_boss == 1 else bosses[ri(0, n_boss - 1)]
                        verits += q[1]
                        earned_v += q[1]
                        tarots += q[2]
                        earned_t += q[2]
                        total_xp += q[3]
                    else:
                        verits += cur_mob[1]
                        earned_v += cur_mob[1]
                        tarots += cur_mob[2]
                        earned_t += cur_mob[2]
                        total_xp += cur_mob[3]

                # Update level when threshold crossed
                while lv < max_level and total_xp >= cum_xp[lv]:
                    lv += 1

                # Occasional Compass Riddle Scroll discovery
                if rr() < riddle_prob:
                    verits += riddle_v
                    earned_v += riddle_v
                    tarots += riddle_t
                    earned_t += riddle_t

                # Track affordability milestones (cumulative earned / wallet)
                if q_grapple < 0 and verits >= grapple_cost:
                    q_grapple = q_count
                if q_init < 0 and earned_v >= init_cost:
                    q_init = q_count
                if q_airstep < 0 and earned_v >= airstep_cost:
                    q_airstep = q_count
                if q_entry < 0 and verits >= entry_boat_cost:
                    q_entry = q_count
                if q_mid < 0 and verits >= mid_boat_cost:
                    q_mid = q_count
                if q_flag < 0 and verits >= flag_boat_cost:
                    q_flag = q_count

                # Spending sinks
                if not has_grapple and verits >= grapple_cost:
                    verits -= grapple_cost; spent_v += grapple_cost; has_grapple = True
                if idx >= 2 and not has_init and verits >= init_cost:
                    verits -= init_cost; spent_v += init_cost; has_init = True
                if idx >= 2 and not has_airstep and verits >= airstep_cost * 1.15:
                    verits -= airstep_cost; spent_v += airstep_cost; has_airstep = True

                if boat_tier == 0 and verits >= entry_boat_cost * 1.2:
                    verits -= entry_boat_cost; spent_v += entry_boat_cost; boat_tier = 1
                elif boat_tier == 1 and idx >= 5 and verits >= mid_boat_cost * 1.15:
                    verits -= mid_boat_cost; spent_v += mid_boat_cost; boat_tier = 2
                elif boat_tier == 2 and idx >= 13 and verits >= flag_boat_cost * 1.15:
                    verits -= flag_boat_cost; spent_v += flag_boat_cost; boat_tier = 3

                if idx >= 3 and mods_bought < n_mods:
                    mv, mt = mods[mods_bought]
                    if verits >= mv * 1.3 and tarots >= mt * 1.3 and rr() < (0.25 if is_cargo else 0.05):
                        verits -= mv; spent_v += mv; tarots -= mt; spent_t += mt; mods_bought += 1

                if w_len > 0 and weapons_bought < 8 and rr() < 0.08:
                    wv, wt = w_list[min(w_len - 1, weapons_bought // 2)]
                    if verits >= wv * 1.25 and tarots >= wt:
                        verits -= wv; spent_v += wv; tarots -= wt; spent_t += wt; weapons_bought += 1

                if idx >= 2 and verits >= 1200 and rr() < 0.12:
                    upkeep = min(verits * 0.05, 800.0 + idx * 1400.0)
                    verits -= upkeep; spent_v += upkeep

                if idx >= 4 and rerolls_done < 4 and verits >= reroll_v * 2.0 and tarots >= reroll_t * 1.6 and rr() < 0.03:
                    verits -= reroll_v; spent_v += reroll_v; tarots -= reroll_t; spent_t += reroll_t; rerolls_done += 1

                if idx >= 8 and refunds_done < 1 and tarots >= refund_t * 1.5 and rr() < 0.02:
                    tarots -= refund_t; spent_t += refund_t; refunds_done += 1

                if idx >= 6 and verits >= 60_000 and rr() < 0.05:
                    gacha = float(floor(min(verits * 0.12, 25_000.0 + idx * 8_000.0)))
                    verits -= gacha; spent_v += gacha

                if verits < 0 or tarots < 0 or verits != verits or tarots != tarots:
                    invalid_balance_count += 1

            isl_act_sum[idx] += isl_actions
            isl_lv_sum[idx] += max(1, lv - lv_start)

        pa = per_arch[arch]
        pa["final_v"].append(verits)
        pa["final_t"].append(tarots)
        pa["ratio_v"].append(earned_v / max(1.0, spent_v))
        pa["ratio_t"].append(earned_t / max(1.0, spent_t))
        pa["quests_total"].append(float(q_count))
        pa["q_grapple"].append(float(q_grapple if q_grapple >= 0 else 99999))
        pa["q_init"].append(float(q_init if q_init >= 0 else 99999))
        pa["q_airstep"].append(float(q_airstep if q_airstep >= 0 else 99999))
        pa["q_entry_boat"].append(float(q_entry if q_entry >= 0 else 99999))
        pa["q_mid_boat"].append(float(q_mid if q_mid >= 0 else 99999))
        pa["q_flagship"].append(float(q_flag if q_flag >= 0 else 99999))

    return {
        "invalid_balance_count": invalid_balance_count,
        "prices": {
            "grapple": grapple_cost,
            "initiation": init_cost,
            "airstep": airstep_cost,
            "entry_boat": entry_boat_cost,
            "mid_armed_boat": mid_boat_cost,
            "flagship_boat": flag_boat_cost,
            "entry_boat_name": paid_boats[0]["name"],
            "mid_armed_boat_name": armed_boats[0]["name"] if armed_boats else "none",
            "flagship_boat_name": max(paid_boats, key=lambda b: b["veritPrice"])["name"],
        },
        "per_arch": per_arch,
        "isl_avg_actions": [isl_act_sum[i] / num_players for i in range(21)],
        "isl_avg_levels": [isl_lv_sum[i] / num_players for i in range(21)],
    }


def main() -> int:
    print("=" * 72)
    print("LEGENDS OF THE TAROS — 10,000-PLAYER ECONOMY MONTE-CARLO (Lv 1 -> 1,850)")
    print("=" * 72)

    data = extract_live_economy_data()
    res = run_simulation(data, num_players=10_000)
    prices = res["prices"]
    pa = res["per_arch"]

    print("\nLive Extracted Anchor Prices (strict quest-only Verits + live killXp):")
    print(f"  #1 Harbor Grapple:      {prices['grapple']:>10,.0f} V|")
    print(f"  #2 Pathway Initiation:  {prices['initiation']:>10,.0f} V|")
    print(f"  #2 Air Step Teacher:    {prices['airstep']:>10,.0f} V|")
    print(f"  Sea 1 Entry Boat:       {prices['entry_boat']:>10,.0f} V| ({prices['entry_boat_name']})")
    print(f"  Sea 1 Mid Armed Boat:   {prices['mid_armed_boat']:>10,.0f} V| ({prices['mid_armed_boat_name']})")
    print(f"  Sea 1 Flagship Boat:    {prices['flagship_boat']:>10,.0f} V| ({prices['flagship_boat_name']})")

    print("\nArchetype Simulation Summaries (p10 | p50 | p90):")
    for arch in ("Standard", "CargoRunner", "BossBounty"):
        m = pa[arch]
        print(f"\n  [{arch}] (n={len(m['final_v']):,})")
        print(f"    Total Actions (Lv 1->1850): {_fmt_p(m['quests_total'], ',.0f')}")
        print(f"    Final Verits Balance:       {_fmt_p(m['final_v'], ',.0f')}")
        print(f"    Final Tarots Balance:       {_fmt_p(m['final_t'], ',.0f')}")
        print(f"    Verits Earned/Spent Ratio:  {_fmt_p(m['ratio_v'], '.2f')}")
        print(f"    Tarots Earned/Spent Ratio:  {_fmt_p(m['ratio_t'], '.2f')}")
        print(f"    Actions to #1 Grapple:      {_fmt_p(m['q_grapple'], ',.0f')}")
        print(f"    Actions to 5k V| (#2 Init): {_fmt_p(m['q_init'], ',.0f')}")
        print(f"    Actions to Entry Boat:      {_fmt_p(m['q_entry_boat'], ',.0f')}")
        print(f"    Actions to Mid Armed Boat:  {_fmt_p(m['q_mid_boat'], ',.0f')}")
        print(f"    Actions to Flagship Boat:   {_fmt_p(m['q_flagship'], ',.0f')}")

    all_ratio_v = pa["Standard"]["ratio_v"] + pa["CargoRunner"]["ratio_v"] + pa["BossBounty"]["ratio_v"]
    all_ratio_t = pa["Standard"]["ratio_t"] + pa["CargoRunner"]["ratio_t"] + pa["BossBounty"]["ratio_t"]
    all_q_grapple = pa["Standard"]["q_grapple"] + pa["CargoRunner"]["q_grapple"] + pa["BossBounty"]["q_grapple"]
    all_q_init = pa["Standard"]["q_init"] + pa["CargoRunner"]["q_init"] + pa["BossBounty"]["q_init"]
    all_q_entry = pa["Standard"]["q_entry_boat"] + pa["CargoRunner"]["q_entry_boat"] + pa["BossBounty"]["q_entry_boat"]
    all_q_mid = pa["Standard"]["q_mid_boat"] + pa["CargoRunner"]["q_mid_boat"] + pa["BossBounty"]["q_mid_boat"]
    all_q_flag = pa["Standard"]["q_flagship"] + pa["CargoRunner"]["q_flagship"] + pa["BossBounty"]["q_flagship"]

    avg_act = res["isl_avg_actions"]
    avg_lvs = res["isl_avg_levels"]
    print("\nIsland Pacing Curve (avg actions to clear band | actions/level):")
    early_apl, mid_apl, late_apl = [], [], []
    mid_max_act = 0.0
    for i in range(1, 21):
        apl = avg_act[i] / max(1.0, avg_lvs[i])
        tag = "EARLY" if i <= 7 else ("MID  " if i <= 15 else "LATE ")
        print(f"  #{i:2d} [{tag}] avg_actions={avg_act[i]:6.2f}  avg_lvs={avg_lvs[i]:6.1f}  actions/lv={apl:.3f}")
        if i <= 7:
            early_apl.append(apl)
        elif i <= 15:
            mid_apl.append(apl)
            mid_max_act = max(mid_max_act, avg_act[i])
        else:
            late_apl.append(apl)

    early_med_apl = statistics.median(early_apl)
    mid_med_apl = statistics.median(mid_apl)
    mid_max_apl = max(mid_apl)
    late_med_apl = statistics.median(late_apl)
    mid_wall_ratio = mid_max_apl / max(0.01, early_med_apl)

    print(
        f"\nBand Median Actions/Level: early(#1-#7)={early_med_apl:.3f}, "
        f"mid(#8-#15)={mid_med_apl:.3f} (max={mid_max_apl:.3f}, max_actions={mid_max_act:.1f}/isl, max/early={mid_wall_ratio:.2f}x), "
        f"late(#16-#20)={late_med_apl:.3f}"
    )

    failures: list[str] = []

    def check(cond: bool, label: str, detail: str) -> None:
        if cond:
            print(f"  [PASS] {label}: {detail}")
        else:
            print(f"  [FAIL] {label}: {detail}")
            failures.append(f"{label}: {detail}")

    print("\nAssertions:")
    check(res["invalid_balance_count"] == 0, "Zero NaN/inf/negative balances", f"invalid_events={res['invalid_balance_count']}")
    p50_rv = statistics.median(all_ratio_v)
    p50_rt = statistics.median(all_ratio_t)
    check(1.0 <= p50_rv <= 12.0, "Healthy Verits faucet-to-sink ratio", f"p50={p50_rv:.2f} ({_fmt_p(all_ratio_v, '.2f')})")
    check(1.0 <= p50_rt <= 35.0, "Healthy Tarots faucet-to-sink ratio", f"p50={p50_rt:.2f} ({_fmt_p(all_ratio_t, '.2f')})")
    p90_grapple = _percentile(sorted(all_q_grapple), 90)
    p90_init = _percentile(sorted(all_q_init), 90)
    check(prices["grapple"] == 100 and p90_grapple <= 2.0, "Affordable #1 Harbor Grapple (100 V|)", f"price={prices['grapple']:.0f} V|, p90_actions={p90_grapple:.1f}")
    check(prices["initiation"] == 5000 and p90_init <= 10.0, "Affordable #2 Pathway Initiation (5,000 V|)", f"price={prices['initiation']:.0f} V|, p90_actions={p90_init:.1f}")
    p90_entry = _percentile(sorted(all_q_entry), 90)
    p90_mid = _percentile(sorted(all_q_mid), 90)
    p90_flag = _percentile(sorted(all_q_flag), 90)
    check(p90_entry <= 10.0 and p90_mid <= 120.0 and p90_flag <= 400.0, "Affordable Sea 1 Boat progression", f"p90 actions -> entry={p90_entry:.0f}, midArmed={p90_mid:.0f}, flagship={p90_flag:.0f}")
    check(
        mid_max_act <= 60.0 and mid_max_apl <= 1.25,
        "No insurmountable mid-game #8-#15 dry-grind wall (<= 60 actions/isl, <= 1.25 actions/lv)",
        f"mid_max={mid_max_act:.1f} actions/isl, mid_max_apl={mid_max_apl:.3f} actions/lv",
    )
    all_solvent = all(min(pa[a]["final_v"]) >= 0 and statistics.median(pa[a]["final_v"]) > 0 for a in pa)
    check(
        all_solvent,
        "All 3 archetypes solvent at Lv 1,850",
        f"p50 V|: Std={statistics.median(pa['Standard']['final_v']):,.0f}, "
        f"Cargo={statistics.median(pa['CargoRunner']['final_v']):,.0f}, "
        f"Boss={statistics.median(pa['BossBounty']['final_v']):,.0f}",
    )

    print("\n" + "=" * 72)
    if failures:
        print(f"RESULT: FAIL ({len(failures)} failed assertions)")
        for f_msg in failures:
            print(f"  - {f_msg}")
        return 1
    print("RESULT: PASS (all economy Monte-Carlo assertions passed)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
