--!strict
-- Shared strict Luau schemas for the 63-Island Three-Sea Quest Atlas,
-- Island #2 Pathway Sanctum, and Humanoid Sequence Potion Alchemy engine.
-- Leaf module: zero internal requires.

export type SeaId = number

export type ArchetypeFamily =
	"Bulwark"
	| "Trickster"
	| "Umbral"
	| "SanguineVerdant"
	| "Cataclysm"
	| "Psionic"

export type QuestCategory =
	"MobSweep"
	| "BossWarrant"
	| "NavalSweep"
	| "Breadcrumb"
	| "PhenomenonUrgent"
	| "SafeCourier"

export type ReagentRewardSpec = {
	ReagentId: string,
	MinCount: number,
	MaxCount: number,
	DropChance: number,
}

export type QuestTierSpec = {
	QuestId: string,
	TierIndex: number,
	Title: string,
	Category: QuestCategory,
	RequiredLevel: number,
	TargetNPCIds: { string },
	RequiredKills: number,
	RewardVerits: number,
	RewardTarots: number,
	RewardEXP: number,
	ReagentRewards: { ReagentRewardSpec },
	CompassTargetTag: string,
}

export type QuestGiverEntry = {
	IslandId: string,
	SeaId: SeaId,
	IslandDisplayName: string,
	IsPhenomenon: boolean,
	IsPeacefulHub: boolean,
	NPCId: string,
	NPCDisplayName: string,
	NPCRoleTitle: string,
	SafePierName: string,
	SplineAttachedIsland: boolean?,
	MirroredLockGates: boolean?,
	FactionTintHex: string,
	ArchetypeDropFamily: ArchetypeFamily,
	CharacteristicGrade: number?,
	Quests: { QuestTierSpec },
}

export type ArchivedPathwayEntry = {
	sequence: number,
	masteryLevel: number,
	masteryExp: number,
	digestionProgress: number,
	moveProficiency: { [string]: number },
}

export type PotionRecipeSpec = {
	targetSeq: number,
	seaReq: SeaId,
	masteryReq: number,
	digestionReq: number,
	charGrade: number,
	charCount: number,
	phialId: string,
	phialCount: number,
	saltId: string,
	saltCount: number,
	veritCost: number,
	tarotCost: number,
	bossDropBaseRate: number,
	bossDropOuterRate: number?,
	softPity: number,
	hardPity: number,
	stationLabel: string,
}

export type ProfileQuestAndAlchemyData = {
	isFirstJoin: boolean,
	onboardingFunnelStep: number,
	completedIslandQuests: { [string]: { [string]: number } },
	alchemyReagents: { [string]: number },
	elixirVault: { [string]: number },
	bossPotionPity: { [string]: number },
	brewedPotionsCareerCount: number,
	lootedBossFullPotion: boolean,
	sea2AscensionSeal: boolean,
	archivedPathways: { [string]: ArchivedPathwayEntry },
}

return {}
