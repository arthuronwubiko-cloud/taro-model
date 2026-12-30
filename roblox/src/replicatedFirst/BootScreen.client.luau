--!strict
-- Sea Action RPG Boot-Up Screen (ReplicatedFirst)
-- Zero-glow matte-ink palette (RGB <= 217, TextStrokeTransparency = 1, ApplyStrokeMode = Border).
-- DeviceSafeInsets layout supporting Desktop (1920x1080) & Compact Notch Mobile (800x360 @ 0.75-1.25x).
-- Single Smart CTA: [ENTER: <LAST SEA> · <LAST ISLAND>] + Fast Mode toggle (NO Sea switcher!).

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)

local player = Players.LocalPlayer
if not player then return end

player:SetAttribute("BootScreenActive", true)

local SEA_LABELS: { [number]: string } = {
	[1] = "FIRST SEA",
	[2] = "SECOND SEA",
	[3] = "THIRD SEA",
}

local FALLBACK_ISLAND_NAMES: { [string]: string } = {
	tarot_sanctuary = "Tarot Sanctuary",
	north_docks = "North Docks",
	seagull_lighthouse = "Seagull Lighthouse",
	iron_foundry = "Iron Foundry",
	whisper_marsh = "Whisper Marsh",
	compass_atoll = "Compass Atoll",
	wrecked_galley = "Wrecked Galley",
	white_sand_dunes = "White Sand Dunes",
	stonewall_fort = "Stonewall Fort",
	hanging_woods = "Hanging Woods",
	puppet_stage_isle = "Puppet Stage Isle",
	stone_turtle_isle = "Stone Turtle Isle",
	storm_cathedral = "Storm Cathedral",
	ash_crater_isle = "Ash Crater Isle",
	crystal_glacier = "Crystal Glacier",
	red_moon_reef = "Red Moon Reef",
	skyfall_trench = "Skyfall Trench",
	iron_lock_prison = "Iron Lock Prison",
	sky_pagodas = "Sky Pagodas",
	glow_trench_isle = "Glow Trench Isle",
	starlight_throne = "Starlight Throne",
}

local IslandsMod: any = nil
pcall(function()
	local shared = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 2)
	local islMod = shared and (shared:FindFirstChild("Islands") or shared:WaitForChild("Islands", 2))
	if islMod and islMod:IsA("ModuleScript") then
		local okMod, mod = pcall(require, islMod)
		if okMod then IslandsMod = mod end
	end
end)

local function resolveIslandName(rawId: any): string
	local id = if typeof(rawId) == "string" and rawId ~= "" then rawId else "north_docks"
	if id == "windmill_terrace" then id = "seagull_lighthouse" end
	if IslandsMod and typeof(IslandsMod.getById) == "function" then
		local ok, def = pcall(IslandsMod.getById, id)
		if ok and def and typeof(def.name) == "string" then return def.name end
	end
	return FALLBACK_ISLAND_NAMES[id] or "North Docks"
end

local function styleCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function styleBorder(parent: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 5)
if not playerGui then
	player:SetAttribute("BootScreenActive", false)
	return
end

local oldBoot = playerGui:FindFirstChild("TarosBootScreen")
if oldBoot then oldBoot:Destroy() end

local bootGui = Instance.new("ScreenGui")
bootGui.Name = "TarosBootScreen"
bootGui.ResetOnSpawn = false
bootGui.IgnoreGuiInset = false
bootGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
bootGui.DisplayOrder = 100
bootGui.Parent = playerGui

local backdrop = Instance.new("Frame")
backdrop.Name = "BootBackdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
backdrop.BackgroundTransparency = 0.28
backdrop.BorderSizePixel = 0
backdrop.Parent = bootGui

local cardW = 500
local cardH = 220

local card = Instance.new("Frame")
card.Name = "BootCard"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(cardW, cardH)
card.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
card.BackgroundTransparency = 0.08
card.BorderSizePixel = 0
card.Parent = backdrop
styleCorner(card, 10)
styleBorder(card, Color3.fromRGB(196, 162, 72), 1.6)

local cardScale = Instance.new("UIScale")
cardScale.Name = "BootCardScale"
cardScale.Scale = 1.0
cardScale.Parent = card

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "TitleLabel"
titleLabel.Position = UDim2.fromOffset(18, 16)
titleLabel.Size = UDim2.fromOffset(cardW - 36, 36)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextSize = 24
titleLabel.TextColor3 = Color3.fromRGB(214, 178, 72)
titleLabel.TextStrokeTransparency = 1
titleLabel.Text = "LEGENDS OF THE TAROS"
titleLabel.Parent = card

