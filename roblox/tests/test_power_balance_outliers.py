#!/usr/bin/env python3
"""
test_power_balance_outliers.py — Headless Luau Power Balance & Outlier Audit.

Loads live modules under roblox/src/shared/:
  - Herbs/SpiritHerbRegistry.luau (113 Spirit Herbs: 108 playable + 5 Second-Sea previews)
  - Pathways/PathwayRegistry.luau (30 Pathways across Ranks 9, 7, 4, 1)
  - MarqueeSetPieceConfig.luau (15 Marquee Set-Pieces + seer_of_fog bonus hook = 16 total)
  - MoveAwakeningConfig.luau (18 open-world [Move ★] trials)
  - CombatConfig.luau (100-HP baseline, combo & skill tables)

Verifies:
  1. Zero NaN / inf / negative / zero-cost-infinite-DPS bugs across all 113 Herbs,
     all 30 Pathways, all 16 Marquee Set-Pieces, and all 18 Awakening Trials.
  2. TTK (against CombatConfig.BASE_MAX_HP = 100 and 10x parity duel HP = 1,000) and
     DPS / Energy efficiency across every Herb and Pathway.
  3. Monotonic rarity median power curve (Common <= Uncommon <= Rare <= Legendary <= Mythical)
     on combined M1+Skill sustained DPS, while documenting the intentional early-game
     Common/Uncommon skill energy/cooldown viability discount (0.85x CD / 0.80x Energy).
  4. Zero broken > 10x outliers (ratio vs. global median and max/min spread) across
     Herbs, Pathways, Marquee Set-Pieces, and Awakening Trials.
  5. Cross-registry referential integrity for all 16 MarqueeSetPieceConfig entries and
     all 18 MoveAwakeningConfig trials (proficiencyRank == 5, labelSuffix == " ★",
     valid dmgMult/cdMult, 16/16 marquee coverage).
"""

from __future__ import annotations

import math
import os
import shutil
import statistics
import subprocess
import tempfile
from pathlib import Path


def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)


ROOT = Path(__file__).resolve().parents[1]
SRC_SHARED = ROOT / "src" / "shared"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")

passed = 0
failed = 0


def check(name: str, ok: bool, detail: str = "") -> None:
    global passed, failed
    if ok:
        passed += 1
        print(f"  [PASS] {name}")
    else:
        failed += 1
        print(f"  [FAIL] {name}" + (f" :: {detail}" if detail else ""))


def is_finite_pos(val: float, allow_zero: bool = False) -> bool:
    if not math.isfinite(val):
        return False
    return val >= 0.0 if allow_zero else val > 0.0


