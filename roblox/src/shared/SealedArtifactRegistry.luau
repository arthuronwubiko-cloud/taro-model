--!strict
-- 12 First-Sea Sealed Artifacts (6 Tarots Vendor Relics + 6 Phenomenon Drop Relics)
-- Every artifact grants a tangible passive buff paired with a clear, counterplayable drawback.
-- Leaf module: zero internal requires.

export type ArtifactModifiers = {
	dmgDelta: number,
	pvpDmgDelta: number,
	hpMultDelta: number,
	speedDelta: number,
	energyCostMult: number,
	selfHpCostPct: number,
	drDelta: number,
	regenMultDelta: number,
	postureTakenMult: number,
	veritsBonusPct: number,
	suppressionPotencyMult: number,
	suppressionResistMult: number,
	cdMult: number,
}

export type SealedArtifactDef = {
	id: string,
	name: string,
	sourceType: "Vendor" | "Phenomenon",
	tarotPrice: number,
	phenomenonId: string?,
	sourceLabel: string,
	buffDesc: string,
	drawbackDesc: string,
	accentColor: Color3,
	mods: ArtifactModifiers,
}

local SealedArtifactRegistry = {}

local ZERO_MODS: ArtifactModifiers = {
	dmgDelta = 0,
	pvpDmgDelta = 0,
	hpMultDelta = 0,
	speedDelta = 0,
	energyCostMult = 1.0,
	selfHpCostPct = 0,
	drDelta = 0,
	regenMultDelta = 0,
	postureTakenMult = 1.0,
	veritsBonusPct = 0,
	suppressionPotencyMult = 1.0,
	suppressionResistMult = 1.0,
	cdMult = 1.0,
}

local function mods(patch: { [string]: number }): ArtifactModifiers
	local m = table.clone(ZERO_MODS) :: any
	for k, v in pairs(patch) do
		m[k] = v
	end
	return m :: ArtifactModifiers
end

