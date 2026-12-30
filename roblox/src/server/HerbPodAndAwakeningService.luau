--!strict
-- Safe-Zone Held 3D Spirit Herb Pods & Open-World Move Awakening Service
--   * Physical faceted ribbed matte 3D Herb Pod Tool (CanBeDropped = false, zero Neon, RGB <= 217)
--   * Safe-Zone [Eat], [Store in Herb Vault], [Inspect Lore/Moves] actions
--   * Zero combat-drop griefing: automatically vaults held pods on Death, Logout, or pod swap
--   * Move Awakening ([Move ★]): requires Rank V Move Proficiency (100%) + thematic open-world feat

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HerbsFolder = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(HerbsFolder:WaitForChild("SpiritHerbRegistry"))
local MoveAwakeningConfig = require(Shared:WaitForChild("MoveAwakeningConfig"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type ServiceDeps = {
	PlayerDataService: any?,
	LoadoutExclusivityService: any?,
	CombatService: any?,
	WorldBuilder: any?,
	Remotes: any?,
	SpiritHerbRegistry: any?,
	MoveAwakeningConfig: any?,
	PbrPalette: any?,
	RemoteSanitizer: any?,
}

export type HeldPodRecord = {
	herbId: string,
	name: string,
	rarity: string,
	family: string,
	tool: Tool?,
	grantedAt: number,
	inSafeZone: boolean,
}

export type AwakeningProgress = {
	moveKey: string,
	unlocked: boolean,
	trial: MoveAwakeningConfig.AwakeningTrialDef?,
	proficiencyPct: number,
	proficiencyRank: number,
	featCount: number,
	featTarget: number,
	canAwaken: boolean,
}

local HerbPodAndAwakeningService = {}

local deps: ServiceDeps = {}
local heldPods: { [number]: HeldPodRecord } = {}
local featProgressByUser: { [number]: { [string]: number } } = {}
local diedConnections: { [number]: RBXScriptConnection } = {}
local seatedConnections: { [number]: RBXScriptConnection } = {}
local charAddedConnections: { [number]: RBXScriptConnection } = {}
local playerRemovingConn: RBXScriptConnection? = nil

local function getHerbReg(): any return deps.SpiritHerbRegistry or SpiritHerbRegistry end

local function getAwakeningCfg(): any return deps.MoveAwakeningConfig or MoveAwakeningConfig end

local function getPbr(): any return deps.PbrPalette or PbrPalette end

local function getSanitizer(): any return deps.RemoteSanitizer or RemoteSanitizer end

local function getRemotes(): any return deps.Remotes or Remotes end

local function getSession(player: Player): any?
	local pds = deps.PlayerDataService
	if not pds or type(pds.getSession) ~= "function" then return nil end
	local ok, session = pcall(pds.getSession, player)
	if ok then return session end
	return nil
end

local function getProfileAndRuntime(player: Player): (any?, any?, any?)
	local session = getSession(player)
	if not session then return nil, nil, nil end
	local profile = session.profile
	if typeof(profile) ~= "table" then return nil, nil, session end
	profile.herbStorageBag = profile.herbStorageBag or {}
	profile.awakenedMoves = profile.awakenedMoves or {}
	profile.moveProficiency = profile.moveProficiency or {}
	return profile, session, session
end

local function isPlayerInSafeZone(player: Player): boolean
	local cs = deps.CombatService
	if cs and type(cs.isPlayerInSafeZone) == "function" then
		local ok, inSafe = pcall(cs.isPlayerInSafeZone, player)
		if ok then return inSafe == true end
	end
	local wb = deps.WorldBuilder
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if wb and typeof(wb.SAFE_PIER_ZONES) == "table" and hrp then
		local hrpPos = (hrp :: BasePart).Position
		local zones: { [any]: { center: Vector3?, radius: number? } } = wb.SAFE_PIER_ZONES
		for _, zone in pairs(zones) do
			if typeof(zone) == "table" and typeof(zone.center) == "Vector3" and type(zone.radius) == "number" then
				local center: Vector3 = zone.center
				local r: number = zone.radius
				local dx = hrpPos.X - center.X
				local dz = hrpPos.Z - center.Z
				if (dx * dx + dz * dz) <= (r * r) then return true end
			end
		end
	end
	return false
end

local function isPlayerInCombat(session: any): boolean
	local les = deps.LoadoutExclusivityService
	if les and type(les.isInCombat) == "function" and session ~= nil then
		local ok, inCombat = pcall(les.isInCombat, session)
		if ok then return inCombat == true end
	end
	if session ~= nil and tonumber(session.combatTagUntil) ~= nil then return os.clock() < (tonumber(session.combatTagUntil) :: number) end
	return false
end

local function notifyPlayer(player: Player, text: string, color: Color3?)
	local pds = deps.PlayerDataService
	if pds and type(pds.notify) == "function" then pcall(pds.notify, player, text, color) end
end

local function syncPlayerState(player: Player, updateVisuals: boolean?)
	local pds = deps.PlayerDataService
	if not pds then return end
	if updateVisuals and type(pds.updateVisuals) == "function" then pcall(pds.updateVisuals, player) end
	if type(pds.syncClient) == "function" then pcall(pds.syncClient, player) end
end

local function fireGenreClient(player: Player, payload: { [string]: any })
	local rem = getRemotes()
	if not rem or type(rem.getEvent) ~= "function" then return end
	local ok, ev = pcall(rem.getEvent, "GenreAction")
	if ok and ev and type(ev.FireClient) == "function" then pcall(function() ev:FireClient(player, payload) end) end
end

local function serializePodRecord(rec: HeldPodRecord?): { [string]: any }?
	if not rec then return nil end
	return {
		herbId = rec.herbId,
		name = rec.name,
		rarity = rec.rarity,
		family = rec.family,
		inSafeZone = rec.inSafeZone,
		autoVaultProtected = true,
	}
end

local function pushHeldPodState(player: Player, notice: string?)
	local rec = heldPods[player.UserId]
	if rec then rec.inSafeZone = isPlayerInSafeZone(player) end
	fireGenreClient(player, {
		kind = "HeldPodState",
		pod = serializePodRecord(rec),
		notice = notice,
	})
end

local function disconnectDied(userId: number)
	local conn = diedConnections[userId]
	if conn then
		diedConnections[userId] = nil
		pcall(function() conn:Disconnect() end)
	end
end

local function disconnectSeated(userId: number)
	local conn = seatedConnections[userId]
	if conn then
		seatedConnections[userId] = nil
		pcall(function() conn:Disconnect() end)
	end
end

local function destroyPodTool(rec: HeldPodRecord?)
	if not rec or not rec.tool then return end
	local tool = rec.tool
	rec.tool = nil
	pcall(function()
		if tool and tool.Parent then tool:Destroy() end
	end)
end

local function weldPart(handle: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

-- Creates a clean faceted, ribbed, matte 3D botanical Spirit Herb pod Tool.
-- Strictly zero Neon, RGB <= 217, and CanBeDropped = false.
local function buildHeldPodTool(herbDef: any): Tool?
	local ok, toolOrErr = pcall(function(): Tool
		local pbr = getPbr()
		local mainCol = pbr.clampAlbedo(herbDef.color or Color3.fromRGB(118, 174, 126), false)
		local accentCol = pbr.clampAlbedo(herbDef.accentColor or Color3.fromRGB(82, 148, 98), false)
		local stemCol = pbr.clampAlbedo(Color3.fromRGB(92, 118, 68), false)

		local tool = Instance.new("Tool")
		tool.Name = "HerbPod_" .. tostring(herbDef.id)
		tool.ToolTip = string.format("[%s] %s (Vault-Protected)", tostring(herbDef.rarity), tostring(herbDef.name))
		tool.RequiresHandle = true
		tool.CanBeDropped = false
		tool.GripPos = Vector3.new(0, -0.35, 0)
		tool:SetAttribute("HeldHerbPodId", tostring(herbDef.id))
		tool:SetAttribute("HeldHerbPodRarity", tostring(herbDef.rarity))

		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(1.05, 1.45, 1.05)
		handle.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(45), 0)
		pbr.applySurface(handle, "TarosWarmPlaster", mainCol)
		handle.Anchored = false
		handle.CanCollide = false
		handle.CastShadow = false
		handle.Massless = true
		handle.Parent = tool

		-- 4 vertical botanical ribs around the faceted core
		for i = 1, 4 do
			local ang = ((i - 1) / 4) * math.pi * 2
			local rib = Instance.new("WedgePart")
			rib.Name = "PodRib_" .. tostring(i)
			rib.Size = Vector3.new(0.34, 1.28, 0.42)
			rib.CFrame = CFrame.new(math.cos(ang) * 0.46, -0.02, math.sin(ang) * 0.46) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
			pbr.applySurface(rib, "TarosBiomeLeaf", accentCol)
			rib.Anchored = false
			rib.CanCollide = false
			rib.CastShadow = false
			rib.Massless = true
			rib.Parent = tool
			weldPart(handle, rib)
		end

		-- 4 angled ribbed crown leaf bracts
		for i = 1, 4 do
			local ang = ((i - 1) / 4) * math.pi * 2 + math.rad(45)
			local bract = Instance.new("WedgePart")
			bract.Name = "PodBract_" .. tostring(i)
			bract.Size = Vector3.new(0.42, 0.24, 0.96)
			bract.CFrame = CFrame.new(math.cos(ang) * 0.48, 0.68, math.sin(ang) * 0.48) * CFrame.Angles(math.rad(-22), -ang + math.pi * 0.5, 0)
			pbr.applySurface(bract, "TarosBiomeLeaf", accentCol)
			bract.Anchored = false
			bract.CanCollide = false
			bract.CastShadow = false
			bract.Massless = true
			bract.Parent = tool
			weldPart(handle, bract)
		end

		-- Straight tapered stem
		local stem = Instance.new("Part")
		stem.Name = "PodStem"
		stem.Size = Vector3.new(0.20, 0.64, 0.20)
		stem.CFrame = CFrame.new(0, 0.95, 0)
		pbr.applySurface(stem, "TarosAgedTimber", stemCol)
		stem.Anchored = false
		stem.CanCollide = false
		stem.CastShadow = false
		stem.Massless = true
		stem.Parent = tool
		weldPart(handle, stem)

		return tool
	end)
	if ok then return toolOrErr end
	return nil
end

local function mountPodTool(player: Player, tool: Tool?)
	if not tool then return end
	local char = player.Character
	if char and char.Parent then
		tool.Parent = char
		return
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then tool.Parent = bp end
end

-- Idempotently returns any held Spirit Herb pod safely to profile.herbStorageBag.
-- Never drops on death or logout.
function HerbPodAndAwakeningService.autoVaultHeldPod(player: Player, reason: string?): (boolean, string?)
	local userId = player.UserId
	local rec = heldPods[userId]
	if not rec then return false, nil end
	heldPods[userId] = nil
	destroyPodTool(rec)

	local profile, _, session = getProfileAndRuntime(player)
	if profile then
		profile.herbStorageBag[rec.herbId] = (profile.herbStorageBag[rec.herbId] or 0) + 1
		if session then session.dirty = true end
	end

	local msg = string.format("%s was auto-vaulted safely into your Herb Vault (%s).", rec.name, tostring(reason or "protected"))
	if reason ~= "logout" then
		notifyPlayer(player, msg, Color3.fromRGB(142, 198, 152))
		syncPlayerState(player, false)
		pushHeldPodState(player, msg)
	end
	return true, msg
end

local EXPLICIT_GUARD_REASONS: { [string]: boolean } = {
	left_safe_zone = true,
	combat = true,
	grapple = true,
	boat_seat = true,
}

-- Auto-vaults any held 3D Spirit Herb pod if outside Safe Zone, in combat, seated, or explicit guard reason.
function HerbPodAndAwakeningService.enforceSafeZonePodGuard(player: Player, reason: string?): (boolean, string?)
	if not player or (typeof(player) ~= "Instance" and type(player) ~= "table") or type((player :: any).UserId) ~= "number" then return false, nil end
	local rec = heldPods[player.UserId]
	if not rec then return false, nil end
	if reason and EXPLICIT_GUARD_REASONS[reason] then return HerbPodAndAwakeningService.autoVaultHeldPod(player, reason) end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart ~= nil then return HerbPodAndAwakeningService.autoVaultHeldPod(player, "boat_seat") end
	local _, rt = getProfileAndRuntime(player)
	if isPlayerInCombat(rt) then return HerbPodAndAwakeningService.autoVaultHeldPod(player, "combat") end
	if not isPlayerInSafeZone(player) then return HerbPodAndAwakeningService.autoVaultHeldPod(player, "left_safe_zone") end
	return false, nil
end

local function bindCharacter(player: Player, character: Model)
	local userId = player.UserId
	disconnectDied(userId)
	disconnectSeated(userId)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		if hum.Died then diedConnections[userId] = hum.Died:Connect(function() HerbPodAndAwakeningService.autoVaultHeldPod(player, "death") end) end
		if hum.Seated then seatedConnections[userId] = hum.Seated:Connect(function(active: boolean, _currentSeatPart: BasePart?)
			if active then HerbPodAndAwakeningService.autoVaultHeldPod(player, "boat_seat") end
		end) end
	end
end

local function ensurePlayerHooks(player: Player)
	local userId = player.UserId
	if player.Character then bindCharacter(player, player.Character) end
	if not charAddedConnections[userId] and player.CharacterAdded then charAddedConnections[userId] = player.CharacterAdded:Connect(function(char: Model) bindCharacter(player, char) end) end
end

function HerbPodAndAwakeningService.getHeldPod(player: Player): HeldPodRecord? return heldPods[player.UserId] end

-- Grants a physical held 3D Spirit Herb pod into the player's hands (Safe Zone friendly).
-- If the player already holds a pod, the prior pod is auto-vaulted safely first.
function HerbPodAndAwakeningService.grantHeldPod(player: Player, herbId: string): (boolean, string, HeldPodRecord?)
	local sanitizer = getSanitizer()
	local cleanId = sanitizer.cleanString(herbId, 64)
	if not cleanId then return false, "Invalid Spirit Herb id.", nil end
	local herbDef = getHerbReg().get(cleanId)
	if not herbDef then return false, "Unknown Spirit Herb: " .. cleanId, nil end

	ensurePlayerHooks(player)

	local userId = player.UserId
	if heldPods[userId] then HerbPodAndAwakeningService.autoVaultHeldPod(player, "swap") end

	local tool = buildHeldPodTool(herbDef)
	mountPodTool(player, tool)

	local rec: HeldPodRecord = {
		herbId = herbDef.id,
		name = tostring(herbDef.name),
		rarity = tostring(herbDef.rarity),
		family = tostring(herbDef.family),
		tool = tool,
		grantedAt = os.clock(),
		inSafeZone = isPlayerInSafeZone(player),
	}
	heldPods[userId] = rec

	local msg = string.format("Holding [%s] %s (auto-vaults on death or logout).", rec.rarity, rec.name)
	notifyPlayer(player, msg, Color3.fromRGB(214, 188, 96))
	pushHeldPodState(player, msg)
	return true, msg, rec
end

-- Withdraws 1 physical Spirit Herb from profile.herbStorageBag into the player's hands.
-- Strictly requires Safe Zone + out of combat and runs inside withPlayerTxLock.
function HerbPodAndAwakeningService.holdPodFromVault(player: Player, herbId: string): (boolean, string, HeldPodRecord?)
	local sanitizer = getSanitizer()
	local cleanId = sanitizer.cleanString(herbId, 64)
	if not cleanId then return false, "Invalid Spirit Herb id.", nil end
	local userId = player.UserId
	local txOk, okRes, msgRes, recRes = sanitizer.withPlayerTxLock(userId, "HoldPod", function(): (boolean, string, HeldPodRecord?)
		local profile, rt, session = getProfileAndRuntime(player)
		if not profile then return false, "Player profile is not ready.", nil end
		if not isPlayerInSafeZone(player) then return false, "Move to a Safe Zone harbor to hold a physical Spirit Herb pod.", nil end
		if isPlayerInCombat(rt) then return false, "Cannot draw a Spirit Herb pod while in combat.", nil end
		local count = profile.herbStorageBag[cleanId] or 0
		if count <= 0 then return false, "You do not have a physical copy of this Spirit Herb in your Herb Vault.", nil end
		local herbDef = getHerbReg().get(cleanId)
		if not herbDef then return false, "Unknown Spirit Herb: " .. cleanId, nil end

		if heldPods[userId] then HerbPodAndAwakeningService.autoVaultHeldPod(player, "swap") end

		-- Re-read count after possible auto-vault swap of the same herbId
		local updatedCount = profile.herbStorageBag[cleanId] or 0
		if updatedCount <= 0 then return false, "You do not have a physical copy of this Spirit Herb in your Herb Vault.", nil end
		profile.herbStorageBag[cleanId] = if updatedCount > 1 then updatedCount - 1 else nil
		if session then session.dirty = true end

		ensurePlayerHooks(player)
		local tool = buildHeldPodTool(herbDef)
		mountPodTool(player, tool)

		local rec: HeldPodRecord = {
			herbId = herbDef.id,
			name = tostring(herbDef.name),
			rarity = tostring(herbDef.rarity),
			family = tostring(herbDef.family),
			tool = tool,
			grantedAt = os.clock(),
			inSafeZone = true,
		}
		heldPods[userId] = rec
		syncPlayerState(player, false)
		local msg = string.format("Drawing [%s] %s from your Herb Vault.", rec.rarity, rec.name)
		pushHeldPodState(player, msg)
		return true, msg, rec
	end)
	if not txOk then return false, "Please wait for your current transaction to finish.", nil end
	return okRes == true, tostring(msgRes), recRes
end

-- Consumes the currently held Spirit Herb pod via LoadoutExclusivityService inside withPlayerTxLock.
-- Enforces Safe Zone (when CombatService is wired) and out-of-combat exclusivity rules.
function HerbPodAndAwakeningService.eatHeldPod(player: Player): (boolean, string)
	local sanitizer = getSanitizer()
	local userId = player.UserId
	local txOk, okRes, msgRes = sanitizer.withPlayerTxLock(userId, "EatHeldPod", function()
		local rec = heldPods[userId]
		if not rec then return false, "You are not holding a Spirit Herb pod." end
		local profile, rt, session = getProfileAndRuntime(player)
		if not profile then return false, "Player profile is not ready." end
		if isPlayerInCombat(rt) then return false, "Cannot eat a Spirit Herb pod while in combat." end
		if deps.CombatService and type(deps.CombatService.isPlayerInSafeZone) == "function" then
			if not isPlayerInSafeZone(player) then return false, "Return to a Safe Zone harbor to consume your Spirit Herb pod safely." end
		end

		local les = deps.LoadoutExclusivityService
		if not les or type(les.consumePhysicalHerb) ~= "function" then return false, "LoadoutExclusivityService is unavailable." end

		-- Stage the held pod temporarily inside herbStorageBag so LoadoutExclusivityService
		-- executes its canonical single-active-herb + Mastery Archive logic atomically.
		local prevCount = profile.herbStorageBag[rec.herbId] or 0
		profile.herbStorageBag[rec.herbId] = prevCount + 1
		local consumeFn: (any, any, string) -> (boolean, any) = les.consumePhysicalHerb
		local consumed, consumeMsg = consumeFn(profile, rt, rec.herbId)
		if not consumed then
			-- Roll back staged count so the pod stays safely in hand (zero dup, zero loss).
			profile.herbStorageBag[rec.herbId] = if prevCount > 0 then prevCount else nil
			return false, tostring(consumeMsg)
		end

		heldPods[userId] = nil
		destroyPodTool(rec)
		if session then session.dirty = true end
		local msg = string.format("Consumed %s! %s", rec.name, tostring(consumeMsg))
		notifyPlayer(player, msg, Color3.fromRGB(118, 206, 146))
		syncPlayerState(player, true)
		pushHeldPodState(player, msg)
		return true, msg
	end)
	if not txOk then return false, "Please wait for your current transaction to finish." end
	return okRes == true, tostring(msgRes)
end

-- Stores the currently held Spirit Herb pod safely back into profile.herbStorageBag.
function HerbPodAndAwakeningService.storeHeldPod(player: Player): (boolean, string)
	local sanitizer = getSanitizer()
	local userId = player.UserId
	local txOk, okRes, msgRes = sanitizer.withPlayerTxLock(userId, "StoreHeldPod", function()
		local rec = heldPods[userId]
		if not rec then return false, "You are not holding a Spirit Herb pod." end
		local profile, _, session = getProfileAndRuntime(player)
		if not profile then return false, "Player profile is not ready." end

		heldPods[userId] = nil
		destroyPodTool(rec)
		profile.herbStorageBag[rec.herbId] = (profile.herbStorageBag[rec.herbId] or 0) + 1
		if session then session.dirty = true end

		local msg = string.format("Stored %s safely inside your Herb Vault.", rec.name)
		notifyPlayer(player, msg, Color3.fromRGB(142, 198, 214))
		syncPlayerState(player, false)
		pushHeldPodState(player, msg)
		return true, msg
	end)
	if not txOk then return false, "Please wait for your current transaction to finish." end
	return okRes == true, tostring(msgRes)
end

-- Returns a complete lore, move list, rarity, and awakening summary for the held pod (or optional herbId).
function HerbPodAndAwakeningService.inspectHeldPod(player: Player, overrideHerbId: string?): (boolean, any)
	local rec = heldPods[player.UserId]
	local herbId = if rec then rec.herbId else nil
	if overrideHerbId ~= nil then
		local clean = getSanitizer().cleanString(overrideHerbId, 64)
		if clean then herbId = clean end
	end
	if not herbId then return false, "You are not holding a Spirit Herb pod." end
	local herbDef = getHerbReg().get(herbId)
	if not herbDef then return false, "Unknown Spirit Herb." end

	local profile = getProfileAndRuntime(player)
	local trials = getAwakeningCfg().getTrialsForSource("herb", herbDef.id)
	local awakenedSummaries = {}
	for _, trial in ipairs(trials) do
		local unlocked = false
		if profile and typeof(profile.awakenedMoves) == "table" then unlocked = profile.awakenedMoves[trial.moveKey] == true end
		table.insert(awakenedSummaries, {
			moveKey = trial.moveKey,
			slotKey = trial.slotKey,
			awakenedTitle = trial.awakenedTitle,
			featLabel = trial.featLabel,
			unlocked = unlocked,
		})
	end

	local moves = herbDef.moves or {}
	local lore = string.format(
		"%s (%s · %s Family). M1 Style: %s (%d hits). Mobility: %s. Vault-protected while carried in Safe Zones.",
		tostring(herbDef.name),
		tostring(herbDef.rarity),
		tostring(herbDef.family),
		tostring(herbDef.m1Style),
		tonumber(herbDef.comboHits) or 5,
		tostring(herbDef.mobility)
	)
	local summary = {
		herbId = herbDef.id,
		name = tostring(herbDef.name),
		rarity = tostring(herbDef.rarity),
		family = tostring(herbDef.family),
		m1Style = tostring(herbDef.m1Style),
		mobility = tostring(herbDef.mobility),
		lore = lore,
		moves = {
			m1Name = tostring(moves.m1Name or "Strike"),
			z = tostring(moves.z or "Z Skill"),
			x = tostring(moves.x or "X Skill"),
			c = tostring(moves.c or "C Skill"),
			v = tostring(moves.v or "V Skill"),
			f = tostring(moves.f or "F Skill"),
			g = tostring(moves.g or "G Finisher"),
		},
		awakeningTrials = awakenedSummaries,
		autoVaultProtected = true,
	}

	fireGenreClient(player, {
		kind = "HeldPodInspect",
		summary = summary,
	})
	return true, summary
end

-- === OPEN-WORLD MOVE AWAKENING ([Move ★]) ===

local function getFeatCountForUser(userId: number, profile: any?, featKey: string): number
	local memMap = featProgressByUser[userId]
	local memVal = if memMap then (memMap[featKey] or 0) else 0
	local profVal = 0
	if profile and typeof(profile.awakeningFeatProgress) == "table" then profVal = tonumber(profile.awakeningFeatProgress[featKey]) or 0 end
	return math.max(memVal, profVal)
end

function HerbPodAndAwakeningService.recordAwakeningFeat(player: Player, featKey: string, amount: number?): number
	local sanitizer = getSanitizer()
	local cleanKey = sanitizer.cleanString(featKey, 64)
	if not cleanKey then return 0 end
	local addAmt = if amount == nil then 1 else amount
	if not sanitizer.isFiniteNumber(addAmt) or addAmt <= 0 then return getFeatCountForUser(player.UserId, getProfileAndRuntime(player), cleanKey) end
	local inc = math.floor(addAmt)
	if inc <= 0 then return getFeatCountForUser(player.UserId, getProfileAndRuntime(player), cleanKey) end

	local userId = player.UserId
	local profile, _, session = getProfileAndRuntime(player)
	local nextVal = getFeatCountForUser(userId, profile, cleanKey) + inc

	local memMap = featProgressByUser[userId]
	if not memMap then
		memMap = {}
		featProgressByUser[userId] = memMap
	end
	memMap[cleanKey] = nextVal

	if profile then
		profile.awakeningFeatProgress = profile.awakeningFeatProgress or {}
		profile.awakeningFeatProgress[cleanKey] = nextVal
		if session then session.dirty = true end
	end

	return nextVal
end

function HerbPodAndAwakeningService.getAwakeningProgress(player: Player, moveKey: string): AwakeningProgress
	local cfg = getAwakeningCfg()
	local trial = cfg.getTrial(moveKey)
	local profile = getProfileAndRuntime(player)
	if not trial or not profile then
		return {
			moveKey = tostring(moveKey),
			unlocked = false,
			trial = trial,
			proficiencyPct = 0,
			proficiencyRank = 1,
			featCount = 0,
			featTarget = if trial then trial.featTarget else 0,
			canAwaken = false,
		}
	end

	local unlocked = profile.awakenedMoves[trial.moveKey] == true
	local profPct = math.clamp(tonumber(profile.moveProficiency[trial.moveKey]) or 0, 0, 100)
	local profRank = cfg.getProficiencyRank(profPct)
	local featCount = getFeatCountForUser(player.UserId, profile, trial.featKey)
	local canAwaken = not unlocked and profRank >= trial.proficiencyRank and profPct >= trial.proficiencyPctReq and featCount >= trial.featTarget

	return {
		moveKey = trial.moveKey,
		unlocked = unlocked,
		trial = trial,
		proficiencyPct = profPct,
		proficiencyRank = profRank,
		featCount = featCount,
		featTarget = trial.featTarget,
		canAwaken = canAwaken,
	}
end

function HerbPodAndAwakeningService.tryAwakenMove(player: Player, moveKey: string): (boolean, string)
	local sanitizer = getSanitizer()
	local cleanKey = sanitizer.cleanString(moveKey, 96)
	if not cleanKey then return false, "Invalid move key." end

	local userId = player.UserId
	local txOk, okRes, msgRes = sanitizer.withPlayerTxLock(userId, "AwakenMove", function()
		local cfg = getAwakeningCfg()
		local trial = cfg.getTrial(cleanKey)
		if not trial then return false, "No awakening trial exists for this move." end
		local profile, _, session = getProfileAndRuntime(player)
		if not profile then return false, "Player profile is not ready." end
		if profile.awakenedMoves[trial.moveKey] == true then return false, trial.awakenedTitle .. " is already awakened." end

		local profPct = math.clamp(tonumber(profile.moveProficiency[trial.moveKey]) or 0, 0, 100)
		local profRank = cfg.getProficiencyRank(profPct)
		if profRank < trial.proficiencyRank or profPct < trial.proficiencyPctReq then return false, string.format("Requires Rank V Proficiency (%d%% / %d%%) for %s.", math.floor(profPct), trial.proficiencyPctReq, trial.moveName) end

		local featCount = getFeatCountForUser(userId, profile, trial.featKey)
		if featCount < trial.featTarget then return false, string.format("Open-world feat incomplete (%d / %d): %s", featCount, trial.featTarget, trial.featLabel) end

		profile.awakenedMoves[trial.moveKey] = true
		if session then session.dirty = true end

		local msg = string.format("Awakened %s! (+%d%% DMG, -%d%% CD)", trial.awakenedTitle, math.floor((trial.dmgMult - 1) * 100 + 0.5), math.floor((1 - trial.cdMult) * 100 + 0.5))
		notifyPlayer(player, msg, Color3.fromRGB(214, 188, 72))
		syncPlayerState(player, false)
		fireGenreClient(player, {
			kind = "AwakeningResult",
			ok = true,
			moveKey = trial.moveKey,
			awakenedTitle = trial.awakenedTitle,
			message = msg,
		})
		return true, msg
	end)
	if not txOk then return false, "Please wait for your current transaction to finish." end
	if not okRes then fireGenreClient(player, {
		kind = "AwakeningResult",
		ok = false,
		moveKey = cleanKey,
		message = tostring(msgRes),
	}) end
	return okRes == true, tostring(msgRes)
end

function HerbPodAndAwakeningService.getAwakenedMoveBonus(profile: any, moveKey: string): MoveAwakeningConfig.AwakenedMoveBonus return getAwakeningCfg().getBonusForProfile(profile, moveKey) end

local function hasActiveInUseLock(player: Player, session: any, skillHint: string?, powerHint: string?): boolean
	if session ~= nil and session.activeCastingUid ~= nil then return true end
	local cdSvc = (deps :: any).AbilityCooldownService
	if not cdSvc and script.Parent then
		local mod = script.Parent:FindFirstChild("AbilityCooldownService")
		if mod then
			local okReq, svc = pcall(require, mod)
			if okReq then cdSvc = svc end
		end
	end
	if cdSvc then
		if type(cdSvc.isInUse) == "function" then
			local candidates: { string } = {}
			if type(skillHint) == "string" and skillHint ~= "" then
				table.insert(candidates, skillHint)
				local slotKey = string.match(skillHint, "([^:]+)$")
				if type(powerHint) == "string" and powerHint ~= "" then
					table.insert(candidates, powerHint .. ":" .. skillHint)
					if slotKey and slotKey ~= "" then
						local upperSlotKey = string.upper(slotKey)
						table.insert(candidates, powerHint .. ":" .. slotKey)
						table.insert(candidates, "herb:" .. powerHint .. ":" .. slotKey)
						table.insert(candidates, "pathway:" .. powerHint .. ":" .. slotKey)
						table.insert(candidates, "Slot2_" .. powerHint .. "_" .. slotKey)
						table.insert(candidates, "Slot4_" .. powerHint .. "_" .. slotKey)
						if upperSlotKey ~= slotKey then
							table.insert(candidates, "Slot2_" .. powerHint .. "_" .. upperSlotKey)
							table.insert(candidates, "Slot4_" .. powerHint .. "_" .. upperSlotKey)
						end
					end
				end
				if slotKey and slotKey ~= "" and slotKey ~= skillHint then table.insert(candidates, slotKey) end
			end
			for _, uid in ipairs(candidates) do
				local okUse, active = pcall(cdSvc.isInUse, player, uid)
				if okUse and active == true then return true end
			end
		end
		if type(cdSvc.isInUseLock) == "function" then
			local okCheck, locked = pcall(cdSvc.isInUseLock, player, skillHint)
			if okCheck and locked == true then return true end
		end
		if type(cdSvc.hasAnyInUseLock) == "function" then
			local okAny, anyLocked = pcall(cdSvc.hasAnyInUseLock, player)
			if okAny and anyLocked == true then return true end
		end
		if type(cdSvc.getInUseLock) == "function" and skillHint then
			local okGet, lockVal = pcall(cdSvc.getInUseLock, player, skillHint)
			if okGet and lockVal then return true end
		end
	end
	return false
end

function HerbPodAndAwakeningService.isMoveAwakenedEnabled(profile: any, powerId: string?, moveKey: string?): boolean
	if typeof(profile) ~= "table" then return true end
	local toggles = profile.awakenedMoveToggles
	if typeof(toggles) ~= "table" then return true end
	if type(powerId) == "string" and powerId ~= "" and typeof(toggles[powerId]) == "table" then
		if type(moveKey) == "string" and moveKey ~= "" then
			local explicit = toggles[powerId][moveKey]
			if explicit == false then
				return false
			elseif explicit == true then
				return true
			end
		end
	end
	return true
end

-- Stores per-move [* AWAKENED] <-> [BASE] toggle in profile.awakenedMoveToggles.
-- Rejects mid-cast changes whenever AbilityCooldownService holds an InUseLock.
function HerbPodAndAwakeningService.setMoveAwakenedToggle(player: Player, powerId: string, moveKey: string, enabled: boolean): (boolean, string)
	local sanitizer = getSanitizer()
	local cleanPower = sanitizer.cleanString(powerId, 64)
	local cleanMove = sanitizer.cleanString(moveKey, 96)
	if not cleanPower or not cleanMove then return false, "Invalid powerId or moveKey." end
	if type(enabled) ~= "boolean" then return false, "Invalid enabled flag." end

	local profile, session = getProfileAndRuntime(player)
	if not profile or not session then return false, "No active profile." end

	if hasActiveInUseLock(player, session, cleanMove, cleanPower) then
		local msg = "Cannot toggle move awakening while a skill is in use (InUseLock active)."
		notifyPlayer(player, msg, Color3.fromRGB(217, 132, 132))
		return false, msg
	end

	local okRes = false
	local msgRes = "Transaction busy."
	sanitizer.withPlayerTxLock(player.UserId, "ToggleMoveAwakened", function()
		profile.awakenedMoveToggles = profile.awakenedMoveToggles or {}
		local bucket = profile.awakenedMoveToggles[cleanPower]
		if typeof(bucket) ~= "table" then
			bucket = {}
			profile.awakenedMoveToggles[cleanPower] = bucket
		end
		bucket[cleanMove] = enabled
		session.dirty = true
		okRes = true
		msgRes = if enabled then string.format("%s [%s]: ★ AWAKENED", cleanPower, cleanMove) else string.format("%s [%s]: BASE", cleanPower, cleanMove)
		syncPlayerState(player, false)
	end)

	fireGenreClient(player, {
		kind = "AwakenedMoveToggleResult",
		ok = okRes,
		powerId = cleanPower,
		moveKey = cleanMove,
		enabled = enabled,
		message = msgRes,
	})
	notifyPlayer(player, msgRes, if okRes then Color3.fromRGB(214, 186, 98) else Color3.fromRGB(217, 132, 132))
	return okRes, msgRes
end

-- === GenreAction DISPATCHER ===

function HerbPodAndAwakeningService.handleGenreAction(player: Player, payload: any): (boolean, boolean, any)
	local sanitizer = getSanitizer()
	if not sanitizer.assertSafeTable(payload, 3, 16) then return false, false, "Invalid payload." end
	local action = sanitizer.cleanString(payload.action, 32)
	if not action then return false, false, "Missing action." end

	local isOurs = (action == "HoldPod" or action == "EatHeldPod" or action == "StoreHeldPod" or action == "InspectHeldPod" or action == "AwakenMove" or action == "ToggleMoveAwakened")
	if not isOurs then return false, false, nil end

	if not sanitizer.checkRateLimit("genre_pod", player.UserId, 10, 1.0) then return true, false, "Action rate limit exceeded. Please slow down." end

	if action == "HoldPod" then
		local herbId = sanitizer.cleanString(payload.herbId, 64)
		if not herbId then return true, false, "Missing herbId." end
		local ok, msg, rec = HerbPodAndAwakeningService.holdPodFromVault(player, herbId)
		return true, ok, if ok then serializePodRecord(rec) else msg
	elseif action == "EatHeldPod" then
		local ok, msg = HerbPodAndAwakeningService.eatHeldPod(player)
		return true, ok, msg
	elseif action == "StoreHeldPod" then
		local ok, msg = HerbPodAndAwakeningService.storeHeldPod(player)
		return true, ok, msg
	elseif action == "InspectHeldPod" then
		local overrideId = if payload.herbId ~= nil then sanitizer.cleanString(payload.herbId, 64) else nil
		local ok, data = HerbPodAndAwakeningService.inspectHeldPod(player, overrideId)
		return true, ok, data
	elseif action == "AwakenMove" then
		local moveKey = sanitizer.cleanString(payload.moveKey, 96)
		if not moveKey then return true, false, "Missing moveKey." end
		local ok, msg = HerbPodAndAwakeningService.tryAwakenMove(player, moveKey)
		return true, ok, msg
	elseif action == "ToggleMoveAwakened" then
		local powerId = sanitizer.cleanString(payload.powerId or payload.sourceId, 64)
		local moveKey = sanitizer.cleanString(payload.moveKey or payload.slotKey, 96)
		if not powerId or not moveKey or type(payload.enabled) ~= "boolean" then return true, false, "Invalid ToggleMoveAwakened payload." end
		local ok, msg = HerbPodAndAwakeningService.setMoveAwakenedToggle(player, powerId, moveKey, payload.enabled)
		return true, ok, msg
	end

	return false, false, nil
end

function HerbPodAndAwakeningService.clearPlayer(playerOrUserId: any)
	local player: Player? = nil
	local userId: number? = nil
	if type(playerOrUserId) == "number" then
		userId = playerOrUserId
		if Players and type(Players.GetPlayerByUserId) == "function" then
			local ok, found = pcall(Players.GetPlayerByUserId, Players, userId)
			if ok and found then player = found end
		end
	elseif (typeof(playerOrUserId) == "Instance" or type(playerOrUserId) == "table") and type((playerOrUserId :: any).UserId) == "number" then
		player = playerOrUserId :: Player
		userId = (playerOrUserId :: any).UserId
	else
		return
	end
	if not userId then return end
	if player then
		HerbPodAndAwakeningService.autoVaultHeldPod(player, "logout")
	else
		local rec = heldPods[userId]
		if rec then
			heldPods[userId] = nil
			destroyPodTool(rec)
		end
	end
	disconnectDied(userId)
	disconnectSeated(userId)
	local charConn = charAddedConnections[userId]
	if charConn then
		charAddedConnections[userId] = nil
		pcall(function() charConn:Disconnect() end)
	end
	featProgressByUser[userId] = nil
	heldPods[userId] = nil
end

function HerbPodAndAwakeningService.init(serviceDeps: ServiceDeps?)
	if serviceDeps then
		if serviceDeps.PlayerDataService ~= nil then deps.PlayerDataService = serviceDeps.PlayerDataService end
		if serviceDeps.LoadoutExclusivityService ~= nil then deps.LoadoutExclusivityService = serviceDeps.LoadoutExclusivityService end
		if serviceDeps.CombatService ~= nil then deps.CombatService = serviceDeps.CombatService end
		if serviceDeps.WorldBuilder ~= nil then deps.WorldBuilder = serviceDeps.WorldBuilder end
		if serviceDeps.Remotes ~= nil then deps.Remotes = serviceDeps.Remotes end
		if serviceDeps.SpiritHerbRegistry ~= nil then deps.SpiritHerbRegistry = serviceDeps.SpiritHerbRegistry end
		if serviceDeps.MoveAwakeningConfig ~= nil then deps.MoveAwakeningConfig = serviceDeps.MoveAwakeningConfig end
		if serviceDeps.PbrPalette ~= nil then deps.PbrPalette = serviceDeps.PbrPalette end
		if serviceDeps.RemoteSanitizer ~= nil then deps.RemoteSanitizer = serviceDeps.RemoteSanitizer end
	end
	if not playerRemovingConn and Players and Players.PlayerRemoving then playerRemovingConn = Players.PlayerRemoving:Connect(function(player: Player) HerbPodAndAwakeningService.clearPlayer(player) end) end
end

return HerbPodAndAwakeningService