def _build_luau_probe() -> str:
    def rd(rel: str) -> str:
        return (SRC_SHARED / rel).read_text(encoding="utf-8")

    return f'''
local function makeColor3(r, g, b)
	return setmetatable({{ R = r, G = g, B = b }}, {{
		__index = {{
			Lerp = function(self, other, a)
				local t = math.clamp(a or 0, 0, 1)
				return makeColor3(
					self.R + (other.R - self.R) * t,
					self.G + (other.G - self.G) * t,
					self.B + (other.B - self.B) * t
				)
			end,
		}},
	}})
end
Color3 = {{
	new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
}}
function typeof(v) return type(v) end

local MODULES = {{}}
local function reg(name, code)
	local fn, err = loadstring(code, name .. ".luau")
	assert(fn ~= nil, "Compile error in " .. name .. ": " .. tostring(err))
	MODULES[name] = fn
end

reg("SpiritHerbTypes", [===[{rd("Herbs/SpiritHerbTypes.luau")}]===])
reg("Herbs_Common_Uncommon", [===[{rd("Herbs/Herbs_Common_Uncommon.luau")}]===])
reg("Herbs_Rare", [===[{rd("Herbs/Herbs_Rare.luau")}]===])
reg("Herbs_Mythical", [===[{rd("Herbs/Herbs_Mythical.luau")}]===])
reg("Herbs_Legendary_Mythical", [===[{rd("Herbs/Herbs_Legendary_Mythical.luau")}]===])
reg("SpiritHerbRegistry", [===[{rd("Herbs/SpiritHerbRegistry.luau")}]===])
reg("Pathways_01_10", [===[{rd("Pathways/Pathways_01_10.luau")}]===])
reg("Pathways_11_20", [===[{rd("Pathways/Pathways_11_20.luau")}]===])
reg("Pathways_21_30", [===[{rd("Pathways/Pathways_21_30.luau")}]===])
reg("PathwayRegistry", [===[{rd("Pathways/PathwayRegistry.luau")}]===])
reg("CombatConfig", [===[{rd("CombatConfig.luau")}]===])
reg("MarqueeSetPieceConfig", [===[{rd("MarqueeSetPieceConfig.luau")}]===])
reg("MoveAwakeningConfig", [===[{rd("MoveAwakeningConfig.luau")}]===])

local CACHE = {{}}
script = {{
	Parent = {{
		WaitForChild = function(_, child) return child end,
	}},
}}
require = function(name)
	if CACHE[name] ~= nil then return CACHE[name] end
	local fn = assert(MODULES[name], "Missing module: " .. tostring(name))
	local out = fn()
	CACHE[name] = out
	return out
end

local SHR = require("SpiritHerbRegistry")
local PR = require("PathwayRegistry")
local CC = require("CombatConfig")
local MPC = require("MarqueeSetPieceConfig")
local MAC = require("MoveAwakeningConfig")

local function numStr(x)
	if type(x) ~= "number" then return "NaN" end
	if x ~= x then return "NaN" end
	if x == math.huge then return "inf" end
	if x == -math.huge then return "-inf" end
	return string.format("%.6f", x)
end

-- Export CombatConfig baseline
print(table.concat({{
	"CFG",
	numStr(CC.BASE_MAX_HP),
	numStr(CC.BASE_MAX_STAMINA),
	numStr(CC.BASE_MAX_SPIRIT),
	numStr(CC.COMBO_COOLDOWN_SEC),
	numStr(CC.COMBO_STAMINA_COST),
}}, "\t"))

local SKILL_KEYS = {{ "Z", "X", "C", "V", "F", "G" }}

-- 1. All Spirit Herbs (CombatService formula: basePower = 28 * skillSpec.dmgMult, m1Base = 22 * (1 + m1Bonus))
for _, h in ipairs(SHR.ALL) do
	local skillDps = 0
	local skillEps = 0
	local badSkill = ""
	for _, k in ipairs(SKILL_KEYS) do
		local sp = SHR.getSkillSpec(h.id, k)
		if not sp then
			badSkill = badSkill .. k .. ":missing;"
		else
			if type(sp.energy) ~= "number" or sp.energy <= 0 or sp.energy ~= sp.energy or sp.energy == math.huge then
				badSkill = badSkill .. k .. ":badEnergy=" .. tostring(sp.energy) .. ";"
			end
			if type(sp.cd) ~= "number" or sp.cd <= 0 or sp.cd ~= sp.cd or sp.cd == math.huge then
				badSkill = badSkill .. k .. ":badCd=" .. tostring(sp.cd) .. ";"
			end
			if type(sp.dmgMult) ~= "number" or sp.dmgMult <= 0 or sp.dmgMult ~= sp.dmgMult or sp.dmgMult == math.huge then
				badSkill = badSkill .. k .. ":badDmg=" .. tostring(sp.dmgMult) .. ";"
			end
			if sp.energy and sp.energy > 0 and sp.cd and sp.cd > 0 and sp.dmgMult and sp.dmgMult >= 0 then
				skillDps += (28 * sp.dmgMult) / sp.cd
				skillEps += sp.energy / sp.cd
			end
		end
	end
	local m1Bonus = SHR.getM1RarityBonus(h.id)
	local m1Base = 22 * (1 + m1Bonus)
	local hits = math.max(1, tonumber(h.comboHits) or 5)
	local avgComboMult = 0
	for i = 1, hits do
		avgComboMult += (CC.COMBO_MULTIPLIERS[math.min(i, #CC.COMBO_MULTIPLIERS)] or 1.55)
	end
	avgComboMult /= hits
	local m1Dps = (m1Base * avgComboMult) / CC.COMBO_COOLDOWN_SEC
	local m1Eps = CC.COMBO_STAMINA_COST / CC.COMBO_COOLDOWN_SEC
	local combinedDps = skillDps + m1Dps
	local combinedEps = skillEps + m1Eps
	local skillEff = if skillEps > 0 then (skillDps / skillEps) else math.huge
	local combEff = if combinedEps > 0 then (combinedDps / combinedEps) else math.huge
	local flightSpd = tonumber(h.flightSpeed) or 0
	local isPreview = if h.secondSeaPreviewOnly then "1" else "0"
	print(table.concat({{
		"HERB",
		tostring(h.id),
		tostring(h.rarity),
		isPreview,
		tostring(hits),
		numStr(m1Dps),
		numStr(skillDps),
		numStr(skillEps),
		numStr(skillEff),
		numStr(combinedDps),
		numStr(combEff),
		numStr(flightSpd),
		badSkill,
	}}, "\t"))
end

-- 2. All 30 Pathways (CombatConfig.SKILLS scaled by PathwayRegistry.getRankPassiveMult + m1Mod.dmgBonus)
local basePathSkillDps = 0
local basePathSkillEps = 0
local badPathCfg = ""
for _, k in ipairs(SKILL_KEYS) do
	local sp = CC.SKILLS[k]
	if not sp then
		badPathCfg = badPathCfg .. k .. ":missing;"
	else
		if type(sp.spiritCost) ~= "number" or sp.spiritCost <= 0 then
			badPathCfg = badPathCfg .. k .. ":badCost;"
		end
		if type(sp.cooldown) ~= "number" or sp.cooldown <= 0 then
			badPathCfg = badPathCfg .. k .. ":badCd;"
		end
		if type(sp.baseDamage) ~= "number" or sp.baseDamage < 0 then
			badPathCfg = badPathCfg .. k .. ":badDmg;"
		end
		basePathSkillDps += sp.baseDamage / sp.cooldown
		basePathSkillEps += sp.spiritCost / sp.cooldown
	end
end
local m1BasePath = 22
local avgM1Path = 0
for i = 1, CC.COMBO_HITS do
	avgM1Path += CC.COMBO_MULTIPLIERS[i]
end
avgM1Path /= CC.COMBO_HITS
local basePathM1Dps = (m1BasePath * avgM1Path) / CC.COMBO_COOLDOWN_SEC
local m1EpsPath = CC.COMBO_STAMINA_COST / CC.COMBO_COOLDOWN_SEC

for _, p in ipairs(PR.ALL) do
	local dmgBonus = (p.m1Mod and tonumber(p.m1Mod.dmgBonus)) or 0
	local hasDual = if (p.synergyFruits and #p.synergyFruits > 0) then "1" else "0"
	local hasDuo = if (p.duoPathways and #p.duoPathways > 0) then "1" else "0"
	local r9 = PR.getRankPassiveMult(9)
	local r7 = PR.getRankPassiveMult(7)
	local r4 = PR.getRankPassiveMult(4)
	local r1 = PR.getRankPassiveMult(1)
	local sDps9 = basePathSkillDps * r9
	local sDps7 = basePathSkillDps * r7
	local sDps1 = basePathSkillDps * r1
	local mDps9 = basePathM1Dps * (1 + dmgBonus) * r9
	local mDps7 = basePathM1Dps * (1 + dmgBonus) * r7
	local mDps1 = basePathM1Dps * (1 + dmgBonus) * r1
	local comb9 = sDps9 + mDps9
	local comb7 = sDps7 + mDps7
	local comb1 = sDps1 + mDps1
	local eff9 = (sDps9 / basePathSkillEps)
	local eff7 = (sDps7 / basePathSkillEps)
	local eff1 = (sDps1 / basePathSkillEps)
	local combEff7 = comb7 / (basePathSkillEps + m1EpsPath)
	print(table.concat({{
		"PATH",
		tostring(p.id),
		numStr(dmgBonus),
		numStr(sDps9),
		numStr(sDps7),
		numStr(sDps1),
		numStr(comb9),
		numStr(comb7),
		numStr(comb1),
		numStr(eff9),
		numStr(eff7),
		numStr(eff1),
		numStr(combEff7),
		numStr(r4),
		hasDual,
		hasDuo,
		badPathCfg,
	}}, "\t"))
end

-- 3. MarqueeSetPieceConfig (15 marquee + 1 seer_of_fog bonus hook = 16 total)
local mpCount = 0
for _, id in ipairs(MPC.ALL_IDS) do
	local sp = MPC.getSetPiece(id)
	mpCount += 1
	local regOk = "0"
	if sp then
		if sp.category == "Herb" and SHR.get(sp.id) ~= nil then regOk = "1" end
		if sp.category == "Pathway" and PR.get(sp.id) ~= nil then regOk = "1" end
	end
	print(table.concat({{
		"MARQUEE",
		tostring(id),
		tostring(sp and sp.category or "MISSING"),
		tostring(sp and sp.kind or "MISSING"),
		if (sp and sp.isBonusHook) then "1" else "0",
		numStr(sp and sp.cooldownSec or -1),
		numStr(sp and sp.energyCost or -1),
		numStr(sp and sp.damageMult or -1),
		numStr(sp and sp.durationSec or -1),
		numStr(sp and sp.radius or -1),
		regOk,
	}}, "\t"))
end
print("MARQUEE_META\t" .. tostring(#MPC.MARQUEE_IDS) .. "\t" .. tostring(#MPC.BONUS_HOOK_IDS) .. "\t" .. tostring(#MPC.ALL_IDS) .. "\t" .. tostring(mpCount))

-- 4. MoveAwakeningConfig (18 trials)
for _, t in ipairs(MAC.TRIALS) do
	local regOk = "0"
	if t.sourceType == "herb" and SHR.get(t.sourceId) ~= nil then regOk = "1" end
	if t.sourceType == "pathway" and PR.get(t.sourceId) ~= nil then regOk = "1" end
	print(table.concat({{
		"AWAKE",
		tostring(t.moveKey),
		tostring(t.sourceType),
		tostring(t.sourceId),
		tostring(t.proficiencyRank),
		tostring(t.proficiencyPctReq),
		numStr(t.dmgMult),
		numStr(t.cdMult),
		tostring(t.labelSuffix),
		tostring(t.featKey),
		numStr(t.featTarget),
		regOk,
	}}, "\t"))
end
'''


