--!strict
-- Sea Danger Zones, Combat Humanoid Fleets & Deterministic Weather Service (Checkpoint 4):
--   * Tier 0 (Safe Harbor < 450st): Calm weather + PvP shield
--   * Tier 1-2 (Corsair Skiff), Tier 3-4 (Corsair Gunboat), Tier 5-6 / Full Moon (Ghost Man-o'-War)
--   * Destructible Hull HP + non-glowing HullHpBillboard (TextStrokeTransparency = 1)
--   * Telegraphed AI broadsides (respects Ship_NightSchooner -45% aggro & Safe Harbor shield)
--   * 0.5x recalibrated Naval Tarot Chest drop (0.175 + weather stormLootBonus) + Phials + Quest credit
--   * Deterministic 5-cell WeatherSync + telegraphed storm lightning (negated by Crystal ships)
--   * ZERO wild creatures/animals — 100% humanoid crews only! All 3D RGB <= 217.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))
local SeaWeatherConfig = require(Shared:WaitForChild("SeaWeatherConfig"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local QuickBvhZone = require(Shared:WaitForChild("QuickBvhZone"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local UPDATE_INTERVAL_SEC = 1.0
local MAX_ACTIVE_PATROLS = 6
local MAX_WRECKAGE_BUOYS = 8
local WRECKAGE_BUOY_TTL_SEC = 180
local WRECKAGE_DESPAWN_DIST = 720
local PATROL_DESPAWN_DIST = 680
local BASE_AGGRO_RADIUS = 220
local BASE_CHEST_DROP_CHANCE = 0.175 -- 0.5x recalibrated rate (A1/A2)

local VORTEX_CELL_SIZE = 760
local VORTEX_CORE_MIN = 35
local VORTEX_CORE_MAX = 65
local VORTEX_OUTER_MIN = 160
local VORTEX_OUTER_MAX = 240

local CONTRABAND_HEAT_MAX = 100
local CONTRABAND_HEAT_DECAY_PER_SEC = 0.65
local INQUISITOR_SPAWN_THRESHOLD = 35

type PatrolState = {
	model: Model,
	orbitCenter: Vector3,
	orbitRadius: number,
	orbitSpeed: number,
	phase: number,
	archetype: string,
	hullHp: number,
	maxHullHp: number,
	contributors: { [Player]: number },
	totalDmg: number,
	lastBroadsideAt: number,
	sinking: boolean,
	targetUserId: number?,
}

type WreckageBuoyState = {
	model: Model,
	pos: Vector3,
	phase: number,
	weatherCellId: string,
	spawnedAt: number,
	collected: boolean,
}

export type WreckageCollectCallback = (player: Player, buoyModel: Model, weatherCellId: string, pos: Vector3) -> boolean?

local SeaDangerService = {}

SeaDangerService.CONTRABAND_HEAT_MAX = CONTRABAND_HEAT_MAX
SeaDangerService.INQUISITOR_SPAWN_THRESHOLD = INQUISITOR_SPAWN_THRESHOLD

SeaDangerService.BAND_NAMES = {
	[0] = "Charted Waters",
	[1] = "Coastal Patrol",
	[2] = "Corsair Lanes",
	[3] = "Tempest Approach",
	[4] = "Black-Swell Reach",
	[5] = "Outer Maelstrom",
	[6] = "The Gray-Fog Rim",
} :: { [number]: string }

local BAND_EDGE_RADII = {
	{ band = 0, edgeDist = 450 },
	{ band = 1, edgeDist = 900 },
	{ band = 2, edgeDist = 1400 },
	{ band = 3, edgeDist = 2100 },
	{ band = 4, edgeDist = 2800 },
	{ band = 5, edgeDist = 4200 },
}

local DEFAULT_BAND_ZONE: QuickBvhZone.ZoneDef = {
	id = "band_6_gray_fog_rim",
	shape = "AABB",
	minX = -math.huge,
	minY = -math.huge,
	minZ = -math.huge,
	maxX = math.huge,
	maxY = math.huge,
	maxZ = math.huge,
	cx = 0,
	cy = 0,
	cz = 0,
	innerRadiusSq = 0,
	outerRadiusSq = 0,
	priority = -1,
	band = 6,
	tag = "SeaDangerBand",
	meta = SeaDangerService.BAND_NAMES[6],
}

local dangerBvh = QuickBvhZone.new(DEFAULT_BAND_ZONE)

local function buildDangerBandBvh()
	dangerBvh = QuickBvhZone.new(DEFAULT_BAND_ZONE)
	for _, isl in ipairs(Islands.LIST) do
		local c = Vector3.new(isl.center.X, 0, isl.center.Z)
		for _, spec in ipairs(BAND_EDGE_RADII) do
			local outerR = isl.radius + spec.edgeDist
			dangerBvh:addCylinder(string.format("%s_b%d", isl.id, spec.band), c, outerR, QuickBvhZone.DEFAULT_HALF_HEIGHT, 10 - spec.band, spec.band, "SeaDangerBand", SeaDangerService.BAND_NAMES[spec.band])
		end
	end
	dangerBvh:build()
end

buildDangerBandBvh()

local activePatrols: { PatrolState } = {}
local activeBuoys: { WreckageBuoyState } = {}
local wreckageCallbacks: { WreckageCollectCallback } = {}
local lastLightningAt: { [number]: number } = {}
local contrabandHeatByUser: { [number]: number } = {}
local contrabandHeatReasonByUser: { [number]: string } = {}
local patrolsFolder: Folder? = nil
local buoysFolder: Folder? = nil
local initialized = false

type PlayerSessionShape = {
	profile: { [string]: unknown }?,
	dirty: boolean?,
}
type ServiceTable = { [string]: unknown }

local function lazyService(name: string): ServiceTable?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	if ok and type(svc) == "table" then return svc :: ServiceTable end
	return nil
end

local function getServiceFn<T>(svc: ServiceTable?, key: string): T?
	if not svc then return nil end
	local member = svc[key]
	if type(member) == "function" then return member :: any end
	return nil
end

local function isFiniteNum(v: unknown): boolean return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

local function readProfileNumber(profile: { [string]: unknown }, key: string): number
	local v = profile[key]
	return if isFiniteNum(v) then v :: number else 0
end

local function computeDangerLevel(pos: Vector3): number
	local hit = dangerBvh:queryLowestBand(pos.X, 0, pos.Z)
	if hit then return math.clamp(hit.band, 0, 6) end
	return 6
end

function SeaDangerService.getContrabandHeat(player: Player): number
	if not player then return 0 end
	local userId = player.UserId
	local cached = contrabandHeatByUser[userId]
	if cached ~= nil then return math.clamp(cached, 0, CONTRABAND_HEAT_MAX) end
	local pds = lazyService("PlayerDataService")
	local getSessionFn = getServiceFn(pds, "getSession") :: ((Player) -> PlayerSessionShape?)?
	local session = if getSessionFn then getSessionFn(player) else nil
	local profile = if session then session.profile else nil
	local seeded = if profile then readProfileNumber(profile, "contrabandHeat") else 0
	seeded = math.clamp(seeded, 0, CONTRABAND_HEAT_MAX)
	contrabandHeatByUser[userId] = seeded
	return seeded
end

function SeaDangerService.addContrabandHeat(player: Player, delta: number, reason: string?): number
	if not player or not isFiniteNum(delta) then return 0 end
	local userId = player.UserId
	local current = SeaDangerService.getContrabandHeat(player)
	local nextHeat = math.clamp(current + delta, 0, CONTRABAND_HEAT_MAX)
	contrabandHeatByUser[userId] = nextHeat
	if type(reason) == "string" and reason ~= "" then contrabandHeatReasonByUser[userId] = string.sub(reason, 1, 48) end
	local pds = lazyService("PlayerDataService")
	local getSessionFn = getServiceFn(pds, "getSession") :: ((Player) -> PlayerSessionShape?)?
	local session = if getSessionFn then getSessionFn(player) else nil
	if session and session.profile then
		session.profile.contrabandHeat = nextHeat
		if nextHeat ~= current then session.dirty = true end
	end
	pcall(function()
		player:SetAttribute("ContrabandHeat", nextHeat)
		if type(reason) == "string" and reason ~= "" then player:SetAttribute("ContrabandHeatReason", contrabandHeatReasonByUser[userId]) end
	end)
	return nextHeat
end

function SeaDangerService.shouldSpawnInquisitorSkiff(player: Player): boolean
	if not player then return false end
	local heat = SeaDangerService.getContrabandHeat(player)
	if heat < INQUISITOR_SPAWN_THRESHOLD then return false end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp and computeDangerLevel(hrp.Position) < 1 then return false end
	return true
end

function SeaDangerService.getDangerBand(pos: Vector3): (number, string)
	local band = computeDangerLevel(pos)
	return band, SeaDangerService.BAND_NAMES[band] or "The Gray-Fog Rim"
end

local function getSeatedBoatModel(player: Player): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat then return nil end
	return seat:FindFirstAncestorOfClass("Model")
end

local function isRidingCrystalBoat(player: Player): boolean
	local boatModel = getSeatedBoatModel(player)
	if not boatModel then return false end
	return boatModel:GetAttribute("HasSkyTrenchCrystal") == true
end

local function cellHash(cx: number, cz: number, salt: number): number
	local n = math.sin(cx * 127.1 + cz * 311.7 + salt * 74.7) * 43758.5453123
	return n - math.floor(n)
end

function SeaDangerService.sampleCurrentVelocity(pos: Vector3, dangerLvl: number, serverTime: number): Vector3
	if dangerLvl < 3 then return Vector3.zero end
	local scale = (dangerLvl - 2) / 4
	local cx = math.floor(pos.X / VORTEX_CELL_SIZE + 0.5)
	local cz = math.floor(pos.Z / VORTEX_CELL_SIZE + 0.5)
	local vx = 0
	local vz = 0

	for ox = -1, 1 do
		for oz = -1, 1 do
			local gx = cx + ox
			local gz = cz + oz
			if cellHash(gx, gz, 1) > 0.35 then
				local hAngle = cellHash(gx, gz, 2) * math.pi * 2
				local driftAng = hAngle + serverTime * 0.045
				local centerX = gx * VORTEX_CELL_SIZE + math.cos(driftAng) * 90
				local centerZ = gz * VORTEX_CELL_SIZE + math.sin(driftAng) * 90
				local rc = VORTEX_CORE_MIN + cellHash(gx, gz, 3) * (VORTEX_CORE_MAX - VORTEX_CORE_MIN)
				local ro = VORTEX_OUTER_MIN + cellHash(gx, gz, 4) * (VORTEX_OUTER_MAX - VORTEX_OUTER_MIN)
				local dx = pos.X - centerX
				local dz = pos.Z - centerZ
				local distSq = dx * dx + dz * dz
				if distSq < ro * ro and distSq > 0.01 then
					local r = math.sqrt(distSq)
					local invR = 1 / r
					local rx = dx * invR
					local rz = dz * invR
					local spin = if cellHash(gx, gz, 5) > 0.5 then 1 else -1
					local tx = -rz * spin
					local tz = rx * spin
					local vMax = (14 + 22 * scale)
					local vTheta = if r < rc then (vMax * (r / rc)) else (vMax * (rc / r))
					local falloff = 1 - r / ro
					local kPull = 9 + 15 * scale
					local vRad = -kPull * falloff * falloff
					vx += tx * vTheta + rx * vRad
					vz += tz * vTheta + rz * vRad
				end
			end
		end
	end

	local driftAngle = serverTime * 0.08 + math.sin(pos.X * 0.0007) * 0.6
	local baseDrift = 2.5 * scale
	vx += math.cos(driftAngle) * baseDrift
	vz += math.sin(driftAngle) * baseDrift
	return Vector3.new(vx, 0, vz)
end

local function updatePatrolBillboard(patrol: PatrolState)
	local hull = patrol.model.PrimaryPart
	if not hull then return end
	local bb = hull:FindFirstChild("HullHpBillboard") :: BillboardGui?
	if not bb then return end
	local ratio = math.clamp(patrol.hullHp / math.max(1, patrol.maxHullHp), 0, 1)
	local bg = bb:FindFirstChild("BarBg")
	local fill = bg and bg:FindFirstChild("Fill") :: Frame?
	if fill then
		fill.Size = UDim2.new(ratio, 0, 1, 0)
		fill.BackgroundColor3 = if ratio > 0.5 then Color3.fromRGB(208, 152, 68) else Color3.fromRGB(204, 62, 62)
	end
	local lbl = bb:FindFirstChild("HpLabel") :: TextLabel?
	if lbl then
		lbl.Text = string.format("%s %d/%d", patrol.model.Name, math.max(0, math.floor(patrol.hullHp)), patrol.maxHullHp)
		lbl.TextStrokeTransparency = 1
	end
end

local function addPatrolBillboard(hull: BasePart, title: string, maxHp: number)
	local bb = Instance.new("BillboardGui")
	bb.Name = "HullHpBillboard"
	bb.Size = UDim2.new(0, 180, 0, 30)
	bb.StudsOffset = Vector3.new(0, 16, 0)
	bb.MaxDistance = 260
	bb.Brightness = 0.85
	bb.LightInfluence = 0.35
	bb.AlwaysOnTop = false
	bb.Parent = hull

	local bg = Instance.new("Frame")
	bg.Name = "BarBg"
	bg.Size = UDim2.new(1, 0, 0, 10)
	bg.Position = UDim2.new(0, 0, 0.55, -5)
	bg.BackgroundColor3 = Color3.fromRGB(24, 22, 28)
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(206, 162, 74)
	st.Thickness = 1
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = bg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(208, 152, 68)
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Name = "HpLabel"
	lbl.Size = UDim2.new(1, 0, 0, 14)
	lbl.Position = UDim2.new(0, 0, 0, -2)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextColor3 = Color3.fromRGB(214, 210, 202)
	lbl.TextStrokeTransparency = 1
	lbl.Text = string.format("%s %d/%d", title, maxHp, maxHp)
	lbl.Parent = bb
end

local function addHumanoidCrewMember(parent: Model, hull: BasePart, localOffset: Vector3, name: string, displayName: string, maxHp: number, torsoColor: Color3, skinColor: Color3, isGhost: boolean)
	local npc = Instance.new("Model")
	npc.Name = name
	npc.Parent = parent
	local trans = if isGhost then 0.25 else 0

	local function addCrewPart(pName: string, size: Vector3, relCF: CFrame, col: Color3, presetOverride: string?): Part
		local p = Instance.new("Part")
		p.Name = pName
		p.Size = size
		p.CFrame = hull.CFrame * CFrame.new(localOffset) * relCF
		local preset = if isGhost then "TarosEmissiveCore" else (presetOverride or "TarosWarmPlaster")
		PbrPalette.applySurface(p, preset, PbrPalette.clampAlbedo(col, false))
		p.Transparency = trans
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Parent = npc
		return p
	end

	local hrp = addCrewPart("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 0, 0), torsoColor)
	npc.PrimaryPart = hrp
	addCrewPart("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.65, 0), skinColor)
	addCrewPart("LeftArm", Vector3.new(0.9, 1.9, 0.9), CFrame.new(-1.45, 0, 0), torsoColor:Lerp(Color3.new(0, 0, 0), 0.15))
	addCrewPart("RightArm", Vector3.new(0.9, 1.9, 0.9), CFrame.new(1.45, 0, 0), torsoColor:Lerp(Color3.new(0, 0, 0), 0.15))
	addCrewPart("LeftLeg", Vector3.new(0.9, 1.9, 0.9), CFrame.new(-0.5, -1.95, 0), Color3.fromRGB(36, 36, 44), "TarosLeatherWrap")
	addCrewPart("RightLeg", Vector3.new(0.9, 1.9, 0.9), CFrame.new(0.5, -1.95, 0), Color3.fromRGB(36, 36, 44), "TarosLeatherWrap")
	addCrewPart("CorsairHat", Vector3.new(2.0, 0.45, 1.8), CFrame.new(0, 2.35, 0), if isGhost then Color3.fromRGB(48, 128, 148) else Color3.fromRGB(32, 24, 28), "TarosLeatherWrap")

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = maxHp
	hum.Health = maxHp
	hum.DisplayName = displayName
	hum.Parent = npc
end

local function buildHumanoidPatrol(pos: Vector3, archetype: string, targetUserId: number?): PatrolState
	local isGhost = archetype == "ghost"
	local isGunboat = archetype == "gunboat"
	local isInquisitor = archetype == "inquisitor"

	local hullSize = if isGhost then Vector3.new(13.5, 4.2, 34) elseif isGunboat then Vector3.new(11, 3.4, 26) elseif isInquisitor then Vector3.new(9.5, 3.0, 22) else Vector3.new(8, 2.6, 18)
	local hullHp = if isGhost then 2400 elseif isGunboat then 1100 elseif isInquisitor then 780 else 450
	local hullColor = if isGhost then Color3.fromRGB(48, 78, 96) elseif isGunboat then Color3.fromRGB(74, 48, 36) elseif isInquisitor then Color3.fromRGB(36, 44, 62) else Color3.fromRGB(98, 66, 44)
	local sailColor = if isGhost then Color3.fromRGB(88, 206, 200) elseif isGunboat then Color3.fromRGB(186, 48, 48) elseif isInquisitor then Color3.fromRGB(196, 162, 74) else Color3.fromRGB(208, 96, 56)
	local hullPreset = if isGhost then "TarosWeatheredSlate" else "TarosAgedTimber"
	local sailPreset = if isGhost then "TarosEmissiveCore" else "TarosSailCanvas"

	local m = Instance.new("Model")
	m.Name = if isGhost then "GhostShipManOWar" elseif isGunboat then "CorsairGunboatPatrol" elseif isInquisitor then "OrderInquisitorSkiff" else "CorsairSkiffPatrol"
	m:SetAttribute("IsSeaDangerPatrol", true)
	m:SetAttribute("PatrolArchetype", archetype)
	m:SetAttribute("IsGhostShip", isGhost)
	m:SetAttribute("IsOrderInquisitor", isInquisitor)
	if targetUserId then m:SetAttribute("TargetUserId", targetUserId) end
	m:SetAttribute("HullHp", hullHp)
	m:SetAttribute("MaxHullHp", hullHp)

	local baseCF = CFrame.new(pos.X, Islands.OCEAN_Y + 1.5, pos.Z)
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = hullSize
	hull.CFrame = baseCF
	PbrPalette.applySurface(hull, hullPreset, hullColor)
	hull.Transparency = if isGhost then 0.18 else 0
	hull.Anchored = true
	hull.Parent = m
	m.PrimaryPart = hull

	local bow = Instance.new("WedgePart")
	bow.Name = "Bow"
	bow.Size = Vector3.new(hullSize.X, hullSize.Y, hullSize.Z * 0.28)
	bow.CFrame = baseCF * CFrame.new(0, 0.1, -(hullSize.Z * 0.64))
	PbrPalette.applySurface(bow, hullPreset, hullColor)
	bow.Transparency = if isGhost then 0.18 else 0
	bow.Anchored = true
	bow.Parent = m

	local mastCount = if isGhost then 3 elseif isGunboat or isInquisitor then 2 else 1
	for idx = 1, mastCount do
		local mastZ = if mastCount == 1 then -1.2 else (-(hullSize.Z * 0.24) + (idx - 1) * (hullSize.Z * 0.26))
		local mastH = if isGhost then 19 elseif isGunboat then 15 elseif isInquisitor then 13.5 else 11.5
		local mast = Instance.new("Part")
		mast.Name = "Mast_" .. tostring(idx)
		mast.Size = Vector3.new(mastH, 0.85, 0.85)
		mast.CFrame = baseCF * CFrame.new(0, mastH * 0.5 + hullSize.Y * 0.4, mastZ) * CFrame.Angles(0, 0, math.pi / 2)
		mast.Shape = Enum.PartType.Cylinder
		PbrPalette.applySurface(mast, hullPreset, hullColor:Lerp(Color3.new(0, 0, 0), 0.28))
		mast.Anchored = true
		mast.CanCollide = false
		mast.CastShadow = false
		mast.Parent = m

		local sail = Instance.new("Part")
		sail.Name = "Sail_" .. tostring(idx)
		sail.Size = Vector3.new(hullSize.X * 0.96, mastH * 0.58, 0.3)
		sail.CFrame = baseCF * CFrame.new(0, mastH * 0.58 + hullSize.Y * 0.4, mastZ - 0.7)
		PbrPalette.applySurface(sail, sailPreset, sailColor)
		sail.Transparency = if isGhost then 0.32 else 0
		sail.Anchored = true
		sail.CanCollide = false
		sail.CastShadow = false
		sail.Parent = m
	end

	local deckY = hullSize.Y * 0.5 + 2.9
	if isGhost then
		local skin = Color3.fromRGB(164, 214, 206)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 9), "PhantomCaptain", "Phantom Captain (Boss)", 2400, Color3.fromRGB(58, 178, 202), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.8, deckY, -4), "SpectralCrew_1", "Spectral Cannoneer", 650, Color3.fromRGB(48, 142, 168), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(3.8, deckY, -4), "SpectralCrew_2", "Spectral Cannoneer", 650, Color3.fromRGB(48, 142, 168), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.5, deckY, 3), "SpectralCrew_3", "Spectral Blade", 650, Color3.fromRGB(48, 142, 168), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(3.5, deckY, 3), "SpectralCrew_4", "Spectral Blade", 650, Color3.fromRGB(48, 142, 168), skin, true)

		local chest = Instance.new("Part")
		chest.Name = "GhostTarotChest"
		chest.Size = Vector3.new(3.4, 2.2, 2.4)
		chest.CFrame = baseCF * CFrame.new(0, hullSize.Y * 0.5 + 1.1, 13)
		PbrPalette.applySurface(chest, "TarosEmissiveCore", Color3.fromRGB(214, 184, 78))
		chest.Anchored = true
		chest.CastShadow = false
		chest.Parent = m
	elseif isGunboat then
		local skin = Color3.fromRGB(208, 174, 142)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 7), "CorsairCaptain", "Corsair Gunboat Captain", 1100, Color3.fromRGB(112, 34, 42), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.4, deckY, -5), "CorsairCannoneer_1", "Corsair Cannoneer", 320, Color3.fromRGB(52, 46, 58), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(3.4, deckY, -5), "CorsairCannoneer_2", "Corsair Cannoneer", 320, Color3.fromRGB(52, 46, 58), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.4, deckY, 1), "CorsairCannoneer_3", "Corsair Cannoneer", 320, Color3.fromRGB(52, 46, 58), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(3.4, deckY, 1), "CorsairCutlass_1", "Corsair Cutlass", 280, Color3.fromRGB(68, 52, 42), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, -9), "CorsairCutlass_2", "Corsair Cutlass", 280, Color3.fromRGB(68, 52, 42), skin, false)
	elseif isInquisitor then
		local skin = Color3.fromRGB(206, 176, 148)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 5.5), "OrderInquisitorCaptain", "Order Inquisitor Captain", 780, Color3.fromRGB(36, 48, 78), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-2.8, deckY, -3.5), "OrderArbiter_1", "Order Arbiter", 260, Color3.fromRGB(48, 54, 72), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(2.8, deckY, -3.5), "OrderArbiter_2", "Order Arbiter", 260, Color3.fromRGB(48, 54, 72), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, -6.5), "OrderHalberdier_1", "Order Halberdier", 240, Color3.fromRGB(142, 118, 64), skin, false)
	else
		local skin = Color3.fromRGB(206, 170, 136)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 4), "CorsairSkiffCaptain", "Corsair Skiff Captain", 450, Color3.fromRGB(92, 40, 48), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-2.2, deckY, -3), "CorsairRifleman_1", "Corsair Rifleman", 160, Color3.fromRGB(56, 48, 44), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(2.2, deckY, -3), "CorsairRifleman_2", "Corsair Rifleman", 160, Color3.fromRGB(56, 48, 44), skin, false)
	end

	addPatrolBillboard(hull, m.Name, hullHp)

	return {
		model = m,
		orbitCenter = Vector3.new(pos.X, Islands.OCEAN_Y + 1.5, pos.Z),
		orbitRadius = if isGhost then 85 elseif isGunboat then 68 elseif isInquisitor then 60 else 52,
		orbitSpeed = if isGhost then 0.16 elseif isGunboat then 0.22 elseif isInquisitor then 0.30 else 0.34,
		phase = math.random() * math.pi * 2,
		archetype = archetype,
		hullHp = hullHp,
		maxHullHp = hullHp,
		contributors = {},
		totalDmg = 0,
		lastBroadsideAt = 0,
		sinking = false,
		targetUserId = targetUserId,
	}
