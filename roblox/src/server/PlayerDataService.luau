--!strict
-- Unified First Sea DataStore Persistence (TarosFirstSea_v2)
-- Persists: Verits (V|), Tarots (auto-migrating/purging any legacy Carrots key), Aura,
-- 10 Stats (9 pts/level), Strict 1-Fruit & 1-Pathway, Persistent Home Island Anchor (#1 default),
-- Mastery Archive, 105 Titles, Promo Codes, and Mobile UI Scale / Fast Mode.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AllyService = require(script.Parent:WaitForChild("AllyService"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local ZoanRigBuilder = require(script.Parent:WaitForChild("ZoanRigBuilder"))

export type ActiveQuest = {
	islandIndex: number,
	kind: "Mob" | "Boss",
	targetName: string,
	required: number,
	progress: number,
}

export type PlayerProfile = {
	level: number,
	xp: number,
	verits: number,
	tarots: number,
	aura: number,
	statPoints: number,
	stats: StatConfig.StatAllocation,
	-- Strict 1-Fruit & 1-Pathway Exclusivity
	activeDevilFruitId: string?,
	ownedPermFruits: { [string]: boolean },
	fruitStorageBag: { [string]: number },
	activePathwayId: string?,
	pathwaySequence: number?,
	demigodUnlocked: boolean,
	masteryArchive: { [string]: number },
	-- Weapons & Single 100 V| Grapple
	ownedWeapons: { [string]: boolean },
	equippedWeapon: string,
	ownedGrapple: boolean,
	-- Persistent Home Anchor (#1 Tethered Docks of Tingen default — NEVER #0!)
	homeIslandId: string,
	-- Haki & Mobility Unlocks
	busoHakiStage: number, -- 0..5
	busoHakiHits: number,
	observationUnlocked: boolean,
	airJumpUnlocked: boolean,
	flashStepUnlocked: boolean,
	-- 105 Titles & Promo Codes
	unlockedTitles: { [string]: boolean },
	equippedTitleId: string?,
	titlePlainWhite: boolean,
	redeemedCodes: { [string]: boolean },
	wildFruitsClaimed: number,
	parriesLanded: number,
	-- Accessories, Passives, Lineages, Aura Colors & Daily Streak
	equippedAccessoryId: string?,
	activeAuraColorId: string,
	lineageId: string,
	activePassiveId: string?,
	dailyStreak: number,
	lastDailyClaimDay: number,
	-- Active Quest & Client UX Settings
	activeQuest: ActiveQuest?,
	mobileUiScale: number,
	fastMode: boolean,
}

export type RuntimeSession = {
	profile: PlayerProfile,
	energy: number, -- Single Merged Blue Energy Pool (Stamina + Spirituality)
	maxEnergy: number,
	activeHotbarSlot: number, -- 1..4 ONLY
	busoActive: boolean,
	instinctActive: boolean,
	instinctDodges: number,
	sprinting: boolean,
	zoanTransformed: boolean,
	comboStep: number,
	lastSwingTime: number,
	parryUntil: number,
	parryCooldownUntil: number,
	iframeUntil: number,
	dodgeCooldownUntil: number,
	stunUntil: number,
	bufferedCounterKey: string?,
	combatTagUntil: number,
	permFruitSwapCooldownUntil: number,
	channelLockUntil: number,
	skillCooldowns: { [string]: number },
	dirty: boolean,
	loadFailed: boolean,
	sessionLockId: string,
}

local DATASTORE_NAME = "TarosFirstSea_v2"
local SERVER_LOCK_ID = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local LOCK_STALE_SEC = 600 -- 10m stale lock recovery if a server crashes hard
local dataStore: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = result
	else
		warn("[Taros] DataStore unavailable (unpublished Studio place?) — running in-memory session fallback.")
	end
end

local PlayerDataService = {}
local sessions: { [Player]: RuntimeSession } = {}

local function createDefaultProfile(): PlayerProfile
	return {
		level = 1,
		xp = 0,
		verits = 250, -- Enough to grab Tingen Harbor Grapple (100 V|) after testing
		tarots = 0,
		aura = 0,
		statPoints = StatConfig.POINTS_PER_LEVEL, -- Start with 9 Stat Points immediately!
		stats = StatConfig.createDefaultAllocation(),
		activeDevilFruitId = nil,
		ownedPermFruits = {},
		fruitStorageBag = {},
		activePathwayId = nil,
		pathwaySequence = nil,
		demigodUnlocked = false,
		masteryArchive = { ["weapon:iron_shortsword"] = 1, ["melee:combat"] = 1 },
		ownedWeapons = { iron_shortsword = true },
		equippedWeapon = "iron_shortsword",
		ownedGrapple = false,
		homeIslandId = "tingen_docks", -- Island #1 Tethered Docks of Tingen
		busoHakiStage = 1,
		busoHakiHits = 0,
		observationUnlocked = false,
		airJumpUnlocked = true,
		flashStepUnlocked = true,
		unlockedTitles = {},
		equippedTitleId = nil,
		titlePlainWhite = false,
		redeemedCodes = {},
		wildFruitsClaimed = 0,
		parriesLanded = 0,
		equippedAccessoryId = nil,
		activeAuraColorId = "obsidian",
		lineageId = "mortal_vanguard",
		activePassiveId = nil,
		dailyStreak = 0,
		lastDailyClaimDay = 0,
		activeQuest = nil,
		mobileUiScale = 1.0,
		fastMode = false,
	}
end

local function sanitizeProfile(raw: any): PlayerProfile
	local def = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return def
	end
	def.level = if typeof(raw.level) == "number" then math.clamp(math.floor(raw.level), 1, StatConfig.MAX_LEVEL) else def.level
	def.xp = if typeof(raw.xp) == "number" then math.max(0, math.floor(raw.xp)) else def.xp
	def.verits = if typeof(raw.verits) == "number" then math.max(0, math.floor(raw.verits)) else def.verits
	-- Migrate/purge any legacy Carrots key cleanly into Tarots
	local rawTarots = if typeof(raw.tarots) == "number" then raw.tarots elseif typeof(raw.carrots) == "number" then raw.carrots else def.tarots
	def.tarots = math.max(0, math.floor(rawTarots))
	def.aura = if typeof(raw.aura) == "number" then math.max(0, math.floor(raw.aura)) else def.aura
	def.statPoints = if typeof(raw.statPoints) == "number" then math.max(0, math.floor(raw.statPoints)) else def.statPoints

	if typeof(raw.stats) == "table" then
		for _, k in ipairs(StatConfig.ORDER) do
			local v = raw.stats[k]
			if typeof(v) == "number" then
				(def.stats :: any)[k] = math.clamp(math.floor(v), 1, StatConfig.STAT_CAP)
			end
		end
	end

	if typeof(raw.activeDevilFruitId) == "string" and DevilFruitRegistry.get(raw.activeDevilFruitId) then
		def.activeDevilFruitId = raw.activeDevilFruitId
	end
	if typeof(raw.ownedPermFruits) == "table" then
		for fid, owned in pairs(raw.ownedPermFruits) do
			if owned == true and DevilFruitRegistry.get(fid) then
				def.ownedPermFruits[fid] = true
			end
		end
	end
	if typeof(raw.fruitStorageBag) == "table" then
		for fid, cnt in pairs(raw.fruitStorageBag) do
			if typeof(cnt) == "number" and cnt > 0 and DevilFruitRegistry.get(fid) then
				def.fruitStorageBag[fid] = math.floor(cnt)
			end
		end
	end
	if typeof(raw.activePathwayId) == "string" and PathwayRegistry.get(raw.activePathwayId) then
		def.activePathwayId = raw.activePathwayId
		def.demigodUnlocked = raw.demigodUnlocked == true
		local m = if typeof(raw.masteryArchive) == "table" then tonumber(raw.masteryArchive["pathway:" .. raw.activePathwayId]) or 1 else 1
		def.pathwaySequence = PathwayRegistry.getSequenceFromMastery(m, def.demigodUnlocked)
	end
	if typeof(raw.masteryArchive) == "table" then
		for k, v in pairs(raw.masteryArchive) do
			if typeof(k) == "string" and typeof(v) == "number" and v >= 1 then
				def.masteryArchive[k] = math.floor(v)
			end
		end
	end
	if typeof(raw.ownedWeapons) == "table" then
		for wid, owned in pairs(raw.ownedWeapons) do
			if owned == true and WeaponsCatalog.WEAPONS[wid] then
				def.ownedWeapons[wid] = true
			end
		end
	end
	if typeof(raw.equippedWeapon) == "string" and (def.ownedWeapons[raw.equippedWeapon] or (raw.equippedWeapon == TingenHarborGrapple.id and raw.ownedGrapple == true)) then
		def.equippedWeapon = raw.equippedWeapon
	end
	def.ownedGrapple = raw.ownedGrapple == true
	if typeof(raw.homeIslandId) == "string" and Islands.getById(raw.homeIslandId) then
		def.homeIslandId = raw.homeIslandId
	end
	def.busoHakiStage = if typeof(raw.busoHakiStage) == "number" then math.clamp(math.floor(raw.busoHakiStage), 0, 5) else def.busoHakiStage
	def.busoHakiHits = if typeof(raw.busoHakiHits) == "number" then math.max(0, math.floor(raw.busoHakiHits)) else 0
	def.observationUnlocked = raw.observationUnlocked == true
	if typeof(raw.unlockedTitles) == "table" then
		for tid, v in pairs(raw.unlockedTitles) do
			if v == true then def.unlockedTitles[tid] = true end
		end
	end
	if typeof(raw.equippedTitleId) == "string" and def.unlockedTitles[raw.equippedTitleId] then
		def.equippedTitleId = raw.equippedTitleId
	end
	def.titlePlainWhite = raw.titlePlainWhite == true
	if typeof(raw.redeemedCodes) == "table" then
		for code, v in pairs(raw.redeemedCodes) do
			if v == true then def.redeemedCodes[code] = true end
		end
	end
	def.wildFruitsClaimed = if typeof(raw.wildFruitsClaimed) == "number" then math.floor(raw.wildFruitsClaimed) else 0
	def.parriesLanded = if typeof(raw.parriesLanded) == "number" then math.floor(raw.parriesLanded) else 0
	-- Preserve all 6 Blox-Fruits / King-Legacy progression fields
	if typeof(raw.equippedAccessoryId) == "string" and AccessoriesAndPassives.getAccessory(raw.equippedAccessoryId) then
		def.equippedAccessoryId = raw.equippedAccessoryId
	end
	if typeof(raw.activeAuraColorId) == "string" and AccessoriesAndPassives.AURA_COLORS[raw.activeAuraColorId] then
		def.activeAuraColorId = raw.activeAuraColorId
	end
	if typeof(raw.lineageId) == "string" and AccessoriesAndPassives.LINEAGES[raw.lineageId] then
		def.lineageId = raw.lineageId
	end
	if typeof(raw.activePassiveId) == "string" and AccessoriesAndPassives.getPassive(raw.activePassiveId) then
		def.activePassiveId = raw.activePassiveId
	end
	def.dailyStreak = if typeof(raw.dailyStreak) == "number" then math.clamp(math.floor(raw.dailyStreak), 0, 7) else 0
	def.lastDailyClaimDay = if typeof(raw.lastDailyClaimDay) == "number" then math.max(0, math.floor(raw.lastDailyClaimDay)) else 0
	def.mobileUiScale = if typeof(raw.mobileUiScale) == "number" then math.clamp(raw.mobileUiScale, 0.75, 1.25) else 1.0
	def.fastMode = raw.fastMode == true
	return def
end

function PlayerDataService.getSession(player: Player): RuntimeSession?
	return sessions[player]
end

-- Attach PBR weapon or 100 V| Tingen Harbor Grapple to player's own R15/R6 Roblox avatar hand
local function addWeaponPart(model: Model, handle: BasePart, name: string, size: Vector3, localOffset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?, isWedge: boolean?): BasePart
	local p: BasePart
	if isWedge then
		p = Instance.new("WedgePart")
	else
		local bp = Instance.new("Part")
		if shape then bp.Shape = shape end
		p = bp
	end
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = handle.CFrame * localOffset
	p.Parent = model

	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
	return p
end

function PlayerDataService.attachSlot3Model(player: Player)
	local session = sessions[player]
	local char = player.Character
	if not session or not char then return end

	local old = char:FindFirstChild("TarosEquippedWeapon")
	if old then old:Destroy() end

	if session.activeHotbarSlot ~= 3 then
		return
	end

	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then return end

	local model = Instance.new("Model")
	model.Name = "TarosEquippedWeapon"

	local isHakiCoated = session.busoActive and session.profile.busoHakiStage >= 1
	local isGrapple = (session.profile.equippedWeapon == TingenHarborGrapple.id and session.profile.ownedGrapple)

	-- CRITICAL: Position & orient handle in the player's hand FIRST before welding any sub-parts!
	local handOffset = if hand.Name == "RightHand"
		then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
		else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = hand.CFrame * handOffset

	if isGrapple then
		-- Sculpted Victorian Tingen Harbor Grapple (Gunmetal forearm housing + brass spool + 3-prong claw)
		handle.Size = Vector3.new(0.55, 0.50, 1.25)
		handle.Color = if isHakiCoated then Color3.fromRGB(22, 18, 32) else TingenHarborGrapple.gauntletColor
		handle.Material = Enum.Material.Metal
		handle.Parent = model

		local spool = addWeaponPart(model, handle, "BrassSpool", Vector3.new(0.45, 0.68, 0.68), CFrame.new(0, 0.25, 0.1), TingenHarborGrapple.spoolAccentColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		spool.Reflectance = 0.2
		addWeaponPart(model, handle, "Barrel", Vector3.new(0.32, 0.32, 0.85), CFrame.new(0, 0.05, -0.95), Color3.fromRGB(48, 52, 62), Enum.Material.Metal)
		for _, ang in ipairs({ 0, 120, 240 }) do
			local prongCF = CFrame.new(0, 0.05, -1.45) * CFrame.Angles(0, 0, math.rad(ang)) * CFrame.new(0, 0.24, -0.25) * CFrame.Angles(math.rad(28), 0, 0)
			addWeaponPart(model, handle, "ClawProng", Vector3.new(0.10, 0.14, 0.55), prongCF, if isHakiCoated then Color3.fromRGB(32, 18, 48) else Color3.fromRGB(205, 214, 228), Enum.Material.Metal, nil, true)
		end
	else
		local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
		local idLower = string.lower(wpn.id)
		local catLower = string.lower(wpn.category or "sword")
		local bladeCol = if isHakiCoated then Color3.fromRGB(24, 18, 36) else wpn.bladeColor
		local bladeMat = if wpn.glowing or isHakiCoated then Enum.Material.Neon else Enum.Material.Metal
		local guardCol = if isHakiCoated then Color3.fromRGB(48, 26, 78) else wpn.accentColor
		local len = math.clamp(wpn.bladeLength or 3.4, 2.4, 5.8)

		handle.Size = Vector3.new(0.22, 0.24, 1.05)
		handle.Color = Color3.fromRGB(72, 46, 30)
		handle.Material = Enum.Material.Fabric
		handle.Parent = model

		-- Metallic Pommel Cap
		addWeaponPart(model, handle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal)

		if string.find(idLower, "gauntlet") or string.find(idLower, "claw") or catLower == "fists" then
			-- Sculpted Armored Gauntlet + 3 Razor Claws
			addWeaponPart(model, handle, "Bracer", Vector3.new(0.72, 0.65, 1.15), CFrame.new(0, 0.05, 0.1), bladeCol, Enum.Material.Metal)
			addWeaponPart(model, handle, "KnuckleGuard", Vector3.new(0.76, 0.26, 0.36), CFrame.new(0, 0.12, -0.52), guardCol, Enum.Material.Metal)
			for _, xOff in ipairs({ -0.22, 0, 0.22 }) do
				addWeaponPart(model, handle, "RazorClaw", Vector3.new(0.08, 0.18, 1.25), CFrame.new(xOff, 0.08, -1.25) * CFrame.Angles(math.rad(-8), 0, 0), bladeCol, bladeMat, nil, true)
			end
		elseif string.find(idLower, "mace") or string.find(idLower, "hammer") then
			-- Sculpted War Mace / Warhammer (Long braced shaft + heavy forged head + spikes)
			addWeaponPart(model, handle, "Shaft", Vector3.new(0.22, 0.22, len * 0.78), CFrame.new(0, 0, -0.45 - len * 0.39), Color3.fromRGB(84, 58, 38), Enum.Material.Wood)
			local headZ = -0.45 - len * 0.78
			addWeaponPart(model, handle, "MaceHead", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0, 0, headZ), bladeCol, bladeMat, Enum.PartType.Ball)
			addWeaponPart(model, handle, "MaceRing", Vector3.new(1.35, 0.28, 1.35), CFrame.new(0, 0, headZ), guardCol, Enum.Material.Metal)
		elseif string.find(idLower, "bisento") or string.find(idLower, "polearm") or string.find(idLower, "spear") or string.find(idLower, "cane") or string.find(idLower, "pipe") then
			-- Sculpted Polearm / Bisento / Soul Cane / Pipe
			addWeaponPart(model, handle, "PoleShaft", Vector3.new(0.20, 0.20, len * 0.95), CFrame.new(0, 0, -0.35 - len * 0.40), guardCol, Enum.Material.Metal)
			local tipZ = -0.35 - len * 0.85
			addWeaponPart(model, handle, "Collar", Vector3.new(0.42, 0.42, 0.35), CFrame.new(0, 0, tipZ + 0.3), guardCol, Enum.Material.Metal)
			if string.find(idLower, "cane") then
				addWeaponPart(model, handle, "SoulOrb", Vector3.new(0.75, 0.75, 0.75), CFrame.new(0, 0, tipZ - 0.35), bladeCol, Enum.Material.Neon, Enum.PartType.Ball)
			else
				addWeaponPart(model, handle, "GlaiveBlade", Vector3.new(0.14, 0.56, 1.65), CFrame.new(0, 0.14, tipZ - 0.75), bladeCol, bladeMat)
				addWeaponPart(model, handle, "GlaiveTip", Vector3.new(0.14, 0.56, 0.65), CFrame.new(0, 0.14, tipZ - 1.90) * CFrame.Angles(0, math.rad(180), 0), bladeCol, bladeMat, nil, true)
			end
		else
			-- Sculpted Sword / Katana / Greatsword (Crossguard + Steel Blade + Edge Trim + Pointed Wedge Tip!)
			local isKatana = string.find(idLower, "katana") ~= nil or string.find(idLower, "wano") ~= nil
			local isGreat = string.find(idLower, "great") ~= nil or len >= 4.4
			local bladeW = if isGreat then 0.16 else 0.10
			local bladeH = if isGreat then 0.58 elseif isKatana then 0.28 else 0.36

			-- Crossguard / Katana Tsuba
			if isKatana then
				addWeaponPart(model, handle, "Tsuba", Vector3.new(0.62, 0.62, 0.14), CFrame.new(0, 0, -0.55), guardCol, Enum.Material.Metal)
			else
				addWeaponPart(model, handle, "Crossguard", Vector3.new(0.28, 1.15, 0.22), CFrame.new(0, 0, -0.55), guardCol, Enum.Material.Metal)
			end

			-- Main Metallic Blade Body
			local mainLen = len * 0.82
			local mainBlade = addWeaponPart(model, handle, "Blade", Vector3.new(bladeW, bladeH, mainLen), CFrame.new(0, 0, -0.64 - mainLen * 0.5), bladeCol, bladeMat)
			mainBlade.Reflectance = if isHakiCoated then 0.05 else 0.28

			-- Razor Edge Highlight Strip
			addWeaponPart(model, handle, "BladeEdge", Vector3.new(bladeW + 0.02, bladeH * 0.26, mainLen * 0.96), CFrame.new(0, -bladeH * 0.38, -0.64 - mainLen * 0.5), if isHakiCoated then Color3.fromRGB(168, 86, 255) else Color3.fromRGB(238, 244, 255), Enum.Material.SmoothPlastic)

			-- Pointed Wedge Tip
			local tipLen = len * 0.22
			local tip = addWeaponPart(model, handle, "BladeTip", Vector3.new(bladeW, bladeH, tipLen), CFrame.new(0, 0, -0.64 - mainLen - tipLen * 0.5) * CFrame.Angles(0, math.rad(180), 0), bladeCol, bladeMat, nil, true)
			tip.Reflectance = if isHakiCoated then 0.05 else 0.28
		end
	end

	local gw = Instance.new("WeldConstraint")
	gw.Part0 = hand
	gw.Part1 = handle
	gw.Parent = handle

	model.Parent = char
end

function PlayerDataService.updateVisuals(player: Player)
	local session = sessions[player]
	local char = player.Character
	if not session or not char then return end

	PlayerDataService.attachSlot3Model(player)

	-- #10 Wearable 3D Boss-Drop Accessory on Head / Neck / Back
	local oldAcc = char:FindFirstChild("TarosEquippedAccessory")
	if oldAcc then oldAcc:Destroy() end
	local accId = (session.profile :: any).equippedAccessoryId
	local accDef = if typeof(accId) == "string" then AccessoriesAndPassives.getAccessory(accId) else nil
	if accDef then
		local attachPart = if accDef.slot == "Head"
			then (char:FindFirstChild("Head") :: BasePart?)
			else ((char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?)
		if attachPart then
			local accPart = Instance.new("Part")
			accPart.Name = "TarosEquippedAccessory"
			accPart.CanCollide = false
			accPart.Massless = true
			accPart.Color = accDef.color
			accPart.Material = if accDef.slot == "Head" then Enum.Material.Metal else Enum.Material.Fabric
			if accDef.slot == "Head" then
				accPart.Size = Vector3.new(1.55, 0.42, 1.55)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.72, 0)
			elseif accDef.slot == "Neck" then
				accPart.Size = Vector3.new(1.75, 0.48, 1.45)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.78, 0)
			else
				accPart.Size = Vector3.new(2.1, 2.7, 0.22)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, -0.35, 0.65) * CFrame.Angles(math.rad(8), 0, 0)
			end
			accPart.Parent = char
			local aw = Instance.new("WeldConstraint")
			aw.Part0 = attachPart
			aw.Part1 = accPart
			aw.Parent = accPart
		end
	end

	-- 6-Stage Busoshoku Armament Haki Highlight (#22 Custom Aura Color + Pathway Blend!)
	local hl = char:FindFirstChild("TarosHakiHighlight") :: Highlight?
	if session.busoActive and session.profile.busoHakiStage >= 1 then
		local customAura = AccessoriesAndPassives.getAuraColor((session.profile :: any).activeAuraColorId)
		local outlineCol = customAura.color
		if customAura.id == "obsidian" and session.profile.activePathwayId then
			local p = PathwayRegistry.get(session.profile.activePathwayId)
			if p and p.hex and p.hex[1] then
				outlineCol = PathwayRegistry.hexToColor3(p.hex[1])
			end
		end
		if not hl then
			hl = Instance.new("Highlight")
			hl.Name = "TarosHakiHighlight"
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = char
		end
		hl.FillColor = if customAura.id == "obsidian" then Color3.fromRGB(18, 16, 26) else customAura.color:Lerp(Color3.fromRGB(18, 16, 26), 0.65)
		hl.OutlineColor = outlineCol
		hl.FillTransparency = math.clamp(0.82 - session.profile.busoHakiStage * 0.10, 0.28, 0.80)
		hl.OutlineTransparency = 0.08
		hl.Enabled = true
	elseif hl then
		hl.Enabled = false
	end

	if session.zoanTransformed and session.profile.activeDevilFruitId then
		ZoanRigBuilder.applyTransformation(char, session.profile.activeDevilFruitId)
	else
		ZoanRigBuilder.clearTransformation(char)
	end

	-- Optional ZoanRigBuilder Buso coating & Pathway aura helpers (Wave 2 impl-combat-vfx-boss)
	local customAura = AccessoriesAndPassives.getAuraColor(session.profile.activeAuraColorId)
	local zrb: any = ZoanRigBuilder
	if type(zrb.applyBusoCoating) == "function" then
		zrb.applyBusoCoating(char, if session.busoActive then session.profile.busoHakiStage else 0, customAura.color)
	end
	if type(zrb.applyPathwayAura) == "function" then
		local pathCol: Color3? = nil
		if session.profile.activePathwayId then
			local pDef = PathwayRegistry.get(session.profile.activePathwayId)
			if pDef and pDef.hex and pDef.hex[1] then
				pathCol = PathwayRegistry.hexToColor3(pDef.hex[1])
			end
		end
		zrb.applyPathwayAura(char, session.profile.activePathwayId, session.profile.pathwaySequence or 9, pathCol)
	end
end

function PlayerDataService.applyDerivedStats(player: Player, healDelta: boolean?)
	local session = sessions[player]
	if not session then return end

	local derived = StatConfig.computeDerived(session.profile.stats)
	session.maxEnergy = derived.maxEnergy
	session.energy = math.min(session.energy, session.maxEnergy)

	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			local prevMax = hum.MaxHealth
			hum.MaxHealth = derived.maxHealth
			if healDelta and derived.maxHealth > prevMax then
				hum.Health = math.min(derived.maxHealth, hum.Health + (derived.maxHealth - prevMax))
			elseif hum.Health > derived.maxHealth then
				hum.Health = derived.maxHealth
			end
			local sprintMult = if session.sprinting then CombatConfig.SPRINT_SPEED_MULT else 1.0
			hum.WalkSpeed = CombatConfig.BASE_WALK_SPEED * derived.dashVelocityMult * sprintMult
		end
	end

	-- Replicate server-authoritative attributes & Roblox leaderstats
	player:SetAttribute("Verits", session.profile.verits)
	player:SetAttribute("Tarots", session.profile.tarots)
	player:SetAttribute("Aura", session.profile.aura)
	StatService.ensureLeaderstats(player, session.profile.level, session.profile.aura, session.profile.verits)
	TitleService.replicateEquippedAttributes(player, {
		unlockedTitles = session.profile.unlockedTitles,
		equippedTitleId = session.profile.equippedTitleId,
		titlePlainWhite = session.profile.titlePlainWhite,
	})
end

function PlayerDataService.syncClient(player: Player)
	local session = sessions[player]
	if not session then return end

	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local hp = if hum then hum.Health else StatConfig.BASE_HEALTH
	local maxHp = if hum then hum.MaxHealth else StatConfig.BASE_HEALTH
	local dualRes = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeDevilFruitId)
	local selfDuoRes = AllyService.hasSelfOnlyDuoResonance(player, session.profile.activePathwayId, function(other: Player): string?
		local s = sessions[other]
		return if s then s.profile.activePathwayId else nil
	end)

	Remotes.getEvent("StateSync"):FireClient(player, {
		profile = session.profile,
		hp = math.floor(hp + 0.5),
		maxHp = math.floor(maxHp + 0.5),
		energy = math.floor(session.energy + 0.5),
		maxEnergy = math.floor(session.maxEnergy + 0.5),
		activeHotbarSlot = session.activeHotbarSlot,
		busoActive = session.busoActive,
		instinctActive = session.instinctActive,
		instinctDodges = session.instinctDodges,
		sprinting = session.sprinting,
		dualTagResonance = dualRes,
		selfDuoResonance = selfDuoRes,
		mobileUiScale = session.profile.mobileUiScale,
		fastMode = session.profile.fastMode,
		xpForNext = StatConfig.getXpForNextLevel(session.profile.level),
	})
end

function PlayerDataService.notify(player: Player, text: string, color: Color3?)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = text,
		color = color or Color3.fromRGB(245, 206, 98),
	})
