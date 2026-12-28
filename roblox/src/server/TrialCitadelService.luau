--!strict
-- TrialCitadelService: 100% Humanoid 5-Wave Order Trial Citadels
-- Locations: #8 Iron Bastion (Sea 1), Sea2_08 Mirage Colosseum (Sea 2), Sea3_06 Obsidian Abyss (Sea 3)
-- Uses QuickBvhZone for lobby ring checks (0 physics GetPartsInPart/.Touched).
-- Teleports returning squads 25 studs outside the lobby ring and requires explicit "ReadyCitadel" (no auto-re-entry).
-- Clamps bonus Tarots to 0 when PlayerLevel > SeaLevelCap + 200.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrialCitadelConfig = require(Shared:WaitForChild("TrialCitadelConfig"))
local QuickBvhZone = require(Shared:WaitForChild("QuickBvhZone"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type ServiceDeps = {
	PlayerDataService: any?,
	Remotes: any?,
	RemoteSanitizer: any?,
	clockFn: (() -> number)?,
	teleportFn: ((Player, Vector3) -> ())?,
	spawnEnemyFn: ((TrialCitadelConfig.CitadelDef, TrialCitadelConfig.WaveDef, Vector3, number) -> any?)?,
}

export type ActiveCitadelRun = {
	citadelId: string,
	seaId: number,
	startedAt: number,
	waveIndex: number,
	totalWaves: number,
	participants: { [number]: Player },
	aliveEnemies: { [string]: any },
	aliveCount: number,
	completed: boolean,
}

export type CitadelResult = {
	ok: boolean,
	reason: string?,
	citadelId: string?,
	grade: TrialCitadelConfig.GradeId?,
	elapsedSec: number?,
	bonusTarots: number?,
	veritsEarned: number?,
	auraEarned: number?,
	exitPos: Vector3?,
}

local TrialCitadelService = {}

local deps: ServiceDeps = {}
local lobbyBvh = QuickBvhZone.new(nil)
local readyByCitadel: { [string]: { [number]: number } } = {}
local activeRuns: { [string]: ActiveCitadelRun } = {}
local playerActiveCitadel: { [number]: string } = {}
local enemyCounter = 0
local citadelsFolder: Folder? = nil
local initialized = false

local function nowClock(): number
	if deps.clockFn then
		return deps.clockFn()
	end
	return os.clock()
end

local function getSanitizer(): any
	return deps.RemoteSanitizer or RemoteSanitizer
end

local function getRemotes(): any
	return deps.Remotes or Remotes
end

local function getPds(): any?
	if deps.PlayerDataService then
		return deps.PlayerDataService
	end
	local mod = script.Parent and script.Parent:FindFirstChild("PlayerDataService")
	if not mod then
		return nil
	end
	local ok, svc = pcall(require, mod)
	return if ok then svc else nil
end

local function notify(player: Player, text: string, color: Color3?)
	local pds = getPds()
	if pds and type(pds.notify) == "function" then
		pcall(pds.notify, player, text, color)
	end
end

local function syncClient(player: Player)
	local pds = getPds()
	if pds and type(pds.syncClient) == "function" then
		pcall(pds.syncClient, player)
	end
end

local function getSession(player: Player): any?
	local pds = getPds()
	if pds and type(pds.getSession) == "function" then
		local ok, sess = pcall(pds.getSession, player)
		if ok then
			return sess
		end
	end
	return nil
end

local function getPlayerPos(player: Player): Vector3?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function teleportPlayer(player: Player, pos: Vector3)
	if deps.teleportFn then
		deps.teleportFn(player, pos)
		return
	end
	local char = player.Character
	if char then
		pcall(function()
			char:PivotTo(CFrame.new(pos))
		end)
	end
end

local function buildLobbyBvh()
	lobbyBvh = QuickBvhZone.new(nil)
	for _, def in ipairs(TrialCitadelConfig.CITADELS) do
		lobbyBvh:addCylinder(def.id, def.center, def.lobbyRadius, 120, 10, 0, "TrialCitadelLobby", def)
	end
	lobbyBvh:build()
end

buildLobbyBvh()

local function getOrCreateFolder(): Folder?
	if citadelsFolder and citadelsFolder.Parent then
		return citadelsFolder
	end
	local ok, ws = pcall(function()
		return Workspace
	end)
	if not ok or not ws then
		return nil
	end
	local existing = ws:FindFirstChild("TrialCitadelHostiles")
	if existing and existing:IsA("Folder") then
		citadelsFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "TrialCitadelHostiles"
	f.Parent = ws
	citadelsFolder = f
	return f
end

-- Spawns a strictly Humanoid matte SmoothPlastic hostile (0 Neon, 0 legacy Sound, RGB <= 217)
local function spawnDefaultHumanoidEnemy(
	def: TrialCitadelConfig.CitadelDef,
	wave: TrialCitadelConfig.WaveDef,
	pos: Vector3,
	slotIdx: number
): any
	enemyCounter += 1
	local enemyId = string.format("citadel_npc_%d", enemyCounter)
	local isCommander = wave.isCommanderWave and slotIdx == 1
	local maxHp = math.floor(140 * wave.hpMult * (if isCommander then 2.2 else 1.0))

	local folder = getOrCreateFolder()
	if not folder then
		return { id = enemyId, isHumanoid = true, isCommander = isCommander, hp = maxHp, maxHp = maxHp, position = pos }
	end

	local npc = Instance.new("Model")
	npc.Name = if isCommander then "OrderCommander" else wave.archetype
	npc:SetAttribute("TrialCitadelId", def.id)
	npc:SetAttribute("CitadelEnemyId", enemyId)
	npc:SetAttribute("IsHumanoidHostile", true)
	npc:SetAttribute("IsCommander", isCommander)

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2, 2, 1)
	hrp.Transparency = 1
	hrp.CanCollide = false
	hrp.Anchored = false
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
	hrp.Parent = npc

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = if isCommander then Vector3.new(2.5, 2.5, 1.3) else Vector3.new(2, 2, 1)
	torso.Material = Enum.Material.SmoothPlastic
	torso.Color = if isCommander then Color3.fromRGB(142, 46, 52) else Color3.fromRGB(64, 72, 86)
	torso.CanCollide = false
	torso.CFrame = hrp.CFrame
	torso.Parent = npc

	local weldTorso = Instance.new("WeldConstraint")
	weldTorso.Part0 = hrp
	weldTorso.Part1 = torso
	weldTorso.Parent = torso

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.25, 1.25, 1.25)
	head.Material = Enum.Material.SmoothPlastic
	head.Color = Color3.fromRGB(196, 168, 140)
	head.CanCollide = false
	head.CFrame = hrp.CFrame * CFrame.new(0, 1.8, 0)
	head.Parent = npc

	local weldHead = Instance.new("WeldConstraint")
	weldHead.Part0 = hrp
	weldHead.Part1 = head
	weldHead.Parent = head

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = maxHp
	hum.Health = maxHp
	hum.Parent = npc

	-- Matte HDR-capped nameplate (Brightness <= 1.0, LightInfluence >= 0.25, TextStrokeTransparency = 1)
	local bb = Instance.new("BillboardGui")
	bb.Name = "UnitPlate"
	bb.Size = UDim2.new(0, 140, 0, 26)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 120
	bb.Brightness = 0.85
	bb.LightInfluence = 0.35
	bb.AlwaysOnTop = false
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextColor3 = Color3.fromRGB(214, 210, 198)
	lbl.TextStrokeTransparency = 1
	lbl.Text = if isCommander then "Order Commander" else wave.archetype
	lbl.Parent = bb

	npc.PrimaryPart = hrp
	npc.Parent = folder

	hum.Died:Connect(function()
		TrialCitadelService.onWaveEnemyDefeated(def.id, enemyId)
		task.delay(0.6, function()
			if npc.Parent then
				npc:Destroy()
			end
		end)
	end)

	return {
		id = enemyId,
		model = npc,
		isHumanoid = true,
		isCommander = isCommander,
		hp = maxHp,
		maxHp = maxHp,
		position = pos,
	}