end

local function sinkPatrolAndAwardLoot(patrol: PatrolState, killer: Player?)
	if patrol.sinking then return end
	patrol.sinking = true
	local hull = patrol.model.PrimaryPart
	local sinkPos = if hull then hull.Position else patrol.orbitCenter
	local nowT = Workspace:GetServerTimeNow()
	local weather = SeaWeatherConfig.sampleWeatherAt(sinkPos, nowT)
	local effectiveChestChance = math.min(0.35, BASE_CHEST_DROP_CHANCE + weather.cell.stormLootBonus)

	local veritReward = if patrol.archetype == "ghost" then 2400 elseif patrol.archetype == "gunboat" then 950 elseif patrol.archetype == "inquisitor" then 720 else 380
	local auraReward = if patrol.archetype == "ghost" then 2800 elseif patrol.archetype == "gunboat" then 1100 elseif patrol.archetype == "inquisitor" then 800 else 420
	local phials = if patrol.archetype == "ghost" then 2 else 1

	local pds = lazyService("PlayerDataService")
	local getSessionFn = getServiceFn(pds, "getSession") :: ((Player) -> PlayerSessionShape?)?
	local addReagentFn = getServiceFn(pds, "addReagent") :: ((Player, string, number) -> ())?
	local addSpecialFn = getServiceFn(pds, "addSpecialItem") :: ((Player, string, number) -> ())?
	local notifyFn = getServiceFn(pds, "notify") :: ((Player, string, Color3) -> ())?
	local syncFn = getServiceFn(pds, "syncClient") :: ((Player) -> ())?
	local safeTotal = math.max(1, patrol.totalDmg)

	if getSessionFn then
		for plr, dmg in pairs(patrol.contributors) do
			if plr.Parent == Players and (dmg / safeTotal) >= 0.10 then
				local s = getSessionFn(plr)
				local profile = if s then s.profile else nil
				if s and profile then
					profile.verits = readProfileNumber(profile, "verits") + veritReward
					profile.aura = math.min(2500000, readProfileNumber(profile, "aura") + auraReward)
					s.dirty = true
					if addReagentFn then addReagentFn(plr, "sea1_spirit_phial", phials) end
					local chestNote = ""
					if math.random() <= effectiveChestChance and addSpecialFn then
						addSpecialFn(plr, "naval_tarot_chest", 1)
						chestNote = " + Naval Tarot Chest!"
					end
					if notifyFn then notifyFn(plr, string.format("FLEET SUNK: %s! +%d V| · +%d Aura · +%dx Phial%s", patrol.model.Name, veritReward, auraReward, phials, chestNote), Color3.fromRGB(214, 186, 98)) end
					if syncFn then syncFn(plr) end
				end
			end
		end
	end

	local questSvc = lazyService("QuestService")
	local onSunkFn = getServiceFn(questSvc, "onNavalFleetSunk") :: ((Player, string, { [Player]: number }, number, Vector3) -> ())?
	if killer and onSunkFn then onSunkFn(killer, patrol.archetype, patrol.contributors, patrol.totalDmg, sinkPos) end

	if patrol.model.Parent then patrol.model:Destroy() end