end

function PlayerDataService.grantCharacterXp(player: Player, xpGain: number, masteryKey: string?, masteryGain: number?)
	local session = sessions[player]
	if not session then return end

	session.profile.xp += math.max(0, math.floor(xpGain))
	local leveledUp = false
	while session.profile.level < StatConfig.MAX_LEVEL and session.profile.xp >= StatConfig.getXpForNextLevel(session.profile.level) do
		session.profile.xp -= StatConfig.getXpForNextLevel(session.profile.level)
		session.profile.level += 1
		session.profile.statPoints += StatConfig.POINTS_PER_LEVEL
		leveledUp = true
	end

	-- Item-Specific Kill Mastery (+50 Mastery = Next Pathway Sequence!)
	if masteryKey and masteryGain and masteryGain > 0 then
		local cur = session.profile.masteryArchive[masteryKey] or 1
		local nextVal = cur + math.floor(masteryGain)
		session.profile.masteryArchive[masteryKey] = nextVal
		if session.profile.activePathwayId and masteryKey == ("pathway:" .. session.profile.activePathwayId) then
			local newSeq = PathwayRegistry.getSequenceFromMastery(nextVal, session.profile.demigodUnlocked)
			if session.profile.pathwaySequence and newSeq < session.profile.pathwaySequence then
				session.profile.pathwaySequence = newSeq
				PlayerDataService.notify(player, string.format("PATHWAY SEQUENCE ASCENDED -> Sequence %d!", newSeq), Color3.fromRGB(102, 232, 248))
				if newSeq == 1 then
					local p = PathwayRegistry.get(session.profile.activePathwayId)
					if p and p.archTitleId then
						TitleService.unlock(player, session.profile :: any, p.archTitleId)
					end
				end
			end
		end
	end

	session.dirty = true
	if leveledUp then
		PlayerDataService.notify(
			player,
			string.format("LEVEL UP! Level %d (+%d Stat Points!)", session.profile.level, StatConfig.POINTS_PER_LEVEL),
			Color3.fromRGB(255, 222, 92)
		)
	end
	TitleService.checkProgressionUnlocks(player, session.profile :: any, session.profile.level, session.profile.aura, session.profile.verits, session.profile.tarots)
	PlayerDataService.applyDerivedStats(player, leveledUp)
	PlayerDataService.syncClient(player)