end

local function fireCitadelEvent(player: Player, payload: { [string]: any })
	local rem = getRemotes()
	if not rem or type(rem.getEvent) ~= "function" then
		return
	end
	local ok, ev = pcall(rem.getEvent, "GenreAction")
	if ok and ev and type(ev.FireClient) == "function" then
		pcall(function()
			ev:FireClient(player, payload)
		end)
	end
end

local function destroyRunEnemies(run: ActiveCitadelRun)
	for _, entry in pairs(run.aliveEnemies) do
		if typeof(entry) == "table" and entry.model and typeof(entry.model) == "Instance" then
			pcall(function()
				entry.model:Destroy()
			end)
		end
	end
	table.clear(run.aliveEnemies)
	run.aliveCount = 0
end

local function spawnWave(run: ActiveCitadelRun, def: TrialCitadelConfig.CitadelDef)
	local wave = def.waves[run.waveIndex]
	if not wave then
		return
	end
	local positions = TrialCitadelConfig.generateRadialSpawnPositions(
		def.center,
		wave.enemyCount,
		wave.spawnRingRadius,
		(run.waveIndex - 1) * 0.45
	)
	run.aliveEnemies = {}
	run.aliveCount = 0
	for i, pos in ipairs(positions) do
		local spawned = if deps.spawnEnemyFn
			then deps.spawnEnemyFn(def, wave, pos, i)
			else spawnDefaultHumanoidEnemy(def, wave, pos, i)
		local enemyId = if typeof(spawned) == "table" and type(spawned.id) == "string"
			then spawned.id
			else string.format("citadel_%s_w%d_%d", def.id, run.waveIndex, i)
		run.aliveEnemies[enemyId] = spawned or { id = enemyId, isHumanoid = true, position = pos }
		run.aliveCount += 1
	end
	for _, p in pairs(run.participants) do
		notify(p, string.format("%s — %s (%d Hostiles)", def.aliasName, wave.label, run.aliveCount), Color3.fromRGB(210, 178, 92))
		fireCitadelEvent(p, {
			kind = "CitadelWaveState",
			citadelId = def.id,
			waveIndex = run.waveIndex,
			totalWaves = run.totalWaves,
			aliveCount = run.aliveCount,
			label = wave.label,
		})
	end
