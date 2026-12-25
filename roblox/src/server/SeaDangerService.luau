--!strict
-- Sea Danger Zones Service (Levels 0..6, updated at 1 Hz):
--   * Sets player:SetAttribute("SeaDangerLevel", lvl)
--   * Tier 0 (Safe Harbor): < 450 studs from any permanent island (#0..#20)
--   * Tier 1-2 (Rough Waters): 450..1400 studs offshore
--   * Tier 3-4 (Abyssal Squall): 1400..2800 studs offshore (currents/whirlpool drag + humanoid Corsair gunboats)
--   * Tier 5-6 (Astral Rim): > 2800 studs offshore (strongest currents + Ghost Ship humanoid patrols)
--   * 100% immune to currents/whirlpool drag when riding a boat with hasSkyTrenchCrystal = true
--   * ZERO wild creatures/animals — 100% humanoid crews only!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local WaveMath = require(Shared:WaitForChild("WaveMath"))

local UPDATE_INTERVAL_SEC = 1.0
local MAX_ACTIVE_PATROLS = 6
local PATROL_DESPAWN_DIST = 680

-- Deterministic Rankine-vortex whirlpool grid parameters synced via Workspace:GetServerTimeNow()
local VORTEX_CELL_SIZE = 760
local VORTEX_CORE_MIN = 35
local VORTEX_CORE_MAX = 65
local VORTEX_OUTER_MIN = 160
local VORTEX_OUTER_MAX = 240

type PatrolState = {
	model: Model,
	orbitCenter: Vector3,
	orbitRadius: number,
	orbitSpeed: number,
	phase: number,
	archetype: string,
}

local SeaDangerService = {}

local activePatrols: { PatrolState } = {}
local patrolsFolder: Folder? = nil
local initialized = false

local function computeDangerLevel(pos: Vector3): number
	local nearest = Islands.getNearestIsland(pos)
	local flatPos = Vector3.new(pos.X, 0, pos.Z)
	local flatCenter = Vector3.new(nearest.center.X, 0, nearest.center.Z)
	local distFromEdge = math.max(0, (flatPos - flatCenter).Magnitude - nearest.radius)

	if distFromEdge < 450 then
		return 0
	elseif distFromEdge < 900 then
		return 1
	elseif distFromEdge < 1400 then
		return 2
	elseif distFromEdge < 2100 then
		return 3
	elseif distFromEdge < 2800 then
		return 4
	elseif distFromEdge < 4200 then
		return 5
	else
		return 6
	end
end

local function isRidingCrystalBoat(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return false
	end
	local seat = hum.SeatPart
	if not seat then
		return false
	end
	local boatModel = seat:FindFirstAncestorOfClass("Model")
	if not boatModel then
		return false
	end
	return boatModel:GetAttribute("HasSkyTrenchCrystal") == true
end

local function getSeatedBoatModel(player: Player): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat then
		return nil
	end
	return seat:FindFirstAncestorOfClass("Model")
end

-- Deterministic hash in [0, 1) for spatial vortex cell seeding
local function cellHash(cx: number, cz: number, salt: number): number
	local n = math.sin(cx * 127.1 + cz * 311.7 + salt * 74.7) * 43758.5453123
	return n - math.floor(n)
end

-- Rankine-vortex whirlpool + ocean current velocity synced via Workspace:GetServerTimeNow()
function SeaDangerService.sampleCurrentVelocity(pos: Vector3, dangerLvl: number, serverTime: number): Vector3
	if dangerLvl < 3 then
		return Vector3.zero
	end
	local scale = (dangerLvl - 2) / 4 -- 0.25 at D3 .. 1.0 at D6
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
					-- Counter-clockwise or clockwise spin deterministically per cell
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

	-- Gentle deterministic open-sea drift even between vortices
	local driftAngle = serverTime * 0.08 + math.sin(pos.X * 0.0007) * 0.6
	local baseDrift = 2.5 * scale
	vx += math.cos(driftAngle) * baseDrift
	vz += math.sin(driftAngle) * baseDrift

	return Vector3.new(vx, 0, vz)
end

-- Helper to construct a welded humanoid crew rig on a patrol deck (100% humanoid — zero creatures/animals!)
local function addHumanoidCrewMember(
	parent: Model,
	hull: BasePart,
	localOffset: Vector3,
	name: string,
	displayName: string,
	maxHp: number,
	torsoColor: Color3,
	skinColor: Color3,
	isGhost: boolean
)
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
		PbrPalette.applySurface(p, preset, col)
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

	-- Distinct tricorn/corsair brimmed hat silhouette for captains & crew
	local hatCol = if isGhost then Color3.fromRGB(48, 128, 148) else Color3.fromRGB(32, 24, 28)
	addCrewPart("CorsairHat", Vector3.new(2.0, 0.45, 1.8), CFrame.new(0, 2.35, 0), hatCol, "TarosLeatherWrap")

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = maxHp
	hum.Health = maxHp
	hum.DisplayName = displayName
	hum.Parent = npc
end

-- Build 1 of 3 escalating 100% humanoid naval archetypes:
--   1. "skiff"   (Danger 1-2): Corsair Skiff, 450 HP, 1 Captain + 2 Riflemen
--   2. "gunboat" (Danger 3-4): Corsair Gunboat / Brig, 1,100 HP, 1 Captain + 3 Cannoneers + 2 Cutlass Crew
--   3. "ghost"   (Danger 5-6 / Full Moon): Ghost Ship Man-o'-War, 2,400 HP, 1 Phantom Captain + 4 Spectral Crew
local function buildHumanoidPatrol(pos: Vector3, archetype: string): PatrolState
	local isGhost = archetype == "ghost"
	local isGunboat = archetype == "gunboat"

	local hullSize = if isGhost
		then Vector3.new(13.5, 4.2, 34)
		elseif isGunboat then Vector3.new(11, 3.4, 26)
		else Vector3.new(8, 2.6, 18)
	local hullHp = if isGhost then 2400 elseif isGunboat then 1100 else 450
	local hullColor = if isGhost
		then Color3.fromRGB(48, 78, 96)
		elseif isGunboat then Color3.fromRGB(74, 48, 36)
		else Color3.fromRGB(98, 66, 44)
	local sailColor = if isGhost
		then Color3.fromRGB(92, 232, 224)
		elseif isGunboat then Color3.fromRGB(186, 48, 48)
		else Color3.fromRGB(224, 98, 56)
	local hullPreset = if isGhost then "TarosWeatheredSlate" else "TarosAgedTimber"
	local sailPreset = if isGhost then "TarosEmissiveCore" else "TarosSailCanvas"
	local sailTrans = if isGhost then 0.32 else 0

	local m = Instance.new("Model")
	m.Name = if isGhost
		then "GhostShipManOWar"
		elseif isGunboat then "CorsairGunboatPatrol"
		else "CorsairSkiffPatrol"
	m:SetAttribute("IsSeaDangerPatrol", true)
	m:SetAttribute("PatrolArchetype", archetype)
	m:SetAttribute("IsGhostShip", isGhost)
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

	-- V-bow wedge (-Z forward)
	local bow = Instance.new("WedgePart")
	bow.Name = "Bow"
	bow.Size = Vector3.new(hullSize.X, hullSize.Y, hullSize.Z * 0.28)
	bow.CFrame = baseCF * CFrame.new(0, 0.1, -(hullSize.Z * 0.64))
	PbrPalette.applySurface(bow, hullPreset, hullColor)
	bow.Transparency = if isGhost then 0.18 else 0
	bow.Anchored = true
	bow.Parent = m

	-- Escalating masts & sails
	local mastCount = if isGhost then 3 elseif isGunboat then 2 else 1
	for idx = 1, mastCount do
		local mastZ = if mastCount == 1 then -1.2 else (-(hullSize.Z * 0.24) + (idx - 1) * (hullSize.Z * 0.26))
		local mastH = if isGhost then 19 elseif isGunboat then 15 else 11.5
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
		sail.Transparency = sailTrans
		sail.Anchored = true
		sail.CanCollide = false
		sail.CastShadow = false
		sail.Parent = m
	end

	local deckY = hullSize.Y * 0.5 + 2.9
	if isGhost then
		local skin = Color3.fromRGB(168, 245, 232)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 9), "PhantomCaptain", "Phantom Captain (Boss)", 2400, Color3.fromRGB(58, 188, 212), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.8, deckY, -4), "SpectralCrew_1", "Spectral Cannoneer", 650, Color3.fromRGB(48, 142, 168), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(3.8, deckY, -4), "SpectralCrew_2", "Spectral Cannoneer", 650, Color3.fromRGB(48, 142, 168), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.5, deckY, 3), "SpectralCrew_3", "Spectral Blade", 650, Color3.fromRGB(48, 142, 168), skin, true)
		addHumanoidCrewMember(m, hull, Vector3.new(3.5, deckY, 3), "SpectralCrew_4", "Spectral Blade", 650, Color3.fromRGB(48, 142, 168), skin, true)

		-- Guaranteed Tarot Chest drop prop on Ghost Ship deck
		local chest = Instance.new("Part")
		chest.Name = "GhostTarotChest"
		chest.Size = Vector3.new(3.4, 2.2, 2.4)
		chest.CFrame = baseCF * CFrame.new(0, hullSize.Y * 0.5 + 1.1, 13)
		PbrPalette.applySurface(chest, "TarosEmissiveCore", Color3.fromRGB(255, 212, 82))
		chest.Anchored = true
		chest.CastShadow = false
		chest.Parent = m
	elseif isGunboat then
		local skin = Color3.fromRGB(218, 178, 142)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 7), "CorsairCaptain", "Corsair Gunboat Captain", 1100, Color3.fromRGB(112, 34, 42), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.4, deckY, -5), "CorsairCannoneer_1", "Corsair Cannoneer", 320, Color3.fromRGB(52, 46, 58), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(3.4, deckY, -5), "CorsairCannoneer_2", "Corsair Cannoneer", 320, Color3.fromRGB(52, 46, 58), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-3.4, deckY, 1), "CorsairCannoneer_3", "Corsair Cannoneer", 320, Color3.fromRGB(52, 46, 58), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(3.4, deckY, 1), "CorsairCutlass_1", "Corsair Cutlass", 280, Color3.fromRGB(68, 52, 42), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, -9), "CorsairCutlass_2", "Corsair Cutlass", 280, Color3.fromRGB(68, 52, 42), skin, false)
	else
		local skin = Color3.fromRGB(214, 174, 138)
		addHumanoidCrewMember(m, hull, Vector3.new(0, deckY, 4), "CorsairSkiffCaptain", "Corsair Skiff Captain", 450, Color3.fromRGB(92, 40, 48), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(-2.2, deckY, -3), "CorsairRifleman_1", "Corsair Rifleman", 160, Color3.fromRGB(56, 48, 44), skin, false)
		addHumanoidCrewMember(m, hull, Vector3.new(2.2, deckY, -3), "CorsairRifleman_2", "Corsair Rifleman", 160, Color3.fromRGB(56, 48, 44), skin, false)
	end

	return {
		model = m,
		orbitCenter = Vector3.new(pos.X, Islands.OCEAN_Y + 1.5, pos.Z),
		orbitRadius = if isGhost then 85 elseif isGunboat then 68 else 52,
		orbitSpeed = if isGhost then 0.16 elseif isGunboat then 0.22 else 0.34,
		phase = math.random() * math.pi * 2,
		archetype = archetype,
	}
