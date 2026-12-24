--!strict
-- 31 Arcane Pathways & Sequence 10 -> Sequence 0 Ascension Data
-- Adapted natively for Roblox from Legends of the Taros: The Day Has Come

export type PathwayPalette = {
	primary: Color3,
	accent: Color3,
	emissive: Color3,
}

export type PathwayInfo = {
	name: string,
	palette: PathwayPalette,
	boltName: string,
	distortionName: string,
	domainName: string,
	passiveDesc: string,
}

local Pathways = {}

Pathways.ORDER = {
	"Unawakened Mortal",
	"Seer of Fog", "Chronos Weaver", "Rift Walker", "Mind Architect", "Solar Herald", "Tempest Sovereign",
	"Ivory Scholar", "Penitent Shade", "Nocturne Veil", "Pale Ferryman", "Dusk Colossus",
	"Calamity Witch", "War Marshal", "Arcane Hermit", "Forge Savant", "Fate Spinner",
	"Verdant Matron", "Crimson Lunar", "Abyssal Maw", "Bound Wraith", "Shadow Sovereign", "Law Arbiter",
	"Mirage Dancer", "Gilded Miser", "Iron Orator", "Ash Nomad", "Waking Dreamer", "Soul Broker",
	"Thorn Penitent", "Star Magistrate",
}

