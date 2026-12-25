--!strict
-- Cross-Sea Horizon Profile Schema (v2)
-- Supports Sea 1 (First Sea: Lv 1-1,850), Sea 2 (Fog-Shattered Archipelago: Lv 1,850-3,250),
-- and Sea 3 (Astral Rim & Abyssal Crown: Lv 3,250-4,650) with JSON-safe string-keyed maps.

local Workspace = game:GetService("Workspace")

export type GateRequirement = {
	level: number,
	maxSequenceNum: number,
	seq7DigestionPct: number?,
	requiredBossIsland: number?,
}

export type SeaDef = {
	id: number,
	key: string,
	name: string,
	minLevel: number,
	maxLevel: number,
	maxPlayerSequence: number,
	maxPlayerMasteryCap: number,
	placeIdAttr: string,
	unlockedByDefault: boolean,
	gateReq: GateRequirement?,
}

export type EligibilityItem = {
	id: string,
	label: string,
	met: boolean,
	currentText: string,
	requiredText: string,
}

export type HorizonFields = {
	schemaVersion: number,
	currentSeaId: number,
	unlockedSeas: { [string]: boolean },
	raceId: string,
	raceVersion: number,
	activeCombatStyleId: string,
	ownedCombatStyles: { [string]: boolean },
	moveProficiency: { [string]: number },
	weaponTemperLevel: { [string]: number },
	seq7DigestionPct: number,
	defeatedBossIslands: { [string]: boolean },
	transitTicketId: string?,
}

export type UiThemeId = "VictorianTarotGold" | "HighContrastPvP"

local ProfileSchema_v2 = {}

ProfileSchema_v2.SCHEMA_VERSION = 2
ProfileSchema_v2.MAX_ATTRIBUTES = 64
ProfileSchema_v2.MAX_ATTR_STRING_LEN = 50
ProfileSchema_v2.DEFAULT_RACE_ID = "mortal_vanguard"
ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID = "tingen_street_brawling"
ProfileSchema_v2.DEFAULT_UI_THEME = "VictorianTarotGold" :: UiThemeId

function ProfileSchema_v2.sanitizeUiTheme(rawTheme: any): UiThemeId
	if rawTheme == "HighContrastPvP" then
		return "HighContrastPvP"
	end
	return "VictorianTarotGold"
end

ProfileSchema_v2.SEAS = {
	[1] = {
		id = 1,
		key = "sea1",
		name = "Place 1: Unified Horizon (First Sea)",
		minLevel = 1,
		maxLevel = 1850,
		maxPlayerSequence = 7,
		maxPlayerMasteryCap = 180,
		placeIdAttr = "Sea1PlaceId",
		unlockedByDefault = true,
		gateReq = nil,
	} :: SeaDef,
	[2] = {
		id = 2,
		key = "sea2",
		name = "Place 2: The Fog-Shattered Archipelago (Second Sea)",
		minLevel = 1850,
		maxLevel = 3250,
		maxPlayerSequence = 4,
		maxPlayerMasteryCap = 400,
		placeIdAttr = "Sea2PlaceId",
		unlockedByDefault = false,
		gateReq = {
			level = 1850,
			maxSequenceNum = 7,
			seq7DigestionPct = 100,
			requiredBossIsland = 20,
		},
	} :: SeaDef,
	[3] = {
		id = 3,
		key = "sea3",
		name = "Place 3: The Astral Rim & Abyssal Crown (Third Sea)",
		minLevel = 3250,
		maxLevel = 4650,
		maxPlayerSequence = 1,
		maxPlayerMasteryCap = 600,
		placeIdAttr = "Sea3PlaceId",
		unlockedByDefault = false,
		gateReq = {
			level = 3250,
			maxSequenceNum = 4,
		},
	} :: SeaDef,
}

function ProfileSchema_v2.createDefaultHorizonFields(): HorizonFields
	return {
		schemaVersion = ProfileSchema_v2.SCHEMA_VERSION,
		currentSeaId = 1,
		unlockedSeas = { sea1 = true },
		raceId = ProfileSchema_v2.DEFAULT_RACE_ID,
		raceVersion = 1,
		activeCombatStyleId = ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID,
		ownedCombatStyles = { [ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID] = true },
		moveProficiency = {},
		weaponTemperLevel = {},
		seq7DigestionPct = 0,
		defeatedBossIslands = {},
		transitTicketId = nil,
	}
