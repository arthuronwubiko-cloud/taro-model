--!strict
-- Global 40-Minute Day/Night Clock (20m Day + 20m Night), 20-Day Master Phenomenon Calendar,
-- Strict ServerStorage.VaultedPhenomena Lockout & Safe Driftwood-Raft Evacuation

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local Islands = require(Shared:WaitForChild("Islands"))

local GerstnerWaveField: any = nil
do
	local gMod = Shared:FindFirstChild("GerstnerWaveField")
	if gMod then
		local okG, modG = pcall(require, gMod)
		if okG then GerstnerWaveField = modG end
	end
end

local PhenomenaClockSchema: any = nil
do
	local sMod = Shared:FindFirstChild("PhenomenaClockSchema")
	if sMod then
		local okS, modS = pcall(require, sMod)
		if okS then PhenomenaClockSchema = modS end
	end
end

local WORLD_EPOCH_UTC = 1767225600
local DAY_LENGTH_SEC = 2400 -- 40 real minutes (20m Daylight + 20m Nighttime)
local CYCLE_DAYS = 20 -- 800 real minutes (13h 20m)

export type ClockSnapshot = {
	daySlot: number, -- 0..19
	isNight: boolean,
	clockTime: number, -- 0..24
	secondsRemainingInDay: number,
	moonPhase: string, -- 8-phase Lunar Cycle (#44)
	isFullMoon: boolean,
	activePhenomenonId: string?,
	activePhenomenonName: string?,
	activePhenomenonCenter: Vector3?,
	-- Transition aliases (mirror canonical keys identically)
	dayIndex: number,
	remainingSec: number,
	activeEventName: string?,
	phenomenonName: string?,
}

local MOON_PHASES = {
	"New Moon",
	"Waxing Crescent",
	"First Quarter",
	"Waxing Gibbous",
	"Full Moon",
	"Waning Gibbous",
	"Last Quarter",
	"Waning Crescent",
}

local PhenomenaClockService = {}
local externalCargoCleanupCb: ((Vector3, number) -> ())? = nil

local vaultFolder: Folder
local activeFolder: Folder
local currentlyActiveId: string? = nil
local lastIsFullMoon = false
local warnedPreDespawnDay: number = -1
local warnedPreSpawnDay: number = -1

local cachedFogColor: Color3? = nil
local cachedFogEnd: number? = nil

local function broadcastToast(text: string, color: Color3)
	local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
	if not remotes then return end
	local toast = remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
	if toast then toast:FireAllClients({ text = text, color = color }) end
	local ticker = remotes:FindFirstChild("ServerTicker") :: RemoteEvent?
	if ticker then ticker:FireAllClients({ text = text, color = color }) end
end

local OWNED_CC_NAMES: { [string]: boolean } = {
	TarosLunarCC = true,
	TarosImpactCC = true,
}

local function cleanupDuplicatePostEffects(container: Instance?)
	if not container then return end
	local keptBloom: BloomEffect? = nil
	local keptAtmo: Atmosphere? = nil
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("BloomEffect") then
			if child.Name == "TarosBloom" and not keptBloom then
				keptBloom = child
			else
				pcall(function() child:Destroy() end)
			end
		elseif child:IsA("SunRaysEffect") then
			-- Remove Baseplate SunRaysEffect so midday glare never triggers HDR washout
			pcall(function() child:Destroy() end)
		elseif child:IsA("Atmosphere") then
			if child.Name == "TarosAtmosphere" and not keptAtmo then
				keptAtmo = child
			else
				pcall(function() child:Destroy() end)
			end
		elseif child:IsA("ColorCorrectionEffect") then
			if not OWNED_CC_NAMES[child.Name] then pcall(function() child:Destroy() end) end
		end
	end
end

local function enforceMatteHdrEnvelope(clockTime: number, isFullMoon: boolean)
	cleanupDuplicatePostEffects(Lighting)
	pcall(function()
		local cam = Workspace.CurrentCamera
		if cam then cleanupDuplicatePostEffects(cam) end
	end)

	-- Smooth day (1.40..1.85) / night (0.60..0.90) brightness curve
	local dayFactor = 0
	if clockTime >= 6 and clockTime <= 18 then dayFactor = math.sin(((clockTime - 6) / 12) * math.pi) end
	local targetBrightness: number
	if dayFactor > 0 then
		targetBrightness = 1.40 + 0.45 * dayFactor
	else
		targetBrightness = if isFullMoon then 0.85 else 0.72
	end
	Lighting.Brightness = math.clamp(targetBrightness, 0.60, 1.85)
	Lighting.ExposureCompensation = math.clamp(if isFullMoon then -0.05 else -0.12, -0.20, 0.0)
	Lighting.EnvironmentSpecularScale = math.min(Lighting.EnvironmentSpecularScale, 0.35)
	if Lighting.EnvironmentSpecularScale <= 0 then Lighting.EnvironmentSpecularScale = 0.30 end
	Lighting.EnvironmentDiffuseScale = math.min(Lighting.EnvironmentDiffuseScale, 0.65)
	if Lighting.EnvironmentDiffuseScale <= 0 then Lighting.EnvironmentDiffuseScale = 0.60 end

	-- Exactly 1 matte-calibrated BloomEffect so RGB <= 217 surfaces never bloom in midday sun
	local existingBloom = Lighting:FindFirstChild("TarosBloom")
	local bloom: BloomEffect
	if existingBloom and existingBloom:IsA("BloomEffect") then
		bloom = existingBloom
	else
		if existingBloom then existingBloom:Destroy() end
		local created = Instance.new("BloomEffect")
		created.Name = "TarosBloom"
		created.Parent = Lighting
		bloom = created
	end
	bloom.Enabled = true
	bloom.Threshold = 2.40
	bloom.Intensity = 0.18
	bloom.Size = 16
end

local function updateLunarLighting(isFullMoon: boolean)
	if cachedFogColor == nil then cachedFogColor = Lighting.FogColor end
	if cachedFogEnd == nil then cachedFogEnd = Lighting.FogEnd end
	local existingCC = Lighting:FindFirstChild("TarosLunarCC")
	local lunarCC: ColorCorrectionEffect
	if existingCC and existingCC:IsA("ColorCorrectionEffect") then
		lunarCC = existingCC
	else
		if existingCC then existingCC:Destroy() end
		local created = Instance.new("ColorCorrectionEffect")
		created.Name = "TarosLunarCC"
		created.Parent = Lighting
		lunarCC = created
	end
	if isFullMoon then
		lunarCC.TintColor = Color3.fromRGB(186, 202, 217)
		lunarCC.Brightness = 0.02
		lunarCC.Contrast = 0.06
		lunarCC.Saturation = -0.10
		Lighting.FogColor = Color3.fromRGB(48, 68, 108)
		Lighting.FogEnd = math.min(cachedFogEnd :: number, 2400)
	else
		lunarCC.TintColor = Color3.new(1, 1, 1)
		lunarCC.Brightness = 0
		lunarCC.Contrast = 0
		lunarCC.Saturation = 0
		Lighting.FogColor = cachedFogColor :: Color3
		Lighting.FogEnd = cachedFogEnd :: number
	end
end

local function getElapsed(): number
	local now = Workspace:GetServerTimeNow()
	return math.max(0, now - WORLD_EPOCH_UTC)
end

local function getPhenomenonForDay(daySlot: number, elapsedSec: number): Islands.PhenomenonDef?
	-- Check #26 Grand Clock of Chronos on empty quiet days (4, 9, 14, 19) once per 48h (72-day) cycle
	if daySlot == 4 or daySlot == 9 or daySlot == 14 or daySlot == 19 then
		local dayIndex = math.floor(elapsedSec / DAY_LENGTH_SEC)
		local dayIn48h = dayIndex % 72
		if dayIn48h < 5 then
			for _, ph in ipairs(Islands.PHENOMENA) do
				if ph.index == 26 then return ph end
			end
		end
	end

	for _, ph in ipairs(Islands.PHENOMENA) do
		if ph.index ~= 26 then
			for _, d in ipairs(ph.activeDays) do
				if d == daySlot then return ph end
			end
		end
	end
	return nil
end

function PhenomenaClockService.getSnapshot(): ClockSnapshot
	local elapsed = getElapsed()
	local dayIndex = math.floor(elapsed / DAY_LENGTH_SEC)
	local daySlot = dayIndex % CYCLE_DAYS
	local secInDay = elapsed % DAY_LENGTH_SEC
	local isNight = secInDay >= (DAY_LENGTH_SEC * 0.5)

	-- Map 0..1200s -> 6:00..18:00 Daylight, 1200..2400s -> 18:00..30:00 (wrapping 0..24) Nighttime
	local clockTime = (6 + (secInDay / DAY_LENGTH_SEC) * 24) % 24
	local ph = getPhenomenonForDay(daySlot, elapsed)
	local moonIdx = (dayIndex % 8) + 1
	local moonPhase = MOON_PHASES[moonIdx]
	local remaining = math.floor(DAY_LENGTH_SEC - secInDay)
	local phName = if ph then ph.name else nil

	local buildPayloadFn = if PhenomenaClockSchema then PhenomenaClockSchema.buildPayload else nil
	if type(buildPayloadFn) == "function" then return buildPayloadFn(daySlot, isNight, clockTime, remaining, moonPhase, isNight and moonIdx == 5, if ph then ph.id else nil, phName, if ph then ph.center else nil) end
	return {
		daySlot = daySlot,
		isNight = isNight,
		clockTime = clockTime,
		secondsRemainingInDay = remaining,
		moonPhase = moonPhase,
		isFullMoon = isNight and moonIdx == 5,
		activePhenomenonId = if ph then ph.id else nil,
		activePhenomenonName = phName,
		activePhenomenonCenter = if ph then ph.center else nil,
		dayIndex = daySlot,
		remainingSec = remaining,
		activeEventName = phName,
		phenomenonName = phName,
	}
end

local function resolveHomeIslandForPlayer(player: Player): Islands.IslandDef
	local homeId: string? = nil
	local pdsMod = script.Parent:FindFirstChild("PlayerDataService")
	if pdsMod then
		local ok, pds = pcall(require, pdsMod)
		if ok and type(pds) == "table" and type((pds :: any).getSession) == "function" then
			local session = (pds :: any).getSession(player)
			if session and session.profile and typeof(session.profile.homeIslandId) == "string" then homeId = session.profile.homeIslandId end
		end
	end
	if not homeId then
		local attr = player:GetAttribute("HomeIslandId")
		if typeof(attr) == "string" then homeId = attr end
	end
	return (if homeId then Islands.getById(homeId) else nil) or Islands.getByIndex(1) or Islands.LIST[1]
end

local SeaMapBoardService: any = nil
do
	local boardMod = script.Parent:FindFirstChild("SeaMapBoardService")
	if boardMod then
		local ok, mod = pcall(require, boardMod)
		if ok then SeaMapBoardService = mod end
	end
end

local function pushPhenomenonToMapBoard(islandId: string?, active: boolean, remainingSec: number)
	if not islandId or islandId == "" then return end
	if not SeaMapBoardService then
		local boardMod = script.Parent:FindFirstChild("SeaMapBoardService")
		if boardMod then
			local ok, mod = pcall(require, boardMod)
			if ok then SeaMapBoardService = mod end
		end
	end
	if SeaMapBoardService and type(SeaMapBoardService.setPhenomenonState) == "function" then pcall(SeaMapBoardService.setPhenomenonState, islandId, active, math.max(0, math.floor(remainingSec))) end
end

function PhenomenaClockService.releaseBoatConstraintsAndWelds(seat: Instance?)
	if not seat then return end
	for _, child in ipairs(seat:GetChildren()) do
		if child.Name == "SeatWeld" or child:IsA("Weld") or child:IsA("WeldConstraint") then pcall(function() child:Destroy() end) end
	end
end

function PhenomenaClockService.setCargoCleanupCallback(cb: ((Vector3, number) -> ())?) externalCargoCleanupCb = cb end

function PhenomenaClockService.clearPhenomenonCargo(phCenter: Vector3, phRadius: number)
	if externalCargoCleanupCb then pcall(externalCargoCleanupCb, phCenter, phRadius + 90) end
	local cargoMod = script.Parent and script.Parent:FindFirstChild("NavalCargoAndScrollService")
	if not cargoMod then return end
	local okC, cargoSvc = pcall(require, cargoMod)
	if okC and cargoSvc and type(cargoSvc.clearCargoInRadius) == "function" then pcall(cargoSvc.clearCargoInRadius, phCenter, phRadius + 90, "phenomenon_evacuation") end
end

local function clearCargoForPhenomenonEvac(userId: number, boatRef: Model?)
	local cargoMod = script.Parent and script.Parent:FindFirstChild("NavalCargoAndScrollService")
	if not cargoMod then return end
	local okC, cargoSvc = pcall(require, cargoMod)
	if okC and cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then
		pcall(cargoSvc.onBoatDestroyedOrRecalled, userId, boatRef, "phenomenon_evacuation")
		if boatRef then
			local boatOwnerId = tonumber(boatRef:GetAttribute("OwnerUserId")) or 0
			if boatOwnerId ~= 0 and boatOwnerId ~= userId then pcall(cargoSvc.onBoatDestroyedOrRecalled, boatOwnerId, boatRef, "phenomenon_evacuation") end
		end
	end
end

-- Safely evacuate players and seated boat crews from a closing phenomenon.
-- Seated boat crews are explicitly unseated (releasing SeatWeld while preserving BuoyancyAlign) and returned to their homeIsland.
function PhenomenaClockService.evacuatePhenomenon(phCenter: Vector3, phRadius: number)
	PhenomenaClockService.clearPhenomenonCargo(phCenter, phRadius)
	local relocatedBoats: { [Model]: boolean } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and char then
			local dist = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(phCenter.X, 0, phCenter.Z)).Magnitude
			if dist <= phRadius + 90 then
				local homeIsl = resolveHomeIslandForPlayer(player)
				local homePos = Islands.getHomeSpawnPosition(homeIsl)
				local seat = hum and hum.SeatPart

				if seat and hum then
					local boatModel = seat:FindFirstAncestorOfClass("Model")
					local isRealBoat = boatModel ~= nil and boatModel ~= char
					PhenomenaClockService.releaseBoatConstraintsAndWelds(seat)
					local boatRef: Model? = if isRealBoat then boatModel else nil
					clearCargoForPhenomenonEvac(player.UserId, boatRef)
					hum.Sit = false
					hum.Jump = true
					pcall(function()
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.AssemblyAngularVelocity = Vector3.zero
					end)
					char:PivotTo(CFrame.new(homePos + Vector3.new(0, 4, 0)))

					-- Relocate the boat cleanly to home dock while preserving & keeping BuoyancyAlign enabled
					if boatRef and boatRef.Parent and not relocatedBoats[boatRef] then
						relocatedBoats[boatRef] = true
						pcall(function()
							local dockSpawn = Islands.getBoatSpawnPosition(homeIsl)
							boatRef:PivotTo(CFrame.new(dockSpawn))
							if boatRef.PrimaryPart then
								boatRef.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
								boatRef.PrimaryPart.AssemblyAngularVelocity = Vector3.zero
								local align = boatRef.PrimaryPart:FindFirstChild("BuoyancyAlign")
								if align and align:IsA("AlignOrientation") then align.Enabled = true end
							end
						end)
					end

					local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
					local toast = remotes and remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
					if toast then toast:FireClient(player, {
						text = string.format("Phenomenon ended: boat crew safely evacuated to %s!", homeIsl.name),
						color = Color3.fromRGB(98, 217, 217),
					}) end
					continue
				end

				-- Clear unseated player's active cargo crate on phenomenon despawn
				clearCargoForPhenomenonEvac(player.UserId, nil)

				local raft = Instance.new("Part")
				raft.Name = "EvacuationDriftwoodRaft"
				raft.Size = Vector3.new(12, 1.2, 12)
				raft.Color = Color3.fromRGB(118, 84, 52)
				raft.Material = Enum.Material.WoodPlanks
				raft.Anchored = true
				local evacRaftY = if GerstnerWaveField and type(GerstnerWaveField.getEvacRaftY) == "function"
					then GerstnerWaveField.getEvacRaftY(hrp.Position.X, hrp.Position.Z, Workspace:GetServerTimeNow(), 2.05)
					else (IslandCoordinateAtlas.SEA_LEVEL_Y + 2.50)
				raft.Position = Vector3.new(hrp.Position.X, evacRaftY, hrp.Position.Z)
				raft.Parent = Workspace

				-- Return-to-Home-Point emergency portal beacon so players aren't stranded in Sea Danger 6
				local beacon = Instance.new("Part")
				beacon.Name = "RescuePortalBeacon"
				beacon.Size = Vector3.new(2.2, 6.5, 2.2)
				beacon.Color = Color3.fromRGB(72, 198, 217)
				beacon.Material = Enum.Material.SmoothPlastic
				beacon.Transparency = 0.2
				beacon.Anchored = true
				beacon.CanCollide = false
				beacon.Position = raft.Position + Vector3.new(0, 3.8, -3.5)
				beacon.Parent = raft

				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "EvacReturnPrompt"
				prompt.ActionText = "Return to Home Point"
				prompt.ObjectText = "Emergency Rescue Portal"
				prompt.KeyboardKeyCode = Enum.KeyCode.E
				prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
				prompt.HoldDuration = 0.25
				prompt.MaxActivationDistance = 18
				prompt.RequiresLineOfSight = false
				prompt.Parent = beacon

				prompt.Triggered:Connect(function(triggerPlayer: Player)
					local tChar = triggerPlayer.Character
					if not tChar then return end
					local tHomeIsl = resolveHomeIslandForPlayer(triggerPlayer)
					local tHomePos = Islands.getHomeSpawnPosition(tHomeIsl)
					tChar:PivotTo(CFrame.new(tHomePos + Vector3.new(0, 4, 0)))
					local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
					local toast = remotes and remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
					if toast then toast:FireClient(triggerPlayer, {
						text = string.format("Evacuated safely to %s!", tHomeIsl.name),
						color = Color3.fromRGB(98, 217, 217),
					}) end
				end)

				char:PivotTo(CFrame.new(raft.Position + Vector3.new(0, 4, 1.5)))
				task.delay(90, function()
					if raft and raft.Parent then raft:Destroy() end
				end)
			end
		end
	end