local PALETTES: { [string]: PathwayPalette } = {
	["Unawakened Mortal"] = { primary = Color3.new(0.16, 0.19, 0.26), accent = Color3.new(0.78, 0.61, 0.24), emissive = Color3.new(0.78, 0.61, 0.24) },
	["Seer of Fog"]       = { primary = Color3.new(0.15, 0.12, 0.25), accent = Color3.new(0.78, 0.61, 0.24), emissive = Color3.new(0.62, 0.40, 0.98) },
	["Chronos Weaver"]    = { primary = Color3.new(0.11, 0.18, 0.25), accent = Color3.new(0.88, 0.76, 0.42), emissive = Color3.new(0.39, 0.82, 1.00) },
	["Rift Walker"]       = { primary = Color3.new(0.11, 0.14, 0.24), accent = Color3.new(0.45, 0.94, 0.87), emissive = Color3.new(0.55, 0.36, 0.96) },
	["Mind Architect"]    = { primary = Color3.new(0.18, 0.15, 0.28), accent = Color3.new(0.85, 0.71, 0.31), emissive = Color3.new(0.89, 0.72, 0.14) },
	["Solar Herald"]      = { primary = Color3.new(0.26, 0.18, 0.10), accent = Color3.new(0.96, 0.76, 0.29), emissive = Color3.new(1.00, 0.82, 0.40) },
	["Tempest Sovereign"] = { primary = Color3.new(0.09, 0.16, 0.27), accent = Color3.new(0.49, 0.83, 0.99), emissive = Color3.new(0.22, 0.74, 0.97) },
	["Ivory Scholar"]     = { primary = Color3.new(0.26, 0.24, 0.22), accent = Color3.new(0.92, 0.88, 0.80), emissive = Color3.new(0.96, 0.90, 0.77) },
	["Penitent Shade"]    = { primary = Color3.new(0.13, 0.12, 0.18), accent = Color3.new(0.58, 0.64, 0.72), emissive = Color3.new(0.65, 0.55, 0.98) },
	["Nocturne Veil"]     = { primary = Color3.new(0.12, 0.10, 0.17), accent = Color3.new(0.55, 0.36, 0.96), emissive = Color3.new(0.75, 0.52, 0.99) },
	["Pale Ferryman"]     = { primary = Color3.new(0.12, 0.18, 0.20), accent = Color3.new(0.60, 0.96, 0.89), emissive = Color3.new(0.37, 0.92, 0.83) },
	["Dusk Colossus"]     = { primary = Color3.new(0.24, 0.14, 0.13), accent = Color3.new(0.85, 0.47, 0.08), emissive = Color3.new(0.96, 0.62, 0.09) },
	["Calamity Witch"]    = { primary = Color3.new(0.21, 0.11, 0.18), accent = Color3.new(0.96, 0.25, 0.37), emissive = Color3.new(0.98, 0.44, 0.52) },
	["War Marshal"]       = { primary = Color3.new(0.25, 0.11, 0.13), accent = Color3.new(0.78, 0.61, 0.24), emissive = Color3.new(0.94, 0.27, 0.27) },
	["Arcane Hermit"]     = { primary = Color3.new(0.13, 0.14, 0.25), accent = Color3.new(0.77, 0.71, 0.99), emissive = Color3.new(0.51, 0.55, 0.97) },
	["Forge Savant"]      = { primary = Color3.new(0.20, 0.15, 0.12), accent = Color3.new(0.98, 0.45, 0.09), emissive = Color3.new(0.98, 0.57, 0.24) },
	["Fate Spinner"]      = { primary = Color3.new(0.15, 0.13, 0.22), accent = Color3.new(0.92, 0.70, 0.08), emissive = Color3.new(0.75, 0.52, 0.99) },
	["Verdant Matron"]    = { primary = Color3.new(0.10, 0.20, 0.15), accent = Color3.new(0.78, 0.61, 0.24), emissive = Color3.new(0.29, 0.87, 0.50) },
	["Crimson Lunar"]     = { primary = Color3.new(0.26, 0.09, 0.13), accent = Color3.new(0.96, 0.25, 0.37), emissive = Color3.new(0.88, 0.11, 0.28) },
	["Abyssal Maw"]       = { primary = Color3.new(0.20, 0.10, 0.10), accent = Color3.new(0.86, 0.15, 0.15), emissive = Color3.new(0.98, 0.45, 0.09) },
	["Bound Wraith"]      = { primary = Color3.new(0.12, 0.16, 0.21), accent = Color3.new(0.40, 0.91, 0.98), emissive = Color3.new(0.13, 0.83, 0.93) },
	["Shadow Sovereign"]  = { primary = Color3.new(0.11, 0.11, 0.15), accent = Color3.new(0.62, 0.40, 0.98), emissive = Color3.new(0.49, 0.23, 0.93) },
	["Law Arbiter"]       = { primary = Color3.new(0.18, 0.15, 0.12), accent = Color3.new(0.92, 0.70, 0.08), emissive = Color3.new(0.98, 0.80, 0.08) },
	["Mirage Dancer"]     = { primary = Color3.new(0.19, 0.12, 0.24), accent = Color3.new(0.96, 0.45, 0.71), emissive = Color3.new(0.91, 0.47, 0.98) },
	["Gilded Miser"]      = { primary = Color3.new(0.23, 0.18, 0.10), accent = Color3.new(0.98, 0.75, 0.14), emissive = Color3.new(0.99, 0.88, 0.28) },
	["Iron Orator"]       = { primary = Color3.new(0.17, 0.19, 0.23), accent = Color3.new(0.58, 0.64, 0.72), emissive = Color3.new(0.89, 0.91, 0.94) },
	["Ash Nomad"]         = { primary = Color3.new(0.20, 0.14, 0.12), accent = Color3.new(0.92, 0.35, 0.05), emissive = Color3.new(0.99, 0.73, 0.45) },
	["Waking Dreamer"]    = { primary = Color3.new(0.15, 0.13, 0.25), accent = Color3.new(0.65, 0.71, 0.99), emissive = Color3.new(0.78, 0.82, 0.99) },
	["Soul Broker"]       = { primary = Color3.new(0.12, 0.18, 0.16), accent = Color3.new(0.20, 0.83, 0.60), emissive = Color3.new(0.43, 0.91, 0.72) },
	["Thorn Penitent"]    = { primary = Color3.new(0.15, 0.18, 0.12), accent = Color3.new(0.52, 0.80, 0.09), emissive = Color3.new(0.64, 0.90, 0.21) },
	["Star Magistrate"]   = { primary = Color3.new(0.11, 0.14, 0.24), accent = Color3.new(0.99, 0.90, 0.54), emissive = Color3.new(0.58, 0.77, 0.99) },
}