local subtitleLabel = Instance.new("TextLabel")
subtitleLabel.Name = "SubtitleLabel"
subtitleLabel.Position = UDim2.fromOffset(18, 52)
subtitleLabel.Size = UDim2.fromOffset(cardW - 36, 22)
subtitleLabel.BackgroundTransparency = 1
subtitleLabel.Font = Enum.Font.GothamBold
subtitleLabel.TextSize = 12
subtitleLabel.TextColor3 = Color3.fromRGB(178, 186, 204)
subtitleLabel.TextStrokeTransparency = 1
subtitleLabel.Text = "FIRST SEA · 21 ISLANDS · SEA ACTION RPG"
subtitleLabel.Parent = card

local progressLabel = Instance.new("TextLabel")
progressLabel.Name = "ProgressLabel"
progressLabel.Position = UDim2.fromOffset(18, 84)
progressLabel.Size = UDim2.fromOffset(cardW - 36, 22)
progressLabel.BackgroundTransparency = 1
progressLabel.Font = Enum.Font.GothamBold
progressLabel.TextSize = 13
progressLabel.TextColor3 = Color3.fromRGB(212, 214, 216)
progressLabel.TextStrokeTransparency = 1
progressLabel.Text = "CHARTING ISLANDS... 0% (0/21)"
progressLabel.Parent = card

local barTrack = Instance.new("Frame")
barTrack.Name = "ProgressTrack"
barTrack.Position = UDim2.fromOffset(18, 112)
barTrack.Size = UDim2.fromOffset(cardW - 36, 16)
barTrack.BackgroundColor3 = Color3.fromRGB(26, 30, 44)
barTrack.BorderSizePixel = 0
barTrack.Parent = card
styleCorner(barTrack, 6)
styleBorder(barTrack, Color3.fromRGB(82, 92, 118), 1)

local barFill = Instance.new("Frame")
barFill.Name = "ProgressFill"
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(194, 156, 62)
barFill.BorderSizePixel = 0
barFill.Parent = barTrack
styleCorner(barFill, 6)

-- Single horizontal row with strictly 2 buttons: Smart CTA Enter + Fast Mode Toggle (NO Sea switcher!)
local fastMode = false
local enterBtn = Instance.new("TextButton")
enterBtn.Name = "EnterWorldButton"
enterBtn.Position = UDim2.fromOffset(18, 148)
enterBtn.Size = UDim2.fromOffset(322, 52)
enterBtn.BackgroundColor3 = Color3.fromRGB(142, 108, 38)
enterBtn.Font = Enum.Font.GothamBlack
enterBtn.TextSize = 12
enterBtn.TextWrapped = true
enterBtn.TextColor3 = Color3.fromRGB(216, 214, 206)
enterBtn.TextStrokeTransparency = 1
enterBtn.Text = "[ENTER: FIRST SEA · NORTH DOCKS]"
enterBtn.Parent = card
styleCorner(enterBtn, 8)
styleBorder(enterBtn, Color3.fromRGB(214, 178, 72), 1.4)

local fastBtn = Instance.new("TextButton")
fastBtn.Name = "FastModeToggleButton"
fastBtn.Position = UDim2.fromOffset(352, 148)
fastBtn.Size = UDim2.fromOffset(130, 52)
fastBtn.BackgroundColor3 = Color3.fromRGB(32, 38, 54)
fastBtn.Font = Enum.Font.GothamBold
fastBtn.TextSize = 12
fastBtn.TextWrapped = true
fastBtn.TextColor3 = Color3.fromRGB(204, 210, 216)
fastBtn.TextStrokeTransparency = 1
fastBtn.Text = "FAST MODE: OFF"
fastBtn.Parent = card
styleCorner(fastBtn, 8)
styleBorder(fastBtn, Color3.fromRGB(88, 102, 132), 1.2)

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	local safeW = math.max(280, if vpW <= 900 then vpW - 88 else vpW - 40)
	local safeH = math.max(200, if vpH <= 480 then vpH - 36 else vpH - 40)
	local rawUserScale = tonumber(player:GetAttribute("UiScale")) or 1.0
	local clampedUser = math.clamp(rawUserScale, 0.75, 1.25)
	local maxFit = math.min((safeW - 12) / cardW, (safeH - 12) / cardH, 1.25)
	cardScale.Scale = math.clamp(math.min(clampedUser, maxFit), 0.75, 1.25)
end

local function updateCtaText()
	local seaId = math.clamp(math.floor(tonumber(player:GetAttribute("CurrentSeaId")) or 1), 1, 3)
	local seaLabel = SEA_LABELS[seaId] or "FIRST SEA"
	local rawIsl = player:GetAttribute("LastIslandId")
	if typeof(rawIsl) ~= "string" or rawIsl == "" then rawIsl = player:GetAttribute("HomeIslandId") end
	local islName = resolveIslandName(rawIsl)
	enterBtn.Text = string.format("[ENTER: %s · %s]", seaLabel, string.upper(islName))