end

function PhenomenaClockService.start(onPhenomenonChanged: ((ClockSnapshot) -> ())?)
	vaultFolder = ServerStorage:FindFirstChild("VaultedPhenomena") :: Folder
	if not vaultFolder then
		vaultFolder = Instance.new("Folder")
		vaultFolder.Name = "VaultedPhenomena"
		vaultFolder.Parent = ServerStorage
	end

	activeFolder = Workspace:FindFirstChild("ActivePhenomena") :: Folder
	if not activeFolder then
		activeFolder = Instance.new("Folder")
		activeFolder.Name = "ActivePhenomena"
		activeFolder.Parent = Workspace
	end

	-- Initialize attributes immediately so WildHerbTreeService / SeaDangerService can read them
	local initSnap = PhenomenaClockService.getSnapshot()
	Workspace:SetAttribute("IsFullMoon", initSnap.isFullMoon)
	Workspace:SetAttribute("MoonPhase", initSnap.moonPhase)
	lastIsFullMoon = initSnap.isFullMoon
	Lighting.ClockTime = initSnap.clockTime
	enforceMatteHdrEnvelope(initSnap.clockTime, initSnap.isFullMoon)
	updateLunarLighting(initSnap.isFullMoon)
	if initSnap.activePhenomenonId then pushPhenomenonToMapBoard(initSnap.activePhenomenonId, true, initSnap.secondsRemainingInDay) end

	task.spawn(function()
		local lastBoardPushAt = 0
		while true do
			local elapsed = getElapsed()
			local dayIndex = math.floor(elapsed / DAY_LENGTH_SEC)
			local snap = PhenomenaClockService.getSnapshot()
			Lighting.ClockTime = snap.clockTime
			enforceMatteHdrEnvelope(snap.clockTime, snap.isFullMoon)

			-- Live Full Moon attributes & rising/falling edge hooks
			Workspace:SetAttribute("IsFullMoon", snap.isFullMoon)
			Workspace:SetAttribute("MoonPhase", snap.moonPhase)
			if snap.isFullMoon ~= lastIsFullMoon then
				lastIsFullMoon = snap.isFullMoon
				updateLunarLighting(snap.isFullMoon)
				if snap.isFullMoon then
					broadcastToast("A Full Moon rises over the First Sea... (2.5x Wild Spirit Herb luck & Sea Danger surge)", Color3.fromRGB(168, 206, 217))
				else
					broadcastToast("The Full Moon fades behind the clouds.", Color3.fromRGB(196, 204, 214))
				end
			end

			-- 5-minute (300s) pre-spawn / pre-despawn warnings for #21-#26 Phenomena
			if snap.secondsRemainingInDay <= 300 and snap.secondsRemainingInDay > 0 then
				if snap.activePhenomenonName and warnedPreDespawnDay ~= dayIndex then
					warnedPreDespawnDay = dayIndex
					broadcastToast(string.format("WARNING: %s vanishes in 5 minutes!", snap.activePhenomenonName), Color3.fromRGB(217, 182, 86))
				end
				local nextDaySlot = (snap.daySlot + 1) % CYCLE_DAYS
				local nextPh = getPhenomenonForDay(nextDaySlot, elapsed + snap.secondsRemainingInDay + 5)
				if nextPh and warnedPreSpawnDay ~= dayIndex then
					warnedPreSpawnDay = dayIndex
					broadcastToast(string.format("OMEN: %s emerges in 5 minutes!", nextPh.name), nextPh.accentColor)
				end
			end

			if snap.activePhenomenonId ~= currentlyActiveId then
				-- Vault previous active phenomenon & safely evacuate players and seated boat crews
				local prevId = currentlyActiveId
				if prevId then
					pushPhenomenonToMapBoard(prevId, false, 0)
					local prevModel = activeFolder:FindFirstChild("Phenomenon_" .. prevId)
					for _, ph in ipairs(Islands.PHENOMENA) do
						if ph.id == prevId then
							PhenomenaClockService.evacuatePhenomenon(ph.center, ph.radius)
							break
						end
					end
					if prevModel then prevModel.Parent = vaultFolder end
				end

				-- Unvault new active phenomenon for this 40-minute day
				local nextId = snap.activePhenomenonId
				currentlyActiveId = nextId
				if nextId then
					local nextModel = vaultFolder:FindFirstChild("Phenomenon_" .. nextId)
					if nextModel then nextModel.Parent = activeFolder end
					pushPhenomenonToMapBoard(nextId, true, snap.secondsRemainingInDay)
				end

				local cb = onPhenomenonChanged
				if cb then cb(snap) end
			elseif currentlyActiveId and (os.clock() - lastBoardPushAt) >= 15.0 then
				lastBoardPushAt = os.clock()
				pushPhenomenonToMapBoard(currentlyActiveId, true, snap.secondsRemainingInDay)
			end

			task.wait(2.0)
		end
	end)
end

return PhenomenaClockService
