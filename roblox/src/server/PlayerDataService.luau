--!strict
-- Unified First Sea DataStore Persistence (TarosFirstSea_v2)
-- Persists: Verits (V|), Tarots (auto-migrating/purging any legacy Carrots key), Aura,
-- 10 Stats (9 pts/level), Strict 1-Fruit & 1-Pathway, Persistent Home Island Anchor (#1 default),
-- Mastery Archive, 105 Titles, Promo Codes, and Mobile UI Scale / Fast Mode.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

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
}

local DATASTORE_NAME = "TarosFirstSea_v2"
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
	def.mobileUiScale = if typeof(raw.mobileUiScale) == "number" then math.clamp(raw.mobileUiScale, 0.75, 1.25) else 1.0
	def.fastMode = raw.fastMode == true
	return def
end

function PlayerDataService.getSession(player: Player): RuntimeSession?
	return sessions[player]
end

-- Attach PBR weapon or 100 V| Tingen Harbor Grapple to player's own R15/R6 Roblox avatar hand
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

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.Material = Enum.Material.Metal

	if isGrapple then
		handle.Size = Vector3.new(0.65, 0.55, 1.1)
		handle.Color = if isHakiCoated then Color3.fromRGB(22, 20, 30) else TingenHarborGrapple.gauntletColor
	else
		local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
		handle.Size = Vector3.new(0.28, 0.28, 1.0)
		handle.Color = wpn.accentColor

		local blade = Instance.new("Part")
		blade.Name = "Blade"
		blade.Size = Vector3.new(0.18, 0.34, wpn.bladeLength)
		blade.Color = if isHakiCoated then Color3.fromRGB(24, 18, 34) else wpn.bladeColor
		blade.Material = if wpn.glowing or isHakiCoated then Enum.Material.Neon else Enum.Material.Metal
		blade.CanCollide = false
		blade.Massless = true
		blade.CFrame = handle.CFrame * CFrame.new(0, 0, -0.55 - wpn.bladeLength * 0.5)
		blade.Parent = model

		local bw = Instance.new("WeldConstraint")
		bw.Part0 = handle
		bw.Part1 = blade
		bw.Parent = blade
	end

	handle.Parent = model
	local offset = if hand.Name == "RightHand" then CFrame.new(0, -0.2, -0.4) else CFrame.new(0, -1.0, -0.45)
	handle.CFrame = hand.CFrame * offset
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

	-- 6-Stage Busoshoku Armament Haki Highlight (blends Dual-Tag Resonance Pathway color!)
	local hl = char:FindFirstChild("TarosHakiHighlight") :: Highlight?
	if session.busoActive and session.profile.busoHakiStage >= 1 then
		local outlineCol = Color3.fromRGB(168, 72, 255)
		if session.profile.activePathwayId then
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
		hl.FillColor = Color3.fromRGB(18, 16, 26)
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
			player:RequestStreamAroundAsync(spawnPos, 3)
		end)
		local lookTarget = Vector3.new(homeIsl.center.X, spawnPos.Y, homeIsl.center.Z)
		character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
	end
end

function PlayerDataService.loadPlayer(player: Player)
	local loaded: any = nil
	if dataStore then
		local ok, data = pcall(function()
			return (dataStore :: DataStore):GetAsync("firstsea_" .. tostring(player.UserId))
		end)
		if ok then loaded = data end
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
	}
	sessions[player] = session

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

function PlayerDataService.savePlayer(player: Player)
	local session = sessions[player]
	if not session or not dataStore then return end
	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync("firstsea_" .. tostring(player.UserId), session.profile)
	end)
	if ok then
		session.dirty = false
	else
		warn("[Taros] Save skipped/failed for", player.Name, err)
	end
end

function PlayerDataService.unloadPlayer(player: Player)
	PlayerDataService.savePlayer(player)
	sessions[player] = nil
end

function PlayerDataService.saveAll()
	for _, p in ipairs(Players:GetPlayers()) do
		PlayerDataService.savePlayer(p)
	end
end

return PlayerDataService