Pathways.PALETTES = PALETTES

-- XP required to break through from Sequence N to Sequence N-1 (10 -> 9 ... 1 -> 0)
Pathways.SEQUENCE_BREAKTHROUGH_XP = {
	[10] = 60,
	[9]  = 120,
	[8]  = 220,
	[7]  = 360,
	[6]  = 540,
	[5]  = 780,
	[4]  = 1100,
	[3]  = 1500,
	[2]  = 2100,
	[1]  = 3000,
}

Pathways.SEQUENCE_TIERS = {
	[10] = "Mortal Initiate",
	[9]  = "Seq 9 · Awakened",
	[8]  = "Seq 8 · Adept",
	[7]  = "Seq 7 · Ascendant",
	[6]  = "Seq 6 · Conduit",
	[5]  = "Seq 5 · Gatekeeper",
	[4]  = "Seq 4 · Demigod",
	[3]  = "Seq 3 · Saint",
	[2]  = "Seq 2 · Angel",
	[1]  = "Seq 1 · Archon",
	[0]  = "Seq 0 · True Sovereign",
}

function Pathways.isValid(pathwayName: string): boolean
	return PALETTES[pathwayName] ~= nil
end

function Pathways.getPalette(pathwayName: string): PathwayPalette
	return PALETTES[pathwayName] or PALETTES["Unawakened Mortal"]
end

function Pathways.getBreakthroughXp(sequenceRank: number): number
	return Pathways.SEQUENCE_BREAKTHROUGH_XP[sequenceRank] or 0
end

-- Damage & Spirituality scaling per sequence rank (Sequence 10 = 1.0x, Sequence 0 = 2.0x)
function Pathways.getSequencePowerMultiplier(sequenceRank: number): number
	local clamped = math.clamp(sequenceRank, 0, 10)
	return 1.0 + (10 - clamped) * 0.10
end

Pathways.SEQUENCE_MILESTONES = {
	[9] = { role = "Awakened",    unlock = "Unlocks [Z] Pathway Bolt & +10% Power" },
	[8] = { role = "Adept",       unlock = "Reinforced Spirit Pool (+20% Power, +12 HP)" },
	[7] = { role = "Ascendant",   unlock = "Unlocks [X] Pathway Distortion AoE (+30% Power)" },
	[6] = { role = "Conduit",     unlock = "Deepened Resonance (+40% Power, +32 Spirit)" },
	[5] = { role = "Gatekeeper",  unlock = "Unlocks [C] Pathway Domain Burst (+50% Power)" },
	[4] = { role = "Demigod",     unlock = "Half-Mythical Form (+60% Power, +36 HP)" },
	[3] = { role = "Saint",       unlock = "Astral Sovereignty (+70% Power, +56 Spirit)" },
	[2] = { role = "Angel",       unlock = "Celestial Authority (+80% Power, +48 HP)" },
	[1] = { role = "Archon",      unlock = "Near-Deity Ascendancy (+90% Power)" },
	[0] = { role = "Sovereign",   unlock = "True Sequence 0 Sovereign (+100% Power)" },
}

function Pathways.getInfo(pathwayName: string): PathwayInfo
	local name = if Pathways.isValid(pathwayName) then pathwayName else "Unawakened Mortal"
	local palette = Pathways.getPalette(name)
	return {
		name = name,
		palette = palette,
		boltName = name == "Unawakened Mortal" and "Spirit Bolt" or (name .. " Bolt"),
		distortionName = name == "Unawakened Mortal" and "Arcane Pulse" or (name .. " Distortion"),
		domainName = name == "Unawakened Mortal" and "Astral Burst" or (name .. " Domain"),
		passiveDesc = "+10% Arcane & Melee power per Sequence ascended (Seq 9 -> Seq 0).",
	}
end

return Pathways