end

function SeaDangerService.damagePatrolHull(model: Model, amount: number, attacker: Player?): boolean
	if amount <= 0 then return false end
	for i = #activePatrols, 1, -1 do
		local p = activePatrols[i]
		if p.model == model and not p.sinking then
			p.hullHp = math.max(0, p.hullHp - amount)
			model:SetAttribute("HullHp", p.hullHp)
			if attacker then
				p.contributors[attacker] = (p.contributors[attacker] or 0) + amount
				p.totalDmg += amount
			end
			updatePatrolBillboard(p)
			if p.hullHp <= 0 then
				table.remove(activePatrols, i)
				sinkPatrolAndAwardLoot(p, attacker)
			end
			return true
		end
	end
	return false
end

function SeaDangerService.computePatrolWeakPointMult(model: Model, hitPos: Vector3): (number, string)
	local hull = model.PrimaryPart
	if not hull then return 1.0, "broadside" end
	local rel = hull.CFrame:PointToObjectSpace(hitPos)
	local halfL = math.max(1.0, hull.Size.Z * 0.5)
	local normZ = rel.Z / halfL
	if normZ >= 0.58 then
		return 1.5, "stern"
	elseif math.abs(normZ) <= 0.22 and math.abs(rel.Y) <= math.max(1.8, hull.Size.Y * 0.55) then
		return 2.0, "magazine"
	end
	return 1.0, "broadside"