local LIST: { SealedArtifactDef } = {
	-- === 6 VENDOR TAROTS RELICS (#0 Sanctuary Curator) ===
	{
		id = "art_brass_monocle",
		name = "Brass Monocle of Tingen",
		sourceType = "Vendor",
		tarotPrice = 120,
		phenomenonId = nil,
		sourceLabel = "#0 Relic Vendor (120 Tarots)",
		buffDesc = "+8% Quest Verits (V|) & +6% Weapon/Skill Damage.",
		drawbackDesc = "-6% Max HP (fragile scholar's focus).",
		accentColor = Color3.fromRGB(204, 174, 88),
		mods = mods({ veritsBonusPct = 0.08, dmgDelta = 0.06, hpMultDelta = -0.06 }),
	},
	{
		id = "art_bloodstained_quill",
		name = "Bloodstained Quill",
		sourceType = "Vendor",
		tarotPrice = 150,
		phenomenonId = nil,
		sourceLabel = "#0 Relic Vendor (150 Tarots)",
		buffDesc = "+12% Skill Damage across Slots 1-4.",
		drawbackDesc = "Each Skill drains 2% current HP (clamped >= 1 HP).",
		accentColor = Color3.fromRGB(184, 58, 72),
		mods = mods({ dmgDelta = 0.12, selfHpCostPct = 0.02 }),
	},
	{
		id = "art_iron_censor",
		name = "Iron Censor of Dusk",
		sourceType = "Vendor",
		tarotPrice = 140,
		phenomenonId = nil,
		sourceLabel = "#0 Relic Vendor (140 Tarots)",
		buffDesc = "+10% Damage Reduction & +25% Presence Suppression resist.",
		drawbackDesc = "-8% Walk/Sprint Speed.",
		accentColor = Color3.fromRGB(132, 146, 162),
		mods = mods({ drDelta = 0.10, suppressionResistMult = 0.75, speedDelta = -0.08 }),
	},
	{
		id = "art_whispering_pocketwatch",
		name = "Whispering Pocketwatch",
		sourceType = "Vendor",
		tarotPrice = 180,
		phenomenonId = nil,
		sourceLabel = "#0 Relic Vendor (180 Tarots)",
		buffDesc = "-10% Skill Cooldowns.",
		drawbackDesc = "+15% Skill Blue Energy cost.",
		accentColor = Color3.fromRGB(108, 174, 212),
		mods = mods({ cdMult = 0.90, energyCostMult = 1.15 }),
	},
	{
		id = "art_charred_lantern",
		name = "Charred Brass Lantern",
		sourceType = "Vendor",
		tarotPrice = 160,
		phenomenonId = nil,
		sourceLabel = "#0 Relic Vendor (160 Tarots)",
		buffDesc = "+8% Move Speed & +18% HP/Energy Regen.",
		drawbackDesc = "+15% Posture damage taken while blocking.",
		accentColor = Color3.fromRGB(208, 134, 62),
		mods = mods({ speedDelta = 0.08, regenMultDelta = 0.18, postureTakenMult = 1.15 }),
	},
	{
		id = "art_silver_shackle",
		name = "Silver Shackle of Order",
		sourceType = "Vendor",
		tarotPrice = 200,
		phenomenonId = nil,
		sourceLabel = "#0 Relic Vendor (200 Tarots)",
		buffDesc = "+30% Presence Suppression potency against lower Sequences.",
		drawbackDesc = "-8% PvP Damage dealt.",
		accentColor = Color3.fromRGB(158, 132, 198),
		mods = mods({ suppressionPotencyMult = 1.30, pvpDmgDelta = -0.08 }),
	},

	-- === 6 PHENOMENON DROP RELICS (#21–#26) ===
	{
		id = "art_bazaar_ledger",
		name = "Gilded Bazaar Ledger",
		sourceType = "Phenomenon",
		tarotPrice = 0,
		phenomenonId = "floating_bazaar",
		sourceLabel = "#21 Floating Black-Market Bazaar (Days 0,5,10,15)",
		buffDesc = "+15% Quest Verits (V|) & +5% all Damage.",
		drawbackDesc = "+12% Posture damage taken while blocking.",
		accentColor = Color3.fromRGB(212, 178, 72),
		mods = mods({ veritsBonusPct = 0.15, dmgDelta = 0.05, postureTakenMult = 1.12 }),
	},
	{
		id = "art_calderon_bell",
		name = "Calderon Brass Bell",
		sourceType = "Phenomenon",
		tarotPrice = 0,
		phenomenonId = "calderon_graveyard",
		sourceLabel = "#22 Calderon's Drifting Graveyard (Day 2)",
		buffDesc = "+10% Damage & +40% Presence Suppression resist.",
		drawbackDesc = "-15% HP/Energy Regen.",
		accentColor = Color3.fromRGB(142, 112, 186),
		mods = mods({ dmgDelta = 0.10, suppressionResistMult = 0.60, regenMultDelta = -0.15 }),
	},
	{
		id = "art_salt_prism",
		name = "Boiling Salt Prism",
		sourceType = "Phenomenon",
		tarotPrice = 0,
		phenomenonId = "boiling_salt_flats",
		sourceLabel = "#23 Boiling Salt-Flats Vault",
		buffDesc = "+11% All Damage & +6% Move Speed.",
		drawbackDesc = "+12% Skill Blue Energy cost.",
		accentColor = Color3.fromRGB(212, 146, 86),
		mods = mods({ dmgDelta = 0.11, speedDelta = 0.06, energyCostMult = 1.12 }),
	},
	{
		id = "art_leviathan_heart",
		name = "Petrified Leviathan Heart",
		sourceType = "Phenomenon",
		tarotPrice = 0,
		phenomenonId = "leviathan_carcass",
		sourceLabel = "#24 Leviathan Carcass (Day 12)",
		buffDesc = "+12% Max HP & +8% Damage Reduction.",
		drawbackDesc = "-10% Walk/Sprint Speed.",
		accentColor = Color3.fromRGB(72, 152, 178),
		mods = mods({ hpMultDelta = 0.12, drDelta = 0.08, speedDelta = -0.10 }),
	},
	{
		id = "art_aurora_compass",
		name = "Aurora Ribbon Compass",
		sourceType = "Phenomenon",
		tarotPrice = 0,
		phenomenonId = "aurora_ice_ribbon",
		sourceLabel = "#25 Aurora Ice-Ribbon Vault",
		buffDesc = "+10% Move Speed & -8% Skill Cooldowns.",
		drawbackDesc = "-8% Max HP.",
		accentColor = Color3.fromRGB(82, 198, 182),
		mods = mods({ speedDelta = 0.10, cdMult = 0.92, hpMultDelta = -0.08 }),
	},
	{
		id = "art_chronos_pendulum",
		name = "Chronos Escapement Pendulum",
		sourceType = "Phenomenon",
		tarotPrice = 0,
		phenomenonId = "grand_clock_chronos",
		sourceLabel = "#26 Grand Clock of Chronos Vault",
		buffDesc = "-12% Skill Cooldowns & +8% All Damage.",
		drawbackDesc = "Each Skill drains 1.5% current HP (clamped >= 1 HP).",
		accentColor = Color3.fromRGB(206, 188, 118),
		mods = mods({ cdMult = 0.88, dmgDelta = 0.08, selfHpCostPct = 0.015 }),
	},
}

SealedArtifactRegistry.ALL = LIST
SealedArtifactRegistry.BY_ID = {} :: { [string]: SealedArtifactDef }
SealedArtifactRegistry.VENDOR_IDS = {} :: { string }
SealedArtifactRegistry.PHENOMENON_IDS = {} :: { string }
SealedArtifactRegistry.BY_PHENOMENON_ID = {} :: { [string]: SealedArtifactDef }

for _, def in ipairs(LIST) do
	SealedArtifactRegistry.BY_ID[def.id] = def
	if def.sourceType == "Vendor" then
		table.insert(SealedArtifactRegistry.VENDOR_IDS, def.id)
	else
		table.insert(SealedArtifactRegistry.PHENOMENON_IDS, def.id)
		if def.phenomenonId then
			SealedArtifactRegistry.BY_PHENOMENON_ID[def.phenomenonId] = def
		end
	end
end

function SealedArtifactRegistry.get(id: string?): SealedArtifactDef?
	if typeof(id) ~= "string" then return nil end
	return SealedArtifactRegistry.BY_ID[id]
end

function SealedArtifactRegistry.getModifiers(id: string?): ArtifactModifiers
	local def = SealedArtifactRegistry.get(id)
	return if def then def.mods else ZERO_MODS
end

return SealedArtifactRegistry