end

function ProfileSchema_v2.sanitizeHorizonFields(raw: any, target: any)
	local defaults = ProfileSchema_v2.createDefaultHorizonFields()
	target.schemaVersion = ProfileSchema_v2.SCHEMA_VERSION

	if typeof(raw) ~= "table" then
		target.currentSeaId = defaults.currentSeaId
		target.unlockedSeas = defaults.unlockedSeas
		target.raceId = target.lineageId or defaults.raceId
		target.lineageId = target.raceId
		target.raceVersion = defaults.raceVersion
		target.activeCombatStyleId = defaults.activeCombatStyleId
		target.ownedCombatStyles = defaults.ownedCombatStyles
		target.moveProficiency = defaults.moveProficiency
		target.weaponTemperLevel = defaults.weaponTemperLevel
		target.seq7DigestionPct = defaults.seq7DigestionPct
		target.defeatedBossIslands = defaults.defeatedBossIslands
		target.transitTicketId = nil
		return
	end

	-- Current Sea ID (1..3)
	local rawSea = tonumber(raw.currentSeaId)
	if rawSea and ProfileSchema_v2.SEAS[math.floor(rawSea)] then
		target.currentSeaId = math.floor(rawSea)
	else
		target.currentSeaId = defaults.currentSeaId
	end

	-- Unlocked Seas (JSON-safe string keys: sea1, sea2, sea3)
	local unlocked: { [string]: boolean } = { sea1 = true }
	if typeof(raw.unlockedSeas) == "table" then
		for k, v in pairs(raw.unlockedSeas) do
			if v == true then
				if k == "sea1" or k == "sea2" or k == "sea3" then
					unlocked[k] = true
				elseif k == 1 or k == "1" then
					unlocked.sea1 = true
				elseif k == 2 or k == "2" then
					unlocked.sea2 = true
				elseif k == 3 or k == "3" then
					unlocked.sea3 = true
				end
			end
		end
	end
	target.unlockedSeas = unlocked

	-- Race ID synchronized with legacy lineageId for zero-loss migration
	local resolvedRace = if typeof(raw.raceId) == "string" and raw.raceId ~= ""
		then raw.raceId
		elseif typeof(target.lineageId) == "string" and target.lineageId ~= "" then target.lineageId
		elseif typeof(raw.lineageId) == "string" and raw.lineageId ~= "" then raw.lineageId
		else defaults.raceId
	target.raceId = resolvedRace
	target.lineageId = resolvedRace

	-- Race Version (1..4; V1 active in Sea 1, V2-V4 Horizon)
	local rawRaceVer = tonumber(raw.raceVersion)
	target.raceVersion = if rawRaceVer then math.clamp(math.floor(rawRaceVer), 1, 4) else defaults.raceVersion

	-- Combat Styles (owned styles & active style)
	local ownedStyles: { [string]: boolean } = { [ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID] = true }
	if typeof(raw.ownedCombatStyles) == "table" then
		for sid, owned in pairs(raw.ownedCombatStyles) do
			if typeof(sid) == "string" and sid ~= "" and owned == true then
				ownedStyles[sid] = true
			end
		end
	end
	target.ownedCombatStyles = ownedStyles

	local rawStyle = raw.activeCombatStyleId
	if typeof(rawStyle) == "string" and ownedStyles[rawStyle] then
		target.activeCombatStyleId = rawStyle
	else
		target.activeCombatStyleId = defaults.activeCombatStyleId
	end

	-- Move Proficiency (0..100 per move key)
	local moveProf: { [string]: number } = {}
	if typeof(raw.moveProficiency) == "table" then
		for mk, mv in pairs(raw.moveProficiency) do
			if typeof(mk) == "string" and typeof(mv) == "number" and mv == mv then
				moveProf[mk] = math.clamp(mv, 0, 100)
			end
		end
	end
	target.moveProficiency = moveProf

	-- Weapon Star-Temper Level (0..5 per weaponId)
	local temper: { [string]: number } = {}
	if typeof(raw.weaponTemperLevel) == "table" then
		for wid, lv in pairs(raw.weaponTemperLevel) do
			if typeof(wid) == "string" and typeof(lv) == "number" and lv == lv then
				temper[wid] = math.clamp(math.floor(lv), 0, 5)
			end
		end
	end
	target.weaponTemperLevel = temper

	-- Sequence 7 Acting Digestion Progress (0..100%)
	local rawDig = tonumber(raw.seq7DigestionPct)
	target.seq7DigestionPct = if rawDig and rawDig == rawDig then math.clamp(rawDig, 0, 100) else 0

	-- Defeated Boss Islands (JSON-safe string keys "1".."20")
	local bosses: { [string]: boolean } = {}
	if typeof(raw.defeatedBossIslands) == "table" then
		for bid, slain in pairs(raw.defeatedBossIslands) do
			if slain == true then
				local key = tostring(bid)
				local idx = tonumber(key)
				if idx and idx >= 1 and idx <= 20 then
					bosses[tostring(math.floor(idx))] = true
				end
			end
		end
	end
	target.defeatedBossIslands = bosses

	-- Optional ephemeral transit ticket ID (bounded length)
	if typeof(raw.transitTicketId) == "string" and raw.transitTicketId ~= "" then
		target.transitTicketId = ProfileSchema_v2.sanitizeAttributeString(raw.transitTicketId)
	else
		target.transitTicketId = nil
	end
