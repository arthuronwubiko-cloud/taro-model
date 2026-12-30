--!strict
-- 6 Pathway-Driven Boss Archetypes across Islands #1–#20
-- Every archetype specifies telegraphed signature counterplay (R-Parry/Dash) & mandatory 2.2s–3.5s breathers.
-- Leaf module: zero internal requires.

export type TelegraphClass = "ParryableAmber" | "UnblockableCrimson" | "JumpableRing" | "LineOfSightPillar"

export type BossArchetypeDef = {
	family: string,
	titleBadge: string,
	accentColor: Color3,
	hpMult: number,
	speedMult: number,
	telegraphSec: number,
	breatherMinSec: number,
	breatherMaxSec: number,
	signatureName: string,
	signatureCue: "Parryable" | "Unblockable",
	telegraphClass: TelegraphClass,
	counterplayHint: string,
	traitDesc: string,
}

local BossArchetypeConfig = {}

BossArchetypeConfig.TELEGRAPH_CLASSES = {
	"ParryableAmber",
	"UnblockableCrimson",
	"JumpableRing",
	"LineOfSightPillar",
} :: { TelegraphClass }

BossArchetypeConfig.PHASE_THRESHOLDS = {
	phase1Min = 0.60, -- 100% - 60%
	phase2Min = 0.30, -- 60% - 30%
	phase3Min = 0.00, -- 30% - 0%
}

BossArchetypeConfig.ARCHETYPES = {
	Bulwark = {
		family = "Bulwark",
		titleBadge = "[BULWARK]",
		accentColor = Color3.fromRGB(196, 152, 82),
		hpMult = 1.15,
		speedMult = 0.94,
		telegraphSec = 0.85,
		breatherMinSec = 2.6,
		breatherMaxSec = 3.5,
		signatureName = "Iron Bastion Leap-Slam",
		signatureCue = "Parryable",
		telegraphClass = "ParryableAmber",
		counterplayHint = "Parry (R) the bastion slam to trigger a heavy stagger window.",
		traitDesc = "High HP & armored stance; cleanly vulnerable to R-Parry stagger.",
	} :: BossArchetypeDef,
	Trickster = {
		family = "Trickster",
		titleBadge = "[TRICKSTER]",
		accentColor = Color3.fromRGB(92, 194, 178),
		hpMult = 0.94,
		speedMult = 1.12,
		telegraphSec = 0.72,
		breatherMinSec = 2.2,
		breatherMaxSec = 3.0,
		signatureName = "Mirror Decoy Flank",
		signatureCue = "Parryable",
		telegraphClass = "ParryableAmber",
		counterplayHint = "Dash (Q) perpendicular or R-Parry the real flanking ring.",
		traitDesc = "Fast flanking cadence with twin mirror-ring strikes.",
	} :: BossArchetypeDef,
	Umbral = {
		family = "Umbral",
		titleBadge = "[UMBRAL]",
		accentColor = Color3.fromRGB(132, 92, 182),
		hpMult = 0.98,
		speedMult = 1.08,
		telegraphSec = 0.78,
		breatherMinSec = 2.4,
		breatherMaxSec = 3.2,
		signatureName = "Veil-Step Ambush",
		signatureCue = "Parryable",
		telegraphClass = "JumpableRing",
		counterplayHint = "Jump or dash across the shadow shock ring and counter the emerging strike.",
		traitDesc = "Short-range shadow reposition behind targets with a jumpable sweep ring.",
	} :: BossArchetypeDef,
	SanguineVerdant = {
		family = "SanguineVerdant",
		titleBadge = "[SANGUINE-VERDANT]",
		accentColor = Color3.fromRGB(178, 72, 108),
		hpMult = 1.06,
		speedMult = 1.00,
		telegraphSec = 0.80,
		breatherMinSec = 2.4,
		breatherMaxSec = 3.3,
		signatureName = "Crimson Briar Snare",
		signatureCue = "Parryable",
		telegraphClass = "JumpableRing",
		counterplayHint = "Jump or Dash (Q) outside the ring — un-dodged hits heal the Boss 4%.",
		traitDesc = "Outer-then-inner briar bursts; un-dodged hits siphon 4% Max HP.",
	} :: BossArchetypeDef,
	Cataclysm = {
		family = "Cataclysm",
		titleBadge = "[CATACLYSM]",
		accentColor = Color3.fromRGB(212, 118, 62),
		hpMult = 1.02,
		speedMult = 1.04,
		telegraphSec = 0.88,
		breatherMinSec = 2.7,
		breatherMaxSec = 3.5,
		signatureName = "Ember-Cone Barrage",
		signatureCue = "Unblockable",
		telegraphClass = "UnblockableCrimson",
		counterplayHint = "Clear the crimson fan telegraphs with Dash (Q) or Air Step.",
		traitDesc = "Wide 3-point unblockable fan sweeps followed by long breathers.",
	} :: BossArchetypeDef,
	Psionic = {
		family = "Psionic",
		titleBadge = "[PSIONIC]",
		accentColor = Color3.fromRGB(108, 162, 212),
		hpMult = 0.96,
		speedMult = 1.02,
		telegraphSec = 0.82,
		breatherMinSec = 2.3,
		breatherMaxSec = 3.2,
		signatureName = "Astrolabe Beam Cross",
		signatureCue = "Unblockable",
		telegraphClass = "LineOfSightPillar",
		counterplayHint = "Break line of sight behind arena pillars or step diagonally into safe quadrants.",
		traitDesc = "Perpendicular geometric line telegraphs rewarding pillar LoS & diagonal footwork.",
	} :: BossArchetypeDef,
}

BossArchetypeConfig.ORDER = {
	"Bulwark",
	"Trickster",
	"Umbral",
	"SanguineVerdant",
	"Cataclysm",
	"Psionic",
}

-- All 20 First-Sea Progression Islands (#1–#20) mapped explicitly to the 6 Archetypes
BossArchetypeConfig.ISLAND_BOSS_FAMILY = {
	[1] = "Trickster",
	[2] = "Bulwark",
	[3] = "Bulwark",
	[4] = "SanguineVerdant",
	[5] = "Psionic",
	[6] = "Cataclysm",
	[7] = "Trickster",
	[8] = "Bulwark",
	[9] = "SanguineVerdant",
	[10] = "Trickster",
	[11] = "Psionic",
	[12] = "Cataclysm",
	[13] = "Bulwark",
	[14] = "Cataclysm",
	[15] = "SanguineVerdant",
	[16] = "Trickster",
	[17] = "Umbral",
	[18] = "Bulwark",
	[19] = "Umbral",
	[20] = "Psionic",
} :: { [number]: string }

function BossArchetypeConfig.getForIsland(islandIndex: number): BossArchetypeDef
	local fam = BossArchetypeConfig.ISLAND_BOSS_FAMILY[islandIndex] or "Bulwark"
	return BossArchetypeConfig.ARCHETYPES[fam] or BossArchetypeConfig.ARCHETYPES.Bulwark
end

function BossArchetypeConfig.getTelegraphClass(islandIndex: number): TelegraphClass return BossArchetypeConfig.getForIsland(islandIndex).telegraphClass end

return BossArchetypeConfig