end

local function ejectSquadOutsideLobby(def: TrialCitadelConfig.CitadelDef, participants: { [number]: Player })
	local idx = 0
	local total = 0
	for _ in pairs(participants) do
		total += 1
	end
	for userId, p in pairs(participants) do
		local angle = if total > 1 then (idx / total) * (math.pi * 2) else 0
		local exitPos = TrialCitadelConfig.getExitPosition(def, angle)
		teleportPlayer(p, exitPos)
		playerActiveCitadel[userId] = nil
		if readyByCitadel[def.id] then
			readyByCitadel[def.id][userId] = nil
		end
		idx += 1
	end
end

function TrialCitadelService.isInLobbyRing(citadelId: string, pos: Vector3): boolean
	return lobbyBvh:queryContains(citadelId, pos.X, pos.Y, pos.Z)
end

function TrialCitadelService.queryLobbyAt(pos: Vector3): TrialCitadelConfig.CitadelDef?
	local hit = lobbyBvh:queryFirst(pos.X, pos.Y, pos.Z)
	if hit and hit.meta then
		return hit.meta :: TrialCitadelConfig.CitadelDef
	end
	return nil
end

function TrialCitadelService.getActiveRun(citadelId: string): ActiveCitadelRun?
	return activeRuns[citadelId]
end