end

function SeaDangerService.damagePatrolsInRadius(center: Vector3, radius: number, amount: number, attacker: Player?): boolean
	local hitAny = false
	for i = #activePatrols, 1, -1 do
		local p = activePatrols[i]
		local hull = p.model.PrimaryPart
		if not p.sinking and hull then
			local extra = if p.archetype == "ghost" then 18 elseif p.archetype == "gunboat" then 14 else 10
			if (hull.Position - center).Magnitude <= (radius + extra) then
				local wpMult = SeaDangerService.computePatrolWeakPointMult(p.model, center)
				if SeaDangerService.damagePatrolHull(p.model, amount * wpMult, attacker) then hitAny = true end
			end
		end
	end
	return hitAny
end

local function firePatrolBroadside(patrol: PatrolState, targetPlayer: Player, targetPos: Vector3)
	local hull = patrol.model.PrimaryPart
	if not hull then return end
	local origin = hull.Position + Vector3.new(0, 4.5, 0)
	local flatDiff = targetPos - origin
	if flatDiff.Magnitude < 1 then return end
	local aimDir = flatDiff.Unit

	-- Telegraph warning ring via CombatFeedback (non-vocal)
	local cfEv = Remotes.getEvent("CombatFeedback")
	cfEv:FireClient(targetPlayer, {
		kind = "NavalTelegraph",
		position = targetPos,
		radius = 12,
		color = Color3.fromRGB(208, 92, 68),
	})

	local shotDmg = if patrol.archetype == "ghost" then 260 elseif patrol.archetype == "gunboat" then 155 else 85
	task.delay(0.65, function()
		if patrol.sinking or not patrol.model.Parent then return end
		local ball = Instance.new("Part")
		ball.Name = "EnemyBroadside"
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.new(1.3, 1.3, 1.3)
		ball.Color = if patrol.archetype == "ghost" then Color3.fromRGB(88, 206, 200) else Color3.fromRGB(48, 42, 40)
		ball.Material = if patrol.archetype == "ghost" then Enum.Material.Glass else Enum.Material.Metal
		ball.Transparency = if patrol.archetype == "ghost" then 0.24 else 0
		ball.Anchored = true
		ball.CanCollide = false
		ball.CastShadow = false
		ball.Position = origin
		ball.Parent = Workspace

		local pos = origin
		local vel = aimDir * 145 + Vector3.new(0, 12, 0)
		local startT = os.clock()
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function(dt: number)
			if not ball.Parent or (os.clock() - startT) > 2.4 then
				if conn then conn:Disconnect() end
				if ball.Parent then ball:Destroy() end
				return
			end
			vel += Vector3.new(0, -18, 0) * dt
			pos += vel * dt
			ball.Position = pos

			local hrp = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if (hrp and (hrp.Position - pos).Magnitude <= 14) or pos.Y <= Islands.OCEAN_Y then
				if conn then conn:Disconnect() end
				if ball.Parent then ball:Destroy() end
				local boatSvc = lazyService("BoatService")
				local applyDmgFn = getServiceFn(boatSvc, "applyHullDamage") :: ((Model, number, Player?, boolean?, boolean?) -> boolean)?
				local seated = getSeatedBoatModel(targetPlayer)
				if seated and seated.PrimaryPart and (seated.PrimaryPart.Position - pos).Magnitude <= 26 and applyDmgFn then
					applyDmgFn(seated, shotDmg, nil, false, false)
				elseif hrp and (hrp.Position - pos).Magnitude <= 16 then
					local hum = targetPlayer.Character and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 then hum:TakeDamage(math.floor(shotDmg * 0.30)) end
				end
			end
		end)
	end)
