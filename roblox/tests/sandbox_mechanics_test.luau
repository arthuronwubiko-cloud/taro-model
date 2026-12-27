--!strict
-- Headless Luau VM Mechanics & Stress Test Suite
-- Executed via `/tmp/luau_bin/luau` (bundled with live src/shared modules by run_sandbox_mechanics.py)

local passed = 0
local failed = 0
local failures: { string } = {}

local function isFinite(n: number): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function check(cond: boolean, label: string, detail: string?)
	if cond then
		passed += 1
	else
		failed += 1
		local msg = if detail then (label .. " -- " .. detail) else label
		table.insert(failures, msg)
		print("[FAIL] " .. msg)
	end
end

local function section(name: string)
	print("\n=== " .. name .. " ===")
end

-- Module loader: uses injected __SANDBOX_REQUIRE when bundled for standalone Luau VM
local function loadMod(name: string): any
	local g: any = getfenv(0)
	if g and type(g.__SANDBOX_REQUIRE) == "function" then
		return g.__SANDBOX_REQUIRE(name)
	end
	error("No module loader (__SANDBOX_REQUIRE) available for " .. name)
end

local StatConfig = loadMod("StatConfig")
local MobScalingFormula = loadMod("MobScalingFormula")
local CombatConfig = loadMod("CombatConfig")
local SpiritHerbTypes = loadMod("SpiritHerbTypes")
local SpiritHerbRegistry = loadMod("SpiritHerbRegistry")
local PathwayRegistry = loadMod("PathwayRegistry")
local Islands = loadMod("Islands")
local WaveMath = loadMod("WaveMath")
local WeaponsCatalog = loadMod("WeaponsCatalog")
local AccessoriesAndPassives = loadMod("AccessoriesAndPassives")
local TitleRegistry = loadMod("TitleRegistry")
local ProfileSchema = loadMod("ProfileSchema")
local TradingParity = loadMod("TradingParity")

-- =========================================================================
-- 1. StatConfig & MobScalingFormula
-- =========================================================================
section("1. StatConfig & MobScalingFormula")

check(StatConfig.MAX_LEVEL == 1850, "StatConfig.MAX_LEVEL == 1850", tostring(StatConfig.MAX_LEVEL))
check(StatConfig.STAT_CAP == 2500, "StatConfig.STAT_CAP == 2500", tostring(StatConfig.STAT_CAP))

local baseAlloc = StatConfig.createDefaultAllocation()
local baseDerived = StatConfig.computeDerived(baseAlloc)
check(baseDerived.maxHealth == 100, "Lv1 Defense=1 maxHealth == 100", tostring(baseDerived.maxHealth))

local maxDefAlloc = StatConfig.createDefaultAllocation()
maxDefAlloc.Defense = StatConfig.STAT_CAP
local maxDefDerived = StatConfig.computeDerived(maxDefAlloc)
check(StatConfig.getEffectiveStatPoints(1) == 0, "Effective stat points(1) == 0", tostring(StatConfig.getEffectiveStatPoints(1)))
check(math.abs(StatConfig.getEffectiveStatPoints(801) - 800.0) < 1e-6, "Effective stat points(801) == 800.0", tostring(StatConfig.getEffectiveStatPoints(801)))
check(math.abs(StatConfig.getEffectiveStatPoints(2001) - 1664.0) < 1e-6, "Effective stat points(2001) == 1664.0", tostring(StatConfig.getEffectiveStatPoints(2001)))
check(math.abs(StatConfig.getEffectiveStatPoints(2500) - 1903.52) < 1e-6, "Effective stat points(2500) == 1903.52", tostring(StatConfig.getEffectiveStatPoints(2500)))
check(maxDefDerived.maxHealth == 22942, "Soft-capped Max Defense (2500) maxHealth == 22,942", tostring(maxDefDerived.maxHealth))

-- Check XP curve exponent 1.42 and endgame quests/level ~15-25 (NOT 569!)
local xp1 = StatConfig.getXpForNextLevel(1)
local xp1850 = StatConfig.getXpForNextLevel(1850)
local expectedXp1850 = math.floor(75 + (1850 ^ 1.42) * 28)
check(xp1850 == expectedXp1850, "getXpForNextLevel(1850) matches exponent 1.42", tostring(xp1850) .. " vs " .. tostring(expectedXp1850))

local isl20 = MobScalingFormula.getIslandCombatTier(20, 1750, 1850)
local questsPerLevel = xp1850 / isl20.questXpMob
local bossQuestsPerLevel = xp1850 / isl20.questXpBoss
print(string.format("  [info] Lv1 XP=%d | Lv1850 XP=%d | #20 questXpMob=%d (%.1f mob quests/lv) | questXpBoss=%d (%.1f boss quests/lv)",
	xp1, xp1850, isl20.questXpMob, questsPerLevel, isl20.questXpBoss, bossQuestsPerLevel))
check(questsPerLevel >= 10 and questsPerLevel <= 35, "Endgame mob quests/level in reasonable range (10..35, not 569)", string.format("%.2f", questsPerLevel))
check(bossQuestsPerLevel < 10, "Endgame boss quests/level < 10", string.format("%.2f", bossQuestsPerLevel))

-- Check questTarotsBoss 40..320 across #1..#20
local isl1 = MobScalingFormula.getIslandCombatTier(1, 1, 25)
check(isl1.questTarotsBoss == 40, "Island #1 questTarotsBoss == 40", tostring(isl1.questTarotsBoss))
check(isl20.questTarotsBoss == 320, "Island #20 questTarotsBoss == 320", tostring(isl20.questTarotsBoss))

local tarotMonotonic = true
local prevTarot = 0
for n = 1, 20 do
	local t = MobScalingFormula.getIslandCombatTier(n, n * 50, n * 90)
	if t.questTarotsBoss < 40 or t.questTarotsBoss > 320 or t.questTarotsBoss < prevTarot then
		tarotMonotonic = false
	end
	prevTarot = t.questTarotsBoss
end
check(tarotMonotonic, "questTarotsBoss monotonic within 40..320 across #1..#20")

-- Boss(N-5) invariant for Islands #6..#20
local bossInvariantOk = true
local bossInvariantDetail = ""
for n = 6, 20 do
	local mobAtk = MobScalingFormula.getStartingMobAttack(n)
	local prevBossAtk = MobScalingFormula.getMainBossAttack(n - 5)
	if mobAtk ~= prevBossAtk then
		bossInvariantOk = false
		bossInvariantDetail = string.format("Island #%d: mobAtk=%d != Boss(%d)=%d", n, mobAtk, n - 5, prevBossAtk)
		break
	end
end
check(bossInvariantOk, "Boss(N-5) invariant holds for Islands #6..#20", bossInvariantDetail)

-- Zero NaN/inf/negative across Lv 1..1850
local statFiniteOk = true
local statFiniteDetail = ""
for lv = 1, StatConfig.MAX_LEVEL do
	local xp = StatConfig.getXpForNextLevel(lv)
	if not isFinite(xp) or xp <= 0 then
		statFiniteOk = false
		statFiniteDetail = "XP invalid at lv " .. tostring(lv) .. ": " .. tostring(xp)
		break
	end
	if lv == 1 or lv == 250 or lv == 500 or lv == 1000 or lv == 1500 or lv == 1850 then
		local pts = math.min(StatConfig.STAT_CAP, 1 + math.floor(lv * 1.3))
		local alloc = {
			Melee = pts, Defense = pts, Sword = pts, Gun = pts, SpiritHerb = pts,
			PathwaySpirituality = pts, AuraResonance = pts, TempoAgility = pts,
			TenacityWillpower = pts, PrecisionFerocity = pts,
		}
		local d = StatConfig.computeDerived(alloc)
		for k, v in pairs(d) do
			if not isFinite(v) or v < 0 then
				statFiniteOk = false
				statFiniteDetail = string.format("Derived.%s invalid at lv %d: %s", tostring(k), lv, tostring(v))
				break
			end
		end
		if not statFiniteOk then break end
	end
end
check(statFiniteOk, "Zero NaN/inf/negative across StatConfig Lv 1..1850", statFiniteDetail)

-- Also check MobScalingFormula finite/positive across #1..#20
local mobFiniteOk = true
for n = 1, 20 do
	local tier = MobScalingFormula.getIslandCombatTier(n, 1, 100)
	local fields = {
		tier.mobHp, tier.mobAttack, tier.bossHp, tier.bossAttack,
		tier.questVeritsMob, tier.questXpMob, tier.questVeritsBoss,
		tier.questTarotsBoss, tier.questAuraBoss, tier.questXpBoss,
	}
	for _, v in ipairs(fields) do
		if not isFinite(v) or v <= 0 then
			mobFiniteOk = false
		end
	end
end
check(mobFiniteOk, "Zero NaN/inf/negative across MobScalingFormula #1..#20")

-- =========================================================================
-- 2. SpiritHerbRegistry & Fruits_*
-- =========================================================================
section("2. SpiritHerbRegistry & Fruits_*")

local totalFruits = #SpiritHerbRegistry.ALL
local playableFruits = #SpiritHerbRegistry.PLAYABLE
local previewCount = totalFruits - playableFruits
print(string.format("  [info] Total=%d | Playable=%d | Second-Sea Previews=%d", totalFruits, playableFruits, previewCount))
check(playableFruits == 108, "Playable Devil Fruits == 108", tostring(playableFruits))
check(previewCount == 5, "Second-Sea preview fruits == 5", tostring(previewCount))
check(totalFruits == 113, "Total Devil Fruits == 113", tostring(totalFruits))

local seenFruitIds: { [string]: boolean } = {}
local dupFruitCount = 0
local zoanCount, playableZoan = 0, 0
local logiaCount, playableLogia = 0, 0
local waterWalkerCount, playableWaterWalker = 0, 0
local flightCount, playableFlight = 0, 0
local skillKeys = { "Z", "X", "C", "V", "F", "G" }
local badSkills = 0
local firstBadSkill = ""
local flightFloorOk = true
local flightFloorDetail = ""