function TrialCitadelService.isPlayerReady(citadelId: string, userId: number): boolean
	local bucket = readyByCitadel[citadelId]
	return bucket ~= nil and bucket[userId] ~= nil
end

function TrialCitadelService.readyCitadel(player: Player, citadelId: string): CitadelResult
	local san = getSanitizer()
	local cleanId = san.cleanString(citadelId, 64)
	if not cleanId then
		return { ok = false, reason = "Invalid citadel id" }
	end
	local def = TrialCitadelConfig.getById(cleanId)
	if not def then
		return { ok = false, reason = "Unknown Trial Citadel" }
	end
	if activeRuns[cleanId] ~= nil then
		return { ok = false, reason = "Trial Citadel already in progress" }
	end

	local pos = getPlayerPos(player)
	if not pos then
		return { ok = false, reason = "Character must be spawned to enter the Trial Citadel" }
	end
	if not TrialCitadelService.isInLobbyRing(cleanId, pos) then
		return { ok = false, reason = "Step inside the Trial Citadel lobby ring and press ReadyCitadel" }
	end

	local bucket = readyByCitadel[cleanId]
	if not bucket then
		bucket = {}
		readyByCitadel[cleanId] = bucket
	end
	local now = nowClock()
	bucket[player.UserId] = now

	local run: ActiveCitadelRun = {
		citadelId = def.id,
		seaId = def.seaId,
		startedAt = now,
		waveIndex = 1,
		totalWaves = TrialCitadelConfig.TOTAL_WAVES,
		participants = { [player.UserId] = player },
		aliveEnemies = {},
		aliveCount = 0,
		completed = false,
	}
	activeRuns[def.id] = run
	playerActiveCitadel[player.UserId] = def.id
	spawnWave(run, def)

	return {
		ok = true,
		citadelId = def.id,
	}
end

local function completeRun(def: TrialCitadelConfig.CitadelDef, run: ActiveCitadelRun)
	if run.completed then
		return
	end
	run.completed = true
	destroyRunEnemies(run)
	activeRuns[def.id] = nil

	local elapsedSec = math.max(0, nowClock() - run.startedAt)
	local grade = TrialCitadelConfig.gradeClearTime(elapsedSec)
	local mult = TrialCitadelConfig.GRADE_TAROT_MULT[grade] or 0.70
	local san = getSanitizer()

	local idx = 0
	local total = 0
	for _ in pairs(run.participants) do
		total += 1
	end

	for userId, p in pairs(run.participants) do
		local exitAngle = if total > 1 then (idx / total) * (math.pi * 2) else 0
		local exitPos = TrialCitadelConfig.getExitPosition(def, exitAngle)
		local bonusTarots = 0
		local veritsEarned = 0
		local auraEarned = 0

		san.withPlayerTxLock(userId, "TrialCitadelReward", function()
			local sess = getSession(p)
			local profile = sess and sess.profile
			if profile then
				local lvl = tonumber(profile.level) or 1
				bonusTarots = TrialCitadelConfig.computeBonusTarots(def.id, grade, lvl)
				veritsEarned = math.floor(def.baseVeritReward * mult + 0.5)
				auraEarned = math.floor(def.baseAuraReward * mult + 0.5)

				profile.verits = (tonumber(profile.verits) or 0) + veritsEarned
				if bonusTarots > 0 then
					profile.tarots = (tonumber(profile.tarots) or 0) + bonusTarots
				end
				profile.aura = (tonumber(profile.aura) or 0) + auraEarned
				sess.dirty = true
				syncClient(p)
			end
			return true
		end)

		teleportPlayer(p, exitPos)
		playerActiveCitadel[userId] = nil
		if readyByCitadel[def.id] then
			readyByCitadel[def.id][userId] = nil
		end

		local msg = if bonusTarots > 0
			then string.format("%s Cleared! Grade %s (%.1fs) · +%d Tarots, +%d V|", def.aliasName, grade, elapsedSec, bonusTarots, veritsEarned)
			else string.format("%s Cleared! Grade %s (%.1fs) · +%d V| (Bonus Tarots clamped above Lv %d)", def.aliasName, grade, elapsedSec, veritsEarned, def.seaLevelCap + TrialCitadelConfig.SMURF_LEVEL_MARGIN)
		notify(p, msg, Color3.fromRGB(214, 186, 98))
		fireCitadelEvent(p, {
			kind = "CitadelCompleted",
			citadelId = def.id,
			grade = grade,
			elapsedSec = elapsedSec,
			bonusTarots = bonusTarots,
			veritsEarned = veritsEarned,
			auraEarned = auraEarned,
			exitPos = exitPos,
			requiresExplicitReady = true,
		})
		idx += 1
	end