end

local function ensurePatrolsFolder(): Folder
	if patrolsFolder and patrolsFolder.Parent then return patrolsFolder end
	local existing = Workspace:FindFirstChild("SeaDangerPatrols") :: Folder?
	if existing then
		patrolsFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "SeaDangerPatrols"
	f.Parent = Workspace
	patrolsFolder = f
	return f
end

local function ensureBuoysFolder(): Folder
	if buoysFolder and buoysFolder.Parent then return buoysFolder end
	local existing = Workspace:FindFirstChild("SeaWreckageBuoys") :: Folder?
	if existing then
		buoysFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "SeaWreckageBuoys"
	f.Parent = Workspace
	buoysFolder = f
	return f
end

local function removeBuoyState(model: Model)
	for i = #activeBuoys, 1, -1 do
		if activeBuoys[i].model == model then table.remove(activeBuoys, i) end
	end
end

function SeaDangerService.registerWreckageCollectCallback(cb: WreckageCollectCallback)
	if type(cb) == "function" then table.insert(wreckageCallbacks, cb) end
end

function SeaDangerService.getActiveWreckageBuoys(): { Model }
	local out: { Model } = {}
	for _, b in ipairs(activeBuoys) do
		if not b.collected and b.model.Parent then table.insert(out, b.model) end
	end
	return out
