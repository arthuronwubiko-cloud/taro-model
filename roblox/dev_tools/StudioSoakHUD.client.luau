--!strict
-- Dev-Only 1-Click Live Roblox Studio Soak HUD.
-- STRICT GUARD: Runs ONLY when RunService:IsStudio() AND Workspace:GetAttribute("DevTestingMode") == true.
-- Matte Victorian Tarot pill (RGB <= 217, TextStrokeTransparency = 1, ApplyStrokeMode.Border,
-- DeviceSafeInsets, >= 44px tap targets, 0 Neon, 0 legacy Sound).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

-- Hard production safety gate
if not RunService:IsStudio() or Workspace:GetAttribute("DevTestingMode") ~= true then return end

local localPlayer = Players.LocalPlayer
if not localPlayer then return end

local REMOTE_NAME = "TarosDevSoakRemote"
local MIN_TAP = 44

-- Strictly matte palette (every RGB channel <= 217)
local COL_BG = Color3.fromRGB(24, 26, 34)
local COL_CARD = Color3.fromRGB(34, 37, 48)
local COL_BORDER = Color3.fromRGB(168, 134, 62)
local COL_SUBTLE_BORDER = Color3.fromRGB(78, 82, 98)
local COL_TEXT = Color3.fromRGB(210, 198, 174)
local COL_MUTED = Color3.fromRGB(154, 148, 136)
local COL_BTN_BG = Color3.fromRGB(58, 72, 98)
local COL_PASS = Color3.fromRGB(74, 148, 98)
local COL_FAIL = Color3.fromRGB(172, 62, 62)
local COL_RUN = Color3.fromRGB(186, 142, 60)
local COL_IDLE = Color3.fromRGB(82, 86, 102)

-- Optional ThermalFpsGovernor lookup (safe fallback if not yet mounted)
local ThermalFpsGovernor: any = nil
do
	local playerScripts = localPlayer:FindFirstChild("PlayerScripts")
	local clientFolder = if playerScripts then playerScripts:FindFirstChild("Client") else nil
	local govMod = if clientFolder then clientFolder:FindFirstChild("ThermalFpsGovernor") else nil
	if govMod and govMod:IsA("ModuleScript") then
		local ok, loaded = pcall(require, govMod)
		if ok and type(loaded) == "table" then ThermalFpsGovernor = loaded end
	end
end

-- Rolling client frame-time EMA (used alongside ThermalFpsGovernor)
local emaFrameMs = 16.67
local EMA_ALPHA = 0.08
local MAX_DT = 0.25
RunService.RenderStepped:Connect(function(dt: number)
	local safeDt = if typeof(dt) == "number" and dt == dt and dt > 0 then math.min(dt, MAX_DT) else 0.01667
	local sampleMs = safeDt * 1000
	emaFrameMs = emaFrameMs + (sampleMs - emaFrameMs) * EMA_ALPHA
end)

