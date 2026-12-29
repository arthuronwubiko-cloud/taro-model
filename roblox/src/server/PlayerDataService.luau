--!strict
-- Unified First Sea DataStore Persistence Facade & Character Visual/Sync Service
-- Persistence engine, schema sanitization, save mutex & 24s BindToClose live in PlayerDataPersistence.luau.
-- Wires LegacyIdMigrationService, DisconnectGraceService, SpawnStreamGuard,
-- DeveloperArsenalService (Q21 spawn/respawn full mastery), and registerPreSaveTeardown(cb).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local ItemEffectCatalog = require(Shared:WaitForChild("ItemEffectCatalog"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))
local AllyService = require(script.Parent:WaitForChild("AllyService"))
local DisconnectGraceService = require(script.Parent:WaitForChild("DisconnectGraceService"))
local PlayerDataPersistence = require(script.Parent:WaitForChild("PlayerDataPersistence"))
local SpawnStreamGuard = require(script.Parent:WaitForChild("SpawnStreamGuard"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local BeastRigBuilder = require(script.Parent:WaitForChild("BeastRigBuilder"))

local LOCK_STALE_SEC = PlayerDataPersistence.LOCK_STALE_SEC
local SERVER_LOCK_ID = PlayerDataPersistence.SERVER_LOCK_ID
local DEFAULT_COMBAT_TAG_SEC = 15.0

export type ActiveQuest = {
	questId: string?,
	islandId: string?,
	islandIndex: number,
	kind: string,
	targetName: string,
	title: string?,
	required: number,
	progress: number,
	acceptedAt: number?,
}

export type PlayerProfile = {
	level: number,
	xp: number,
	verits: number,
	tarots: number,
	aura: number,
	statPoints: number,
	stats: StatConfig.StatAllocation,
	activeHerbId: string?,
	ownedPermHerbs: { [string]: boolean },
	herbStorageBag: { [string]: number },
	activePathwayId: string?,
	pathwayRank: number?,
	demigodUnlocked: boolean,
	masteryArchive: { [string]: number },
	ownedWeapons: { [string]: boolean },
	equippedWeapon: string,
	ownedGrapple: boolean,
	homeIslandId: string,
	lastIslandId: string,
	auraStage: number,
	auraHits: number,
	foresightUnlocked: boolean,
	airJumpUnlocked: boolean,
	flashStepUnlocked: boolean,
	unlockedTitles: { [string]: boolean },
	equippedTitleId: string?,
	titlePlainWhite: boolean,
	redeemedCodes: { [string]: boolean },
	wildHerbsClaimed: number,
	parriesLanded: number,
	equippedAccessoryId: string?,
	ownedAccessories: { [string]: boolean },
	activeAuraColorId: string,
	lineageId: string,
	activePassiveId: string?,
	dailyStreak: number,
	lastDailyClaimDay: number,
	activeQuest: ActiveQuest?,
	mobileUiScale: number,
	fastMode: boolean,
	uiTheme: string,
	processedReceipts: { [string]: boolean },
	LastSavedData: { [string]: any }?,
	schemaVersion: number,
	currentSeaId: number,
	unlockedSeas: { [string]: boolean },
	raceId: string,
	raceVersion: number,
	activeCombatStyleId: string,
	ownedCombatStyles: { [string]: boolean },
	moveProficiency: { [string]: number },
	weaponTemperLevel: { [string]: number },
	rank7MasteryPct: number,
	defeatedBossIslands: { [string]: boolean },
	transitTicketId: string?,
	isFirstJoin: boolean,
	onboardingFunnelStep: number,
	completedIslandQuests: { [string]: { [string]: number } },
	alchemyReagents: { [string]: number },
	elixirVault: { [string]: number },
	bossPotionPity: { [string]: number },
	brewedPotionsCareerCount: number,
	lootedBossFullPotion: boolean,
	sea2AscensionSeal: boolean,
	archivedPathways: { [string]: any },
	showRaceOrnament: boolean,
	activeRelicId: string?,
	ownedRelics: { [string]: boolean },
	bossAccessoryPity: { [string]: number },
	boundRelicPity: { [string]: number },
	herbGachaPity: { rare: number, legendary: number, mythical: number },
	herbGachaRarePity: number,
	herbGachaLegPity: number,
	herbGachaMythPity: number,
	specialItems: { [string]: number },
	masteryHourglassSecRemaining: number,
	tuningBuffExpiresAt: number,
	tuningBuffBonusPct: number,
	archivedDevPrevHerbId: string?,
	archivedDevPrevPathwayId: string?,
	archivedDevPrevRank: number?,
	ownedBoats: { [string]: boolean },
	selectedAmmoType: string,
	secretOrderId: string?,
	secretOrderName: string?,
	secretOrderColorId: string,
	pvpMercyUntil: number,
	discoveredIslands: { [string]: boolean },
	discoveredHerbs: { [string]: boolean },
	discoveredPathways: { [string]: boolean },
	claimedCodexMilestones: { [string]: boolean },
	controllerSkillMode: string,
	controllerAssistMode: string,
	hapticStrength: number,
	buildPresets: { [string]: any },
	awakenedMoves: { [string]: boolean },
	shipMods: { [string]: string },
	activeRiddleScroll: { [string]: any }?,
	cargoRunsCompleted: number,
	weaponInscriptions: { [string]: { affixes: { [string]: number }, keystone: string? } },
	awakenedMoveToggles: { [string]: { [string]: boolean } },
	auraTransferLedger: { [string]: { count: number, windowStartUtc: number } },
}

export type RuntimeSession = {
	profile: PlayerProfile,
	energy: number,
	maxEnergy: number,
	activeHotbarSlot: number,
	auraActive: boolean,
	foresightActive: boolean,
	foresightDodges: number,
	sprinting: boolean,
	beastTransformed: boolean,
	beastForm: BeastRigBuilder.BeastForm,
	comboStep: number,
	lastSwingTime: number,
	parryUntil: number,
	parryCooldownUntil: number,
	iframeUntil: number,
	dodgeCooldownUntil: number,
	stunUntil: number,
	bufferedCounterKey: string?,
	devTrueStunUntil: number,
	devTrueStunCasterId: number?,
	devFlags: DevArsenalConfig.DevFlags,
	combatTagUntil: number,
	pvpCombatTagUntil: number,
	pveCombatTagUntil: number,
	permHerbSwapCooldownUntil: number,
	channelLockUntil: number,
	skillCooldowns: { [string]: number },
	dirty: boolean,
	loadFailed: boolean,
	sessionLockId: string,
	lastLockRefresh: number,
	lastShipSinkTime: number,
	bootEntered: boolean,
	_sessionLockId: string?,
}

local PlayerDataService = {}
PlayerDataService.LOCK_STALE_SEC = LOCK_STALE_SEC

local sessions: { [Player]: RuntimeSession } = {}
local soulReadyNotified: { [Player]: number } = {}
local charConnections: { [Player]: { RBXScriptConnection } } = {}

local PLAYABLE_HERB_IDS: { string } = {}
for _, h in ipairs(SpiritHerbRegistry.PLAYABLE) do
	table.insert(PLAYABLE_HERB_IDS, h.id)
end

local function disconnectCharListeners(player: Player)
	local conns = charConnections[player]
	if conns then
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
		charConnections[player] = nil
	end
end

local function tryGetDevArsenalService(): any?
	local mod = script.Parent and script.Parent:FindFirstChild("DeveloperArsenalService")
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	return if ok and type(svc) == "table" then svc else nil
end

function PlayerDataService.registerPreSaveTeardown(cb: (player: Player) -> ()) PlayerDataPersistence.registerPreSaveTeardown(cb) end

function PlayerDataService.getSession(player: Player): RuntimeSession? return sessions[player] end

function PlayerDataService.getAllSessions(): { [Player]: RuntimeSession } return sessions end

function PlayerDataService.recordProcessedReceipt(player: Player, receiptId: string): boolean
	local session = sessions[player]
	if not session or typeof(receiptId) ~= "string" then return false end
	local rid = string.sub(receiptId, 1, 80)
	if #rid == 0 then return false end
	local def = session.profile
	if def.processedReceipts[rid] == true then return false end
	def.processedReceipts[rid] = true
	def.LastSavedData = { savedAtUnix = os.time(), lastReceiptId = rid }
	session.dirty = true
	return true
end

function PlayerDataService.setUiTheme(player: Player, rawTheme: any): string?
	local session = sessions[player]
	if not session then return nil end
	local clean = ProfileSchema.sanitizeUiTheme(rawTheme)
	session.profile.uiTheme = clean
	session.dirty = true
	return clean
end

function PlayerDataService.fetchAuraLeaderboard(limit: number?): { { userId: number, aura: number } } return PlayerDataPersistence.fetchAuraLeaderboard(limit, sessions) end

function PlayerDataService.attachSlot3Model(player: Player) PlayerDataPersistence.attachSlot3Model(sessions[player], player.Character) end

function PlayerDataService.updateVisuals(player: Player)
	local session = sessions[player]
	local char = player.Character
	if not session or not char or not char.Parent then return end
	PlayerDataService.attachSlot3Model(player)

	local oldAcc = char:FindFirstChild("TarosEquippedAccessory")
	if oldAcc then oldAcc:Destroy() end
	local accId = session.profile.equippedAccessoryId
	local bossAccDef = if typeof(accId) == "string" then BossAccessoryRegistry.get(accId) else nil
	local legacyAccDef = if not bossAccDef and typeof(accId) == "string" then AccessoriesAndPassives.getAccessory(accId) else nil
	if bossAccDef or legacyAccDef then
		local slotKind: string = if bossAccDef then bossAccDef.attachmentSlot elseif legacyAccDef then legacyAccDef.slot else "Back"
		local isHeadSlot = (slotKind == "Head" or slotKind == "HatAttachment" or slotKind == "FaceFrontAttachment")
		local accColor = if bossAccDef then bossAccDef.color else (legacyAccDef :: any).color
		local attachPart = if isHeadSlot then char:FindFirstChild("Head") :: BasePart? else (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
		if attachPart then
			local accPart = Instance.new("Part")
			accPart.Name = "TarosEquippedAccessory"
			accPart.CanCollide = false
			accPart.Massless = true
			accPart.TopSurface = Enum.SurfaceType.Smooth
			accPart.BottomSurface = Enum.SurfaceType.Smooth
			local useMetal = isHeadSlot or slotKind == "RightShoulderAttachment"
			PbrPalette.applySurface(accPart, if useMetal then "TarosBrushedBrass" else "TarosSailCanvas", PbrPalette.clampAlbedo(accColor, useMetal))
			if slotKind == "HatAttachment" or slotKind == "Head" then
				accPart.Size = Vector3.new(1.55, 0.42, 1.55)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.72, 0)
			elseif slotKind == "FaceFrontAttachment" then
				accPart.Size = Vector3.new(1.18, 0.34, 0.24)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.14, -0.58)
			elseif slotKind == "NeckAttachment" or slotKind == "Neck" then
				accPart.Size = Vector3.new(1.75, 0.48, 1.45)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.78, 0)
			elseif slotKind == "RightShoulderAttachment" then
				accPart.Size = Vector3.new(2.35, 0.56, 1.05)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.65, 0)
			elseif slotKind == "WaistCenterAttachment" then
				accPart.Size = Vector3.new(2.15, 0.38, 1.15)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, -0.82, 0)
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

	local oldOrn = char:FindFirstChild("TarosRaceOrnament")
	if oldOrn then oldOrn:Destroy() end
	if session.profile.showRaceOrnament ~= false then
		local rDef = RaceRegistry.get(session.profile.raceId or session.profile.lineageId)
		local isHeadOrn = (rDef.id == "astral_elf" or rDef.id == "umbral_wraith" or rDef.id == "tideborn")
		local ornTarget = if isHeadOrn then char:FindFirstChild("Head") :: BasePart? else (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
		if ornTarget then
			local orn = Instance.new("Part")
			orn.Name = "TarosRaceOrnament"
			orn.CanCollide = false
			orn.Massless = true
			orn.TopSurface = Enum.SurfaceType.Smooth
			orn.BottomSurface = Enum.SurfaceType.Smooth
			PbrPalette.applySurface(orn, "TarosBrushedBrass", rDef.color)
			if rDef.id == "seraphic" then
				orn.Size = Vector3.new(1.85, 0.22, 0.22)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 1.05, 0.58)
			elseif rDef.id == "clockwork_automaton" then
				orn.Shape = Enum.PartType.Cylinder
				orn.Size = Vector3.new(0.20, 1.30, 1.30)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.15, 0.62) * CFrame.Angles(0, math.rad(90), 0)
			elseif rDef.id == "mortal_vanguard" then
				orn.Size = Vector3.new(2.25, 0.26, 0.65)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.68, 0)
			elseif isHeadOrn then
				orn.Size = Vector3.new(1.38, 0.18, 1.38)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.56, 0)
			else
				orn.Size = Vector3.new(1.25, 0.45, 0.18)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.20, 0.58)
			end
			orn.Parent = char
			local ow = Instance.new("WeldConstraint")
			ow.Part0 = ornTarget
			ow.Part1 = orn
			ow.Parent = orn
		end
	end

	local legacyHl = char:FindFirstChild("TarosAuraHighlight")
	if legacyHl then legacyHl:Destroy() end
	local activeHerbDef = if session.profile.activeHerbId then SpiritHerbRegistry.get(session.profile.activeHerbId) else nil
	local targetForm: BeastRigBuilder.BeastForm = if session.beastTransformed
			and activeHerbDef
			and activeHerbDef.family == "Beast"
		then (if session.beastForm == "FullBeast" or session.beastForm == "Hybrid" then session.beastForm else "Hybrid")
		else "Base"
	if targetForm ~= "Base" and activeHerbDef then
		session.beastForm = targetForm
		BeastRigBuilder.applyTransformation(char, activeHerbDef.id, targetForm)
	else
		session.beastForm = "Base"
		BeastRigBuilder.clearTransformation(char)
	end

	local auraStage = if session.auraActive then session.profile.auraStage else 0
	local isAuraActive = session.auraActive and session.profile.auraStage >= 1
	if activeHerbDef and activeHerbDef.family == "Elemental" and session.activeHotbarSlot ~= 3 then
		BeastRigBuilder.applyElementalWeaponLimb(char, activeHerbDef, isAuraActive)
	else
		BeastRigBuilder.clearElementalWeaponLimb(char)
	end

	local customAura = AccessoriesAndPassives.getAuraColor(session.profile.activeAuraColorId)
	local auraOutlineCol = customAura.color
	local pathHex: string? = nil
	if session.profile.activePathwayId then
		local pDef = PathwayRegistry.get(session.profile.activePathwayId)
		if pDef and pDef.hex and pDef.hex[1] then
			pathHex = pDef.hex[1]
			if customAura.id == "obsidian" then auraOutlineCol = PathwayRegistry.hexToColor3(pDef.hex[1]) end
		end
	end
	BeastRigBuilder.applyAuraCoating(char, auraStage, auraOutlineCol)
	BeastRigBuilder.applyPathwayAura(char, session.profile.pathwayRank or 9, pathHex)