end

local buoyIdSeq = 0

function SeaDangerService.spawnWreckageBuoy(pos: Vector3, weatherCellId: string): Model?
	if #activeBuoys >= MAX_WRECKAGE_BUOYS then return nil end
	buoyIdSeq += 1
	local buoyId = string.format("buoy_%d_%d_%d", math.floor(os.clock() * 1000), buoyIdSeq, math.random(1000, 9999))
	local model = Instance.new("Model")
	model.Name = "WreckageBuoy_" .. weatherCellId
	model:SetAttribute("IsWreckageBuoy", true)
	model:SetAttribute("BuoyId", buoyId)
	model:SetAttribute("WeatherCellId", weatherCellId)

	local baseCF = CFrame.new(pos.X, Islands.OCEAN_Y + 0.6, pos.Z)
	local cask = Instance.new("Part")
	cask.Name = "BuoyCask"
	cask.Shape = Enum.PartType.Cylinder
	cask.Size = Vector3.new(2.8, 2.2, 2.2)
	cask.CFrame = baseCF * CFrame.Angles(0, 0, math.pi / 2)
	PbrPalette.applySurface(cask, "TarosAgedTimber", Color3.fromRGB(108, 76, 48))
	cask.Anchored = true
	cask.CanCollide = false
	cask.Parent = model
	model.PrimaryPart = cask

	local band = Instance.new("Part")
	band.Name = "BuoyBrassBand"
	band.Size = Vector3.new(2.4, 0.36, 2.4)
	band.CFrame = baseCF * CFrame.new(0, 0.4, 0)
	PbrPalette.applySurface(band, "TarosBrushedBrass", Color3.fromRGB(168, 134, 68))
	band.Anchored = true
	band.CanCollide = false
	band.CastShadow = false
	band.Parent = model

	local beacon = Instance.new("Part")
	beacon.Name = "BuoyLanternGlass"
	beacon.Shape = Enum.PartType.Ball
	beacon.Size = Vector3.new(0.85, 0.85, 0.85)
	beacon.CFrame = baseCF * CFrame.new(0, 2.0, 0)
	local beaconColor = if weatherCellId == "StormChoirTempest" then Color3.fromRGB(98, 194, 212) else Color3.fromRGB(212, 168, 86)
	PbrPalette.applySurface(beacon, "TarosGlacierIce", beaconColor)
	beacon.Material = Enum.Material.Glass
	beacon.Transparency = 0.20
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CastShadow = false
	beacon.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SalvageBuoyPrompt"
	prompt.ActionText = "Salvage Wreckage Buoy"
	prompt.ObjectText = if weatherCellId == "StormChoirTempest" then "Storm Flotsam" else "Fog Buoy"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = cask

	local state: WreckageBuoyState = {
		model = model,
		pos = Vector3.new(pos.X, Islands.OCEAN_Y + 0.6, pos.Z),
		phase = math.random() * math.pi * 2,
		weatherCellId = weatherCellId,
		spawnedAt = os.clock(),
		collected = false,
	}

	pcall(function() CollectionService:AddTag(model, "WreckageBuoy") end)

	pcall(function()
		model.Destroying:Connect(function()
			state.collected = true
			removeBuoyState(model)
		end)
	end)

	prompt.Triggered:Connect(function(player: Player)
		if state.collected or not model.Parent then return end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (hrp.Position - state.pos).Magnitude > 32 then return end
		state.collected = true
		removeBuoyState(model)

		local handled = false
		for _, cb in ipairs(wreckageCallbacks) do
			local okCb, res = pcall(cb, player, model, state.weatherCellId, state.pos)
			if okCb and res == true then handled = true end
		end

		if not handled then
			local pds = lazyService("PlayerDataService")
			local getSessionFn = getServiceFn(pds, "getSession") :: ((Player) -> PlayerSessionShape?)?
			local addReagentFn = getServiceFn(pds, "addReagent") :: ((Player, string, number) -> ())?
			local notifyFn = getServiceFn(pds, "notify") :: ((Player, string, Color3) -> ())?
			local syncFn = getServiceFn(pds, "syncClient") :: ((Player) -> ())?
			if getSessionFn then
				local s = getSessionFn(player)
				local profile = if s then s.profile else nil
				if s and profile then
					local bonus = if state.weatherCellId == "StormChoirTempest" then 320 else 180
					profile.verits = readProfileNumber(profile, "verits") + bonus
					s.dirty = true
					if addReagentFn then addReagentFn(player, "sea1_spirit_phial", 1) end
					if notifyFn then notifyFn(player, string.format("Salvaged Wreckage Buoy! +%d V| · +1x Phial", bonus), Color3.fromRGB(214, 186, 98)) end
					if syncFn then syncFn(player) end
				end
			end
		end

		if model.Parent then model:Destroy() end
	end)

	model.Parent = ensureBuoysFolder()
	table.insert(activeBuoys, state)
	return model