end

function TrialCitadelService.onWaveEnemyDefeated(citadelId: string, enemyId: string): (boolean, string?)
	local run = activeRuns[citadelId]
	if not run or run.completed then
		return false, "No active run"
	end
	if not run.aliveEnemies[enemyId] then
		return false, "Unknown enemy id"
	end
	run.aliveEnemies[enemyId] = nil
	run.aliveCount = math.max(0, run.aliveCount - 1)

	if run.aliveCount == 0 then
		local def = TrialCitadelConfig.getById(citadelId)
		if not def then
			activeRuns[citadelId] = nil
			return false, "Missing citadel def"
		end
		if run.waveIndex >= run.totalWaves then
			completeRun(def, run)
			return true, "COMPLETED"
		else
			run.waveIndex += 1
			spawnWave(run, def)
			return true, "NEXT_WAVE"
		end
	end
	return true, "ENEMY_DEFEATED"
end

function TrialCitadelService.leaveCitadel(player: Player): CitadelResult
	local cid = playerActiveCitadel[player.UserId]
	if not cid then
		return { ok = false, reason = "Not in a Trial Citadel" }
	end
	local def = TrialCitadelConfig.getById(cid)
	local run = activeRuns[cid]
	local exitPos: Vector3? = nil
	if def then
		exitPos = TrialCitadelConfig.getExitPosition(def, 0)
		teleportPlayer(player, exitPos)
	end
	playerActiveCitadel[player.UserId] = nil
	if readyByCitadel[cid] then
		readyByCitadel[cid][player.UserId] = nil
	end
	if run then
		run.participants[player.UserId] = nil
		if next(run.participants) == nil then
			destroyRunEnemies(run)
			activeRuns[cid] = nil
		end
	end
	return { ok = true, citadelId = cid, exitPos = exitPos }
end

function TrialCitadelService.clearPlayer(playerOrUserId: Player | number)
	local userId = if typeof(playerOrUserId) == "number" then playerOrUserId else playerOrUserId.UserId
	local cid = playerActiveCitadel[userId]
	playerActiveCitadel[userId] = nil
	for _, bucket in pairs(readyByCitadel) do
		bucket[userId] = nil
	end
	if cid then
		local run = activeRuns[cid]
		if run then
			run.participants[userId] = nil
			if next(run.participants) == nil then
				destroyRunEnemies(run)
				activeRuns[cid] = nil
			end
		end
	end
end

function TrialCitadelService.init(customDeps: ServiceDeps?)
	if customDeps then
		for k, v in pairs(customDeps) do
			(deps :: any)[k] = v
		end
	end
	buildLobbyBvh()
	if initialized then
		return
	end
	initialized = true
	pcall(function()
		Players.PlayerRemoving:Connect(function(player)
			TrialCitadelService.clearPlayer(player)
		end)
	end)
end

-- Helper exposed for tests / cleanup
function TrialCitadelService._resetForTests()
	for _, run in pairs(activeRuns) do
		destroyRunEnemies(run)
	end
	table.clear(activeRuns)
	table.clear(readyByCitadel)
	table.clear(playerActiveCitadel)
	deps = {}
	buildLobbyBvh()
end

return TrialCitadelService