end

function PlayerDataService.applyDerivedStats(player: Player, healDelta: boolean?)
	local session = sessions[player]
	if not session then return end
	local derived = StatConfig.computeDerived(session.profile.stats)
	session.maxEnergy = derived.maxEnergy
	session.energy = math.min(session.energy, session.maxEnergy)
	local char = player.Character
	if char and char.Parent then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			local prevMax = hum.MaxHealth
			hum.MaxHealth = derived.maxHealth
			if healDelta and derived.maxHealth > prevMax then
				hum.Health = math.min(derived.maxHealth, hum.Health + (derived.maxHealth - prevMax))
			elseif hum.Health > derived.maxHealth then
				hum.Health = derived.maxHealth
			end
			hum.WalkSpeed = CombatConfig.BASE_WALK_SPEED * derived.dashVelocityMult * (if session.sprinting then CombatConfig.SPRINT_SPEED_MULT else 1.0)
		end
	end
	player:SetAttribute("Verits", session.profile.verits)
	player:SetAttribute("Tarots", session.profile.tarots)
	player:SetAttribute("Aura", session.profile.aura)
	player:SetAttribute("CurrentSeaId", session.profile.currentSeaId)
	player:SetAttribute("LastIslandId", ProfileSchema.sanitizeAttributeString(session.profile.lastIslandId))
	player:SetAttribute("RaceVersion", session.profile.raceVersion)
	StatService.ensureLeaderstats(player, session.profile.level, session.profile.aura, session.profile.verits)
	TitleService.replicateEquippedAttributes(player, {
		unlockedTitles = session.profile.unlockedTitles,
		equippedTitleId = session.profile.equippedTitleId,
		titlePlainWhite = session.profile.titlePlainWhite,
	})