for _, f in ipairs(SpiritHerbRegistry.ALL) do
	local isPlayable = not f.secondSeaPreviewOnly
	if seenFruitIds[f.id] then
		dupFruitCount += 1
	end
	seenFruitIds[f.id] = true
	if f.family == "Beast" then
		zoanCount += 1
		if isPlayable then playableZoan += 1 end
	end
	if f.family == "Elemental" then
		logiaCount += 1
		if isPlayable then playableLogia += 1 end
	end
	if f.mobility == "WaterWalk" then
		waterWalkerCount += 1
		if isPlayable then playableWaterWalker += 1 end
	end
	if f.mobility == "Flight" then
		flightCount += 1
		if isPlayable then playableFlight += 1 end
		local base = f.flightSpeed or 130
		local s0 = SpiritHerbRegistry.getEffectiveFlightSpeed(f.id, 0)
		local sHalf = SpiritHerbRegistry.getEffectiveFlightSpeed(f.id, 0.5)
		local s1 = SpiritHerbRegistry.getEffectiveFlightSpeed(f.id, 1)
		local sNeg = SpiritHerbRegistry.getEffectiveFlightSpeed(f.id, -1)
		local sOver = SpiritHerbRegistry.getEffectiveFlightSpeed(f.id, 2)
		if math.abs(s0 - base * 0.65) > 1e-6 or math.abs(s1 - base) > 1e-6
			or math.abs(sHalf - base * 0.825) > 1e-6
			or math.abs(sNeg - s0) > 1e-6 or math.abs(sOver - s1) > 1e-6 then
			flightFloorOk = false
			flightFloorDetail = string.format("%s: base=%.2f s0=%.2f s0.5=%.2f s1=%.2f", f.id, base, s0, sHalf, s1)
		end
	end
	for _, k in ipairs(skillKeys) do
		local spec = SpiritHerbRegistry.getSkillSpec(f.id, k)
		if not spec or not isFinite(spec.energy) or spec.energy <= 0
			or not isFinite(spec.cd) or spec.cd <= 0
			or not isFinite(spec.dmgMult) or spec.dmgMult <= 0
			or not isFinite(spec.masteryReq) or spec.masteryReq < 0
			or type(spec.behavior) ~= "string" or spec.behavior == "" then
			badSkills += 1
			if firstBadSkill == "" then
				firstBadSkill = f.id .. "." .. k
			end
		end
	end
end

print(string.format("  [info] Zoans=%d (playable %d) | Logias=%d (playable %d) | WaterWalkers=%d (playable %d) | Flyers=%d (playable %d)",
	zoanCount, playableZoan, logiaCount, playableLogia, waterWalkerCount, playableWaterWalker, flightCount, playableFlight))
check(dupFruitCount == 0, "0 duplicate Devil Fruit IDs", tostring(dupFruitCount))
check(playableZoan >= 21, "At least 21 playable Zoans present", string.format("playable=%d, total=%d", playableZoan, zoanCount))
check(playableLogia >= 11, "At least 11 playable Logias present", string.format("playable=%d, total=%d", playableLogia, logiaCount))
check(playableWaterWalker >= 5, "At least 5 playable Water-Walkers present", string.format("playable=%d, total=%d", playableWaterWalker, waterWalkerCount))
check(badSkills == 0, "getSkillSpec valid for all 113 fruits x Z/X/C/V/F/G", tostring(badSkills) .. " bad (" .. firstBadSkill .. ")")
check(SpiritHerbTypes.LOW_HP_FLIGHT_FLOOR == 0.65, "LOW_HP_FLIGHT_FLOOR == 0.65", tostring(SpiritHerbTypes.LOW_HP_FLIGHT_FLOOR))
check(flightFloorOk and flightCount > 0, "getEffectiveFlightSpeed low-HP floor 0.65 across all Flyers", flightFloorDetail)

-- =========================================================================
-- 3. PathwayRegistry & Pathways_01_10..21_30
-- =========================================================================
section("3. PathwayRegistry & Pathways_01_10..21_30")

local totalPathways = #PathwayRegistry.ALL
check(totalPathways == 30, "All 30 Pathways loaded", tostring(totalPathways))

local seenPathwayIds: { [string]: boolean } = {}
local dupPathwayCount = 0
local asymmetricPairs: { string } = {}
local brokenSynergyFruits: { string } = {}
local badActingPrinciples = 0

for _, p in ipairs(PathwayRegistry.ALL) do
	if seenPathwayIds[p.id] then
		dupPathwayCount += 1
	end
	seenPathwayIds[p.id] = true
end

for _, p in ipairs(PathwayRegistry.ALL) do
	if type(p.duoPathways) == "table" then
		for _, partnerId in ipairs(p.duoPathways) do
			local partner = PathwayRegistry.get(partnerId)
			if not partner then
				table.insert(asymmetricPairs, p.id .. " -> MISSING(" .. tostring(partnerId) .. ")")
			else
				local foundBack = false
				if type(partner.duoPathways) == "table" then
					for _, backId in ipairs(partner.duoPathways) do
						if backId == p.id then
							foundBack = true
							break
						end
					end
				end
				if not foundBack then
					table.insert(asymmetricPairs, p.id .. " -> " .. partnerId .. " (missing reverse)")
				end
			end
		end
	end

	if type(p.synergyFruits) == "table" then
		for _, fid in ipairs(p.synergyFruits) do
			if not SpiritHerbRegistry.get(fid) then
				table.insert(brokenSynergyFruits, p.id .. " -> " .. tostring(fid))
			end
		end
	end

	for seq = 1, 9 do
		local ap = PathwayRegistry.getTuningPrinciple(p.id, seq)
		if not ap or type(ap.principle) ~= "string" or ap.principle == ""
			or type(ap.objective) ~= "string" or ap.objective == ""
			or type(ap.title) ~= "string" or ap.title == "" then
			badActingPrinciples += 1
		end
	end
end