end

function ProfileSchema_v2.getSea(seaId: number): SeaDef
	local idx = math.floor(tonumber(seaId) or 1)
	return ProfileSchema_v2.SEAS[idx] or ProfileSchema_v2.SEAS[1]
end

function ProfileSchema_v2.getPlaceId(seaId: number): number
	local sea = ProfileSchema_v2.getSea(seaId)
	local ok, val = pcall(function()
		return Workspace:GetAttribute(sea.placeIdAttr)
	end)
	if ok and typeof(val) == "number" and val == val and val > 0 then
		return math.floor(val)
	end
	return 0
end

function ProfileSchema_v2.sanitizeAttributeString(val: string?): string
	if typeof(val) ~= "string" then
		return ""
	end
	if #val > ProfileSchema_v2.MAX_ATTR_STRING_LEN then
		return string.sub(val, 1, ProfileSchema_v2.MAX_ATTR_STRING_LEN)
	end
	return val
end

function ProfileSchema_v2.checkSea2Eligibility(profile: any): (boolean, { EligibilityItem })
	local p = if typeof(profile) == "table" then profile else {}
	local req = ProfileSchema_v2.SEAS[2].gateReq :: GateRequirement

	local level = tonumber(p.level) or 1
	local levelMet = level >= req.level

	local seq = tonumber(p.pathwaySequence)
	local seqMet = (seq ~= nil and seq <= req.maxSequenceNum)

	local digReq = req.seq7DigestionPct or 100
	local dig = tonumber(p.seq7DigestionPct) or 0
	local digMet = dig >= digReq

	local bossKey = tostring(req.requiredBossIsland or 20)
	local bosses = p.defeatedBossIslands
	local bossMet = (typeof(bosses) == "table" and bosses[bossKey] == true)

	local checklist: { EligibilityItem } = {
		{
			id = "level",
			label = "Character Level",
			met = levelMet,
			currentText = string.format("Lv %d", math.floor(level)),
			requiredText = string.format("Lv %d", req.level),
		},
		{
			id = "pathway_seq",
			label = "Pathway Sequence",
			met = seqMet,
			currentText = if seq then string.format("Seq %d", math.floor(seq)) else "Mortal (None)",
			requiredText = string.format("Seq %d or higher", req.maxSequenceNum),
		},
		{
			id = "seq7_digestion",
			label = "Seq-7 Acting Digestion",
			met = digMet,
			currentText = string.format("%d%%", math.floor(dig + 0.5)),
			requiredText = string.format("%d%%", digReq),
		},
		{
			id = "boss_20",
			label = "Island #20 Sefirah Boss",
			met = bossMet,
			currentText = if bossMet then "Defeated" else "Not Defeated",
			requiredText = "Defeat Island #20 Boss",
		},
	}

	return (levelMet and seqMet and digMet and bossMet), checklist
end

return ProfileSchema_v2