end

function PlayerDataService.syncClient(player: Player)
	local session = sessions[player]
	if not session or not player.Parent then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local hp = if hum then hum.Health else StatConfig.BASE_HEALTH
	local maxHp = if hum then hum.MaxHealth else StatConfig.BASE_HEALTH
	local dualRes = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeHerbId)
	local duoState = AllyService.computeDuoResonance(player, function(other: Player): string?
		local s = sessions[other]
		return if s then s.profile.activePathwayId else nil
	end)
	local sAny: any = session
	local char = player.Character
	local isFlying = sAny.isFlying == true or player:GetAttribute("IsFlying") == true or (char ~= nil and char:GetAttribute("IsFlying") == true)
	local baseFlightSpeed = tonumber(sAny.baseFlightSpeed) or tonumber(player:GetAttribute("BaseFlightSpeed")) or (if char then tonumber(char:GetAttribute("BaseFlightSpeed")) else nil) or 0
	local herbStock, herbStockResetIn = AccessoriesAndPassives.getRotatingHerbStock(os.time(), PLAYABLE_HERB_IDS)
	player:SetAttribute("ActiveHerbId", ProfileSchema.sanitizeAttributeString(session.profile.activeHerbId))
	local activeRaceId = session.profile.raceId or session.profile.lineageId or ProfileSchema.DEFAULT_RACE_ID
	player:SetAttribute("RaceId", ProfileSchema.sanitizeAttributeString(activeRaceId))
	local activeHDef = if session.profile.activeHerbId and not DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId) then SpiritHerbRegistry.get(session.profile.activeHerbId) else nil
	local herbFam = if activeHDef then RaceRegistry.getHerbAffinityFamily(activeHDef) else nil
	local pathFam = if session.profile.activePathwayId and not DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId) then PathwaySanctumConfig.getFamilyForPathway(session.profile.activePathwayId) else nil
	local triTag = RaceRegistry.computeTriTagResonance(activeRaceId, herbFam, pathFam, dualRes)
	local supState = sAny.presenceSuppressionState or { active = false, gap = 0, speedPenalty = 0, postureRegenPenalty = 0, sourceName = nil }
	local potionReady = false
	if session.profile.activePathwayId then
		local curRank = session.profile.pathwayRank or 9
		local targetRank = curRank - 1
		local seaId = session.profile.currentSeaId or 1
		if targetRank >= PotionRegistry.getSeaRankCeiling(seaId) then
			local potKey = PotionRegistry.getPotionKey(session.profile.activePathwayId, targetRank)
			local recipe = PotionRegistry.getRecipe(targetRank)
			local curMas = session.profile.masteryArchive["pathway:" .. session.profile.activePathwayId] or 1
			if recipe and (session.profile.elixirVault[potKey] or 0) > 0 and curMas >= recipe.masteryReq then
				local tuneReq = recipe.tuningReq or recipe.progressReq or 0
				if tuneReq <= 0 or (session.profile.rank7MasteryPct or 0) >= tuneReq then potionReady = true end
			end
		end
	end
	player:SetAttribute("PotionReady", potionReady)
	local isAuthDev = AdminRBACService.isAuthorizedDeveloper(player)
	local devStunRem = math.max(0, (session.devTrueStunUntil or 0) - os.clock())
	player:SetAttribute("DevTrueStunned", devStunRem > 0)
	player:SetAttribute("AirJumpUnlocked", session.profile.airJumpUnlocked == true)
	player:SetAttribute("FlashStepUnlocked", session.profile.flashStepUnlocked == true)
	local aggregatedEquip = EquipmentStatAggregator.recalculate(session.profile, {
		lowHp = (hp / math.max(1, maxHp)) <= 0.45,
		isNight = player:GetAttribute("IsNight") == true,
	})
	Remotes.getEvent("StateSync"):FireClient(player, {
		profile = session.profile,
		hp = math.floor(hp + 0.5),
		maxHp = math.floor(maxHp + 0.5),
		energy = math.floor(session.energy + 0.5),
		maxEnergy = math.floor(session.maxEnergy + 0.5),
		activeHotbarSlot = session.activeHotbarSlot,
		auraActive = session.auraActive,
		foresightActive = session.foresightActive,
		foresightDodges = session.foresightDodges,
		maxForesightDodges = CombatConfig.INSTINCT_MAX_DODGES + aggregatedEquip.bonusInstinctDodges,
		sprinting = session.sprinting,
		blocking = sAny.blocking == true,
		beastTransformed = session.beastTransformed,
		beastForm = session.beastForm,
		furyMeter = math.floor((tonumber(sAny.furyMeter) or 0) + 0.5),
		posture = math.floor((tonumber(sAny.posture) or 0) + 0.5),
		postureMax = math.floor(CombatConfig.HOLD_BLOCK_POSTURE_MAX * (1 + aggregatedEquip.postureMaxMult) + 0.5),
		elementalCharges = math.floor(tonumber(sAny.elementalBar) or 0),
		elementalMax = math.floor(tonumber(sAny.elementalBarMax) or 0),
		bufferedCounterKey = session.bufferedCounterKey,
		stunRemaining = math.max(0, (session.stunUntil or 0) - os.clock()),
		devTrueStunRemaining = devStunRem,
		isFlying = isFlying,
		baseFlightSpeed = baseFlightSpeed,
		foresightUnlocked = session.profile.foresightUnlocked == true,
		airJumpUnlocked = session.profile.airJumpUnlocked == true,
		flashStepUnlocked = session.profile.flashStepUnlocked == true,
		demigodUnlocked = session.profile.demigodUnlocked == true,
		ownedPermHerbs = session.profile.ownedPermHerbs,
		herbStock = herbStock,
		herbStockResetIn = herbStockResetIn,
		dualTagResonance = dualRes,
		triTagResonance = triTag,
		presenceSuppression = supState,
		showRaceOrnament = session.profile.showRaceOrnament ~= false,
		activeRelicId = session.profile.activeRelicId,
		ownedRelics = session.profile.ownedRelics,
		aggregatedEquip = aggregatedEquip,
		specialItems = session.profile.specialItems,
		bossAccessoryPity = session.profile.bossAccessoryPity,
		boundRelicPity = session.profile.boundRelicPity,
		masteryHourglassSecRemaining = session.profile.masteryHourglassSecRemaining,
		tuningBuffBonusPct = session.profile.tuningBuffBonusPct,
		tuningBuffExpiresAt = session.profile.tuningBuffExpiresAt,
		ownedBoats = session.profile.ownedBoats,
		selectedAmmoType = session.profile.selectedAmmoType,
		shipRespawnCooldownSec = math.max(0, 15.0 - (os.clock() - (session.lastShipSinkTime or 0))),
		selfDuoResonance = duoState.active,
		duoSelfBonus = duoState.selfBonus,
		duoRadiatedBonus = duoState.radiatedBonus,
		duoRadiatedStacks = duoState.radiatedStacks,
		duoTotalBonus = duoState.totalBonus,
		mobileUiScale = session.profile.mobileUiScale,
		fastMode = session.profile.fastMode,
		uiTheme = session.profile.uiTheme,
		potionReady = potionReady,
		isAuthorizedDev = isAuthDev,
		devRole = AdminRBACService.getRole(player),
		devFlags = if isAuthDev then session.devFlags else nil,
		xpForNext = StatConfig.getXpForNextLevel(session.profile.level),
	})
