--!strict
-- Global 40-Minute Day/Night Clock (20m Day + 20m Night), 20-Day Master Phenomenon Calendar,
-- Strict ServerStorage.VaultedPhenomena Lockout & Safe Driftwood-Raft Evacuation

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))

local WORLD_EPOCH_UTC = 1767225600
local DAY_LENGTH_SEC = 2400 -- 40 real minutes (20m Daylight + 20m Nighttime)
local CYCLE_DAYS = 20       -- 800 real minutes (13h 20m)

export type ClockSnapshot = {
	daySlot: number,         -- 0..19
	isNight: boolean,
	clockTime: number,       -- 0..24
	secondsRemainingInDay: number,
	moonPhase: string,       -- 8-phase Lunar Cycle (#44)
	isFullMoon: boolean,
	activePhenomenonId: string?,
	activePhenomenonName: string?,
	activePhenomenonCenter: Vector3?,
}

local MOON_PHASES = {
	"New Moon", "Waxing Crescent", "First Quarter", "Waxing Gibbous",
	"Full Moon", "Waning Gibbous", "Last Quarter", "Waning Crescent",
}

local PhenomenaClockService = {}

local vaultFolder: Folder
local activeFolder: Folder
local currentlyActiveId: string? = nil
local lastIsFullMoon = false
local warnedPreDespawnDay: number = -1
local warnedPreSpawnDay: number = -1

local function broadcastToast(text: string, color: Color3)
	local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
	if not remotes then
		return
	end
	local toast = remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
	if toast then
		toast:FireAllClients({ text = text, color = color })
	end
	local ticker = remotes:FindFirstChild("ServerTicker") :: RemoteEvent?
	if ticker then
		ticker:FireAllClients(text)
	end
end

local function updateLunarLighting(isFullMoon: boolean)
	local lunarCC = Lighting:FindFirstChild("TarosLunarCC") :: ColorCorrectionEffect?
	if not lunarCC then
		lunarCC = Instance.new("ColorCorrectionEffect")
		lunarCC.Name = "TarosLunarCC"
		lunarCC.Parent = Lighting
	end
	if isFullMoon then
		lunarCC.TintColor = Color3.fromRGB(205, 224, 255)
		lunarCC.Brightness = 0.06
		lunarCC.Contrast = 0.08
		lunarCC.Saturation = -0.10
		Lighting.FogColor = Color3.fromRGB(48, 68, 108)
	else
		lunarCC.TintColor = Color3.new(1, 1, 1)
		lunarCC.Brightness = 0
		lunarCC.Contrast = 0
		lunarCC.Saturation = 0
	end
end

local function getElapsed(): number
	local now = Workspace:GetServerTimeNow()
	return math.max(0, now - WORLD_EPOCH_UTC)
end

local function getPhenomenonForDay(daySlot: number, elapsedSec: number): Islands.PhenomenonDef?
	-- Check #26 Grand Clock of Chronos on empty quiet days (4, 9, 14, 19) every ~48h cycle
	if daySlot == 4 or daySlot == 9 or daySlot == 14 or daySlot == 19 then
		local hours48Slot = math.floor(elapsedSec / (48 * 3600))
		local targetQuietDays = { 4, 9, 14, 19 }
		if targetQuietDays[(hours48Slot % 4) + 1] == daySlot then
			for _, ph in ipairs(Islands.PHENOMENA) do
				if ph.index == 26 then
					return ph
				end
			end
		end
	end

	for _, ph in ipairs(Islands.PHENOMENA) do
		if ph.index ~= 26 then
			for _, d in ipairs(ph.activeDays) do
				if d == daySlot then
					return ph
				end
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

	return {
		daySlot = daySlot,
		isNight = isNight,
		clockTime = clockTime,
		secondsRemainingInDay = math.floor(DAY_LENGTH_SEC - secInDay),
		moonPhase = moonPhase,
		isFullMoon = isNight and moonIdx == 5,
		activePhenomenonId = if ph then ph.id else nil,
		activePhenomenonName = if ph then ph.name else nil,
		activePhenomenonCenter = if ph then ph.center else nil,
	}
end

-- Safely evacuate players standing on a closing phenomenon onto a buoyant driftwood raft
local function evacuatePhenomenon(phCenter: Vector3, phRadius: number)
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local dist = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(phCenter.X, 0, phCenter.Z)).Magnitude
			if dist <= phRadius + 90 then
				local raft = Instance.new("Part")
				raft.Name = "EvacuationDriftwoodRaft"
				raft.Size = Vector3.new(10, 1.2, 10)
				raft.Color = Color3.fromRGB(118, 84, 52)
				raft.Material = Enum.Material.WoodPlanks
				raft.Anchored = true
				raft.Position = Vector3.new(hrp.Position.X, Islands.OCEAN_Y + 0.8, hrp.Position.Z)
				raft.Parent = Workspace
				char:PivotTo(CFrame.new(raft.Position + Vector3.new(0, 4, 0)))
				task.delay(45, function()
					if raft and raft.Parent then
						raft:Destroy()
					end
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

	-- Initialize attributes immediately so WildFruitTreeService / SeaDangerService can read them
	local initSnap = PhenomenaClockService.getSnapshot()
	Workspace:SetAttribute("IsFullMoon", initSnap.isFullMoon)
	Workspace:SetAttribute("MoonPhase", initSnap.moonPhase)
	lastIsFullMoon = initSnap.isFullMoon
	updateLunarLighting(initSnap.isFullMoon)

	task.spawn(function()
		while true do
			local elapsed = getElapsed()
			local dayIndex = math.floor(elapsed / DAY_LENGTH_SEC)
			local snap = PhenomenaClockService.getSnapshot()
			Lighting.ClockTime = snap.clockTime

			-- Live Full Moon attributes & rising/falling edge hooks
			Workspace:SetAttribute("IsFullMoon", snap.isFullMoon)
			Workspace:SetAttribute("MoonPhase", snap.moonPhase)
			if snap.isFullMoon ~= lastIsFullMoon then
				lastIsFullMoon = snap.isFullMoon
				updateLunarLighting(snap.isFullMoon)
				if snap.isFullMoon then
					broadcastToast("A Full Moon rises over the First Sea... (2.5x Wild Fruit luck & Sea Danger surge)", Color3.fromRGB(168, 212, 255))
				else
					broadcastToast("The Full Moon fades behind the clouds.", Color3.fromRGB(205, 212, 224))
				end
			end

			-- 5-minute (300s) pre-spawn / pre-despawn warnings for #21-#26 Phenomena
			if snap.secondsRemainingInDay <= 300 and snap.secondsRemainingInDay > 0 then
				if snap.activePhenomenonName and warnedPreDespawnDay ~= dayIndex then
					warnedPreDespawnDay = dayIndex
					broadcastToast(
						string.format("WARNING: %s vanishes in 5 minutes!", snap.activePhenomenonName),
						Color3.fromRGB(255, 196, 86)
					)
				end
				local nextDaySlot = (snap.daySlot + 1) % CYCLE_DAYS
				local nextPh = getPhenomenonForDay(nextDaySlot, elapsed + snap.secondsRemainingInDay + 5)
				if nextPh and warnedPreSpawnDay ~= dayIndex then
					warnedPreSpawnDay = dayIndex
					broadcastToast(
						string.format("OMEN: %s emerges in 5 minutes!", nextPh.name),
						nextPh.accentColor
					)
				end
			end

			if snap.activePhenomenonId ~= currentlyActiveId then
				-- Vault previous active phenomenon & safely evacuate players
				if currentlyActiveId then
					local prevModel = activeFolder:FindFirstChild("Phenomenon_" .. currentlyActiveId)
					if prevModel then
						for _, ph in ipairs(Islands.PHENOMENA) do
							if ph.id == currentlyActiveId then
								evacuatePhenomenon(ph.center, ph.radius)
								break
							end
						end
						prevModel.Parent = vaultFolder
					end
				end

				-- Unvault new active phenomenon for this 40-minute day
				currentlyActiveId = snap.activePhenomenonId
				if currentlyActiveId then
					local nextModel = vaultFolder:FindFirstChild("Phenomenon_" .. currentlyActiveId)
					if nextModel then
						nextModel.Parent = activeFolder
					end
				end

				if onPhenomenonChanged then
					onPhenomenonChanged(snap)
				end
			end

			task.wait(2.0)
		end
	end)
end

return PhenomenaClockService