def main() -> int:
    print("=== Power Balance & Outlier Audit (Headless Luau) ===")

    if not LUAU_BIN.exists():
        check("Luau binary available", False, f"Missing {LUAU_BIN}")
        return 1

    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(_build_luau_probe())
        tmp_path = Path(tmp.name)

    try:
        res = subprocess.run([str(LUAU_BIN), str(tmp_path)], capture_output=True, text=True)
    finally:
        tmp_path.unlink(missing_ok=True)

    if res.returncode != 0:
        check("Headless Luau module load & probe execution", False, (res.stdout + "\n" + res.stderr).strip())
        return 1

    check("Headless Luau loaded live Herb, Pathway, Marquee, Awakening & CombatConfig modules", True)

    base_hp = 100.0
    parity_hp = 1000.0
    herbs: list[dict] = []
    pathways: list[dict] = []
    marquees: list[dict] = []
    marquee_meta: tuple[int, int, int, int] = (0, 0, 0, 0)
    awakenings: list[dict] = []

    for line in res.stdout.splitlines():
        cols = line.split("\t")
        tag = cols[0]
        if tag == "CFG":
            base_hp = float(cols[1])
            parity_hp = base_hp * 10.0
        elif tag == "HERB":
            herbs.append({
                "id": cols[1],
                "rarity": cols[2],
                "preview": cols[3] == "1",
                "hits": int(cols[4]),
                "m1_dps": float(cols[5]),
                "skill_dps": float(cols[6]),
                "skill_eps": float(cols[7]),
                "skill_eff": float(cols[8]),
                "comb_dps": float(cols[9]),
                "comb_eff": float(cols[10]),
                "flight_spd": float(cols[11]),
                "bad_skill": cols[12] if len(cols) > 12 else "",
            })
        elif tag == "PATH":
            pathways.append({
                "id": cols[1],
                "dmg_bonus": float(cols[2]),
                "skill_dps_9": float(cols[3]),
                "skill_dps_7": float(cols[4]),
                "skill_dps_1": float(cols[5]),
                "comb_dps_9": float(cols[6]),
                "comb_dps_7": float(cols[7]),
                "comb_dps_1": float(cols[8]),
                "eff_9": float(cols[9]),
                "eff_7": float(cols[10]),
                "eff_1": float(cols[11]),
                "comb_eff_7": float(cols[12]),
                "r4_mult": float(cols[13]),
                "has_dual": cols[14] == "1",
                "has_duo": cols[15] == "1",
                "bad_cfg": cols[16] if len(cols) > 16 else "",
            })
        elif tag == "MARQUEE":
            marquees.append({
                "id": cols[1],
                "category": cols[2],
                "kind": cols[3],
                "is_bonus": cols[4] == "1",
                "cd": float(cols[5]),
                "energy": float(cols[6]),
                "dmg_mult": float(cols[7]),
                "duration": float(cols[8]),
                "radius": float(cols[9]),
                "reg_ok": cols[10] == "1",
            })
        elif tag == "MARQUEE_META":
            marquee_meta = (int(cols[1]), int(cols[2]), int(cols[3]), int(cols[4]))
        elif tag == "AWAKE":
            awakenings.append({
                "move_key": cols[1],
                "source_type": cols[2],
                "source_id": cols[3],
                "prof_rank": int(cols[4]),
                "prof_pct": int(cols[5]),
                "dmg_mult": float(cols[6]),
                "cd_mult": float(cols[7]),
                "suffix": cols[8],
                "feat_key": cols[9],
                "feat_target": float(cols[10]),
                "reg_ok": cols[11] == "1",
            })

    # === 1. SPIRIT HERBS (113) ===
    print(f"\n--- Spirit Herbs Balance Audit (baseline HP={base_hp:.0f}, parity duel HP={parity_hp:.0f}) ---")
    check(f"SpiritHerbRegistry.ALL count == 113 (got {len(herbs)})", len(herbs) == 113)
    preview_count = sum(1 for h in herbs if h["preview"])
    check(f"Playable/Preview split == 108/5 (got {len(herbs) - preview_count}/{preview_count})", (len(herbs) - preview_count) == 108 and preview_count == 5)

    herb_bad: list[str] = []
    for h in herbs:
        if h["bad_skill"]:
            herb_bad.append(f"{h['id']}: {h['bad_skill']}")
        for field in ("m1_dps", "skill_dps", "skill_eps", "skill_eff", "comb_dps", "comb_eff"):
            if not is_finite_pos(h[field]):
                herb_bad.append(f"{h['id']}: invalid {field}={h[field]}")
        if not is_finite_pos(h["flight_spd"], allow_zero=True) or h["flight_spd"] > 300:
            herb_bad.append(f"{h['id']}: suspicious flight_spd={h['flight_spd']}")
    check("Zero NaN/inf/negative/zero-cost-infinite-DPS across all 113 Spirit Herbs", len(herb_bad) == 0, "; ".join(herb_bad[:10]))

    rarity_order = ["Common", "Uncommon", "Rare", "Legendary", "Mythical"]
    tier_medians_comb: dict[str, float] = {}
    tier_medians_skill_eff: dict[str, float] = {}
    for r in rarity_order:
        bucket = [h for h in herbs if h["rarity"] == r]
        if not bucket:
            continue
        comb_vals = [h["comb_dps"] for h in bucket]
        skill_vals = [h["skill_dps"] for h in bucket]
        eff_vals = [h["skill_eff"] for h in bucket]
        ttk_100 = statistics.median([base_hp / h["comb_dps"] for h in bucket])
        ttk_1000 = statistics.median([parity_hp / h["comb_dps"] for h in bucket])
        med_comb = statistics.median(comb_vals)
        med_skill = statistics.median(skill_vals)
        med_eff = statistics.median(eff_vals)
        tier_medians_comb[r] = med_comb
        tier_medians_skill_eff[r] = med_eff
        print(
            f"  [STAT] {r:<9} (n={len(bucket):2d}) | combDPS med={med_comb:6.2f} "
            f"[{min(comb_vals):.1f}..{max(comb_vals):.1f}] | skillDPS med={med_skill:5.2f} | "
            f"DPS/E med={med_eff:.3f} | TTK@100={ttk_100:.2f}s | TTK@1000={ttk_1000:.2f}s"
        )

    cu_med = statistics.median([h["comb_dps"] for h in herbs if h["rarity"] in ("Common", "Uncommon")])
    rare_med = tier_medians_comb["Rare"]
    leg_med = tier_medians_comb["Legendary"]
    myth_med = tier_medians_comb["Mythical"]
    mono_ok = (
        tier_medians_comb["Common"] <= tier_medians_comb["Uncommon"] <= rare_med <= leg_med <= myth_med
        and cu_med <= rare_med <= leg_med <= myth_med
    )
    check(
        f"Monotonic combined DPS tier curve (C={tier_medians_comb['Common']:.2f} <= U={tier_medians_comb['Uncommon']:.2f} <= R={rare_med:.2f} <= L={leg_med:.2f} <= M={myth_med:.2f})",
        mono_ok,
    )
    print(
        f"  [INFO] Early-game viability note: skill-only DPS/Energy intentionally tapers from "
        f"Common/Uncommon ({tier_medians_skill_eff['Common']:.3f}) -> Mythical ({tier_medians_skill_eff['Mythical']:.3f}) "
        f"via 0.85x CD / 0.80x Energy multipliers while Mythical wins on M1 scaling, flight/domain & set-pieces."
    )

    all_herb_comb = [h["comb_dps"] for h in herbs if is_finite_pos(h["comb_dps"])]
    all_herb_eff = [h["skill_eff"] for h in herbs if is_finite_pos(h["skill_eff"])]
    herb_med_comb = statistics.median(all_herb_comb)
    herb_med_eff = statistics.median(all_herb_eff)
    herb_outliers = [
        h["id"]
        for h in herbs
        if h["comb_dps"] > herb_med_comb * 10.0
        or h["comb_dps"] < herb_med_comb / 10.0
        or h["skill_eff"] > herb_med_eff * 10.0
        or h["skill_eff"] < herb_med_eff / 10.0
    ]
    herb_spread = max(all_herb_comb) / min(all_herb_comb)
    check(
        f"Zero >10x Herb DPS/efficiency outliers (spread={herb_spread:.2f}x across 113 Herbs)",
        len(herb_outliers) == 0 and herb_spread <= 10.0,
        ", ".join(herb_outliers),
    )

    # === 2. PATHWAYS (30) ===
    print("\n--- Pathways Balance Audit (30 Pathways across Ranks 9 / 7 / 4 / 1) ---")
    check(f"PathwayRegistry.ALL count == 30 (got {len(pathways)})", len(pathways) == 30)

    path_bad: list[str] = []
    for p in pathways:
        if p["bad_cfg"]:
            path_bad.append(f"{p['id']}: {p['bad_cfg']}")
        for field in ("skill_dps_9", "skill_dps_7", "skill_dps_1", "comb_dps_9", "comb_dps_7", "comb_dps_1", "eff_9", "eff_7", "eff_1", "comb_eff_7"):
            if not is_finite_pos(p[field]):
                path_bad.append(f"{p['id']}: invalid {field}={p[field]}")
        if not is_finite_pos(p["dmg_bonus"], allow_zero=True) or p["dmg_bonus"] > 0.50:
            path_bad.append(f"{p['id']}: suspicious m1Mod.dmgBonus={p['dmg_bonus']}")
    check("Zero NaN/inf/negative/zero-cost-infinite-DPS across all 30 Pathways", len(path_bad) == 0, "; ".join(path_bad[:10]))

    p_comb_9 = [p["comb_dps_9"] for p in pathways]
    p_comb_7 = [p["comb_dps_7"] for p in pathways]
    p_comb_1 = [p["comb_dps_1"] for p in pathways]
    p_eff_7 = [p["eff_7"] for p in pathways]
    print(
        f"  [STAT] Rank 9  (base)   | combDPS med={statistics.median(p_comb_9):6.2f} [{min(p_comb_9):.1f}..{max(p_comb_9):.1f}] | "
        f"TTK@1000={statistics.median([parity_hp / x for x in p_comb_9]):.2f}s"
    )
    print(
        f"  [STAT] Rank 7  (Sea 1)  | combDPS med={statistics.median(p_comb_7):6.2f} [{min(p_comb_7):.1f}..{max(p_comb_7):.1f}] | "
        f"skillDPS/E med={statistics.median(p_eff_7):.3f} | TTK@1000={statistics.median([parity_hp / x for x in p_comb_7]):.2f}s"
    )
    print(
        f"  [STAT] Rank 1  (Sea 3)  | combDPS med={statistics.median(p_comb_1):6.2f} [{min(p_comb_1):.1f}..{max(p_comb_1):.1f}] | "
        f"TTK@1000={statistics.median([parity_hp / x for x in p_comb_1]):.2f}s"
    )

    p_mono = statistics.median(p_comb_9) < statistics.median(p_comb_7) < statistics.median(p_comb_1)
    check("Monotonic Pathway Rank power curve (Rank 9 < Rank 7 < Rank 1)", p_mono)

    p_spread = max(p_comb_7) / min(p_comb_7)
    check(f"Zero >10x Pathway outliers at Sea-1 cap Rank 7 (spread={p_spread:.2f}x)", p_spread <= 10.0)

    # Check TTK bounds at 1000 parity duel HP (reasonable action-RPG window: 1.5s..15s)
    all_ttk_1000 = [parity_hp / h["comb_dps"] for h in herbs] + [parity_hp / p["comb_dps_7"] for p in pathways]
    check(
        f"Parity duel TTK@1000HP inside [1.5s..15.0s] (min={min(all_ttk_1000):.2f}s, max={max(all_ttk_1000):.2f}s)",
        min(all_ttk_1000) >= 1.5 and max(all_ttk_1000) <= 15.0,
    )

    # === 3. MARQUEE SET-PIECES (15 + 1 BONUS HOOK = 16) ===
    print("\n--- Marquee Set-Pieces Validation (15 + seer_of_fog bonus hook = 16) ---")
    n_marquee, n_bonus, n_all, n_iter = marquee_meta
    check(
        f"MarqueeSetPieceConfig counts: 15 marquee + 1 bonus = 16 total (got {n_marquee} + {n_bonus} = {n_all})",
        n_marquee == 15 and n_bonus == 1 and n_all == 16 and n_iter == 16,
    )
    has_seer = any(m["id"] == "seer_of_fog" and m["is_bonus"] for m in marquees)
    check("seer_of_fog registered as bonus hook in MarqueeSetPieceConfig", has_seer)

    mp_bad: list[str] = []
    mp_dmg_effs: list[float] = []
    for m in marquees:
        if not m["reg_ok"]:
            mp_bad.append(f"{m['id']}: missing from {m['category']} registry")
        if not is_finite_pos(m["cd"]):
            mp_bad.append(f"{m['id']}: bad cd={m['cd']}")
        if not is_finite_pos(m["energy"]):
            mp_bad.append(f"{m['id']}: bad energy={m['energy']}")
        if not is_finite_pos(m["duration"]):
            mp_bad.append(f"{m['id']}: bad duration={m['duration']}")
        if not is_finite_pos(m["radius"]):
            mp_bad.append(f"{m['id']}: bad radius={m['radius']}")
        if not is_finite_pos(m["dmg_mult"], allow_zero=True):
            mp_bad.append(f"{m['id']}: bad dmg_mult={m['dmg_mult']}")
        elif m["dmg_mult"] > 0:
            # dps proxy per energy unit (28 base power * dmgMult / cd / (energy / cd)) = 28 * dmgMult / energy
            eff = (28.0 * m["dmg_mult"]) / m["energy"]
            mp_dmg_effs.append(eff)
            if not is_finite_pos(eff):
                mp_bad.append(f"{m['id']}: non-finite eff")
    check("All 16 Marquee Set-Pieces resolve cleanly with valid finite costs/CDs/radii/durations", len(mp_bad) == 0, "; ".join(mp_bad))
    mp_spread = (max(mp_dmg_effs) / min(mp_dmg_effs)) if mp_dmg_effs else 999.0
    print(
        f"  [STAT] Offensive set-pieces (n={len(mp_dmg_effs)}, utility/0-dmg={len(marquees) - len(mp_dmg_effs)}) | "
        f"dmg/E med={statistics.median(mp_dmg_effs):.3f} [{min(mp_dmg_effs):.3f}..{max(mp_dmg_effs):.3f}] | spread={mp_spread:.2f}x"
    )
    check(f"Zero >10x offensive Marquee Set-Piece outliers (spread={mp_spread:.2f}x)", mp_spread <= 10.0)

    # === 4. MOVE AWAKENING CONFIG (18 TRIALS) ===
    print("\n--- Move Awakening Trials Validation (18 [Move ★] trials) ---")
    check(f"MoveAwakeningConfig.TRIALS count == 18 (got {len(awakenings)})", len(awakenings) == 18)

    awk_bad: list[str] = []
    awk_sources: set[str] = set()
    awk_keys: set[str] = set()
    for a in awakenings:
        awk_sources.add(a["source_id"])
        if a["move_key"] in awk_keys:
            awk_bad.append(f"dup moveKey {a['move_key']}")
        awk_keys.add(a["move_key"])
        if not a["reg_ok"]:
            awk_bad.append(f"{a['move_key']}: sourceId '{a['source_id']}' missing from {a['source_type']} registry")
        if a["prof_rank"] != 5 or a["prof_pct"] != 100:
            awk_bad.append(f"{a['move_key']}: expected Rank 5/100%, got {a['prof_rank']}/{a['prof_pct']}%")
        if a["suffix"] != " ★":
            awk_bad.append(f"{a['move_key']}: expected labelSuffix ' ★', got {a['suffix']!r}")
        if not (math.isfinite(a["dmg_mult"]) and 1.0 < a["dmg_mult"] <= 2.0):
            awk_bad.append(f"{a['move_key']}: invalid dmgMult={a['dmg_mult']}")
        if not (math.isfinite(a["cd_mult"]) and 0.5 <= a["cd_mult"] <= 1.0):
            awk_bad.append(f"{a['move_key']}: invalid cdMult={a['cd_mult']}")
        if not is_finite_pos(a["feat_target"]):
            awk_bad.append(f"{a['move_key']}: invalid featTarget={a['feat_target']}")

    check("All 18 Awakening Trials have Rank 5, 100%, ' ★', finite dmgMult (1..2x), cdMult (0.5..1.0x), valid sourceId", len(awk_bad) == 0, "; ".join(awk_bad))

    missing_marquee_trials = sorted(m["id"] for m in marquees if m["id"] not in awk_sources)
    check("All 16 MarqueeSetPieceConfig powers have matching MoveAwakeningConfig trials", len(missing_marquee_trials) == 0, ", ".join(missing_marquee_trials))

    dmg_mults = [a["dmg_mult"] for a in awakenings]
    cd_mults = [a["cd_mult"] for a in awakenings]
    print(
        f"  [STAT] Awakening bonuses: dmgMult=[{min(dmg_mults):.2f}..{max(dmg_mults):.2f}] "
        f"(med={statistics.median(dmg_mults):.2f}) | cdMult=[{min(cd_mults):.2f}..{max(cd_mults):.2f}] "
        f"(med={statistics.median(cd_mults):.2f})"
    )

    # Combined worst-case awakened + Rank 1 stacking check (no >10x power explosion)
    max_awk_dmg = max(dmg_mults)
    max_awk_cd = min(cd_mults)
    worst_herb_dps = max(all_herb_comb) * max_awk_dmg / max_awk_cd
    baseline_herb_dps = min(all_herb_comb)
    stacked_ratio = worst_herb_dps / baseline_herb_dps
    check(
        f"Awakened capstone vs. entry Herb spread <= 10x (stacked={stacked_ratio:.2f}x)",
        stacked_ratio <= 10.0,
    )

    print(f"\n=== POWER BALANCE SUMMARY: {passed} PASSED, {failed} FAILED ===")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