end

function PlayerDataService.notify(player: Player, text: string, color: Color3?)
	if not player.Parent then return end
	Remotes.getEvent("ToastMessage"):FireClient(player, { text = text, color = color or Color3.fromRGB(217, 186, 88) })
end

function PlayerDataService.addReagent(player: Player, reagentId: string, count: number)
	local session = sessions[player]
	if not session or typeof(reagentId) ~= "string" or not RemoteSanitizer.isFiniteNumber(count) or count <= 0 then return end
	session.profile.alchemyReagents[reagentId] = (session.profile.alchemyReagents[reagentId] or 0) + math.floor(count)
	session.dirty = true
end

function PlayerDataService.addElixir(player: Player, potionKey: string, count: number)
	local session = sessions[player]
	if not session or typeof(potionKey) ~= "string" or not RemoteSanitizer.isFiniteNumber(count) or count <= 0 then return end
	session.profile.elixirVault[potionKey] = (session.profile.elixirVault[potionKey] or 0) + math.floor(count)
	session.dirty = true
end

function PlayerDataService.addSpecialItem(player: Player, itemId: string, count: number): boolean
	local session = sessions[player]
	if not session or not ItemEffectCatalog.getSpecial(itemId) or not RemoteSanitizer.isFiniteNumber(count) or count <= 0 then return false end
	session.profile.specialItems = session.profile.specialItems or {}
	session.profile.specialItems[itemId] = (session.profile.specialItems[itemId] or 0) + math.floor(count)
	session.dirty = true
	return true