end

local function updateProgress()
	local rawBuilt = tonumber(Workspace:GetAttribute("WorldIslandsBuilt")) or 0
	local built = math.clamp(math.floor(rawBuilt), 0, 21)
	local ready = Workspace:GetAttribute("WorldReady") == true
	local pct = math.clamp(math.floor((built / 21) * 100 + 0.5), 0, 100)
	if ready then
		pct = 100
		progressLabel.Text = string.format("WORLD READY · 100%% (%d/21 ISLANDS)", built)
		enterBtn.BackgroundColor3 = Color3.fromRGB(168, 128, 42)
	else
		progressLabel.Text = string.format("CHARTING ISLANDS... %d%% (%d/21)", pct, built)
		enterBtn.BackgroundColor3 = Color3.fromRGB(78, 70, 48)
	end
	barFill.Size = UDim2.fromScale(pct / 100, 1)
end

local dismissed = false
local orbitConn: RBXScriptConnection? = nil
local orbitAngle = 0
local enterRequested = false

local function setupOrbitCamera()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	pcall(function()
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(Vector3.new(260, 145, 0), Vector3.new(0, 24, 0))
	end)
	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then
		orbitConn = sig:Connect(function(dt: number)
			if dismissed then return end
			local curCam = Workspace.CurrentCamera
			if not curCam then return end
			orbitAngle += (tonumber(dt) or 0.016) * 0.16
			local eye = Vector3.new(math.cos(orbitAngle) * 260, 145, math.sin(orbitAngle) * 260)
			pcall(function()
				curCam.CameraType = Enum.CameraType.Scriptable
				curCam.CFrame = CFrame.lookAt(eye, Vector3.new(0, 24, 0))
			end)
		end)
	end
end

local function dismissBootScreen()
	if dismissed then return end
	dismissed = true
	local conn = orbitConn
	if conn then
		pcall(function() conn:Disconnect() end)
		orbitConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then pcall(function() cam.CameraType = Enum.CameraType.Custom end) end
	player:SetAttribute("BootScreenActive", false)
	if bootGui then bootGui.Enabled = false end
end

local bootRemote: RemoteEvent? = nil
local function getBootRemote(): RemoteEvent?
	if bootRemote and bootRemote.Parent then return bootRemote end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local remMod = shared and shared:FindFirstChild("Remotes")
	if remMod then
		local ok, Remotes = pcall(require, remMod)
		if ok and Remotes and type(Remotes.getEvent) == "function" then
			local okEv, ev = pcall(Remotes.getEvent, "BootAction")
			if okEv and ev then
				bootRemote = ev
				return ev
			end
		end
	end
	local folder = ReplicatedStorage:FindFirstChild("TarosRemotes")
	local ev = folder and folder:FindFirstChild("BootAction")
	if ev and ev:IsA("RemoteEvent") then
		bootRemote = ev
		return ev
	end
	return nil
end

local function bindBootRemoteListener(ev: RemoteEvent)
	ev.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then return end
		if payload.action == "Entered" or payload.action == "RoutingSea" then dismissBootScreen() end
	end)
end

fastBtn.MouseButton1Click:Connect(function()
	fastMode = not fastMode
	fastBtn.Text = if fastMode then "FAST MODE: ON" else "FAST MODE: OFF"
	fastBtn.BackgroundColor3 = if fastMode then Color3.fromRGB(48, 128, 76) else Color3.fromRGB(32, 38, 54)
end)

enterBtn.MouseButton1Click:Connect(function()
	if dismissed or enterRequested then return end
	enterRequested = true
	enterBtn.Text = "ENTERING WORLD..."
	local ev = getBootRemote()
	if ev then
		ev:FireServer({
			action = "EnterWorld",
			fastMode = fastMode,
		})
	else
		dismissBootScreen()
	end
end)

Workspace:GetAttributeChangedSignal("WorldIslandsBuilt"):Connect(updateProgress)
Workspace:GetAttributeChangedSignal("WorldReady"):Connect(updateProgress)
player:GetAttributeChangedSignal("LastIslandId"):Connect(updateCtaText)
player:GetAttributeChangedSignal("HomeIslandId"):Connect(updateCtaText)
player:GetAttributeChangedSignal("CurrentSeaId"):Connect(updateCtaText)
player:GetAttributeChangedSignal("UiScale"):Connect(updateResponsiveScale)

updateResponsiveScale()
updateCtaText()
updateProgress()
setupOrbitCamera()

local PRELOAD_TIMEOUT_SEC = 4.5
local PRELOAD_BATCH_SIZE = 12