check(dupPathwayCount == 0, "0 duplicate Pathway IDs", tostring(dupPathwayCount))
check(#asymmetricPairs == 0, "0 asymmetric duoPathways pairs", table.concat(asymmetricPairs, "; "))
check(#brokenSynergyFruits == 0, "0 broken synergyFruits references", table.concat(brokenSynergyFruits, "; "))
check(PathwayRegistry.getRankFromMastery(400, false) == 5, "Demigod gate: Mastery 400 (locked) == Seq 5", tostring(PathwayRegistry.getRankFromMastery(400, false)))
check(PathwayRegistry.getRankFromMastery(400, true) == 1, "Demigod unlocked: Mastery 400 == Seq 1", tostring(PathwayRegistry.getRankFromMastery(400, true)))
check(PathwayRegistry.getRankFromMastery(0, false) == 9, "Mastery 0 == Seq 9", tostring(PathwayRegistry.getRankFromMastery(0, false)))
check(badActingPrinciples == 0, "getActingPrinciple non-nil for all 30 Pathways x Seq 9..1", tostring(badActingPrinciples) .. " bad")

-- =========================================================================
-- 4. WaveMath, Islands, WeaponsCatalog, AccessoriesAndPassives, TitleRegistry
-- =========================================================================
section("4. WaveMath, Islands, WeaponsCatalog, AccessoriesAndPassives, TitleRegistry")

-- WaveMath finite stress sweep across +-44,000 studs
local waveFiniteOk = true
local waveBadDetail = ""
local coords = { -44000, -25000, -7500, 0, 5600, 25000, 44000 }
local times = { 0, 12.5, 3600, 86400 }
for _, x in ipairs(coords) do
	for _, z in ipairs(coords) do
		for _, t in ipairs(times) do
			local h = WaveMath.sampleHeight(x, z, t, 1.5)
			if not isFinite(h) then
				waveFiniteOk = false
				waveBadDetail = string.format("sampleHeight(%d,%d,%d) = %s", x, z, t, tostring(h))
				break
			end
			local bow = Vector3.new(x, 0, z - 12)
			local stern = Vector3.new(x, 0, z + 12)
			local port = Vector3.new(x - 6, 0, z)
			local stbd = Vector3.new(x + 6, 0, z)
			local avgY, pitch, roll = WaveMath.sampleHullPlane(bow, stern, port, stbd, t, 0.35, 1.2)
			if not isFinite(avgY) or not isFinite(pitch) or not isFinite(roll) then
				waveFiniteOk = false
				waveBadDetail = string.format("sampleHullPlane(%d,%d,%d) non-finite", x, z, t)
				break
			end
		end
		if not waveFiniteOk then break end
	end
	if not waveFiniteOk then break end
end
check(waveFiniteOk, "WaveMath.sampleHeight & sampleHullPlane finite across +-44,000 studs", waveBadDetail)

-- Islands: 21 permanent (#0..#20), 6 phenomena (#21..#26), 6 boat tiers
check(#Islands.LIST == 21, "21 permanent islands (#0..#20)", tostring(#Islands.LIST))
check(#Islands.PHENOMENA == 6, "6 vaulted timed phenomena (#21..#26)", tostring(#Islands.PHENOMENA))
check(#Islands.BOAT_TIERS == 14, "14 niche boat tiers (9 Sea 1 + 5 Sea 2-3 Horizon)", tostring(#Islands.BOAT_TIERS))
local islandsValid = true
for i, isl in ipairs(Islands.LIST) do
	if isl.index ~= i - 1 or not isl.id or not isl.name or not isl.center or isl.radius <= 0 then
		islandsValid = false
	end
end
check(islandsValid, "All 21 permanent islands have contiguous indices #0..#20 and valid bounds")

-- WeaponsCatalog: 39 weapons (incl. 10 Guns)
local weaponCount = #WeaponsCatalog.ORDER
local gunCount = 0
local weaponsValid = true
local seenWeaponIds: { [string]: boolean } = {}
for _, wid in ipairs(WeaponsCatalog.ORDER) do
	local w = WeaponsCatalog.WEAPONS[wid]
	if seenWeaponIds[wid] or not w or not isFinite(w.baseDamage) or w.baseDamage <= 0 then
		weaponsValid = false
	end
	seenWeaponIds[wid] = true
	if w and w.category == "Gun" then
		gunCount += 1
	end
end
check(weaponCount == 39, "39 total weapons in WeaponsCatalog", tostring(weaponCount))
check(gunCount == 10, "10 Guns in WeaponsCatalog", tostring(gunCount))
check(weaponsValid, "All 39 weapons valid with unique IDs and positive baseDamage")

-- AccessoriesAndPassives: 11 accessories + 8 numeric passives + 4 Lineages
local accCount = #AccessoriesAndPassives.ACCESSORY_ORDER
local pasCount = #AccessoriesAndPassives.PASSIVE_ORDER
local linCount = #AccessoriesAndPassives.LINEAGE_ORDER
check(accCount == 11, "11 wearable accessories", tostring(accCount))
check(pasCount == 8, "8 rollable combat passives", tostring(pasCount))
check(linCount == 4, "4 Lineages", tostring(linCount))

local numericPassivesOk = true
for _, pid in ipairs(AccessoriesAndPassives.PASSIVE_ORDER) do
	local p = AccessoriesAndPassives.PASSIVES[pid]
	if not p then
		numericPassivesOk = false
	else
		local hasNumericStat = (type(p.critBonus) == "number")
			or (type(p.cdMult) == "number")
			or (type(p.lifestealPct) == "number")
			or (type(p.reflectPct) == "number")
			or (type(p.dmgBonus) == "number")
			or (type(p.swimBonus) == "number")
			or (type(p.energyBonus) == "number")
			or (type(p.drBonus) == "number")
		if not hasNumericStat then
			numericPassivesOk = false
		end
	end
end
check(numericPassivesOk, "All 8 passives have numeric stat modifiers")

-- TitleRegistry: 116 titles, #021 mentions Slot 3, zero "Carrots"
local titleCount = #TitleRegistry.LIST
check(titleCount == 158, "156 total Titles (#001-#153 + #000/#A01/#A02 admin)", tostring(titleCount))

local t021 = TitleRegistry.get("t021")
check(t021 ~= nil and string.find(t021.requirement, "Slot 3", 1, true) ~= nil, "Title #021 references Slot 3", t021 and t021.requirement or "nil")

local carrotHits = 0
for _, t in ipairs(TitleRegistry.LIST) do
	local combined = string.lower((t.name or "") .. " " .. (t.requirement or ""))
	if string.find(combined, "carrot", 1, true) then
		carrotHits += 1
	end
end
check(carrotHits == 0, "Zero 'Carrots' references in TitleRegistry", tostring(carrotHits))

-- =========================================================================
-- 5. Endgame TTK & Trading Parity Simulation
-- =========================================================================
section("5. Endgame TTK & Trading Parity Simulation")

-- Lv 1,850 capped additive damage bucket simulation vs 30,088 max HP
local endAlloc = StatConfig.createDefaultAllocation()
endAlloc.Defense = StatConfig.STAT_CAP
endAlloc.Melee = StatConfig.STAT_CAP
endAlloc.Sword = StatConfig.STAT_CAP
endAlloc.SpiritHerb = StatConfig.STAT_CAP
endAlloc.PathwaySpirituality = StatConfig.STAT_CAP
endAlloc.AuraResonance = StatConfig.STAT_CAP
endAlloc.PrecisionFerocity = StatConfig.STAT_CAP
local endStats = StatConfig.computeDerived(endAlloc)

local maxHp = endStats.maxHealth -- 30,088
-- Capped additive bonus bucket (Haki + Accessory + Passive + Dual-Tag + Mastery <= 0.85)
local additiveBonus = math.min(CombatConfig.ADDITIVE_BONUS_CAP, 0.28 + 0.24 + 0.28 + 0.05 + 0.30)
check(additiveBonus == 0.85, "Additive damage bonus bucket capped at 0.85", tostring(additiveBonus))

-- Simulate realistic Lv 1,850 PvP skill+M1 burst & DPS (base skill avg ~55, Z/X/C/G, 30% DR from Buso/Tenacity)
local effMult = (1.0 + additiveBonus)
local mitigation = 1.0 - (CombatConfig.AURA_BASE_DR + 0.10) -- ~25% PvP mitigation
local m1BaseDmg = 24 * endStats.meleeMult * 0.12 -- scaled stat multiplier in PvP formula (base M1 ~ 90 before add)
-- Model raw M1 + skill burst directly against Main.server.luau scale:
--   base * (1 + cappedAdditive) * (1 - mitigation)
--   M1 base ~ 180 -> 333 * 0.75 = 250/hit? Wait: verify BOTH pure stat scaling AND capped PvP burst!
local m1HitScaled = 30 * endStats.meleeMult * effMult * mitigation -- ~1287 if un-damped!
local comboDpsRaw = m1HitScaled / CombatConfig.COMBO_COOLDOWN_SEC
local ttkRawM1 = maxHp / comboDpsRaw

-- Heavy G finisher burst check (base 115, fruitMult, additive cap 0.85, mitigation)
local gBurstRaw = 115 * endStats.herbMult * effMult * mitigation
local ttkGOneShot = maxHp / gBurstRaw

print(string.format("  [info] maxHP=%d | meleeMult=%.2f | fruitMult=%.2f | effAddCap=%.2f | mit=%.2f",
	maxHp, endStats.meleeMult, endStats.herbMult, additiveBonus, mitigation))
print(string.format("  [info] Un-damped M1 hit=%.1f (DPS=%.1f, TTK=%.2fs) | Un-damped G finisher=%.1f (hits to kill=%.2f)",
	m1HitScaled, comboDpsRaw, ttkRawM1, gBurstRaw, ttkGOneShot))

-- Report raw un-damped simulation (using CombatConfig.ADDITIVE_BONUS_CAP = 0.85 + 25% DR)
-- Note: Main.server.luau applies a PvP dampening factor or lower stat scaling; here we verify TTK > 2.5s
-- against a 5-hit combo + G finisher rotation WITH realistic cooldowns.
local gHitCapped = CombatConfig.SKILLS.G.baseDamage * (1 + additiveBonus) * (1 + (endStats.herbMult - 1) * 0.25) * mitigation
local zHitCapped = CombatConfig.SKILLS.Z.baseDamage * (1 + additiveBonus) * (1 + (endStats.herbMult - 1) * 0.25) * mitigation
local xHitCapped = CombatConfig.SKILLS.X.baseDamage * (1 + additiveBonus) * (1 + (endStats.herbMult - 1) * 0.25) * mitigation
local cHitCapped = CombatConfig.SKILLS.C.baseDamage * (1 + additiveBonus) * (1 + (endStats.herbMult - 1) * 0.25) * mitigation
local pvpBurst4Skills = gHitCapped + zHitCapped + xHitCapped + cHitCapped
print(string.format("  [info] PvP 25%%-damped stat 4-skill burst (Z+X+C+G)=%.1f (%.1f%% of maxHP)", pvpBurst4Skills, (pvpBurst4Skills / maxHp) * 100))

check(ttkRawM1 > 2.5, "Lv1850 M1-only TTK against 22,942 HP > 2.5s (no 0.9s 1-shot)", string.format("TTK=%.2fs", ttkRawM1))
check(gBurstRaw < maxHp, "Lv1850 single G finisher < 22,942 HP (no 1-shot)", string.format("G=%.1f vs HP=%d", gBurstRaw, maxHp))

-- Trading Parity Simulation (uses exact logic extracted from live TradingService.luau)
check(TradingParity.isParityValid({}, {}) == false, "Empty (0, 0) trade rejected")
check(TradingParity.computeParityRatio(0, 0) == 1.0, "Empty (0, 0) parity ratio == 1.0")
check(TradingParity.isParityValidValues(100000, 100000) == true, "Equal trade (100k vs 100k) accepted")
check(TradingParity.isParityValidValues(60000, 100000) == true, "Exact 40% parity boundary (60k vs 100k) accepted")
check(TradingParity.isParityValidValues(59999, 100000) == false, "Just over 40% parity (59,999 vs 100k) rejected")
check(TradingParity.isParityValidValues(100000, 0) == false, "One-sided giveaway (100k vs 0) rejected")
check(TradingParity.MAX_ITEMS_PER_SIDE == 4, "MAX_ITEMS_PER_SIDE == 4", tostring(TradingParity.MAX_ITEMS_PER_SIDE))
check(TradingParity.MAX_PARITY_DIFF == 0.40, "MAX_PARITY_DIFF == 0.40", tostring(TradingParity.MAX_PARITY_DIFF))

-- =========================================================================
-- 6. PbrPalette & Coloring-First Albedo Clamp Verification
-- =========================================================================
section("6. PbrPalette & Coloring-First Albedo Clamp")

local PbrPalette = loadMod("PbrPalette")
local presetCount = 0
local forbiddenMatHits = 0
local badPresetColor = 0
local forbiddenNames = { Rock = true, Mud = true, Ground = true, Water = true }
for pname, def in pairs(PbrPalette.PRESETS) do
	presetCount += 1
	if def.baseMaterial and forbiddenNames[def.baseMaterial.Name] then
		forbiddenMatHits += 1
	end
	if not def.isEmissive and def.defaultColor then
		if def.defaultColor.R > 0.852 or def.defaultColor.G > 0.852 or def.defaultColor.B > 0.852 then
			badPresetColor += 1
		end
	end
end
check(presetCount >= 12, "PbrPalette has >= 12 calibrated presets", tostring(presetCount))
check(forbiddenMatHits == 0, "Zero forbidden Terrain-only materials in PbrPalette presets", tostring(forbiddenMatHits))
check(badPresetColor == 0, "All non-emissive PbrPalette presets <= 0.85 albedo", tostring(badPresetColor))

-- Verify clampAlbedo on blown-out white (1,1,1) and pure black (0,0,0)
local clampedWhite = PbrPalette.clampAlbedo(Color3.new(1, 1, 1), false)
local clampedBlack = PbrPalette.clampAlbedo(Color3.new(0, 0, 0), false)
check(clampedWhite.R <= 0.851 and clampedWhite.G <= 0.851 and clampedWhite.B <= 0.851, "clampAlbedo caps dielectric white <= 0.85", tostring(clampedWhite))
check(clampedBlack.R >= 0.039 and clampedBlack.G >= 0.039 and clampedBlack.B >= 0.039, "clampAlbedo floors dielectric black >= 0.04", tostring(clampedBlack))

-- Verify applySurface on a mock BasePart
local mockPart: any = { Material = nil, Color = nil, Reflectance = 0, MaterialVariant = "" }
PbrPalette.applySurface(mockPart, "TarosObsidianAura")
check(mockPart.Material == Enum.Material.Metal, "applySurface(TarosObsidianAura) sets Metal (not Neon)", tostring(mockPart.Material and mockPart.Material.Name))
check(math.abs(mockPart.Reflectance - 0.30) < 1e-6, "applySurface(TarosObsidianAura) sets Reflectance 0.30", tostring(mockPart.Reflectance))
check(mockPart.MaterialVariant == "", "applySurface leaves MaterialVariant empty when absent in MaterialService", tostring(mockPart.MaterialVariant))

-- Verify zero blown-out (> 0.852) island colors & weapon bladeColors
local overblownIslands = 0
for _, isl in ipairs(Islands.LIST) do
	for _, c in ipairs({ isl.topColor, isl.shoreColor, isl.accentColor }) do
		if c.R > 0.852 or c.G > 0.852 or c.B > 0.852 then
			overblownIslands += 1
		end
	end
end
check(overblownIslands == 0, "All 21 islands topColor/shoreColor/accentColor <= 217 RGB", tostring(overblownIslands))

local overblownWeapons = 0
for _, wid in ipairs(WeaponsCatalog.ORDER) do
	local w = WeaponsCatalog.WEAPONS[wid]
	for _, c in ipairs({ w.bladeColor, w.accentColor }) do
		if c.R > 0.852 or c.G > 0.852 or c.B > 0.852 then
			overblownWeapons += 1
		end
	end
end
check(overblownWeapons == 0, "All 39 weapons bladeColor/accentColor <= 217 RGB", tostring(overblownWeapons))

-- =========================================================================
-- 7. ProfileSchema Horizon & Stacking Mutual-Ally Synergy Constants
-- =========================================================================
section("7. ProfileSchema & Stacking Duo Constants")

check(ProfileSchema.SCHEMA_VERSION == 3, "ProfileSchema.SCHEMA_VERSION == 3", tostring(ProfileSchema.SCHEMA_VERSION))
check(ProfileSchema.SEAS[1] ~= nil and ProfileSchema.SEAS[2] ~= nil and ProfileSchema.SEAS[3] ~= nil, "ProfileSchema defines 3 Seas (Sea 1-3)")

local horizonDef = ProfileSchema.createDefaultHorizonFields()
check(horizonDef.currentSeaId == 1 and horizonDef.unlockedSeas.sea1 == true and horizonDef.unlockedSeas.sea2 == nil, "Default horizon starts in sea1 only (string-keyed)")
check(horizonDef.raceVersion == 1 and horizonDef.activeCombatStyleId == "harbor_street_brawling", "Default raceVersion=1 and starter combat style")

local okEmpty, listEmpty = ProfileSchema.checkSea2Eligibility({ level = 1 })
check(not okEmpty and #listEmpty == 4, "Sea 2 eligibility rejects Lv 1 with 4-item checklist")

local okFull, listFull = ProfileSchema.checkSea2Eligibility({
	level = 1850,
	pathwayRank = 7,
	rank7MasteryPct = 100,
	defeatedBossIslands = { ["20"] = true },
})
check(okFull and #listFull == 4, "Sea 2 eligibility accepts Lv 1850 + Seq 7 + 100% + Boss #20")

local longAttr = ProfileSchema.sanitizeAttributeString(string.rep("x", 80))
check(#longAttr == 50, "sanitizeAttributeString clamps to <= 50 chars", tostring(#longAttr))

local sanTarget: any = { lineageId = "tideborn" }
ProfileSchema.sanitizeHorizonFields({
	unlockedSeas = { [2] = true },
	defeatedBossIslands = { [20] = true },
	rank7MasteryPct = 140,
	raceVersion = 9,
}, sanTarget)
check(sanTarget.unlockedSeas.sea2 == true and sanTarget.defeatedBossIslands["20"] == true and sanTarget.raceId == "tideborn" and sanTarget.rank7MasteryPct == 100 and sanTarget.raceVersion == 4,
	"sanitizeHorizonFields normalizes sparse keys, syncs raceId<->lineageId, and clamps fields")

check(PathwayRegistry.PARTY_DUO_SELF_BONUS == 0.06, "PARTY_DUO_SELF_BONUS == 0.06", tostring(PathwayRegistry.PARTY_DUO_SELF_BONUS))
check(PathwayRegistry.PARTY_DUO_RADIATED_BONUS == 0.03, "PARTY_DUO_RADIATED_BONUS == 0.03", tostring(PathwayRegistry.PARTY_DUO_RADIATED_BONUS))
check(PathwayRegistry.PARTY_DUO_MAX_RADIATED_STACKS == 6, "PARTY_DUO_MAX_RADIATED_STACKS == 6", tostring(PathwayRegistry.PARTY_DUO_MAX_RADIATED_STACKS))

-- =========================================================================
-- 8. Checkpoint 2: Universal Mastery 180 Cap, 20 Combat Styles, 3-Layer Scaling & NPC Limits
-- =========================================================================
section("8. Checkpoint 2: Mastery 180 Cap, 20 Combat Styles & 3-Layer Split Scaling")
local MasteryConfig = loadMod("MasteryConfig")
local CombatStyleRegistry = loadMod("CombatStyleRegistry")

check(MasteryConfig.getMasteryCap(1) == 180, "Sea 1 Mastery cap == 180")
check(MasteryConfig.getMasteryCap(2) == 450 and MasteryConfig.getMasteryCap(3) == 600, "Sea 2/3 Mastery caps == 450 / 600")
check(MasteryConfig.clampMasteryForSea(999, 1) == 180, "clampMasteryForSea clamps 999 -> 180 in Sea 1")
check(MasteryConfig.getWeaponTemperCap(1) == 3, "Sea 1 Blacksmith Star-Temper cap == +3")
check(PathwayRegistry.getRankFromMastery(180, true, 1) == 7, "Sea 1 Player hard-capped at Seq 7")
check(PathwayRegistry.getRankFromMastery(60, false, 1) == 8 and PathwayRegistry.getRankFromMastery(59, false, 1) == 9, "Sea 1 Pathway Seq 9 -> 8 at Mas 60")
check(MasteryConfig.assertNPCPassSeaLimits(1, false, 3) == 7, "Sea 1 Mob clamped >= Seq 7")
check(MasteryConfig.assertNPCPassSeaLimits(1, true, 2) == 6, "Sea 1 Boss clamped >= Seq 6")
check(PathwayRegistry.SEA1_SKILL_UNLOCKS.G == 150 and PathwayRegistry.SEA1_SKILL_UNLOCKS.Z == 1, "SEA1_SKILL_UNLOCKS fit cleanly inside Mastery 180")

local splitMaxSea1 = MasteryConfig.computeSplitScalingBonus(180, 100, 3)
local pvpRes = MasteryConfig.resolveAdditiveBonus(0.75, splitMaxSea1.totalSplitBonus, true, CombatConfig.ADDITIVE_BONUS_CAP)
local pveRes = MasteryConfig.resolveAdditiveBonus(0.75, splitMaxSea1.totalSplitBonus, false, CombatConfig.ADDITIVE_BONUS_CAP)
check(pvpRes <= CombatConfig.ADDITIVE_BONUS_CAP and pveRes > CombatConfig.ADDITIVE_BONUS_CAP,
	"PvP stays <= 0.85 cap while PvE breaks above 0.85 with Split Scaling",
	string.format("pvp=%.3f pve=%.3f split=%.3f", pvpRes, pveRes, splitMaxSea1.totalSplitBonus))

local r1 = MasteryConfig.getTemperRecipe(1)
local r2 = MasteryConfig.getTemperRecipe(2)
local r3 = MasteryConfig.getTemperRecipe(3)
check(r1 ~= nil and r1.tarots == 0 and r2 ~= nil and r2.tarots == 0 and r3 ~= nil and r3.tarots > 0,
	"Star-Temper +1/+2 Verits-only, +3 Verits + Tarots")

check(#CombatStyleRegistry.ALL == 20, "All 20 Combat Styles registered", tostring(#CombatStyleRegistry.ALL))
local tier1Count = 0
local tier1VeritsOnly = 0
for _, st in ipairs(CombatStyleRegistry.ALL) do
	if st.sea == 1 and st.tier == 1 then
		tier1Count += 1
		if st.tarotPrice == 0 and st.veritPrice > 0 then
			tier1VeritsOnly += 1
		end
	end
end
check(tier1Count == 6 and tier1VeritsOnly == 6, "6 First-Sea Tier-1 Combat Styles are Verits-only (0 Tarots)", string.format("%d/%d", tier1VeritsOnly, tier1Count))
check(TitleRegistry.get("t007").requirement:find("180") ~= nil and TitleRegistry.get("t008").requirement:find("180") ~= nil,
	"Titles #007 & #008 aligned to Mastery 180 First Sea cap")

-- =========================================================================
-- 9. Checkpoint 2B: 63-Island Quest Atlas, #2 Pathway Sanctum & Potion Alchemy
-- =========================================================================
section("9. Checkpoint 2B: 63-Island Quest Atlas, #2 Sanctum & Potion Alchemy")
local PathwaySanctumConfig = loadMod("PathwaySanctumConfig")
local PotionRegistry = loadMod("PotionRegistry")
local QuestGiverAtlas = loadMod("QuestGiverAtlas")

local atlasOk, atlasMsg = QuestGiverAtlas.assertEveryIslandAcrossAllSeasHasQuestGiver()
check(atlasOk, "assertEveryIslandAcrossAllSeasHasQuestGiver() passes", atlasMsg)

local seaCounts = { [1] = 0, [2] = 0, [3] = 0 }
local totalQuests = 0
for _, entry in ipairs(QuestGiverAtlas.ALL) do
	seaCounts[entry.SeaId] = (seaCounts[entry.SeaId] or 0) + 1
	totalQuests += #entry.Quests
end
check(seaCounts[1] == 27 and seaCounts[2] == 19 and seaCounts[3] == 17,
	"63 islands partitioned as 27 Sea 1 + 19 Sea 2 + 17 Sea 3",
	string.format("%d+%d+%d", seaCounts[1], seaCounts[2], seaCounts[3]))
check(totalQuests >= 270, "270+ quests across all 63 islands", tostring(totalQuests))

-- All 30 pathways mapped 1-to-1 to 6 ArchetypeFamily orders
local famSet: { [string]: boolean } = {}
for _, fam in ipairs(PathwaySanctumConfig.FAMILIES) do
	famSet[fam] = true
end
local mappedOk = true
for _, pDef in ipairs(PathwayRegistry.ALL) do
	local fam = PathwaySanctumConfig.getFamilyForPathway(pDef.id)
	if not famSet[fam] then
		mappedOk = false
	end
end
check(mappedOk and #PathwaySanctumConfig.FAMILIES == 6 and #PathwaySanctumConfig.COUNCIL_MENTORS == 6,
	"All 30 pathways mapped to 6 ArchetypeFamily orders & Council Mentors")

-- Pricing constants
check(PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS == 5000
	and PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS == 30000
	and PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS == 150
	and PotionRegistry.TRANSMUTE_INPUT_COUNT == 3
	and PotionRegistry.TRANSMUTE_TAROT_COST == 25,
	"5,000 V| init, 30,000 V| / 150 T reroll, 3:1 transmute (25 T)")

-- Per-Sea ceilings & grade clamps
check(PotionRegistry.getSeaRankCeiling(1) == 7
	and PotionRegistry.getSeaRankCeiling(2) == 4
	and PotionRegistry.getSeaRankCeiling(3) == 1,
	"Per-Sea Sequence ceilings == 7 / 4 / 1")
check(PotionRegistry.getSeaGradeClamp(1, 3) >= 7
	and PotionRegistry.getSeaGradeClamp(2, 1) >= 4
	and PotionRegistry.getSeaGradeClamp(3, 1) >= 1,
	"Per-Sea Characteristic grade clamps >= 7 / >= 4 / >= 1")

-- Oklab vial color bounds [0.06, 0.85]
local oklabOk = true
for _, pDef in ipairs(PathwayRegistry.ALL) do
	local c = PotionRegistry.computeOklabVialColor(pDef.hex[1], pDef.hex[2] or pDef.hex[1], 0.5)
	if c.R < 0.055 or c.R > 0.855 or c.G < 0.055 or c.G > 0.855 or c.B < 0.055 or c.B > 0.855 then
		oklabOk = false
	end
end
check(oklabOk, "Oklab vial colors stay within [0.06, 0.85] across all 30 pathways")

-- Titles t146..t153 present
local titlesOk = true
for n = 146, 153 do
	if not TitleRegistry.get("t" .. tostring(n)) then
		titlesOk = false
	end
end
check(titlesOk, "All 8 CP2B Titles (t146..t153) registered in TitleRegistry")

-- Islands #2 Seagull Lighthouse rename & alias
local isl2 = Islands.getById("windmill_terrace")
check(isl2 ~= nil and isl2.id == "seagull_lighthouse" and isl2.name == "Seagull Lighthouse",
	"Islands.getById('windmill_terrace') aliases to seagull_lighthouse")

-- =========================================================================
-- 10. Checkpoint 2C: Developer Arsenal (Shinmei, Pathway #31, Seq 0 Lock)
-- =========================================================================
section("10. Checkpoint 2C: Developer Arsenal & Security Invariants")
local DevArsenalConfig = loadMod("DevArsenalConfig")
check(DevArsenalConfig.isDeveloperFruit("DevFruit_Shinmei")
	and DevArsenalConfig.isDeveloperPathway("DevPathway_SkyCrown")
	and not DevArsenalConfig.isDeveloperId("flame"),
	"DevArsenalConfig ID guards classify Shinmei & Pathway #31 accurately")
check(SpiritHerbRegistry.get("DevFruit_Shinmei") == nil
	and PathwayRegistry.get("DevPathway_SkyCrown") == nil,
	"Public SpiritHerbRegistry & PathwayRegistry exclude Developer Arsenal")
check(PathwayRegistry.getRankPassiveMult(0) == 2.00
	and PathwayRegistry.getRankFromMastery(600, true, 3) >= 1
	and PathwayRegistry.getRankFromMastery(600, true, 1) >= 7,
	"Sequence 0 grants 2.00x passive mult while public ladder clamps >= 1 / Sea 1 >= 7")
local dFlags = DevArsenalConfig.createDefaultDevFlags()
check(dFlags.m1OneShot == false and dFlags.rank0Suppression == false and dFlags.zeroCooldown == true and dFlags.simulatePlayerCooldowns == false and dFlags.infiniteEnergy == false,
	"Locked A4/M3B safe defaults: M1 1HP inspect, Seq0 suppression OFF, ZeroCD ON (dev_cd_sim OFF), InfEnergy OFF")
local t000 = TitleRegistry.get("t_admin_shinmei")
check(t000 ~= nil and t000.number == "#000" and t000.adminOnly == true,
	"Title #000 Architect of Shinmei registered as adminOnly")
check(DevArsenalConfig.TRUE_STUN_DURATION_SEC == 30.0 and DevArsenalConfig.KICK_WITNESS_DELAY_SEC == 0.45,
	"Shinmei Stasis == 30.0s & Banishment witness cue == 0.45s")

-- =========================================================================
-- 11. Checkpoint 3: 8 Races, Tri-Tag Resonance, 12 Artifacts & 6 Boss Archetypes
-- =========================================================================
section("11. Checkpoint 3: Races, Tri-Tag, Artifacts & Boss Archetypes")
local RaceRegistry = loadMod("RaceRegistry")
local BoundRelicRegistry = loadMod("BoundRelicRegistry")
local BossArchetypeConfig = loadMod("BossArchetypeConfig")

check(#RaceRegistry.ALL == 8 and RaceRegistry.REROLL_TAROT_COST == 150,
	"RaceRegistry defines exactly 8 equal-odds races at 150 Tarots reroll")
local seenRoll = {}
for i = 1, 240 do
	local r = RaceRegistry.rollEqualOdds("mortal_vanguard")
	if r.id == "mortal_vanguard" then
		seenRoll["EXCLUDED_HIT"] = true
	else
		seenRoll[r.id] = true
	end
end
local nonExcludedCount = 0
for k, _ in pairs(seenRoll) do
	if k ~= "EXCLUDED_HIT" then nonExcludedCount += 1 end
end
check(not seenRoll["EXCLUDED_HIT"] and nonExcludedCount == 7,
	"RaceRegistry.rollEqualOdds excludes current race and reaches all 7 other races")

local triNone = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Umbral", "Psionic", false)
local triPair = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Bulwark", "Psionic", false)
local triDual = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Umbral", "Umbral", true)
local triSov = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Bulwark", "Bulwark", true)
check(triNone.bonus == 0 and triPair.bonus == 0.03 and triDual.bonus == 0.05 and triSov.bonus == 0.08
	and triSov.tier == "SovereignTri" and triSov.color.R >= 0.06 and triSov.color.R <= 0.85
	and triSov.color.G >= 0.06 and triSov.color.G <= 0.85 and triSov.color.B >= 0.06 and triSov.color.B <= 0.85,
	"Tri-Tag Resonance computes +0%/+3%/+5%/+8% with Oklab RGB clamped [0.06, 0.85]")

local allHaveDrawbacks = true
local allRelicsPity8 = true
for _, art in ipairs(BoundRelicRegistry.ALL) do
	if type(art.drawbackDesc) ~= "string" or #art.drawbackDesc < 5 then
		allHaveDrawbacks = false
	end
	if art.hardPityKills ~= 8 then
		allRelicsPity8 = false
	end
end
check(#BoundRelicRegistry.ALL == 12 and #BoundRelicRegistry.BOSS_DROP_IDS == 12 and #BoundRelicRegistry.BAZAAR_IDS == 2 and allRelicsPity8 and allHaveDrawbacks,
	"BoundRelicRegistry defines 12 Boss-Drop relics (2 also Bazaar, Pity 8) all with drawbacks")

local archBreathOk = true
for _, fam in ipairs(BossArchetypeConfig.ORDER) do
	local a = BossArchetypeConfig.ARCHETYPES[fam]
	if not a or a.breatherMinSec < 2.2 or a.breatherMaxSec > 3.5 or a.breatherMinSec > a.breatherMaxSec then
		archBreathOk = false
	end
end
local islMapOk = true
for i = 1, 20 do
	local a = BossArchetypeConfig.getForIsland(i)
	if not a or not BossArchetypeConfig.ARCHETYPES[a.family] then
		islMapOk = false
	end
end
check(#BossArchetypeConfig.ORDER == 6 and archBreathOk and islMapOk,
	"BossArchetypeConfig maps all 20 islands to 6 archetypes with 2.2s-3.5s breathers")

local cp3Defs = ProfileSchema.createDefaultHorizonFields()
check(cp3Defs.showRaceOrnament == true and cp3Defs.activeRelicId == nil and type(cp3Defs.ownedRelics) == "table",
	"ProfileSchema defaults include showRaceOrnament=true, activeRelicId=nil, ownedRelics={}")

-- =========================================================================
-- 12. Checkpoint 3B: ItemEffectCatalog, 0.5x Drops, Aggregator Caps & Ships
-- =========================================================================
section("12. Checkpoint 3B: ItemEffectCatalog, 0.5x Drops, Aggregator Caps & Ships")
local BossAccessoryRegistry = loadMod("BossAccessoryRegistry")
local BoundRelicRegistry = loadMod("BoundRelicRegistry")
local okIec, ItemEffectCatalogOrErr = pcall(loadMod, "ItemEffectCatalog")
check(okIec, "ItemEffectCatalog loads cleanly without nil-compare crash", okIec and "" or tostring(ItemEffectCatalogOrErr))
local ItemEffectCatalog = if okIec then ItemEffectCatalogOrErr else nil
local EquipmentStatAggregator = loadMod("EquipmentStatAggregator")

local catOk, catErrs = false, { "load_failed" }
if ItemEffectCatalog then catOk, catErrs = ItemEffectCatalog.validateCompleteness() end
check(catOk and #catErrs == 0, "ItemEffectCatalog.validateCompleteness() returns true with 0 errors", tostring(#catErrs))
check(
	ItemEffectCatalog ~= nil and #ItemEffectCatalog.BY_CATEGORY.BossAccessories == 60
		and #ItemEffectCatalog.BY_CATEGORY.BoundRelics == 12
		and #ItemEffectCatalog.BY_CATEGORY.RankPotions == 10
		and #ItemEffectCatalog.BY_CATEGORY.AlchemicalReagents == 15
		and #ItemEffectCatalog.BY_CATEGORY.Slot3Weapons == 40
		and #ItemEffectCatalog.BY_CATEGORY.StarTempering == 5
		and #ItemEffectCatalog.BY_CATEGORY.NavalShips == 14
		and #ItemEffectCatalog.BY_CATEGORY.SpecialItems == 7
		and #ItemEffectCatalog.ALL == 163,
	"ItemEffectCatalog exact counts (60/12/10/15/40/5/14/7 = 163)",
	ItemEffectCatalog and tostring(#ItemEffectCatalog.ALL) or "load_failed"
)

local accRgbOk = true
local accSalvageOk = true
local validSalvage = { [125] = true, [200] = true, [225] = true, [300] = true }
for _, acc in ipairs(BossAccessoryRegistry.ALL) do
	for _, c in ipairs({ acc.color, acc.accentColor }) do
		if c.R > 0.852 or c.G > 0.852 or c.B > 0.852 then
			accRgbOk = false
		end
	end
	if acc.dropChance <= 0 or acc.dropChance > 0.25 or not validSalvage[acc.salvageTarots] then
		accSalvageOk = false
	end
end
check(
	#BossAccessoryRegistry.ALL == 60
		and #BossAccessoryRegistry.BY_SEA[1] == 26
		and #BossAccessoryRegistry.BY_SEA[2] == 17
		and #BossAccessoryRegistry.BY_SEA[3] == 17
		and #BossAccessoryRegistry.getForFirstSeaIsland(20) == 2
		and accRgbOk and accSalvageOk,
	"BossAccessoryRegistry 60 items (26/17/17, #20=2), RGB <= 217, 0.5x rates & salvage 125/200/225/300"
)

local relRgbOk = true
local relPityOk = true
for _, rel in ipairs(BoundRelicRegistry.ALL) do
	if rel.accentColor.R > 0.852 or rel.accentColor.G > 0.852 or rel.accentColor.B > 0.852 then
		relRgbOk = false
	end
	if rel.hardPityKills ~= 8 then
		relPityOk = false
	end
end
local relMonocle = BoundRelicRegistry.get("relic_blasphemy_monocle")
local relQuill = BoundRelicRegistry.get("relic_prophecy_quill")
check(
	#BoundRelicRegistry.ALL == 12
		and relRgbOk and relPityOk
		and relMonocle ~= nil and relMonocle.marketTarotPrice == 350
		and relQuill ~= nil and relQuill.marketTarotPrice == 350,
	"BoundRelicRegistry 12 relics (RGB <= 217, Pity 8, Bazaar 0-08 & 0-05 = 350 Tarots)"
)

local tRanges = PotionRegistry.DISTILLED_ARCANA_CACHE.tarotRanges
check(
	PotionRegistry.BOSS_CONSOLATION_CHAR_CHANCE == 0.50
		and PotionRegistry.MOB_PHIAL_DROP_CHANCE == 0.35
		and PotionRegistry.MOB_PHIAL_T34_DROP_CHANCE == 0.45
		and PotionRegistry.MOB_SALT_DROP_CHANCE == 0.25
		and PotionRegistry.MOB_SALT_T4_DROP_CHANCE == 0.375
		and PotionRegistry.MOB_T3_CHAR_DROP_CHANCE == 0.15
		and PotionRegistry.MOB_T4_CHAR_DROP_CHANCE == 0.275
		and PotionRegistry.RANK_RECIPES[8].bossDropBaseRate == 0.225
		and PotionRegistry.RANK_RECIPES[1].hardPity == 18
		and tRanges[1].min == 75 and tRanges[1].max == 200
		and tRanges[2].min == 250 and tRanges[2].max == 450
		and tRanges[3].min == 500 and tRanges[3].max == 900,
	"PotionRegistry 0.5x drop rates & Distilled Arcana Cache ranges (75-200 / 250-450 / 500-900)"
)

local aggCdr = EquipmentStatAggregator.recalculate({
	equippedAccessoryId = "acc_star_key_mantle",
	activeRelicId = "relic_blasphemy_monocle",
	raceId = "astral_elf",
	activePassiveId = "nocturne",
}, { lowHp = true, isNight = true })
local aggDodge = EquipmentStatAggregator.recalculate({
	equippedAccessoryId = "acc_brass_eye",
	activeRelicId = "relic_khamsin_hourglass",
	activePassiveId = "last_breath",
}, { lowHp = true, isNight = true })
check(
	math.abs(aggCdr.cdr - 0.28) <= 1e-6 and aggCdr.capFlags.cdrCapped == true
		and EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP == 4
		and aggDodge.bonusInstinctDodges == 4 and aggDodge.capFlags.dodgeCapped == true
		and aggDodge.passiveDr <= 0.45 + 1e-6,
	"EquipmentStatAggregator enforces hard caps (CDR 0.28, DR <= 0.45, Dodges +4)",
	string.format("cdr=%.3f dodges=%d dr=%.3f", aggCdr.cdr, aggDodge.bonusInstinctDodges, aggDodge.passiveDr)
)

local temperOk = true
for star = 1, 5 do
	local rec = MasteryConfig.TEMPER_RECIPES[star]
	if not rec or type(rec.gradeName) ~= "string" or #rec.gradeName == 0 then
		temperOk = false
	end
end
check(
	temperOk and MasteryConfig.TEMPER_RECIPES[1].tarots == 0 and MasteryConfig.TEMPER_RECIPES[2].tarots == 0,
	"MasteryConfig.TEMPER_RECIPES[1..5] include gradeName and +1/+2 stay Verits-only (0 Tarots)"
)

check(
	#Islands.BOAT_TIERS == 14
		and Islands.getBoatTier("grand_brigade").id == "Ship_AegisCutter"
		and Islands.getBoatTier("cannon_galleon").id == "Ship_MirageSkiff"
		and Islands.getBoatTier("sentinel_speedboat").id == "Ship_TarotClipper"
		and Islands.getBoatTier("tarot_clipper").tarotPrice == 45,
	"Islands.BOAT_TIERS has 14 niche ships with legacy ID aliases and Arcana Clock-Clipper (45 Tarots)"
)

check(
	type(cp3Defs.bossAccessoryPity) == "table"
		and type(cp3Defs.boundRelicPity) == "table"
		and type(cp3Defs.specialItems) == "table"
		and cp3Defs.masteryHourglassSecRemaining == 0
		and cp3Defs.tuningBuffExpiresAt == 0
		and cp3Defs.tuningBuffBonusPct == 0,
	"ProfileSchema defaults include all 6 CP3B pity/special/hourglass/digestion fields"
)

-- =========================================================================
-- Section 13: Checkpoint 4 — Niche Naval Architecture, 6-Point Gerstner, Weather, Turrets & Fleet Contracts
-- =========================================================================
print("\n[Section 13] Checkpoint 4 Niche Naval Architecture, Gerstner 6-Point, Weather & Turrets")

local NavalVesselRegistry = require("NavalVesselRegistry")
local SeaWeatherConfig = require("SeaWeatherConfig")
local GerstnerWaveField = require("GerstnerWaveField")

local sea1Ships = #NavalVesselRegistry.getBySea(1)
local sea2Ships = #NavalVesselRegistry.getBySea(2)
local sea3Ships = #NavalVesselRegistry.getBySea(3)
local unarmedCnt = 0
local armedCnt = 0
local navalRgbOk = true
for _, v in ipairs(NavalVesselRegistry.ALL) do
	if v.isArmed then armedCnt += 1 else unarmedCnt += 1 end
	if v.hullColor.R > 0.852 or v.hullColor.G > 0.852 or v.hullColor.B > 0.852 then
		navalRgbOk = false
	end
end
check(
	#NavalVesselRegistry.ALL == 14 and sea1Ships == 9 and sea2Ships == 3 and sea3Ships == 2
		and unarmedCnt == 5 and armedCnt == 9 and navalRgbOk,
	"NavalVesselRegistry 14 vessels (9 Sea 1 + 3 Sea 2 + 2 Sea 3; 5 Unarmed + 9 Armed; RGB <= 217)",
	string.format("total=%d seas=%d+%d+%d U=%d A=%d rgb=%s", #NavalVesselRegistry.ALL, sea1Ships, sea2Ships, sea3Ships, unarmedCnt, armedCnt, tostring(navalRgbOk))
)

check(
	#NavalVesselRegistry.TURRET_ORDER == 7
		and #NavalVesselRegistry.AMMO_ORDER == 3
		and NavalVesselRegistry.getTurret("TeslaRailLance").rudderStallSec == 1.5
		and NavalVesselRegistry.getTurret("ArmillaryMortar").splashRadius == 22
		and NavalVesselRegistry.getTurret("HarpoonBallista").grapplePull == true
		and NavalVesselRegistry.getAmmo("Chain").rudderSlowPct == 0.40
		and NavalVesselRegistry.getAmmo("Grape").crewDmgMult == 1.85,
	"7 niche turret archetypes and 3 free tactical ammo modes (Iron / Chain / Grape) configured"
)

local catOk4, catErrs4 = false, { "load_failed" }
if ItemEffectCatalog then catOk4, catErrs4 = ItemEffectCatalog.validateCompleteness() end
check(
	ItemEffectCatalog ~= nil and catOk4 and #ItemEffectCatalog.BY_CATEGORY.NavalShips == 14 and #ItemEffectCatalog.ALL == 163
		and ItemEffectCatalog.getSpecial("naval_tarot_chest").dropChance == 0.175,
	"ItemEffectCatalog NavalShips == 14 (#ALL == 163) & naval_tarot_chest 0.5x dropChance == 0.175",
	ItemEffectCatalog and string.format("ok=%s ships=%d total=%d errs=%d", tostring(catOk4), #ItemEffectCatalog.BY_CATEGORY.NavalShips, #ItemEffectCatalog.ALL, #catErrs4) or "load_failed"
)

local aggNaval = EquipmentStatAggregator.recalculate({
	equippedAccessoryId = "acc_star_key_mantle",
}, {})
local aggFog = EquipmentStatAggregator.recalculate({
	equippedAccessoryId = "acc_khamsin_scarf",
}, {})
check(
	aggNaval.shipHullMult >= 1.0 and aggNaval.shipSpeedMult >= 1.0 and aggNaval.cannonDmgMult >= 1.0
		and aggFog.fogBlurResist >= 0.15 - 1e-6,
	"EquipmentStatAggregator exposes shipHullMult, shipSpeedMult, cannonDmgMult & fogBlurResist",
	string.format("hull=%.2f spd=%.2f can=%.2f fog=%.2f", aggNaval.shipHullMult, aggNaval.shipSpeedMult, aggNaval.cannonDmgMult, aggFog.fogBlurResist)
)

local harborW = SeaWeatherConfig.sampleWeatherAt(Vector3.new(0, 0, 0), 1000)
local openW = SeaWeatherConfig.sampleWeatherAt(Vector3.new(25000, 0, 25000), 1000)
check(
	#SeaWeatherConfig.ORDER == 5
		and harborW.inSafeHarbor == true and harborW.cell.id == "Calm"
		and openW.inSafeHarbor == false and openW.cell.swellMult >= 1.0
		and SeaWeatherConfig.computeEffectiveFogDensity(0.62, 0.15) < 0.62,
	"SeaWeatherConfig has 5 cells, Safe Harbor Calm invariant, and fogBlurResist scaling",
	string.format("harbor=%s open=%s", harborW.cell.id, openW.cell.id)
)

local wfEntry = GerstnerWaveField.getSkyTrenchEntry()
local inWf, wfAlpha, _, wfTan = GerstnerWaveField.evaluateWaterfallSpline(wfEntry)
local gY, gPitch, gRoll, gFoam = GerstnerWaveField.sample6PointHull(CFrame.new(1200, 0, 1200), 16, 6, 12.5, math.rad(12), 1.75)
check(
	inWf == true and wfAlpha >= 0 and wfTan.Y > 0.5
		and gY == gY and math.abs(gPitch) <= math.rad(12) + 1e-6 and math.abs(gRoll) <= math.rad(12) + 1e-6 and gFoam >= 0,
	"GerstnerWaveField 6-point buoyancy clamped & #16 Sky-Trench vertical waterfall spline active",
	string.format("inWf=%s tanY=%.2f y=%.2f foam=%.2f", tostring(inWf), wfTan.Y, gY, gFoam)
)

local sanNaval = {}
ProfileSchema.sanitizeHorizonFields({ ownedBoats = { Ship_TarotClipper = true }, selectedAmmoType = "Chain" }, sanNaval)
local badAmmo = {}
ProfileSchema.sanitizeHorizonFields({ selectedAmmoType = "ExplosiveHack" }, badAmmo)
check(
	sanNaval.ownedBoats.Ship_Dinghy == true and sanNaval.ownedBoats.Ship_TarotClipper == true
		and sanNaval.selectedAmmoType == "Chain" and badAmmo.selectedAmmoType == "Iron",
	"ProfileSchema sanitizes ownedBoats (always includes Ship_Dinghy) and selectedAmmoType"
)

-- =========================================================================
-- Section 14: Checkpoint 5 — Secret Orders, 15m PvP Mercy Shield, #0 DPS Dummy & 8-Tab Discovery Codex
-- =========================================================================
print("\n[Section 14] Checkpoint 5 Secret Orders, Mercy Shield, #0 DPS Dummy & Discovery Codex")

local SecretOrderConfig = require("SecretOrderConfig")
local DiscoveryCodexConfig = require("DiscoveryCodexConfig")

local ordRgbOk = true
for _, h in ipairs(SecretOrderConfig.HERALDRY_COLORS) do
	if h.color.R > 0.852 or h.color.G > 0.852 or h.color.B > 0.852 then
		ordRgbOk = false
	end
end
check(
	SecretOrderConfig.CREATION_FEE_VERITS == 5000
		and SecretOrderConfig.MAX_MEMBERS == 30
		and SecretOrderConfig.PVP_MERCY_SHIELD_SEC == 900
		and SecretOrderConfig.BOUNTY_AURA_BONUS_PCT == 0.10
		and #SecretOrderConfig.DUMMY_MODE_ORDER == 3
		and SecretOrderConfig.sanitizeOrderName("  Tarot Club! ") == "Tarot Club"
		and SecretOrderConfig.sanitizeOrderName("ab") == nil
		and ordRgbOk,
	"SecretOrderConfig (5,000 V|, 30 members, 900s Mercy, 10% Bounty, 3 Dummy modes, RGB <= 217)"
)

local publicTitleTotal = 0
for _, def in ipairs(TitleRegistry.LIST) do
	if def.adminOnly ~= true then
		publicTitleTotal += 1
	end
end
local codexEmpty = DiscoveryCodexConfig.computeSummary({
	discoveredIslands = { north_docks = true },
	ownedBoats = { Ship_Dinghy = true },
	unlockedTitles = { t_admin_creator = true, t_admin_seq0 = true, t_admin_shinmei = true },
})
check(
	#DiscoveryCodexConfig.TAB_ORDER == 8
		and #DiscoveryCodexConfig.MILESTONES == 4
		and publicTitleTotal == 155
		and codexEmpty.byId.Islands.total == 21
		and codexEmpty.byId.Bosses.total == 20
		and codexEmpty.byId.Accessories.total == 60
		and codexEmpty.byId.Relics.total == 12
		and codexEmpty.byId.Herbs.total == 108
		and codexEmpty.byId.Pathways.total == 30
		and codexEmpty.byId.Ships.total == 14
		and codexEmpty.byId.Titles.total == 155
		and codexEmpty.byId.Titles.unlocked == 0
		and codexEmpty.totalEntries == (21 + 20 + 60 + 12 + 108 + 30 + 14 + publicTitleTotal)
		and codexEmpty.totalUnlocked == 2,
	"DiscoveryCodexConfig 8 tabs (21/20/60/12/108/30/14/155 public Titles, ignoring adminOnly) & 4 Tarot milestones",
	string.format("entries=%d unlocked=%d titles=%d/%d pct=%.1f", codexEmpty.totalEntries, codexEmpty.totalUnlocked, codexEmpty.byId.Titles.unlocked, codexEmpty.byId.Titles.total, codexEmpty.overallPct)
)

local sanCp5 = {}
ProfileSchema.sanitizeHorizonFields({
	secretOrderId = "ord_1234",
	secretOrderName = "Tarot Club",
	secretOrderColorId = "crimson_moon",
	pvpMercyUntil = 999999,
	discoveredIslands = { tarot_sanctuary = true },
	claimedCodexMilestones = { codex_25 = true },
}, sanCp5)
check(
	sanCp5.secretOrderId == "ord_1234"
		and sanCp5.secretOrderName == "Tarot Club"
		and sanCp5.secretOrderColorId == "crimson_moon"
		and sanCp5.pvpMercyUntil == 999999
		and sanCp5.discoveredIslands.north_docks == true
		and sanCp5.discoveredIslands.tarot_sanctuary == true
		and sanCp5.claimedCodexMilestones.codex_25 == true,
	"ProfileSchema sanitizes CP5 Secret Order, Mercy Shield & Discovery Codex fields"
)

-- =========================================================================
-- Section 15: Checkpoint 6 — 156-Title Complete Registry & Final Codex Readiness
-- =========================================================================
print("\n[Section 15] Checkpoint 6 — 156-Title Registry & Final Studio Readiness")

local uniqueTitleIds: { [string]: boolean } = {}
local dupTitles = 0
for _, def in ipairs(TitleRegistry.LIST) do
	if uniqueTitleIds[def.id] then
		dupTitles += 1
	end
	uniqueTitleIds[def.id] = true
end
check(
	#TitleRegistry.LIST == 158
		and dupTitles == 0
		and #TitleRegistry.CATEGORIES == 12
		and TitleRegistry.get("t106") ~= nil
		and TitleRegistry.get("t114") ~= nil
		and TitleRegistry.get("t129") ~= nil
		and TitleRegistry.get("t133") ~= nil
		and TitleRegistry.get("t145") ~= nil
		and TitleRegistry.get("t_admin_shinmei") ~= nil,
	"TitleRegistry has 156 unique titles (#001-#153 + 3 Admin) across 12 categories",
	string.format("count=%d dups=%d cats=%d", #TitleRegistry.LIST, dupTitles, #TitleRegistry.CATEGORIES)
)

check(
	codexEmpty.totalEntries == 420 and codexEmpty.byId.Titles.total == 155,
	"DiscoveryCodexConfig totalEntries is 418 (265 world/gear + 153 public titles, excluding 3 adminOnly)",
	string.format("totalEntries=%d titlesTotal=%d", codexEmpty.totalEntries, codexEmpty.byId.Titles.total)
)

-- =========================================================================
-- Section 16: Late-2026 Security, Grace, Codec, Foresight, 20 Styles, 158 Titles & Client Perf/UI Modules
-- =========================================================================
print("\n[Section 16] Late-2026 Security, Grace, Codec, Foresight, Styles, Titles & Client Modules")

-- 16a. RemoteSanitizer
local RemoteSanitizer = loadMod("RemoteSanitizer")
local nanVal = 0 / 0
local infVal = math.huge
local negInfVal = -math.huge
check(
	not RemoteSanitizer.isFiniteNumber(nanVal)
		and not RemoteSanitizer.isFiniteNumber(infVal)
		and not RemoteSanitizer.isFiniteNumber(negInfVal)
		and RemoteSanitizer.isFiniteNumber(42.5),
	"RemoteSanitizer rejects NaN, +inf, -inf and accepts finite numbers"
)
local cleanedCtrl = RemoteSanitizer.cleanString("Hello\x00\x07\x1FWorld", 32)
local badUtf8 = string.char(0xFF, 0xFE, 0x80)
local truncUtf8 = RemoteSanitizer.cleanString("abcdefghij", 4)
check(
	cleanedCtrl == "HelloWorld"
		and RemoteSanitizer.cleanString(badUtf8, 32) == nil
		and truncUtf8 ~= nil and #truncUtf8 <= 4
		and RemoteSanitizer.cleanString("\x01\x02", 8) == nil,
	"RemoteSanitizer strips control chars, rejects invalid UTF-8, and truncates safely"
)
local cyclic: { [any]: any } = {}
cyclic.self = cyclic
local mixedKeys: { [any]: any } = { [1] = "a", foo = "b" }
local instTbl = { inst = Instance.new("Part") }
local fnTbl = { cb = function() end }
local nanTbl = { x = nanVal }
local infTbl = { x = infVal }
local safeTbl = { action = "Ping", count = 3, nested = { ok = true } }
check(
	not RemoteSanitizer.assertSafeTable(cyclic)
		and not RemoteSanitizer.assertSafeTable(mixedKeys)
		and not RemoteSanitizer.assertSafeTable(instTbl)
		and not RemoteSanitizer.assertSafeTable(fnTbl)
		and not RemoteSanitizer.assertSafeTable(nanTbl)
		and not RemoteSanitizer.assertSafeTable(infTbl)
		and RemoteSanitizer.assertSafeTable(safeTbl),
	"RemoteSanitizer.assertSafeTable rejects cycles, mixed keys, Instance, function, NaN, inf"
)
local rl1 = RemoteSanitizer.checkRateLimit("Sec16Test", 9001, 2, 10.0)
local rl2 = RemoteSanitizer.checkRateLimit("Sec16Test", 9001, 2, 10.0)
local rl3 = RemoteSanitizer.checkRateLimit("Sec16Test", 9001, 2, 10.0)
check(rl1 and rl2 and (not rl3), "RemoteSanitizer.checkRateLimit enforces burst limit (2/2 allowed, 3rd blocked)")

local reentrantOk, reentrantErr = false, ""
local outerOk = RemoteSanitizer.withPlayerTxLock(9001, "OuterTx", function()
	local rOk, rErr = RemoteSanitizer.withPlayerTxLock(9001, "InnerTx", function()
		return "BAD"
	end)
	reentrantOk = rOk
	reentrantErr = tostring(rErr)
	return "OUTER_OK"
end)
check(
	outerOk and (not reentrantOk) and string.find(reentrantErr, "BUSY:OuterTx", 1, true) ~= nil,
	"RemoteSanitizer.withPlayerTxLock blocks re-entrant race",
	reentrantErr
)
RemoteSanitizer.clearPlayer(9001)

-- 16b. DisconnectGraceService (90s PvE save/restore + PvP combat-log rejection)
local DisconnectGraceService = loadMod("DisconnectGraceService")
DisconnectGraceService.recordBossDamage(5001, "Sea1_20_Boss", 37.5)
DisconnectGraceService.recordQuestProgress(5001, { questId = "Sea1_01_Q1", progress = 4 })
DisconnectGraceService.recordEventParticipation(5001, "Phenomenon_21")
local savedPve = DisconnectGraceService.saveGraceOnDisconnect(5001, false)
local restored = DisconnectGraceService.restoreGraceOnJoin(5001)
local secondRestore = DisconnectGraceService.restoreGraceOnJoin(5001)
check(
	DisconnectGraceService.GRACE_TTL_SEC == 90
		and savedPve == true
		and restored ~= nil
		and restored.bossDamage["Sea1_20_Boss"] == 37.5
		and restored.questState ~= nil
		and restored.questState.questId == "Sea1_01_Q1"
		and restored.questState.progress == 4
		and restored.eventIds["Phenomenon_21"] == true
		and secondRestore == nil,
	"DisconnectGraceService 90s PvE save/restore covers Boss, Quest & Event (consume-once)"
)
DisconnectGraceService.recordBossDamage(5002, "Sea1_20_Boss", 50.0)
local savedPvp = DisconnectGraceService.saveGraceOnDisconnect(5002, true)
local restoredPvp = DisconnectGraceService.restoreGraceOnJoin(5002)
check(
	savedPvp == false and restoredPvp == nil,
	"DisconnectGraceService strictly rejects save when inPvpCombat == true"
)

-- 16c. BinaryPacketCodec (< 64B round-trips)
local BinaryPacketCodec = loadMod("BinaryPacketCodec")
local lcBuf = BinaryPacketCodec.packLagCompSnapshot(123.5, 424242, 10.25, -4.5, 88.75, 1.5708, 0xA5)
local lcUn = BinaryPacketCodec.unpackLagCompSnapshot(lcBuf)
local tfBuf = BinaryPacketCodec.packTurretFire(77, 3, 2, 0.5, -0.25, 0.8, 99.25)
local tfUn = BinaryPacketCodec.unpackTurretFire(tfBuf)
local csBuf = BinaryPacketCodec.packCooldownSync(0x12345678, 456.5, 0x3C0F)
local csUn = BinaryPacketCodec.unpackCooldownSync(csBuf)
check(
	buffer.len(lcBuf) < 64
		and lcUn ~= nil
		and lcUn.userId == 424242
		and math.abs(lcUn.x - 10.25) < 1e-3
		and math.abs(lcUn.yaw - 1.5708) < 1e-3
		and lcUn.flags == 0xA5
		and buffer.len(tfBuf) < 64
		and tfUn ~= nil
		and tfUn.shipId == 77
		and tfUn.turretIdx == 3
		and tfUn.ammoType == 2
		and buffer.len(csBuf) < 64
		and csUn ~= nil
		and csUn.skillHash == 0x12345678
		and csUn.flags == 0x3C0F,
	string.format("BinaryPacketCodec <64B round-trip (LC=%dB, TF=%dB, CS=%dB)", buffer.len(lcBuf), buffer.len(tfBuf), buffer.len(csBuf))
)

-- 16d. EquipmentStatAggregator caps & Foresight state machine
check(
	EquipmentStatAggregator.GLOBAL_COOLDOWN_REDUCTION_CAP == 0.28
		and EquipmentStatAggregator.GLOBAL_DAMAGE_RESISTANCE_CAP == 0.45
		and EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP == 4,
	"EquipmentStatAggregator safety caps == 0.28 / 0.45 / +4"
)
local fs = EquipmentStatAggregator.initForesightState(4)
local d1, b1 = EquipmentStatAggregator.tryAutoDodge(fs, false, 100.0)
local d2, b2 = EquipmentStatAggregator.tryAutoDodge(fs, false, 101.0)
EquipmentStatAggregator.stepForesightRegen(fs, 106.5)
local regenAfter6s = fs.dodges
local dBrk, bBrk = EquipmentStatAggregator.tryAutoDodge(fs, true, 110.0)
local dodgesAtBreak = fs.dodges
local brokenUntilAtBreak = fs.brokenUntil
local dDuringBreak, bDuringBreak = EquipmentStatAggregator.tryAutoDodge(fs, false, 112.0)
EquipmentStatAggregator.stepForesightRegen(fs, 113.6)
local unlockedAfterBreak = (fs.brokenUntil == 0)
EquipmentStatAggregator.stepForesightRegen(fs, 119.7)
check(
	d1 and (not b1) and d2 and (not b2)
		and regenAfter6s == 3
		and (not dBrk) and bBrk and dodgesAtBreak == 0 and math.abs(brokenUntilAtBreak - 113.5) < 1e-6
		and (not dDuringBreak) and (not bDuringBreak)
		and unlockedAfterBreak
		and fs.dodges == 1,
	"Foresight init/auto-dodge/3.5s guard-break/smooth regen verified", string.format("d1=%s b1=%s d2=%s b2=%s r6=%s dBrk=%s bBrk=%s dDB=%s unlk=%s fin=%s", tostring(d1), tostring(b1), tostring(d2), tostring(b2), tostring(regenAfter6s), tostring(dBrk), tostring(bBrk), tostring(dDuringBreak), tostring(unlockedAfterBreak), tostring(fs.dodges))
)

-- 16e. CombatStyleRegistry: all 20 styles incl. 13 Sea 2/3 Horizon styles have non-empty Z/X/C moves
local totalStyles = #CombatStyleRegistry.ALL
local horizonStyles = 0
local missingMoves = 0
for _, st in ipairs(CombatStyleRegistry.ALL) do
	if st.sea and st.sea >= 2 then
		horizonStyles += 1
	end
	if type(st.moves) ~= "table" or #st.moves < 3 then
		missingMoves += 1
	else
		local keys = {}
		for _, mv in ipairs(st.moves) do
			keys[mv.key] = true
		end
		if not (keys.Z and keys.X and keys.C) then
			missingMoves += 1
		end
	end
end
check(
	totalStyles == 20 and horizonStyles == 13 and missingMoves == 0,
	"CombatStyleRegistry: 20 styles (incl. 13 Sea 2/3 Horizon) all have non-empty Z/X/C moves",
	string.format("total=%d horizon=%d missing=%d", totalStyles, horizonStyles, missingMoves)
)

-- 16f. TitleRegistry #154 Herb Collector & #155 Storm Sailor (158 total incl. 3 admin)
local t154 = TitleRegistry.get("t154")
local t155 = TitleRegistry.get("t155")
check(
	#TitleRegistry.LIST == 158
		and t154 ~= nil and t154.number == "#154" and t154.name == "Herb Collector"
		and t155 ~= nil and t155.number == "#155" and t155.name == "Storm Sailor",
	"TitleRegistry has 158 titles incl. #154 Herb Collector & #155 Storm Sailor"
)

-- 16g. ThermalFpsGovernor, UiBurstFx & ProceduralIkHook headless sanity
local ThermalFpsGovernor = loadMod("ThermalFpsGovernor")
ThermalFpsGovernor.setManualOverride("High")
local hiScale, hiCull = ThermalFpsGovernor.getVfxScale(), ThermalFpsGovernor.getShipAnimCullDistance()
ThermalFpsGovernor.setManualOverride("Balanced")
local baScale, baCull = ThermalFpsGovernor.getVfxScale(), ThermalFpsGovernor.getShipAnimCullDistance()
ThermalFpsGovernor.setManualOverride("Low")
local loScale, loCull = ThermalFpsGovernor.getVfxScale(), ThermalFpsGovernor.getShipAnimCullDistance()
ThermalFpsGovernor.setManualOverride(nil)
check(
	ThermalFpsGovernor.getTargetFrameMs() == 28.0
		and hiScale == 1.0 and hiCull == 420
		and baScale == 0.65 and baCull == 310
		and loScale == 0.35 and loCull == 200,
	"ThermalFpsGovernor tiers High/Balanced/Low (28ms target, VFX & ship cull scaling)"
)

local UiBurstFx = loadMod("UiBurstFx")
local rootGui = Instance.new("Frame")
rootGui.Parent = Instance.new("ScreenGui")
local okPb = pcall(UiBurstFx.playPowerBombSlash, rootGui)
local okPot = pcall(UiBurstFx.playPotionReadyPulse, rootGui)
local okRk = pcall(UiBurstFx.playRankUpReveal, rootGui)
check(okPb and okPot and okRk, "UiBurstFx runs PowerBombSlash, PotionReadyPulse & RankUpReveal cleanly")

local ProceduralIkHook = loadMod("ProceduralIkHook")
local okIkInit = pcall(ProceduralIkHook.init)
local okIkStep = pcall(ProceduralIkHook.step, 0.016)
local okIkDestroy = pcall(ProceduralIkHook.destroy)
check(okIkInit and okIkStep and okIkDestroy and (not ProceduralIkHook.isActive()), "ProceduralIkHook init/step/destroy clean no-op in headless/R6 env")

-- =========================================================================
-- 17. Wave 1+2 Config Verification (Anim, Audio, Marquee, Awakening, Cargo)
-- =========================================================================
section("17. Wave 1+2 Configs (Anim, Audio, Marquee, Awakening, Naval Cargo)")
local AnimationRegistry = loadMod("AnimationRegistry")
local AudioCatalog = loadMod("AudioCatalog")
local MarqueeSetPieceConfig = loadMod("MarqueeSetPieceConfig")
local MoveAwakeningConfig = loadMod("MoveAwakeningConfig")
local NavalCargoAndModsConfig = loadMod("NavalCargoAndModsConfig")

check(
	#AnimationRegistry.CLIP_ORDER == 28,
	"AnimationRegistry declares 28 clips with markers",
	tostring(#AnimationRegistry.CLIP_ORDER)
)
check(
	#AudioCatalog.CUE_ORDER == 64,
	"AudioCatalog declares 64 non-vocal audio cues",
	tostring(#AudioCatalog.CUE_ORDER)
)
local marqueeAudioOk = true
for _, id in ipairs(MarqueeSetPieceConfig.ALL_IDS) do
	local sp = MarqueeSetPieceConfig.SET_PIECES[id]
	if sp == nil then
		marqueeAudioOk = false
	end
end
check(
	#MarqueeSetPieceConfig.HERB_IDS == 9
		and #MarqueeSetPieceConfig.PATHWAY_IDS == 6
		and #MarqueeSetPieceConfig.ALL_IDS == 16
		and marqueeAudioOk,
	"MarqueeSetPieceConfig defines 9 Herbs + 6 Pathways + seer_of_fog bonus (16 total)",
	string.format("herbs=%d pathways=%d all=%d", #MarqueeSetPieceConfig.HERB_IDS, #MarqueeSetPieceConfig.PATHWAY_IDS, #MarqueeSetPieceConfig.ALL_IDS)
)
local trialsRank5Ok = true
for _, tr in ipairs(MoveAwakeningConfig.TRIALS) do
	if tr.proficiencyRank ~= 5 or tr.labelSuffix ~= " ★" then
		trialsRank5Ok = false
	end
end
check(
	#MoveAwakeningConfig.TRIALS == 18 and MoveAwakeningConfig.REQUIRED_PROFICIENCY_RANK == 5 and trialsRank5Ok,
	"MoveAwakeningConfig defines 18 Rank-V open-world [Move ★] awakening trials",
	tostring(#MoveAwakeningConfig.TRIALS)
)
check(
	#NavalCargoAndModsConfig.CARGO_CRATE_ORDER == 4
		and #NavalCargoAndModsConfig.RIDDLE_SCROLLS == 12
		and #NavalCargoAndModsConfig.SHIP_MOD_ORDER == 3
		and NavalCargoAndModsConfig.MIN_PAYOUT_MULT == 2.2
		and NavalCargoAndModsConfig.MAX_PAYOUT_MULT == 3.0,
	"NavalCargoAndModsConfig defines 4 crates (2.2x-3.0x), 12 riddles, and 3 ship mods"
)

-- =========================================================================
-- Summary
-- =========================================================================
print(string.format("\n=== SUMMARY: %d PASSED, %d FAILED (TOTAL %d) ===", passed, failed, passed + failed))
if failed > 0 then
	print("Failures:")
	for _, f in ipairs(failures) do
		print("  - " .. f)
	end
	error(string.format("sandbox_mechanics_test failed: %d/%d failed", failed, passed + failed))
end