end

function PlayerDataService.grantCharacterXp(player: Player, xpGain: number, masteryKey: string?, masteryGain: number?)
	local session = sessions[player]
	if not session then return end
	session.profile.xp += if RemoteSanitizer.isFiniteNumber(xpGain) then math.max(0, math.floor(xpGain)) else 0
	local seaIdForCap = session.profile.currentSeaId or 1
	local maxLevelForSea = StatConfig.getMaxLevelForSea(seaIdForCap)
	local leveledUp = false
	while session.profile.level < maxLevelForSea and session.profile.xp >= StatConfig.getXpForNextLevel(session.profile.level) do
		session.profile.xp -= StatConfig.getXpForNextLevel(session.profile.level)
		session.profile.level += 1
		session.profile.statPoints += StatConfig.POINTS_PER_LEVEL
		leveledUp = true
	end
	if masteryKey and masteryGain and RemoteSanitizer.isFiniteNumber(masteryGain) and masteryGain > 0 then
		local seaId = session.profile.currentSeaId or 1
		local hgMult = if (session.profile.masteryHourglassSecRemaining or 0) > 0 then 2.0 else 1.0
		local cur = session.profile.masteryArchive[masteryKey] or 1
		local nextVal = MasteryConfig.clampMasteryForSea(cur + math.floor(masteryGain * hgMult + 0.5), seaId)
		session.profile.masteryArchive[masteryKey] = nextVal
		if string.sub(masteryKey, 1, 6) == "melee:" and nextVal >= 180 then
			TitleService.unlock(player, session.profile :: any, "t007")
		elseif string.sub(masteryKey, 1, 7) == "weapon:" and nextVal >= 180 then
			TitleService.unlock(player, session.profile :: any, "t008")
		end
		if session.profile.activePathwayId and masteryKey == ("pathway:" .. session.profile.activePathwayId) then
			local targetRank = (session.profile.pathwayRank or 9) - 1
			if targetRank >= PotionRegistry.getSeaRankCeiling(seaId) then
				local recipe = PotionRegistry.getRecipe(targetRank)
				if recipe and nextVal >= recipe.masteryReq and soulReadyNotified[player] ~= targetRank then
					soulReadyNotified[player] = targetRank
					PlayerDataService.notify(player, string.format("[SOUL READY] Mastery Lv %d reached! Visit Alchemist Reid on #2 Seagull Lighthouse or drink your Rank %d Tonic!", nextVal, targetRank), Color3.fromRGB(102, 206, 217))
				end
			end
		end
	end
	session.dirty = true
	if leveledUp then PlayerDataService.notify(player, string.format("LEVEL UP! Level %d (+%d Stat Points!)", session.profile.level, StatConfig.POINTS_PER_LEVEL), Color3.fromRGB(217, 194, 82)) end
	TitleService.checkProgressionUnlocks(player, session.profile :: any, session.profile.level, session.profile.aura, session.profile.verits, session.profile.tarots)
	PlayerDataService.applyDerivedStats(player, leveledUp)
	PlayerDataService.syncClient(player)