end

local function ensurePatrolsFolder(): Folder
	if patrolsFolder and patrolsFolder.Parent then
		return patrolsFolder
	end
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

function SeaDangerService.init()
	if initialized then
		return
	end
	initialized = true
	ensurePatrolsFolder()

	-- Smooth throttled patrol bobbing & circling loop (synced via Workspace:GetServerTimeNow())
	local bobAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		bobAccum += dt
		if bobAccum < 0.08 then
			return
		end
		bobAccum = 0
		local t = Workspace:GetServerTimeNow()
		for i = #activePatrols, 1, -1 do
			local p = activePatrols[i]
			if not p.model.Parent or not p.model.PrimaryPart then
				table.remove(activePatrols, i)
				continue
			end
			local ang = p.phase + t * p.orbitSpeed
			local px = p.orbitCenter.X + math.cos(ang) * p.orbitRadius
			local pz = p.orbitCenter.Z + math.sin(ang) * p.orbitRadius
			local waveY = WaveMath.sampleHeight(px, pz, t, 1.0)
			local yaw = -ang -- tangent heading
			local pitch = math.sin(t * 1.4 + p.phase) * math.rad(4.5)
			local roll = math.cos(t * 1.1 + p.phase) * math.rad(5.5)
			p.model:PivotTo(CFrame.new(px, waveY + 1.5, pz) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll))
		end
	end)

	task.spawn(function()
		while true do
			local nowT = Workspace:GetServerTimeNow()
			local isFullMoon = Workspace:GetAttribute("IsFullMoon") == true
			local spawnChance = if isFullMoon then 0.25 else 0.16

			-- Prune destroyed or abandoned patrols
			for i = #activePatrols, 1, -1 do
				local patrol = activePatrols[i]
				local hull = patrol.model.PrimaryPart
				if not patrol.model.Parent or not hull then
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

			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not hrp then
					player:SetAttribute("SeaDangerLevel", 0)
					continue
				end

				local lvl = computeDangerLevel(hrp.Position)
				player:SetAttribute("SeaDangerLevel", lvl)

				-- Tier 3..6: Apply deterministic Rankine-vortex whirlpool/current velocity UNLESS riding a Sky-Trench Crystal boat
				local seatedBoat = getSeatedBoatModel(player)
				if lvl >= 3 and hrp.Position.Y <= Islands.OCEAN_Y + 28 and not isRidingCrystalBoat(player) then
					local vortexVel = SeaDangerService.sampleCurrentVelocity(hrp.Position, lvl, nowT)
					if seatedBoat and seatedBoat.PrimaryPart then
						-- Persist drift vector for BoatService's LinearVelocity buoyancy solver
						seatedBoat:SetAttribute("CurrentDriftVel", vortexVel)
					elseif not hrp.Anchored then
						hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + vortexVel * 0.22
					end
				elseif seatedBoat then
					seatedBoat:SetAttribute("CurrentDriftVel", Vector3.zero)
				end

				-- Escalating 100% humanoid patrols: Skiff (D1-2), Gunboat (D3-4), Ghost Ship (D5-6 / Full Moon)
				if lvl >= 1 and #activePatrols < MAX_ACTIVE_PATROLS and math.random() < spawnChance then
					local archetype = if lvl >= 5 or (isFullMoon and lvl >= 3)
						then "ghost"
						elseif lvl >= 3 then "gunboat"
						else "skiff"
					local spawnAngle = math.random() * math.pi * 2
					local spawnOffset = Vector3.new(math.cos(spawnAngle) * 145, 0, math.sin(spawnAngle) * 145)
					local patrol = buildHumanoidPatrol(hrp.Position + spawnOffset, archetype)
					patrol.model.Parent = ensurePatrolsFolder()
					table.insert(activePatrols, patrol)
				end
			end

			task.wait(UPDATE_INTERVAL_SEC)
		end
	end)
end

return SeaDangerService