end

function SeaDangerService.init()
	if initialized then return end
	initialized = true
	ensurePatrolsFolder()
	ensureBuoysFolder()

	if Players.PlayerRemoving then
		Players.PlayerRemoving:Connect(function(leaving: Player)
			lastLightningAt[leaving.UserId] = nil
			contrabandHeatByUser[leaving.UserId] = nil
			contrabandHeatReasonByUser[leaving.UserId] = nil
			for _, patrol in ipairs(activePatrols) do
				patrol.contributors[leaving] = nil
				if patrol.targetUserId == leaving.UserId then patrol.targetUserId = nil end
			end
		end)
	end

	local bobAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		bobAccum += dt
		if bobAccum < 0.08 then return end
		local stepDt = bobAccum
		bobAccum = 0
		local t = Workspace:GetServerTimeNow()
		for i = #activePatrols, 1, -1 do
			local p = activePatrols[i]
			if not p.model.Parent or not p.model.PrimaryPart or p.sinking then
				table.remove(activePatrols, i)
				continue
			end
			-- Dynamically vector Order Inquisitor Skiffs toward high-heat targets outside Safe Harbor
			if p.archetype == "inquisitor" and p.targetUserId then
				local targetPlr = Players:GetPlayerByUserId(p.targetUserId)
				local targetHrp = targetPlr and targetPlr.Character and targetPlr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if targetHrp and computeDangerLevel(targetHrp.Position) >= 1 then
					local goal = Vector3.new(targetHrp.Position.X, Islands.OCEAN_Y + 1.5, targetHrp.Position.Z)
					local diff = goal - p.orbitCenter
					local d = diff.Magnitude
					if d > 18 then
						p.orbitCenter += diff.Unit * math.min(d - 18, 22 * stepDt)
					end
				end
			end
			local ang = p.phase + t * p.orbitSpeed
			local px = p.orbitCenter.X + math.cos(ang) * p.orbitRadius
			local pz = p.orbitCenter.Z + math.sin(ang) * p.orbitRadius
			local sampleW = SeaWeatherConfig.sampleWeatherAt(Vector3.new(px, 0, pz), t)
			local waveY = GerstnerWaveField.sampleHeight(px, pz, t, sampleW.cell.swellMult)
			local yaw = -ang
			local pitch = math.sin(t * 1.4 + p.phase) * math.rad(4.5 * sampleW.cell.swellMult)
			local roll = math.cos(t * 1.1 + p.phase) * math.rad(5.5 * sampleW.cell.swellMult)
			p.model:PivotTo(CFrame.new(px, waveY + 1.5, pz) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll))
		end

		for i = #activeBuoys, 1, -1 do
			local b = activeBuoys[i]
			if b.collected or not b.model.Parent or not b.model.PrimaryPart then
				table.remove(activeBuoys, i)
				continue
			end
			local bSample = SeaWeatherConfig.sampleWeatherAt(b.pos, t)
			local waveY = GerstnerWaveField.sampleHeight(b.pos.X, b.pos.Z, t, bSample.cell.swellMult)
			local sway = math.sin(t * 1.6 + b.phase) * math.rad(9.0)
			b.model:PivotTo(CFrame.new(b.pos.X, waveY + 0.65, b.pos.Z) * CFrame.Angles(sway, b.phase, sway * 0.7))
		end
	end)

	task.spawn(function()
		local weatherEv = Remotes.getEvent("WeatherSync")
		while true do
			local nowT = Workspace:GetServerTimeNow()
			local clockNow = os.clock()
			local isFullMoon = Workspace:GetAttribute("IsFullMoon") == true
			local spawnChance = if isFullMoon then 0.25 else 0.16

			for i = #activePatrols, 1, -1 do
				local patrol = activePatrols[i]
				local hull = patrol.model.PrimaryPart
				if not patrol.model.Parent or not hull or patrol.sinking then
					table.remove(activePatrols, i)
					continue
				end
				local keep = false
				for _, plr in ipairs(Players:GetPlayers()) do
					local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hrp and (hrp.Position - hull.Position).Magnitude <= PATROL_DESPAWN_DIST then
						keep = true
						break
					end
				end
				if not keep then
					patrol.model:Destroy()
					table.remove(activePatrols, i)
				end
			end

			-- Despawn expired or far-away Floating Wreckage Buoys cleanly
			for i = #activeBuoys, 1, -1 do
				local b = activeBuoys[i]
				if b.collected or not b.model.Parent or (clockNow - b.spawnedAt) >= WRECKAGE_BUOY_TTL_SEC then
					if b.model.Parent then b.model:Destroy() end
					table.remove(activeBuoys, i)
					continue
				end
				local keepBuoy = false
				for _, plr in ipairs(Players:GetPlayers()) do
					local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hrp and (hrp.Position - b.pos).Magnitude <= WRECKAGE_DESPAWN_DIST then
						keepBuoy = true
						break
					end
				end
				if not keepBuoy then
					b.model:Destroy()
					table.remove(activeBuoys, i)
				end
			end

			local cargoSvc = lazyService("NavalCargoAndScrollService")
			local getActiveCargoFn = getServiceFn(cargoSvc, "getActiveCargo") :: ((number) -> unknown)?

			for _, player in ipairs(Players:GetPlayers()) do
				-- Decay ContrabandHeat cleanly when not actively hauling contraband cargo
				local activeCargo = if getActiveCargoFn then getActiveCargoFn(player.UserId) else nil
				local currentHeat = SeaDangerService.getContrabandHeat(player)
				if currentHeat > 0 and activeCargo == nil then SeaDangerService.addContrabandHeat(player, -CONTRABAND_HEAT_DECAY_PER_SEC * UPDATE_INTERVAL_SEC, "decay") end

				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not hrp then
					player:SetAttribute("SeaDangerLevel", 0)
					player:SetAttribute("SeaDangerBand", 0)
					player:SetAttribute("SeaDangerBandName", SeaDangerService.BAND_NAMES[0])
					player:SetAttribute("WeatherCellId", "Calm")
					continue
				end

				local lvl, bandName = SeaDangerService.getDangerBand(hrp.Position)
				player:SetAttribute("SeaDangerLevel", lvl)
				player:SetAttribute("SeaDangerBand", lvl)
				player:SetAttribute("SeaDangerBandName", bandName)
				local wSample = SeaWeatherConfig.sampleWeatherAt(hrp.Position, nowT)
				player:SetAttribute("WeatherCellId", wSample.cell.id)

				-- Spawn collectible Floating Wreckage Buoys during SaltFogVeil / StormChoirTempest
				if (wSample.cell.id == "SaltFogVeil" or wSample.cell.id == "StormChoirTempest") and not wSample.inSafeHarbor and #activeBuoys < MAX_WRECKAGE_BUOYS and math.random() < 0.14 then
					local bAngle = math.random() * math.pi * 2
					local bDist = 90 + math.random() * 140
					local bPos = hrp.Position + Vector3.new(math.cos(bAngle) * bDist, 0, math.sin(bAngle) * bDist)
					SeaDangerService.spawnWreckageBuoy(bPos, wSample.cell.id)
				end

				-- WeatherSync + telegraphed storm lightning (negated by Sky-Trench Crystal ships)
				local lightningPos: Vector3? = nil
				if wSample.cell.lightningIntervalSec > 0 and not wSample.inSafeHarbor and not isRidingCrystalBoat(player) then
					local lastL = lastLightningAt[player.UserId] or 0
					if (clockNow - lastL) >= wSample.cell.lightningIntervalSec then
						lastLightningAt[player.UserId] = clockNow
						lightningPos = hrp.Position + Vector3.new((math.random() - 0.5) * 44, 0, (math.random() - 0.5) * 44)
						local strikePos = lightningPos
						task.delay(1.4, function()
							if not player.Parent or not player.Character then return end
							if isRidingCrystalBoat(player) then return end
							local curHrp = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if curHrp and (curHrp.Position - strikePos).Magnitude <= 22 then
								local seated = getSeatedBoatModel(player)
								local boatSvc = lazyService("BoatService")
								local applyDmgFn = getServiceFn(boatSvc, "applyHullDamage") :: ((Model, number, Player?, boolean?, boolean?) -> boolean)?
								if seated and applyDmgFn then
									applyDmgFn(seated, 120, nil, false, true)
								else
									local hum = player.Character:FindFirstChildOfClass("Humanoid")
									if hum and hum.Health > 0 then hum:TakeDamage(65) end
								end
							end
						end)
					end
				end

				weatherEv:FireClient(player, {
					cellId = wSample.cell.id,
					displayName = wSample.cell.displayName,
					swellMult = wSample.cell.swellMult,
					fogDensity = wSample.cell.fogDensity,
					crosswindSpeed = wSample.cell.crosswindSpeed,
					stormLootBonus = wSample.cell.stormLootBonus,
					foleyKey = wSample.cell.foleyKey,
					dangerLevel = lvl,
					inSafeHarbor = wSample.inSafeHarbor,
					lightningPos = lightningPos,
					contrabandHeat = SeaDangerService.getContrabandHeat(player),
				})

				local seatedBoat = getSeatedBoatModel(player)
				if lvl >= 3 and hrp.Position.Y <= Islands.OCEAN_Y + 28 and not isRidingCrystalBoat(player) then
					local vortexVel = SeaDangerService.sampleCurrentVelocity(hrp.Position, lvl, nowT)
					if seatedBoat and seatedBoat.PrimaryPart then
						seatedBoat:SetAttribute("CurrentDriftVel", vortexVel)
					elseif not hrp.Anchored then
						hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + vortexVel * 0.22
					end
				elseif seatedBoat then
					seatedBoat:SetAttribute("CurrentDriftVel", Vector3.zero)
				end

				if lvl >= 1 and #activePatrols < MAX_ACTIVE_PATROLS then
					local spawnInq = SeaDangerService.shouldSpawnInquisitorSkiff(player)
					local heatNorm = SeaDangerService.getContrabandHeat(player) / CONTRABAND_HEAT_MAX
					local effectiveChance = if spawnInq then math.min(0.55, spawnChance + heatNorm * 0.35) else spawnChance
					if math.random() < effectiveChance then
						local archetype = if spawnInq then "inquisitor" elseif lvl >= 5 or (isFullMoon and lvl >= 3) then "ghost" elseif lvl >= 3 then "gunboat" else "skiff"
						local spawnAngle = math.random() * math.pi * 2
						local spawnOffset = Vector3.new(math.cos(spawnAngle) * 145, 0, math.sin(spawnAngle) * 145)
						local patrol = buildHumanoidPatrol(hrp.Position + spawnOffset, archetype, if spawnInq then player.UserId else nil)
						patrol.model.Parent = ensurePatrolsFolder()
						table.insert(activePatrols, patrol)
					end
				end
			end

			-- Telegraphed AI patrol broadsides (respects NightSchooner -45% aggro & Safe Harbor shield)
			for _, patrol in ipairs(activePatrols) do
				local hull = patrol.model.PrimaryPart
				if hull and not patrol.sinking and (clockNow - patrol.lastBroadsideAt) >= (if patrol.archetype == "ghost" then 4.5 else 5.8) then
					for _, plr in ipairs(Players:GetPlayers()) do
						local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if hrp and computeDangerLevel(hrp.Position) >= 1 then
							local boat = getSeatedBoatModel(plr)
							local aggroMult = if boat then NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy").aggroRadiusMult else 1.0
							if (hrp.Position - hull.Position).Magnitude <= (BASE_AGGRO_RADIUS * aggroMult) then
								patrol.lastBroadsideAt = clockNow
								firePatrolBroadside(patrol, plr, hrp.Position)
								break
							end
						end
					end
				end
			end

			task.wait(UPDATE_INTERVAL_SEC)
		end
	end)
end

return SeaDangerService