end

function PlayerDataService.recordMoveProficiency(player: Player, moveKey: string, gainPct: number)
	local session = sessions[player]
	if not session or typeof(moveKey) ~= "string" or moveKey == "" then return end
	local gain = if RemoteSanitizer.isFiniteNumber(gainPct) then math.max(0, gainPct) else 0
	if gain <= 0 then return end
	session.profile.moveProficiency = session.profile.moveProficiency or {}
	local cur = session.profile.moveProficiency[moveKey] or 0
	if cur >= 100 then return end
	session.profile.moveProficiency[moveKey] = math.clamp(cur + gain, 0, 100)
	session.dirty = true
end

local function teleportToHomeAnchor(player: Player, character: Model)
	local session = sessions[player]
	if not session or not character.Parent then return end
	local homeIsl = Islands.getById(session.profile.homeIslandId) or Islands.getByIndex(1)
	if homeIsl then
		local spawnPos = Islands.getHomeSpawnPosition(homeIsl)
		SpawnStreamGuard.safeSpawnCharacter(player, character, CFrame.lookAt(spawnPos, Vector3.new(homeIsl.center.X, spawnPos.Y, homeIsl.center.Z)))
	end
end

function PlayerDataService.teleportToIsland(player: Player, islandId: string?): Islands.IslandDef?
	local session = sessions[player]
	if not session then return nil end
	local isl = (if typeof(islandId) == "string" and islandId ~= "" then Islands.getById(islandId) else nil) or Islands.getById(session.profile.homeIslandId) or Islands.getByIndex(1)
	if not isl then return nil end
	local character = player.Character
	if character and character.Parent then
		local spawnPos = Islands.getHomeSpawnPosition(isl)
		SpawnStreamGuard.safeSpawnCharacter(player, character, CFrame.lookAt(spawnPos, Vector3.new(isl.center.X, spawnPos.Y, isl.center.Z)))
	end
	player:SetAttribute("LastIslandId", ProfileSchema.sanitizeAttributeString(isl.id))
	return isl
end