local function runBoundedAssetPreload()
	local preloadEntries: { { id: string, isAudio: boolean } } = {}
	local seen: { [string]: boolean } = {}
	local function addId(id: any, isAudio: boolean?)
		if typeof(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(preloadEntries, { id = id, isAudio = (isAudio == true) })
		end
	end

	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		if not shared then return end
		local audioMod = shared:FindFirstChild("AudioCatalog")
		if audioMod then
			local AudioCatalog = require(audioMod)
			if AudioCatalog and type(AudioCatalog.getPreloadIds) == "function" then
				for _, id in ipairs(AudioCatalog.getPreloadIds()) do
					addId(id, true)
				end
			end
		end
		local pbrMod = shared:FindFirstChild("PbrPalette")
		if pbrMod then
			local PbrPalette = require(pbrMod)
			if PbrPalette and type(PbrPalette.getPrebakedPreloadIds) == "function" then
				for _, id in ipairs(PbrPalette.getPrebakedPreloadIds()) do
					addId(id, false)
				end
			end
		end
	end)

	-- Also pick up PREBAKED_SURFACE_ASSETS if PbrMaterialInit published them
	pcall(function()
		local g: any = _G
		local prebaked = g.TarosPrebakedSurfaceAssets
		if type(prebaked) == "table" then
			for _, desc in pairs(prebaked) do
				if type(desc) == "table" then
					local d = desc :: { [string]: any }
					if d.enabled == true then
						addId(d.colorMap, false)
						addId(d.normalMap, false)
						addId(d.metalnessMap, false)
						addId(d.roughnessMap, false)
					end
				end
			end
		end
	end)

	if #preloadEntries == 0 then return end

	local cp: any = nil
	pcall(function() cp = game:GetService("ContentProvider") end)
	if not cp or type(cp.PreloadAsync) ~= "function" then return end

	local total = #preloadEntries
	local completed = 0
	local done = false
	local timedOut = false
	local watchdogThread: thread? = nil
	local tempAudioPlayers: { Instance } = {}

	local function finishPreload(fromTimeout: boolean)
		if done then return end
		done = true
		if fromTimeout then
			timedOut = true
		elseif watchdogThread then
			local wt = watchdogThread
			pcall(function() task.cancel(wt) end)
		end
		watchdogThread = nil
		for _, inst in ipairs(tempAudioPlayers) do
			pcall(function() inst:Destroy() end)
		end
		table.clear(tempAudioPlayers)
		if not dismissed then updateProgress() end
	end

	-- Bounded 4.5s timeout watchdog so slow or offline mobile CDNs smoothly advance
	watchdogThread = task.delay(PRELOAD_TIMEOUT_SEC, function()
		if not done then finishPreload(true) end
	end)

	-- Chunked per-batch pcall so a single stalled/failing asset batch cannot block or abort boot.
	-- Audio IDs must be wrapped in AudioPlayer instances (never raw strings, which PreloadAsync treats as Images).
	task.spawn(function()
		for startIdx = 1, total, PRELOAD_BATCH_SIZE do
			if done or timedOut or dismissed then break end
			local batch: { any } = {}
			local endIdx = math.min(total, startIdx + PRELOAD_BATCH_SIZE - 1)
			for i = startIdx, endIdx do
				local entry = preloadEntries[i]
				if entry.isAudio then
					local okAp, ap = pcall(function(): Instance
						local playerInst = Instance.new("AudioPlayer")
						playerInst.Asset = entry.id
						return playerInst
					end)
					if okAp and ap then
						table.insert(tempAudioPlayers, ap)
						table.insert(batch, ap)
					end
				else
					table.insert(batch, entry.id)
				end
			end
			if #batch > 0 then
				local ok = pcall(function()
					local cpSvc = game:GetService("ContentProvider")
					cpSvc:PreloadAsync(batch, function(_assetId: string, _status: any)
						if timedOut or done or dismissed then return end
						completed += 1
						if Workspace:GetAttribute("WorldReady") ~= true then
							local pct = math.clamp(math.floor((completed / total) * 100 + 0.5), 0, 100)
							progressLabel.Text = string.format("PRELOADING ASSETS... %d%% (%d/%d)", pct, completed, total)
							barFill.Size = UDim2.fromScale(pct / 100, 1)
						end
					end)
				end)
				if not ok then completed = math.min(total, completed + #batch) end
			end
		end
		finishPreload(false)
	end)
end

task.defer(function()
	local ev = getBootRemote()
	if ev then
		bindBootRemoteListener(ev)
	else
		local folder = ReplicatedStorage:WaitForChild("TarosRemotes", 5)
		local found = folder and folder:WaitForChild("BootAction", 5)
		if found and found:IsA("RemoteEvent") then
			bootRemote = found
			bindBootRemoteListener(found)
		end
	end
end)

task.defer(runBoundedAssetPreload)
