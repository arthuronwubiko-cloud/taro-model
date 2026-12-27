--!strict
-- Exact Boss(N - 5) Open-Sailing Mob Scaling Formula & Quest-Only Verits / Boss Tarots Math

export type MobTierStats = {
	islandIndex: number,
	mobLevel: number,
	mobHp: number,
	mobAttack: number,
	bossLevel: number,
	bossHp: number,
	bossAttack: number,
	bossHasAutoAura: boolean,
	questVeritsMob: number,
	questXpMob: number,
	questVeritsBoss: number,
	questTarotsBoss: number,
	questAuraBoss: number,
	questXpBoss: number,
}

local MobScalingFormula = {}

-- Main Island Boss Attack Power curve across Islands #1..#20
function MobScalingFormula.getMainBossAttack(islandIndex: number): number
	local n = math.clamp(islandIndex, 1, 20)
	return math.floor(24 * (1.24 ^ (n - 1)) + 0.5)
end

-- Main Island Boss HP (~20x standard tier durability)
function MobScalingFormula.getMainBossHp(islandIndex: number): number
	local n = math.clamp(islandIndex, 1, 20)
	return math.floor(1800 * (1.28 ^ (n - 1)) + 0.5)
end

-- Starting Mob Attack on Island N:
--   For N >= 6: StartingMobAttack(N) == MainBossAttack(N - 5)
--   For N = 2..5: 0.35x -> 0.85x of MainBossAttack(1)
--   For N = 1: 0.32x of MainBossAttack(1)
function MobScalingFormula.getStartingMobAttack(islandIndex: number): number
	local n = math.clamp(islandIndex, 1, 20)
	if n >= 6 then
		return MobScalingFormula.getMainBossAttack(n - 5)
	end
	local boss1 = MobScalingFormula.getMainBossAttack(1)
	local earlyMults = { [1] = 0.32, [2] = 0.35, [3] = 0.52, [4] = 0.68, [5] = 0.85 }
	return math.max(6, math.floor(boss1 * (earlyMults[n] or 0.5) + 0.5))
end

function MobScalingFormula.getStartingMobHp(islandIndex: number): number
	local bossHp = MobScalingFormula.getMainBossHp(islandIndex)
	return math.max(85, math.floor(bossHp / 20 + 0.5))
end

function MobScalingFormula.getIslandCombatTier(islandIndex: number, minLevel: number, maxLevel: number): MobTierStats
	local n = math.clamp(islandIndex, 1, 20)
	local mobAtk = MobScalingFormula.getStartingMobAttack(n)
	local mobHp = MobScalingFormula.getStartingMobHp(n)
	local bossAtk = MobScalingFormula.getMainBossAttack(n)
	local bossHp = MobScalingFormula.getMainBossHp(n)

	-- Strict Quest-Only Verits (V|) & Boss Bounty Tarots (40 -> 320 Tarots, NO RAIDS!)
	local questVeritsMob = math.floor(450 * (1.27 ^ (n - 1)) + 0.5)
	local questVeritsBoss = math.floor(questVeritsMob * 3.2 + 0.5)
	local questTarotsBoss = math.floor(40 + ((n - 1) / 19) * 280 + 0.5) -- 40 on #1 -> 320 on #20
	local questAuraBoss = math.floor(5000 * (1.22 ^ (n - 1)) + 0.5)
	local questXpMob = math.floor(140 * (1.373 ^ (n - 1)) + 0.5)
	local questXpBoss = math.floor(questXpMob * 3.5 + 0.5)

	return {
		islandIndex = n,
		mobLevel = minLevel,
		mobHp = mobHp,
		mobAttack = mobAtk,
		bossLevel = maxLevel,
		bossHp = bossHp,
		bossAttack = bossAtk,
		bossHasAutoAura = true, -- All Main Bosses pierce Elemental immunity automatically
		questVeritsMob = questVeritsMob,
		questXpMob = questXpMob,
		questVeritsBoss = questVeritsBoss,
		questTarotsBoss = questTarotsBoss,
		questAuraBoss = questAuraBoss,
		questXpBoss = questXpBoss,
	}
end

return MobScalingFormula