function PlayerDataService.loadPlayer(player: Player)
	local loaded, loadFailed, migratedChanges = PlayerDataPersistence.acquireSessionLockAndLoad(player)
	local profile: PlayerProfile = PlayerDataPersistence.sanitizeProfile(loaded) :: any
	local graceSnap = DisconnectGraceService.restoreGraceOnJoin(player.UserId)
	if graceSnap and graceSnap.questState and next(graceSnap.questState) ~= nil and profile.activeQuest == nil then profile.activeQuest = graceSnap.questState :: any end

	local isAuthDev = AdminRBACService.isAuthorizedDeveloper(player)
	local strippedReasons: { string } = {}
	if isAuthDev then
		if DevArsenalConfig.isDeveloperId(profile.activeHerbId) or DevArsenalConfig.isDeveloperId(profile.activePathwayId) or profile.pathwayRank == 0 then profile.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] = true end
	else
		if DevArsenalConfig.isDeveloperFruit(profile.activeHerbId) then
			table.insert(strippedReasons, "herb=" .. tostring(profile.activeHerbId))
			profile.activeHerbId = profile.archivedDevPrevHerbId
		end
		if DevArsenalConfig.isDeveloperPathway(profile.activePathwayId) then
			table.insert(strippedReasons, "pathway=" .. tostring(profile.activePathwayId))
			profile.activePathwayId = profile.archivedDevPrevPathwayId
			local seaMinRank = MasteryConfig.SEA_PLAYER_MIN_RANK[profile.currentSeaId or 1] or 7
			profile.pathwayRank = math.max(seaMinRank, profile.archivedDevPrevRank or 9)
		elseif profile.pathwayRank == 0 then
			table.insert(strippedReasons, "rank=0")
			profile.pathwayRank = MasteryConfig.SEA_PLAYER_MIN_RANK[profile.currentSeaId or 1] or 7
		end
		profile.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] = nil
	end

	-- Q21 OnProfileLoaded hook: verified auto-loadout Admins spawn with 600 Mastery + Rank V (*)
	local devSvc = tryGetDevArsenalService()
	local adminChanged = false
	if devSvc and type(devSvc.ensureAdminFullMasteryAndEquip) == "function" then
		local okAdmin, changed = pcall(devSvc.ensureAdminFullMasteryAndEquip, player, profile, { reason = "OnProfileLoaded" })
		if okAdmin and changed == true then adminChanged = true end
	end

	local derived = StatConfig.computeDerived(profile.stats)
	local session: RuntimeSession = {
		profile = profile,
		energy = derived.maxEnergy,
		maxEnergy = derived.maxEnergy,
		activeHotbarSlot = 1,
		auraActive = false,
		foresightActive = false,
		foresightDodges = CombatConfig.INSTINCT_MAX_DODGES,
		sprinting = false,
		beastTransformed = false,
		beastForm = "Base",
		comboStep = 0,
		lastSwingTime = 0,
		parryUntil = 0,
		parryCooldownUntil = 0,
		iframeUntil = 0,
		dodgeCooldownUntil = 0,
		stunUntil = 0,
		bufferedCounterKey = nil,
		devTrueStunUntil = 0,
		devTrueStunCasterId = nil,
		devFlags = DevArsenalConfig.createDefaultDevFlags(),
		combatTagUntil = 0,
		pvpCombatTagUntil = 0,
		pveCombatTagUntil = 0,
		permHerbSwapCooldownUntil = 0,
		channelLockUntil = 0,
		skillCooldowns = {},
		dirty = (#strippedReasons > 0) or (migratedChanges > 0) or adminChanged,
		loadFailed = loadFailed,
		sessionLockId = SERVER_LOCK_ID,
		_sessionLockId = SERVER_LOCK_ID,
		lastLockRefresh = os.time(),
		lastShipSinkTime = 0,
		bootEntered = false,
	}
	sessions[player] = session

	if #strippedReasons > 0 then AdminRBACService.recordAudit(player, "None", "ProfileDevStrip", player.UserId, "stripped: " .. table.concat(strippedReasons, ", ")) end
	if loadFailed then
		PlayerDataService.notify(player, "Cloud save temporarily locked/unavailable — session is read-only to protect your progress.", Color3.fromRGB(217, 152, 86))
		-- Kick-on-nil / failed load on live servers so empty/stale sessions can never overwrite real data
		if loaded == nil and not RunService:IsStudio() then
			pcall(function() player:Kick("Cloud save could not be loaded safely. Please rejoin shortly.") end)
			return
		end
	end

	disconnectCharListeners(player)
	charConnections[player] = {}
	local conns = charConnections[player]

	local function onCharacterAdded(character: Model)
		if not character.Parent and not player.Parent then return end
		local hum = character:WaitForChild("Humanoid", 5) :: Humanoid?
		if not hum or not player.Parent or not character.Parent then return end
		task.defer(function()
			if not player.Parent or not character.Parent or not sessions[player] then return end
			local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
			local okCd, cdSvc = false, nil
			if cdMod then
				okCd, cdSvc = pcall(require, cdMod)
			end
			if okCd and cdSvc and type(cdSvc.onPlayerRespawn) == "function" then cdSvc.onPlayerRespawn(player, (session :: any).lastDeathWasPvp == true) end
			(session :: any).lastDeathWasPvp = false
			-- Q21 Respawn enforcement
			local dSvc = tryGetDevArsenalService()
			if dSvc and type(dSvc.ensureAdminFullMasteryAndEquip) == "function" then pcall(dSvc.ensureAdminFullMasteryAndEquip, player, session.profile, { reason = "Respawn" }) end
			teleportToHomeAnchor(player, character)
			if not player.Parent or not character.Parent then return end
			PlayerDataService.applyDerivedStats(player, false)
			hum.Health = hum.MaxHealth
			PlayerDataService.updateVisuals(player)
			if session.profile.isFirstJoin == true then
				local isl1 = Islands.getByIndex(1)
				if isl1 then
					local spawnPos = Islands.getHomeSpawnPosition(isl1)
					local dir = Vector3.new(isl1.center.X - spawnPos.X, 0, isl1.center.Z - spawnPos.Z)
					local fwd = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
					Remotes.getEvent("OnboardingSync"):FireClient(player, {
						kind = "FirstJoinFocus",
						spawnPos = spawnPos,
						targetPos = spawnPos + fwd * 18,
						showPierBeam = true,
					})
				end
				session.profile.isFirstJoin = false
				session.profile.onboardingFunnelStep = math.max(session.profile.onboardingFunnelStep or 1, 1)
				session.dirty = true
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 1, "SpawnedNorthDocksPier")
			end
			PlayerDataService.syncClient(player)
		end)
		local lastHealthSyncAt = 0
		local lastSyncedHp = math.floor(hum.Health + 0.5)
		local pendingHealthFlush = false
		table.insert(
			conns,
			hum.HealthChanged:Connect(function(newHp: number)
				if not player.Parent or not sessions[player] then return end
				local rounded = math.floor((newHp or hum.Health) + 0.5)
				if rounded == lastSyncedHp then return end
				local now = os.clock()
				local critical = (rounded <= 0) or (rounded >= math.floor(hum.MaxHealth + 0.5))
				if critical or (now - lastHealthSyncAt) >= 0.25 then
					lastHealthSyncAt = now
					lastSyncedHp = rounded
					pendingHealthFlush = false
					PlayerDataService.syncClient(player)
				elseif not pendingHealthFlush then
					pendingHealthFlush = true
					task.delay(math.max(0.05, 0.25 - (now - lastHealthSyncAt)), function()
						if not pendingHealthFlush then return end
						pendingHealthFlush = false
						if player.Parent and sessions[player] and hum.Parent then
							local curHp = math.floor(hum.Health + 0.5)
							if curHp ~= lastSyncedHp then
								lastHealthSyncAt = os.clock()
								lastSyncedHp = curHp
								PlayerDataService.syncClient(player)
							end
						end
					end)
				end
			end)
		)
	end

	table.insert(conns, player.CharacterAdded:Connect(onCharacterAdded))
	if player.Character then onCharacterAdded(player.Character) end
	PlayerDataService.applyDerivedStats(player, false)
	PlayerDataService.syncClient(player)