end

-- Teleport player to their Persistent Home Point Anchor (both fresh join & death respawn!)
local function teleportToHomeAnchor(player: Player, character: Model)
	local session = sessions[player]
	if not session then return end
	local homeIsl = Islands.getById(session.profile.homeIslandId) or Islands.getByIndex(1)
	if homeIsl then
		local spawnPos = Islands.getHomeSpawnPosition(homeIsl)
		pcall(function()
			player:RequestStreamAroundAsync(spawnPos, 4)
		end)
		local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lookTarget = Vector3.new(homeIsl.center.X, spawnPos.Y, homeIsl.center.Z)
		if hrp then
			hrp.Anchored = true
			character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
			hrp.AssemblyLinearVelocity = Vector3.zero
			task.delay(0.55, function()
				if hrp and hrp.Parent then
					hrp.Anchored = false
				end
			end)
		else
			character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
		end
	end
end

function PlayerDataService.loadPlayer(player: Player)
	local loaded: any = nil
	local loadFailed = false
	if dataStore then
		local nowUnix = os.time()
		local ok, data = pcall(function()
			return (dataStore :: DataStore):UpdateAsync("firstsea_" .. tostring(player.UserId), function(old: any)
				if typeof(old) == "table" then
					local lockId = old._sessionLockId
					local lockTime = tonumber(old._sessionLockTime) or 0
					if typeof(lockId) == "string" and lockId ~= "" and lockId ~= SERVER_LOCK_ID and (nowUnix - lockTime) < LOCK_STALE_SEC then
						-- Another live server currently holds the session lock; do not steal/overwrite
						loadFailed = true
						return nil
					end
					old._sessionLockId = SERVER_LOCK_ID
					old._sessionLockTime = nowUnix
					return old
				end
				local fresh: any = createDefaultProfile()
				fresh._sessionLockId = SERVER_LOCK_ID
				fresh._sessionLockTime = nowUnix
				return fresh
			end)
		end)
		if ok then
			loaded = data
		else
			loadFailed = true
			warn("[Taros] DataStore load failed for", player.Name, data, "— write-guard enabled so saved data cannot be overwritten.")
		end
	end

	local profile = sanitizeProfile(loaded)
	local derived = StatConfig.computeDerived(profile.stats)
	local session: RuntimeSession = {
		profile = profile,
		energy = derived.maxEnergy,
		maxEnergy = derived.maxEnergy,
		activeHotbarSlot = 1,
		busoActive = false,
		instinctActive = false,
		instinctDodges = 4,
		sprinting = false,
		zoanTransformed = false,
		comboStep = 0,
		lastSwingTime = 0,
		parryUntil = 0,
		parryCooldownUntil = 0,
		iframeUntil = 0,
		dodgeCooldownUntil = 0,
		stunUntil = 0,
		bufferedCounterKey = nil,
		combatTagUntil = 0,
		permFruitSwapCooldownUntil = 0,
		channelLockUntil = 0,
		skillCooldowns = {},
		dirty = false,
		loadFailed = loadFailed,
		sessionLockId = SERVER_LOCK_ID,
	}
	sessions[player] = session

	if loadFailed then
		PlayerDataService.notify(player, "Cloud save temporarily locked/unavailable — session is read-only to protect your progress.", Color3.fromRGB(255, 168, 92))
	end

	local function onCharacterAdded(character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
		task.defer(function()
			teleportToHomeAnchor(player, character)
			PlayerDataService.applyDerivedStats(player, false)
			hum.Health = hum.MaxHealth
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end)
		hum.HealthChanged:Connect(function()
			PlayerDataService.syncClient(player)
		end)
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
	PlayerDataService.applyDerivedStats(player, false)
	PlayerDataService.syncClient(player)
end

local function buildSaveSnapshot(profile: PlayerProfile, releaseLock: boolean): { [string]: any }
	local snap: { [string]: any } = {}
	for k, v in pairs(profile :: any) do
		snap[k] = v
	end
	if releaseLock then
		snap._sessionLockId = nil
		snap._sessionLockTime = nil
	else
		snap._sessionLockId = SERVER_LOCK_ID
		snap._sessionLockTime = os.time()
	end
	return snap
end

function PlayerDataService.savePlayer(player: Player, releaseLock: boolean?)
	local session = sessions[player]
	if not session or not dataStore then return end
	if session.loadFailed then
		warn("[Taros] Write-guard blocked save for", player.Name, "(load failed or session locked by another server).")
		return
	end
	local shouldRelease = releaseLock == true
	local ok, err = pcall(function()
		(dataStore :: DataStore):UpdateAsync("firstsea_" .. tostring(player.UserId), function(old: any)
			if typeof(old) == "table" then
				local lockId = old._sessionLockId
				local lockTime = tonumber(old._sessionLockTime) or 0
				if typeof(lockId) == "string" and lockId ~= "" and lockId ~= session.sessionLockId and (os.time() - lockTime) < LOCK_STALE_SEC then
					-- Lost session lock to a newer server; refuse to overwrite
					return nil
				end
			end
			return buildSaveSnapshot(session.profile, shouldRelease)
		end)
	end)
	if ok then
		session.dirty = false
	else
		warn("[Taros] Save skipped/failed for", player.Name, err)
	end
end

function PlayerDataService.unloadPlayer(player: Player)
	PlayerDataService.savePlayer(player, true)
	sessions[player] = nil
end

function PlayerDataService.saveAll()
	for _, p in ipairs(Players:GetPlayers()) do
		PlayerDataService.savePlayer(p, false)
	end
end

return PlayerDataService
