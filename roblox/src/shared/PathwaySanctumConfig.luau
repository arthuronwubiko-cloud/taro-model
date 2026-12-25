--!strict
-- Island #2 Gull-Cry Lighthouse — Consolidated First-Sea Pathway & Apothecary Sanctum Config
-- Leaf module: zero internal requires.

export type CouncilMentorDef = {
	family: string,
	alcoveIndex: number,
	mentorName: string,
	title: string,
	accentHex: string,
	accentColor: Color3,
	digestionPrinciple: string,
	pathways: { string },
}

local PathwaySanctumConfig = {}

PathwaySanctumConfig.SANCTUM_ISLAND_INDEX = 2
PathwaySanctumConfig.SANCTUM_ISLAND_ID = "gull_cry_lighthouse"
PathwaySanctumConfig.SANCTUM_DISPLAY_NAME = "Gull-Cry Lighthouse Sanctum"

-- Locked First-Time Initiation vs Escalated Repeat Reroll Sink
PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS = 5000
PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS = 30000
PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS = 150
PathwaySanctumConfig.ERASER_PHENOMENON_ID = "calderon_graveyard"
PathwaySanctumConfig.ERASER_PHENOMENON_INDEX = 22
PathwaySanctumConfig.GEPPO_TEACHER_COST_VERITS = 10000

-- All 30 Pathways mapped 1-to-1 to the Council of Six Order Mentors (5 per family)
PathwaySanctumConfig.PATHWAY_TO_FAMILY = {
	-- 1. Bulwark Family
	dusk_colossus = "Bulwark",
	war_marshal = "Bulwark",
	forge_savant = "Bulwark",
	iron_orator = "Bulwark",
	law_arbiter = "Bulwark",

	-- 2. Trickster Family
	seer_of_fog = "Trickster",
	chronos_weaver = "Trickster",
	rift_walker = "Trickster",
	fate_spinner = "Trickster",
	mirage_dancer = "Trickster",

	-- 3. Umbral Family
	nocturne_veil = "Umbral",
	penitent_shade = "Umbral",
	pale_ferryman = "Umbral",
	shadow_sovereign = "Umbral",
	bound_wraith = "Umbral",

	-- 4. Sanguine & Verdant Family (4 core + Star Magistrate secondary balance below)
	crimson_lunar = "SanguineVerdant",
	verdant_matron = "SanguineVerdant",
	thorn_penitent = "SanguineVerdant",
	abyssal_maw = "SanguineVerdant",

	-- 5. Cataclysm Family
	tempest_sovereign = "Cataclysm",
	solar_herald = "Cataclysm",
	calamity_witch = "Cataclysm",
	ash_nomad = "Cataclysm",
	star_magistrate = "Cataclysm",

	-- 6. Psionic & Contract Family
	mind_architect = "Psionic",
	ivory_scholar = "Psionic",
	arcane_hermit = "Psionic",
	soul_broker = "Psionic",
	gilded_miser = "Psionic",
	waking_dreamer = "Psionic",
} :: { [string]: string }

PathwaySanctumConfig.FAMILIES = {
	"Bulwark",
	"Trickster",
	"Umbral",
	"SanguineVerdant",
	"Cataclysm",
	"Psionic",
}

PathwaySanctumConfig.COUNCIL_MENTORS = {
	{
		family = "Bulwark",
		alcoveIndex = 1,
		mentorName = "Prelate Iron-Crest",
		title = "BULWARK ORDER MENTOR",
		accentHex = "#E09F3E",
		accentColor = Color3.fromRGB(224, 159, 62),
		digestionPrinciple = "Land 0.28s R-Parries, shatter guard postures, and hold close-range zone pressure.",
		pathways = { "dusk_colossus", "war_marshal", "forge_savant", "iron_orator", "law_arbiter" },
	},
	{
		family = "Trickster",
		alcoveIndex = 2,
		mentorName = "Seeress Gray-Veil",
		title = "TRICKSTER ORDER MENTOR",
		accentHex = "#00C8B8",
		accentColor = Color3.fromRGB(0, 200, 184),
		digestionPrinciple = "Chain Observation K dodges, 1.75s stun-buffer reversals, and spatial blinks.",
		pathways = { "seer_of_fog", "chronos_weaver", "rift_walker", "fate_spinner", "mirage_dancer" },
	},
	{
		family = "Umbral",
		alcoveIndex = 3,
		mentorName = "Consul Pale-Lantern",
		title = "UMBRAL ORDER MENTOR",
		accentHex = "#9D4EDD",
		accentColor = Color3.fromRGB(157, 78, 221),
		digestionPrinciple = "Execute low-HP targets, strike from flanks/night cover, and siphon Blue Energy.",
		pathways = { "nocturne_veil", "penitent_shade", "pale_ferryman", "shadow_sovereign", "bound_wraith" },
	},
	{
		family = "SanguineVerdant",
		alcoveIndex = 4,
		mentorName = "Matron Scarlet-Briar",
		title = "SANGUINE & VERDANT MENTOR",
		accentHex = "#D94262",
		accentColor = Color3.fromRGB(217, 66, 98),
		digestionPrinciple = "Pop bleed/spore DoT stacks, sustain with lifesteal, and support allied crews.",
		pathways = { "crimson_lunar", "verdant_matron", "thorn_penitent", "abyssal_maw" },
	},
	{
		family = "Cataclysm",
		alcoveIndex = 5,
		mentorName = "Cantor Storm-Crown",
		title = "CATACLYSM ORDER MENTOR",
		accentHex = "#4EA8DE",
		accentColor = Color3.fromRGB(78, 168, 222),
		digestionPrinciple = "Weave aerial Geppo combos, sea-weather duels, and elemental burst finishers.",
		pathways = { "tempest_sovereign", "solar_herald", "calamity_witch", "ash_nomad", "star_magistrate" },
	},
	{
		family = "Psionic",
		alcoveIndex = 6,
		mentorName = "Archivist Brass-Quill",
		title = "PSIONIC & CONTRACT MENTOR",
		accentHex = "#C8B872",
		accentColor = Color3.fromRGB(200, 184, 114),
		digestionPrinciple = "Weave all 4 Hotbar slots ([1]->[2]->[3]->[4]) and detonate weakpoint seals.",
		pathways = { "mind_architect", "ivory_scholar", "arcane_hermit", "soul_broker", "gilded_miser", "waking_dreamer" },
	},
} :: { CouncilMentorDef }

function PathwaySanctumConfig.getFamilyForPathway(pathwayId: string?): string
	if not pathwayId then
		return "Trickster"
	end
	return PathwaySanctumConfig.PATHWAY_TO_FAMILY[pathwayId] or "Trickster"
end

function PathwaySanctumConfig.getMentorByFamily(family: string?): CouncilMentorDef
	for _, m in ipairs(PathwaySanctumConfig.COUNCIL_MENTORS) do
		if m.family == family then
			return m
		end
	end
	return PathwaySanctumConfig.COUNCIL_MENTORS[2]
end

function PathwaySanctumConfig.getMentorForPathway(pathwayId: string?): CouncilMentorDef
	return PathwaySanctumConfig.getMentorByFamily(PathwaySanctumConfig.getFamilyForPathway(pathwayId))
end

return PathwaySanctumConfig