end

function PlayerDataService.savePlayer(player: Player, releaseLock: boolean?): (boolean, string?)
	return PlayerDataPersistence.savePlayer(player, sessions[player], function(p: Player) return sessions[p] end, releaseLock)
end

function PlayerDataService.needsLockRefresh(player: Player): boolean return PlayerDataPersistence.needsLockRefresh(sessions[player]) end

function PlayerDataService.reacquireSessionLock(player: Player): (boolean, string?) return PlayerDataPersistence.reacquireSessionLock(player, sessions[player]) end

function PlayerDataService.endSessionAndSave(player: Player): (boolean, string?) return PlayerDataService.savePlayer(player, true) end

task.spawn(function()
	while true do
		task.wait(60)
		for _, p in ipairs(Players:GetPlayers()) do
			local s = sessions[p]
			if s and not s.loadFailed and (s.dirty or PlayerDataPersistence.needsLockRefresh(s)) then PlayerDataService.savePlayer(p, false) end
		end
	end
end)

function PlayerDataService.tagPvpCombat(player: Player, durationSec: number?)
	local session = sessions[player]
	if not session then return end
	local dur = if RemoteSanitizer.isFiniteNumber(durationSec) and (durationSec :: number) > 0 then durationSec :: number else DEFAULT_COMBAT_TAG_SEC
	local untilTs = os.clock() + dur
	if untilTs > (session.pvpCombatTagUntil or 0) then session.pvpCombatTagUntil = untilTs end
	if untilTs > (session.combatTagUntil or 0) then session.combatTagUntil = untilTs end
end

function PlayerDataService.tagPveCombat(player: Player, durationSec: number?)
	local session = sessions[player]
	if not session then return end
	local dur = if RemoteSanitizer.isFiniteNumber(durationSec) and (durationSec :: number) > 0 then durationSec :: number else DEFAULT_COMBAT_TAG_SEC
	local untilTs = os.clock() + dur
	if untilTs > (session.pveCombatTagUntil or 0) then session.pveCombatTagUntil = untilTs end
	if untilTs > (session.combatTagUntil or 0) then session.combatTagUntil = untilTs end
end

function PlayerDataService.isInPvpCombat(player: Player): boolean
	local session = sessions[player]
	return if session then os.clock() < (session.pvpCombatTagUntil or 0) else false
end

function PlayerDataService.isInAnyCombat(player: Player): boolean
	local session = sessions[player]
	if not session then return false end
	return os.clock() < math.max(session.combatTagUntil or 0, session.pvpCombatTagUntil or 0, session.pveCombatTagUntil or 0)
end

function PlayerDataService.unloadPlayer(player: Player)
	local session = sessions[player]
	local inPvp = if session then os.clock() < (session.pvpCombatTagUntil or 0) else false
	DisconnectGraceService.saveGraceOnDisconnect(player.UserId, inPvp)
	PlayerDataPersistence.runPreSaveTeardowns(player)
	PlayerDataService.savePlayer(player, true)
	disconnectCharListeners(player)
	sessions[player] = nil
	soulReadyNotified[player] = nil
	PlayerDataPersistence.clearPlayerMutex(player)
	RemoteSanitizer.clearPlayer(player.UserId)
end

function PlayerDataService.saveAll() PlayerDataPersistence.saveAll(PlayerDataService.savePlayer) end

Players.PlayerRemoving:Connect(function(p: Player)
	soulReadyNotified[p] = nil
	disconnectCharListeners(p)
end)

return PlayerDataService