local function collectClientSnapshot(): { [string]: any }
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(0, 0)
	local vpW = math.floor(vp.X + 0.5)
	local vpH = math.floor(vp.Y + 0.5)
	local isMobileEmu = vpW > 0 and vpH > 0 and vpW <= 900 and vpH <= 450

	local govEma: number? = nil
	local tier = "N/A"
	local targetMs = 28.0
	local vfxScale = 1.0
	local cullDist = 420
	if ThermalFpsGovernor then
		local okE, valE = pcall(ThermalFpsGovernor.getEmaFrameMs)
		if okE and typeof(valE) == "number" and valE > 0 then govEma = valE end
		local okT, valT = pcall(ThermalFpsGovernor.getTier)
		if okT and typeof(valT) == "string" then tier = valT end
		local okTarget, valTarget = pcall(ThermalFpsGovernor.getTargetFrameMs)
		if okTarget and typeof(valTarget) == "number" then targetMs = valTarget end
		local okV, valV = pcall(ThermalFpsGovernor.getVfxScale)
		if okV and typeof(valV) == "number" then vfxScale = valV end
		local okC, valC = pcall(ThermalFpsGovernor.getShipAnimCullDistance)
		if okC and typeof(valC) == "number" then cullDist = valC end
	end

	local activeEma = govEma or emaFrameMs
	local fps = if activeEma > 0.01 then math.min(240, 1000 / activeEma) else 0

	-- Count client-side pooled AudioPlayer/AudioEmitter (VfxController creates TarosFoleyPool on client)
	local clientAudioPlayers = 0
	local clientAudioEmitters = 0
	local clientLegacySounds = 0
	local clientNeonParts = 0
	local clientBadTextStroke = 0
	local foleyPool = Workspace:FindFirstChild("TarosFoleyPool")
	if foleyPool then
		for _, desc in ipairs(foleyPool:GetDescendants()) do
			if desc:IsA("AudioPlayer") then
				clientAudioPlayers += 1
			elseif desc:IsA("AudioEmitter") then
				clientAudioEmitters += 1
			elseif desc:IsA("Sound") then
				clientLegacySounds += 1
			end
		end
	end
	for _, desc in ipairs(StarterGui:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Material == Enum.Material.Neon then
			clientNeonParts += 1
		elseif desc:IsA("Sound") then
			clientLegacySounds += 1
		elseif desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
			if desc.TextStrokeTransparency == 0 then
				clientBadTextStroke += 1
			end
		end
	end

	-- Probe Wave-2/3 client readiness (read-only pcall; zero side effects)
	local playerScripts = localPlayer:FindFirstChild("PlayerScripts")
	local clientFolder = if playerScripts then playerScripts:FindFirstChild("Client") else nil
	local hasVfxTelegraphs = false
	local vfxAmberMatteOk = false
	local vfxCrimsonMatteOk = false
	if clientFolder then
		local vfxMod = clientFolder:FindFirstChild("VfxController")
		if vfxMod and vfxMod:IsA("ModuleScript") then
			local okV, vfx = pcall(require, vfxMod)
			if okV and type(vfx) == "table" and type(vfx.TELEGRAPH_COLORS) == "table" then
				local amber = vfx.TELEGRAPH_COLORS.AmberRing
				local crimson = vfx.TELEGRAPH_COLORS.CrimsonWedge
				vfxAmberMatteOk = typeof(amber) == "Color3" and amber.R <= 0.86 and amber.G <= 0.86 and amber.B <= 0.86
				vfxCrimsonMatteOk = typeof(crimson) == "Color3" and crimson.R <= 0.86 and crimson.G <= 0.86 and crimson.B <= 0.86
				hasVfxTelegraphs = type(vfx.renderGroundTelegraph) == "function" and vfxAmberMatteOk and vfxCrimsonMatteOk
			end
		end
	end

	local beastClipPassed = 0
	local beastClipTotal = 0
	if clientFolder then
		local animMod = clientFolder:FindFirstChild("AnimationController")
		if animMod and animMod:IsA("ModuleScript") then
			local okA, anim = pcall(require, animMod)
			if okA and type(anim) == "table" and type(anim.verifyBeastClipBindings) == "function" then
				local okB, resB = pcall(anim.verifyBeastClipBindings)
				if okB and type(resB) == "table" then
					beastClipPassed = tonumber(resB.passed) or 0
					beastClipTotal = tonumber(resB.total) or 0
				end
			end
		end
	end

	local hasBootScreen = false
	local rf = game:GetService("ReplicatedFirst")
	hasBootScreen = rf:FindFirstChild("BootScreen") ~= nil

	local wave2ClientCount = 0
	if clientFolder then
		for _, modName in ipairs({ "WorldPulseWidget", "CombatRecapWidget", "MarqueeSetPieceVfx" }) do
			if clientFolder:FindFirstChild(modName) ~= nil then
				wave2ClientCount += 1
			end
		end
	end
	if (playerScripts and playerScripts:FindFirstChild("HeldHerbPodController") ~= nil) or (clientFolder and clientFolder:FindFirstChild("HeldHerbPodController") ~= nil) then
		wave2ClientCount += 1
	end

	local hasCombatCamera = false
	local hasSpatialAudioPool = false
	local hasThreatArcHud = false
	local hasIslandDressing = false
	local hasLightingCalib = false
	local hasTarosStyleSheet = false
	local audioPoolSheetCount = 0
	if clientFolder then
		hasCombatCamera = clientFolder:FindFirstChild("CombatCameraController") ~= nil
		hasThreatArcHud = clientFolder:FindFirstChild("ThreatArcHUDController") ~= nil
		hasIslandDressing = clientFolder:FindFirstChild("ClientIslandDressingController") ~= nil
		hasLightingCalib = clientFolder:FindFirstChild("LightingCalibrationController") ~= nil
		hasTarosStyleSheet = clientFolder:FindFirstChild("TarosStyleSheet") ~= nil
		local audioMod = clientFolder:FindFirstChild("SpatialAudioPool")
		if audioMod and audioMod:IsA("ModuleScript") then
			hasSpatialAudioPool = true
			local okSap, sap = pcall(require, audioMod)
			if okSap and type(sap) == "table" and tonumber(sap.SHEET_COUNT) then
				audioPoolSheetCount = tonumber(sap.SHEET_COUNT) or 0
			elseif okSap and type(sap) == "table" and type(sap.getSheetCount) == "function" then
				local okC, c = pcall(sap.getSheetCount)
				if okC and tonumber(c) then audioPoolSheetCount = tonumber(c) or 0 end
			end
		end
	end
	if audioPoolSheetCount == 0 then
		local rsShared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
		local gen = if rsShared then rsShared:FindFirstChild("GeneratedAssets") else nil
		local aud = if gen then gen:FindFirstChild("audio") else nil
		if aud and aud:IsA("ModuleScript") then
			local okAud, audTbl = pcall(require, aud)
			if okAud and type(audTbl) == "table" then audioPoolSheetCount = tonumber(audTbl.SHEET_COUNT) or 0 end
		end
	end
	if playerScripts then
		hasCombatCamera = hasCombatCamera or playerScripts:FindFirstChild("CombatCameraController") ~= nil
		hasThreatArcHud = hasThreatArcHud or playerScripts:FindFirstChild("ThreatArcHUDController") ~= nil
		hasIslandDressing = hasIslandDressing or playerScripts:FindFirstChild("ClientIslandDressingController") ~= nil
		hasLightingCalib = hasLightingCalib or playerScripts:FindFirstChild("LightingCalibrationController") ~= nil
	end

	local smallTapTargetCount = 0
	local badScreenInsetsCount = 0
	local pGui = localPlayer:FindFirstChild("PlayerGui")
	if pGui then
		for _, gui in ipairs(pGui:GetChildren()) do
			if gui:IsA("ScreenGui") and (gui.Name == "TarosHud" or gui.Name == "NavalHelmHud" or gui.Name == "StudioSoakHUD") then
				if gui.ScreenInsets ~= Enum.ScreenInsets.DeviceSafeInsets then
					badScreenInsetsCount += 1
				end
				for _, desc in ipairs(gui:GetDescendants()) do
					if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible then
						local sz = desc.AbsoluteSize
						if sz.X > 0 and sz.Y > 0 and (sz.Y < 44 or sz.X < 44) and desc.Name ~= "CollapseToggle" then
							smallTapTargetCount += 1
						end
					end
				end
			end
		end
	end

	local ambientCitizenCount = 0
	local citizensFolder = Workspace:FindFirstChild("ClientHarborCitizens") or Workspace:FindFirstChild("AmbientHarborCitizens")
	if citizensFolder then ambientCitizenCount = #citizensFolder:GetChildren() end

	return {
		viewportWidth = vpW,
		viewportHeight = vpH,
		isMobileEmulator = isMobileEmu,
		fps = math.floor(fps * 10 + 0.5) / 10,
		emaFrameMs = math.floor(activeEma * 100 + 0.5) / 100,
		targetFrameMs = targetMs,
		qualityTier = tier,
		vfxScale = vfxScale,
		shipCullDist = cullDist,
		clientAudioPlayers = clientAudioPlayers,
		clientAudioEmitters = clientAudioEmitters,
		clientLegacySounds = clientLegacySounds,
		clientNeonParts = clientNeonParts,
		clientBadTextStroke = clientBadTextStroke,
		hasThermalGovernor = ThermalFpsGovernor ~= nil,
		hasVfxTelegraphs = hasVfxTelegraphs,
		vfxAmberMatteOk = vfxAmberMatteOk,
		vfxCrimsonMatteOk = vfxCrimsonMatteOk,
		beastClipPassed = beastClipPassed,
		beastClipTotal = beastClipTotal,
		hasBootScreen = hasBootScreen,
		wave2ClientCount = wave2ClientCount,
		hasCombatCamera = hasCombatCamera,
		hasSpatialAudioPool = hasSpatialAudioPool,
		hasThreatArcHud = hasThreatArcHud,
		hasIslandDressing = hasIslandDressing,
		hasLightingCalib = hasLightingCalib,
		hasTarosStyleSheet = hasTarosStyleSheet,
		smallTapTargetCount = smallTapTargetCount,
		badScreenInsetsCount = badScreenInsetsCount,
		ambientCitizenCount = ambientCitizenCount,
		audioPoolSheetCount = audioPoolSheetCount,
	}
end

local function addBorderStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = color
	st.Thickness = thickness
	st.Parent = parent
	return st
end

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeLabel(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2, textSize: number, color: Color3, font: Enum.Font, xAlign: Enum.TextXAlignment?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.TextSize = textSize
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 1
	lbl.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Text = text
	lbl.Parent = parent
	return lbl
end

-- Build ScreenGui inside PlayerGui
local playerGui = localPlayer:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("StudioSoakHUD")
if oldGui then oldGui:Destroy() end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "StudioSoakHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 900
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "SoakPanel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -12, 0, 12)
panel.Size = UDim2.fromOffset(316, 48)
panel.BackgroundColor3 = COL_BG
panel.BorderSizePixel = 0
panel.ClipsDescendants = true
panel.Parent = screenGui
addCorner(panel, 8)
local panelStroke = addBorderStroke(panel, COL_BORDER, 1.5)

-- Top compact pill bar (always >= 44px height for mobile/desktop tap target compliance)
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 48)
topBar.BackgroundTransparency = 1
topBar.Parent = panel

local runBtn = Instance.new("TextButton")
runBtn.Name = "RunSoakButton"
runBtn.Position = UDim2.fromOffset(6, 2)
runBtn.Size = UDim2.new(1, -108, 0, MIN_TAP)
runBtn.BackgroundColor3 = COL_BTN_BG
runBtn.BorderSizePixel = 0
runBtn.AutoButtonColor = true
runBtn.Font = Enum.Font.GothamBold
runBtn.TextSize = 11
runBtn.TextColor3 = COL_TEXT
runBtn.TextStrokeTransparency = 1
runBtn.Text = "[RUN 1-CLICK STUDIO SOAK]"
runBtn.Parent = topBar
addCorner(runBtn, 6)
addBorderStroke(runBtn, COL_BORDER, 1)

local statusBadge = Instance.new("TextLabel")
statusBadge.Name = "StatusBadge"
statusBadge.Position = UDim2.new(1, -98, 0, 8)
statusBadge.Size = UDim2.fromOffset(46, 32)
statusBadge.BackgroundColor3 = COL_IDLE
statusBadge.BorderSizePixel = 0
statusBadge.Font = Enum.Font.GothamBlack
statusBadge.TextSize = 10
statusBadge.TextColor3 = COL_TEXT
statusBadge.TextStrokeTransparency = 1
statusBadge.Text = "IDLE"
statusBadge.Parent = topBar
addCorner(statusBadge, 5)
addBorderStroke(statusBadge, COL_SUBTLE_BORDER, 1)

local collapseBtn = Instance.new("TextButton")
collapseBtn.Name = "CollapseToggle"
collapseBtn.Position = UDim2.new(1, -48, 0, 2)
collapseBtn.Size = UDim2.fromOffset(MIN_TAP, MIN_TAP)
collapseBtn.BackgroundColor3 = COL_CARD
collapseBtn.BorderSizePixel = 0
collapseBtn.AutoButtonColor = true
collapseBtn.Font = Enum.Font.GothamBold
collapseBtn.TextSize = 14
collapseBtn.TextColor3 = COL_TEXT
collapseBtn.TextStrokeTransparency = 1
collapseBtn.Text = "▼"
collapseBtn.Parent = topBar
addCorner(collapseBtn, 6)
addBorderStroke(collapseBtn, COL_SUBTLE_BORDER, 1)

-- Expandable details drawer
local body = Instance.new("Frame")
body.Name = "DetailsBody"
body.Position = UDim2.fromOffset(6, 52)
body.Size = UDim2.new(1, -12, 0, 260)
body.BackgroundColor3 = COL_CARD
body.BorderSizePixel = 0
body.Visible = false
body.Parent = panel
addCorner(body, 6)
addBorderStroke(body, COL_SUBTLE_BORDER, 1)

local telemetryLbl = makeLabel(body, "TelemetryLabel", "FPS: -- | EMA: --ms | Tier: --", UDim2.new(1, -14, 0, 20), UDim2.fromOffset(7, 5), 10, COL_TEXT, Enum.Font.GothamMedium)
local viewportLbl = makeLabel(body, "ViewportLabel", "Viewport: --x--", UDim2.new(1, -14, 0, 18), UDim2.fromOffset(7, 23), 10, COL_MUTED, Enum.Font.Gotham)

-- Studio-only TargetSeaId (1/2/3) switcher (>= 44px tap targets)
local seaBar = Instance.new("Frame")
seaBar.Name = "TargetSeaSwitcher"
seaBar.Position = UDim2.fromOffset(7, 43)
seaBar.Size = UDim2.new(1, -14, 0, MIN_TAP)
seaBar.BackgroundTransparency = 1
seaBar.Parent = body

local seaBtns: { [number]: TextButton } = {}
local currentTargetSea = math.clamp(math.floor(tonumber(Workspace:GetAttribute("TargetSeaId")) or 1), 1, 3)
local function paintSeaButtons(activeSea: number)
	currentTargetSea = activeSea
	for id, btn in pairs(seaBtns) do
		local isSel = id == activeSea
		btn.BackgroundColor3 = if isSel then COL_BTN_BG else COL_BG
		btn.TextColor3 = if isSel then COL_TEXT else COL_MUTED
	end
end

for seaId = 1, 3 do
	local btn = Instance.new("TextButton")
	btn.Name = string.format("SeaSwitch_%d", seaId)
	btn.Size = UDim2.new(1 / 3, -4, 0, MIN_TAP)
	btn.Position = UDim2.new((seaId - 1) / 3, if seaId == 1 then 0 else 2, 0, 0)
	btn.BackgroundColor3 = COL_BG
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.TextColor3 = COL_MUTED
	btn.TextStrokeTransparency = 1
	btn.Text = string.format("SEA %d", seaId)
	btn.Parent = seaBar
	addCorner(btn, 5)
	addBorderStroke(btn, COL_SUBTLE_BORDER, 1)
	seaBtns[seaId] = btn
end
paintSeaButtons(currentTargetSea)

local divider = Instance.new("Frame")
divider.Name = "Divider"
divider.Position = UDim2.fromOffset(7, 91)
divider.Size = UDim2.new(1, -14, 0, 1)
divider.BackgroundColor3 = COL_SUBTLE_BORDER
divider.BorderSizePixel = 0
divider.Parent = body

type RowRefs = {
	dot: Frame,
	title: TextLabel,
	detail: TextLabel,
}

local checkDefs = {
	{ id = "world_streaming", title = "1. World & Streaming" },
	{ id = "sea_map_boards", title = "2. Sea Map Boards & Waypoint" },
	{ id = "audio_pbr_matte", title = "3. Audio, PBR & Matte" },
	{ id = "route_teleport", title = "4. Route Teleport Guard" },
	{ id = "wave2_smoke", title = "5. Wave 2 Systems Smoke" },
	{ id = "wave2_ui_surfaces", title = "6. T25-T28 Wave-2 UI Ready" },
	{ id = "boss_telegraphs", title = "7. Boss Amber/Crimson Cues" },
	{ id = "beast_morph_retargets", title = "8. 21-Beast Morph Retargets" },
	{ id = "boot_watchdog", title = "9. BootScreen 4.5s Watchdog" },
	{ id = "poisson_density_and_plinths", title = "10. Poisson Density & Plinths" },
	{ id = "rogue_lighting_and_caves", title = "11. Rogue Lighting & Caves" },
	{ id = "crowd_director_and_actors", title = "12. Crowd Director & Actors" },
	{ id = "camera_audio_and_aju", title = "13. Camera, Audio & AJU" },
	{ id = "mobile_800x360_hud_check", title = "14. Mobile 800x360 HUD" },
}

local rowsScroll = Instance.new("ScrollingFrame")
rowsScroll.Name = "ChecksScroll"
rowsScroll.Position = UDim2.fromOffset(0, 94)
rowsScroll.Size = UDim2.new(1, 0, 1, -96)
rowsScroll.BackgroundTransparency = 1
rowsScroll.BorderSizePixel = 0
rowsScroll.ScrollBarThickness = 4
rowsScroll.ScrollBarImageColor3 = COL_BORDER
rowsScroll.CanvasSize = UDim2.fromOffset(0, #checkDefs * 31 + 4)
rowsScroll.Parent = body

local rowById: { [string]: RowRefs } = {}
for i, def in ipairs(checkDefs) do
	local y = 2 + (i - 1) * 31
	local row = Instance.new("Frame")
	row.Name = "Row_" .. def.id
	row.Position = UDim2.fromOffset(6, y)
	row.Size = UDim2.new(1, -16, 0, 28)
	row.BackgroundTransparency = 1
	row.Parent = rowsScroll

	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.Position = UDim2.fromOffset(2, 9)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.BackgroundColor3 = COL_IDLE
	dot.BorderSizePixel = 0
	dot.Parent = row
	addCorner(dot, 5)

	local title = makeLabel(row, "Title", def.title, UDim2.new(1, -20, 0, 14), UDim2.fromOffset(18, 0), 10, COL_TEXT, Enum.Font.GothamBold)
	local detail = makeLabel(row, "Detail", "Pending", UDim2.new(1, -20, 0, 13), UDim2.fromOffset(18, 14), 9, COL_MUTED, Enum.Font.Gotham)
	rowById[def.id] = { dot = dot, title = title, detail = detail }
end

local isExpanded = false
local isBusy = false
local EXPANDED_HEIGHT = 320
local COLLAPSED_HEIGHT = 48

local function setExpanded(expanded: boolean)
	isExpanded = expanded
	body.Visible = expanded
	panel.Size = UDim2.fromOffset(316, if expanded then EXPANDED_HEIGHT else COLLAPSED_HEIGHT)
	collapseBtn.Text = if expanded then "▲" else "▼"
end

collapseBtn.Activated:Connect(function() setExpanded(not isExpanded) end)

local soakRemote: RemoteEvent? = nil
for seaId, btn in pairs(seaBtns) do
	btn.Activated:Connect(function()
		paintSeaButtons(seaId)
		local targetRemote = soakRemote or ReplicatedStorage:FindFirstChild(REMOTE_NAME)
		if targetRemote and targetRemote:IsA("RemoteEvent") then pcall(function()
			targetRemote:FireServer({
				action = "setSea",
				targetSeaId = seaId,
			})
		end) end
	end)
end

-- Draggable support (mouse + touch) anchored cleanly to topBar / statusBadge
local dragging = false
local dragStartPos = Vector2.zero
local panelStartOffset = Vector2.zero

local function clampPanelToViewport(newX: number, newY: number): (number, number)
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local pW = panel.AbsoluteSize.X
	local pH = panel.AbsoluteSize.Y
	local minX = -(vp.X - pW - 8)
	local maxX = -4
	local minY = 4
	local maxY = math.max(minY, vp.Y - pH - 8)
	return math.clamp(newX, minX, maxX), math.clamp(newY, minY, maxY)
end

topBar.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
		panelStartOffset = Vector2.new(panel.Position.X.Offset, panel.Position.Y.Offset)
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not dragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStartPos
		local cx, cy = clampPanelToViewport(panelStartOffset.X + delta.X, panelStartOffset.Y + delta.Y)
		panel.Position = UDim2.new(1, math.floor(cx), 0, math.floor(cy))
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)

local function setBadge(text: string, bg: Color3, border: Color3)
	statusBadge.Text = text
	statusBadge.BackgroundColor3 = bg
	panelStroke.Color = border
end

local function resetRows()
	for _, refs in pairs(rowById) do
		refs.dot.BackgroundColor3 = COL_IDLE
		refs.detail.Text = "Queued..."
		refs.detail.TextColor3 = COL_MUTED
	end
end

local function applyTelemetryDisplay()
	local snap = collectClientSnapshot()
	telemetryLbl.Text = string.format("FPS %.1f | EMA %.1fms/%.0fms | Tier: %s | VFX %.2fx", snap.fps, snap.emaFrameMs, snap.targetFrameMs, snap.qualityTier, snap.vfxScale)
	local emuNote = if snap.isMobileEmulator then "MOBILE EMU (compact layout)" else "Desktop viewport"
	if snap.viewportWidth == 800 and snap.viewportHeight == 360 then emuNote = "MOBILE EMU 800x360 DETECTED" end
	viewportLbl.Text = string.format("Viewport: %dx%d · %s", snap.viewportWidth, snap.viewportHeight, emuNote)
end

-- Periodic FPS/viewport telemetry refresh
task.spawn(function()
	while screenGui.Parent do
		applyTelemetryDisplay()
		task.wait(0.5)
	end
end)

-- Connect to server soak remote
task.spawn(function()
	local inst = ReplicatedStorage:WaitForChild(REMOTE_NAME, 15)
	if not inst or not inst:IsA("RemoteEvent") then
		setBadge("ERR", COL_FAIL, COL_FAIL)
		runBtn.Text = "SOAK REMOTE MISSING"
		return
	end
	soakRemote = inst

	inst.OnClientEvent:Connect(function(msg: any)
		if type(msg) ~= "table" then return end
		if msg.kind == "seaChanged" then
			local newSea = math.clamp(math.floor(tonumber(msg.targetSeaId) or currentTargetSea), 1, 3)
			paintSeaButtons(newSea)
			return
		end
		if msg.kind == "progress" then
			local refs = rowById[tostring(msg.id)]
			if refs then
				if msg.status == "running" then
					refs.dot.BackgroundColor3 = COL_RUN
					refs.detail.TextColor3 = COL_TEXT
				elseif msg.status == "pass" then
					refs.dot.BackgroundColor3 = COL_PASS
					refs.detail.TextColor3 = COL_PASS
				else
					refs.dot.BackgroundColor3 = COL_FAIL
					refs.detail.TextColor3 = COL_FAIL
				end
				refs.detail.Text = tostring(msg.detail or "")
			end
			setBadge(string.format("%d/%d", tonumber(msg.checkIndex) or 0, tonumber(msg.totalChecks) or 14), COL_RUN, COL_RUN)
		elseif msg.kind == "result" and type(msg.report) == "table" then
			isBusy = false
			runBtn.Text = "[RE-RUN STUDIO SOAK]"
			local report = msg.report
			local checks = report.checks
			if type(checks) == "table" then
				for _, resRaw in ipairs(checks) do
					if type(resRaw) == "table" then
						local res = resRaw :: { [string]: any }
						local refs = rowById[tostring(res.id)]
						if refs then
							refs.dot.BackgroundColor3 = if res.passed then COL_PASS else COL_FAIL
							refs.detail.TextColor3 = if res.passed then COL_PASS else COL_FAIL
							refs.detail.Text = tostring(res.detail or "")
						end
					end
				end
			end
			if report.overall == "PASS" then
				setBadge("PASS", COL_PASS, COL_PASS)
			else
				setBadge("FAIL", COL_FAIL, COL_FAIL)
			end
			setExpanded(true)
		elseif msg.kind == "busy" then
			isBusy = false
			runBtn.Text = "[RUN 1-CLICK STUDIO SOAK]"
			setBadge("BUSY", COL_RUN, COL_RUN)
		elseif msg.kind == "error" then
			isBusy = false
			runBtn.Text = "[RE-RUN STUDIO SOAK]"
			setBadge("FAIL", COL_FAIL, COL_FAIL)
		end
	end)
end)

runBtn.Activated:Connect(function()
	if isBusy then return end
	if not soakRemote then
		local inst = ReplicatedStorage:FindFirstChild(REMOTE_NAME)
		if inst and inst:IsA("RemoteEvent") then
			soakRemote = inst
		else
			setBadge("ERR", COL_FAIL, COL_FAIL)
			return
		end
	end
	isBusy = true
	resetRows()
	setExpanded(true)
	setBadge("RUN", COL_RUN, COL_RUN)
	runBtn.Text = "RUNNING SOAK..."
	local snap = collectClientSnapshot()
	applyTelemetryDisplay()
	local targetRemote = soakRemote :: RemoteEvent
	pcall(function()
		targetRemote:FireServer({
			action = "run",
			client = snap,
		})
	end)
end)
