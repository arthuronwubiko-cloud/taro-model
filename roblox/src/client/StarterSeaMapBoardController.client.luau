--!strict
-- Starter Sea Map Board Client Controller (split with SeaMapBoardMarkers.luau).
-- Hydrates all 6 dockside SeaMapBoardSurface SurfaceGuis (Sea1 x2, Sea2_00 x2, Sea3_00 x2),
-- handles [E / Y] inspect camera focus via flat sibling InputContext (SeaMapBoardModalContext),
-- enforces cross-sea pin & NaN flashpoint rejection, and renders a visual 3D Sailing Waypoint Beacon.
-- ZERO fast-travel teleports; modern AudioPlayer -> Wire -> AudioEmitter audio; 0 StyleSheet leaks.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SeaMapBoardMarkers = require(script.Parent:WaitForChild("SeaMapBoardMarkers"))

local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end

local isFiniteNumber = SeaMapBoardMarkers.isFiniteNumber

local function styleTag(inst: Instance?, cls: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then pcall(TarosStyleSheet.tag, inst, cls) end
end

local function styleSetClass(inst: Instance?, cls: string, group: { string }?)
	if TarosStyleSheet and type(TarosStyleSheet.setClass) == "function" then pcall(TarosStyleSheet.setClass, inst, cls, group) end
end

local PIN_BTN_CLASSES = { "TarosMapBrassBtn", "TarosMapPinnedBtn" }
local ALLY_BTN_CLASSES = { "TarosMapToggleIdle", "TarosMapToggleActive" }

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

type AllyShipEntry = SeaMapBoardMarkers.AllyShipEntry
type FlashpointEntry = SeaMapBoardMarkers.FlashpointEntry
type SurfaceBoardRecord = SeaMapBoardMarkers.SurfaceBoardRecord

-- Live viewer & world state
local currentSeaId = 1
local playerLevel = 1
local clearedIslands: { [string]: boolean } = {}
local bossAlive: { [string]: boolean } = {}
local phenomenaState: { [string]: { active: boolean, remainingSec: number } } = {}
local activeEventText = "Next 40-min Sea Event Radar: Scanning horizon..."
local pinnedIslandId: string? = nil
local selectedIslandId: string? = nil
local inspecting = false
local activeBoardModel: Model? = nil
local prevCameraType: Enum.CameraType? = nil
local prevCameraCF: CFrame? = nil
local activeDollyTween: Tween? = nil
local dollyTargetCF: CFrame? = nil
local showAllyShips = false
local allyShips: { AllyShipEntry } = {}
local activeFlashpoint: FlashpointEntry? = nil

local beaconColumn: Part? = nil
local _hudGui: ScreenGui? = nil
local bearingPill: Frame? = nil
local bearingLabel: TextLabel? = nil
local modalOverlay: Frame? = nil
local _selectedSummaryStrip: Frame? = nil
local modalDetailLabel: TextLabel? = nil
local pinWaypointBtn: TextButton? = nil
local allyToggleBtn: TextButton? = nil
local surfaceMapRecords: { SurfaceBoardRecord } = {}

-- Modern non-vocal brass bell chime (AudioPlayer -> Wire -> AudioEmitter; zero legacy Sound)
local function playBrassBellChime()
	pcall(function()
		local host = Workspace.CurrentCamera
		if not host then return end
		local ap = Instance.new("AudioPlayer")
		ap.Name = "SeaMapBellPlayer"
		local apAny: any = ap
		apAny.AssetId = "rbxassetid://9114488953"
		ap.Volume = 0.25
		ap.Parent = host

		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "SeaMapBellEmitter"
		emitter.Parent = host

		local wire = Instance.new("Wire")
		wire.SourceInstance = ap
		wire.TargetInstance = emitter
		wire.Parent = host

		ap:Play()
		task.delay(2.5, function()
			ap:Destroy()
			wire:Destroy()
			emitter:Destroy()
		end)
	end)
end

-- Translucent 3D horizon light-column beacon (visual waypoint ONLY; zero teleport!)
local function ensureBeaconColumn(targetPos: Vector3, accent: Color3)
	if not beaconColumn or not beaconColumn.Parent then
		local col = Instance.new("Part")
		col.Name = "SeaMapWaypointBeacon"
		col.Size = Vector3.new(10, 620, 10)
		col.Anchored = true
		col.CanCollide = false
		col.CanQuery = false
		col.CastShadow = false
		col.Material = Enum.Material.SmoothPlastic
		col.Transparency = 0.72
		col.Shape = Enum.PartType.Cylinder
		col.Parent = Workspace
		beaconColumn = col
	end
	if beaconColumn then
		beaconColumn.Color = accent
		beaconColumn.CFrame = CFrame.new(targetPos.X, 300, targetPos.Z) * CFrame.Angles(0, 0, math.rad(90))
		beaconColumn.Transparency = 0.72
	end
end

local function clearWaypointBeacon(sendServer: boolean)
	pinnedIslandId = nil
	if beaconColumn and beaconColumn.Parent then
		beaconColumn:Destroy()
		beaconColumn = nil
	end
	if bearingPill then bearingPill.Visible = false end
	if sendServer then pcall(function() Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "ClearWaypoint" }) end) end
end

local function pinWaypoint(islandId: string, silent: boolean?)
	local entry = IslandCoordinateAtlas.getById(islandId)
	if not entry then return end
	-- Reject cross-sea waypoint pins strictly
	if entry.seaId ~= nil and entry.seaId ~= currentSeaId then return end
	pinnedIslandId = entry.id
	ensureBeaconColumn(entry.center, SeaMapBoardMarkers.COL_GOLD)
	if bearingPill then bearingPill.Visible = true end
	if not silent then
		playBrassBellChime()
		pcall(function() Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "PinWaypoint", islandId = entry.id }) end)
		pcall(function() Workspace:SetAttribute("SeaMapHintTarget", entry.id) end)
	end
end

-- Build flat sibling InputContext strictly for inspect mode (ZERO nested InputContexts)
local modalContext: Instance? = nil
local function setupModalInputContext(closeFn: () -> (), pinFn: () -> (), cycleFn: (dir: number) -> ())
	local folder = playerGui:FindFirstChild("TarosInputContexts") :: Folder?
	local resolvedFolder: Folder
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "TarosInputContexts"
		newFolder.Parent = playerGui
		resolvedFolder = newFolder
	else
		resolvedFolder = folder
	end
	local existingCtx = resolvedFolder:FindFirstChild("SeaMapBoardModalContext")
	if existingCtx then
		modalContext = existingCtx
		return
	end

	pcall(function()
		local ic = Instance.new("InputContext")
		ic.Name = "SeaMapBoardModalContext"
		ic.Priority = 3000
		ic.Sink = true
		ic.Enabled = false
		ic.Parent = resolvedFolder
		modalContext = ic

		local function addIsolatedAction(actionName: string, keyCode: Enum.KeyCode, onPressed: () -> ())
			local act = Instance.new("InputAction")
			act.Name = actionName
			act.Parent = ic

			local binding = Instance.new("InputBinding")
			binding.Name = actionName .. "_Binding"
			binding.KeyCode = keyCode
			pcall(function()
				(binding :: any).PressedThreshold = 0.5
				(binding :: any).ReleasedThreshold = 0.2
			end)
			binding.Parent = act

			act.Pressed:Connect(function()
				if inspecting then onPressed() end
			end)
		end

		addIsolatedAction("SeaMapCloseKey", Enum.KeyCode.Escape, closeFn)
		addIsolatedAction("SeaMapClosePad", Enum.KeyCode.ButtonB, closeFn)
		addIsolatedAction("SeaMapPinKey", Enum.KeyCode.Return, pinFn)
		addIsolatedAction("SeaMapPinPad", Enum.KeyCode.ButtonA, pinFn)
		addIsolatedAction("SeaMapPrevKey", Enum.KeyCode.Left, function() cycleFn(-1) end)
		addIsolatedAction("SeaMapNextKey", Enum.KeyCode.Right, function() cycleFn(1) end)
		addIsolatedAction("SeaMapPrevPad", Enum.KeyCode.ButtonL1, function() cycleFn(-1) end)
		addIsolatedAction("SeaMapNextPad", Enum.KeyCode.ButtonR1, function() cycleFn(1) end)
	end)
end

local function skipDollyTween(snapToTarget: boolean)
	if activeDollyTween then
		local tw = activeDollyTween
		activeDollyTween = nil
		pcall(function() tw:Cancel() end)
		if snapToTarget and dollyTargetCF then
			local cam = Workspace.CurrentCamera
			if cam then cam.CFrame = dollyTargetCF end
		end
	end
	dollyTargetCF = nil
end

local function setInspectMode(enabled: boolean, boardModel: Model?)
	if enabled == inspecting then return end
	inspecting = enabled
	activeBoardModel = if enabled then boardModel else nil

	if modalContext then
		local ctx: any = modalContext
		pcall(function() ctx.Enabled = enabled end)
	end

	local cam = Workspace.CurrentCamera
	if enabled then
		local rec = SeaMapBoardMarkers.getRecommendedIsland(currentSeaId, playerLevel)
		if rec then selectedIslandId = rec.id end
		if cam and boardModel then
			skipDollyTween(false)
			prevCameraType = cam.CameraType
			prevCameraCF = cam.CFrame
			local anchor = boardModel:FindFirstChild("InspectCameraAnchor")
			local face = boardModel:FindFirstChild("ChartDisplayFace")
			if anchor and anchor:IsA("BasePart") and face and face:IsA("BasePart") then
				cam.CameraType = Enum.CameraType.Scriptable
				local targetCF = CFrame.lookAt(anchor.Position, face.Position)
				dollyTargetCF = targetCF
				local okTw, tw = pcall(function() return TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = targetCF }) end)
				if okTw and tw then
					activeDollyTween = tw
					tw.Completed:Connect(function()
						if activeDollyTween == tw then
							activeDollyTween = nil
							dollyTargetCF = nil
						end
					end)
					tw:Play()
				else
					cam.CFrame = targetCF
					dollyTargetCF = nil
				end
			end
		end
	else
		skipDollyTween(false)
		if cam and prevCameraType then
			cam.CameraType = prevCameraType
			if prevCameraCF then cam.CFrame = prevCameraCF end
		end
	end

	if modalOverlay then modalOverlay.Visible = enabled end
end

local function refreshModalDetails()
	if not modalDetailLabel then return end
	local entry = if selectedIslandId then IslandCoordinateAtlas.getById(selectedIslandId) else nil
	if not entry then
		modalDetailLabel.Text = "Select an island to pin a sailing beacon."
		if pinWaypointBtn then pinWaypointBtn.Text = "PIN 3D WAYPOINT" end
		return
	end

	local refPos: Vector3? = nil
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp and hrp:IsA("BasePart") then
		refPos = hrp.Position
	elseif activeBoardModel and activeBoardModel.PrimaryPart then
		refPos = activeBoardModel.PrimaryPart.Position
	end

	local distBearingStr = "Charted"
	if refPos then
		local delta = Vector3.new(entry.center.X - refPos.X, 0, entry.center.Z - refPos.Z)
		local distMeters = math.floor(delta.Magnitude * 0.28 + 0.5)
		distBearingStr = string.format("%dm %s", distMeters, SeaMapBoardMarkers.getCompassBearing(delta))
	end

	local statusParts: { string } = {}
	if bossAlive[entry.id] then table.insert(statusParts, "BOSS ALIVE") end
	local phInfo = phenomenaState[entry.id]
	if phInfo and phInfo.active then table.insert(statusParts, "EVENT LIVE") end
	if activeFlashpoint and activeFlashpoint.islandId == entry.id then table.insert(statusParts, "FLASHPOINT") end
	if clearedIslands[entry.id] then table.insert(statusParts, "CLEARED") end
	if (not entry.isHub) and (entry.minLevel - playerLevel > 75) then table.insert(statusParts, "HIGH DANGER") end
	local statusStr = if #statusParts > 0 then table.concat(statusParts, " / ") else "Clear Waters"

	modalDetailLabel.Text = string.format("%s · Lv %d–%d · %s · %s", entry.name, entry.minLevel, entry.maxLevel, distBearingStr, statusStr)
	if pinWaypointBtn then
		local isPinned = (pinnedIslandId == entry.id)
		pinWaypointBtn.Text = if isPinned then "WAYPOINT PINNED" else "PIN 3D WAYPOINT"
		styleSetClass(pinWaypointBtn, if isPinned then "TarosMapPinnedBtn" else "TarosMapBrassBtn", PIN_BTN_CLASSES)
	end
end

local function cycleSelection(dir: number)
	local list = IslandCoordinateAtlas.getBySea(currentSeaId)
	if #list == 0 then return end
	local idx = 1
	for i, e in ipairs(list) do
		if e.id == selectedIslandId then
			idx = i
			break
		end
	end
	idx = ((idx - 1 + dir) % #list) + 1
	selectedIslandId = list[idx].id
	refreshModalDetails()
end

-- Build compact HUD compass bearing pill & bottom-docked Selected Island Summary Strip
local function buildHud()
	local existing = playerGui:FindFirstChild("SeaMapBoardHud")
	if existing then existing:Destroy() end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SeaMapBoardHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = playerGui
	_hudGui = gui

	local pill = Instance.new("Frame")
	pill.Name = "WaypointBearingPill"
	pill.Size = UDim2.fromOffset(300, 38)
	pill.Position = UDim2.new(0.5, -150, 0, 56)
	pill.BackgroundTransparency = 0.22
	pill.BorderSizePixel = 0
	pill.Visible = false
	pill.Parent = gui
	styleTag(pill, "TarosMapPill")
	bearingPill = pill

	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UDim.new(0, 10)
	pCorner.Parent = pill

	local pStroke = Instance.new("UIStroke")
	pStroke.Color = SeaMapBoardMarkers.COL_BRASS
	pStroke.Thickness = 1.5
	pStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pStroke.Parent = pill

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "BearingText"
	bLbl.Size = UDim2.new(1, -24, 1, 0)
	bLbl.Position = UDim2.fromOffset(12, 0)
	bLbl.BackgroundTransparency = 1
	bLbl.TextSize = 15
	bLbl.TextStrokeTransparency = 1
	bLbl.Text = ""
	bLbl.Parent = pill
	styleTag(bLbl, "TarosMapParchmentText")
	bearingLabel = bLbl

	local overlay = Instance.new("Frame")
	overlay.Name = "InspectOverlay"
	overlay.AnchorPoint = Vector2.new(0.5, 1)
	overlay.Size = UDim2.new(0.94, 0, 0, 76)
	overlay.Position = UDim2.new(0.5, 0, 1, -12)
	overlay.BackgroundTransparency = 0.12
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.Parent = gui
	styleTag(overlay, "TarosMapOverlay")
	modalOverlay = overlay

	local oSizeCap = Instance.new("UISizeConstraint")
	oSizeCap.MaxSize = Vector2.new(760, 84)
	oSizeCap.MinSize = Vector2.new(280, 64)
	oSizeCap.Parent = overlay

	local oCorner = Instance.new("UICorner")
	oCorner.CornerRadius = UDim.new(0, 12)
	oCorner.Parent = overlay

	local oStroke = Instance.new("UIStroke")
	oStroke.Color = SeaMapBoardMarkers.COL_BRASS
	oStroke.Thickness = 2
	oStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	oStroke.Parent = overlay

	local strip = Instance.new("Frame")
	strip.Name = "SelectedIslandSummaryStrip"
	strip.Size = UDim2.new(1, -20, 1, -12)
	strip.Position = UDim2.fromOffset(10, 6)
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.Parent = overlay
	_selectedSummaryStrip = strip

	local dLbl = Instance.new("TextLabel")
	dLbl.Name = "DetailText"
	dLbl.Size = UDim2.new(1, -268, 1, 0)
	dLbl.Position = UDim2.fromOffset(4, 0)
	dLbl.BackgroundTransparency = 1
	dLbl.TextScaled = true
	dLbl.TextWrapped = true
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextStrokeTransparency = 1
	dLbl.Text = ""
	dLbl.Parent = strip
	styleTag(dLbl, "TarosMapParchmentText")
	modalDetailLabel = dLbl

	local pinBtn = Instance.new("TextButton")
	pinBtn.Name = "PinWaypointBtn"
	pinBtn.Size = UDim2.fromOffset(148, 44)
	pinBtn.AnchorPoint = Vector2.new(1, 0.5)
	pinBtn.Position = UDim2.new(1, -112, 0.5, 0)
	pinBtn.BorderSizePixel = 0
	pinBtn.TextSize = 12
	pinBtn.TextWrapped = true
	pinBtn.TextStrokeTransparency = 1
	pinBtn.Text = "PIN 3D WAYPOINT"
	pinBtn.AutoButtonColor = false
	pinBtn.Selectable = true
	pinBtn:SetAttribute("GamepadPrimaryAction", true)
	pinBtn.Parent = strip
	styleSetClass(pinBtn, "TarosMapBrassBtn", PIN_BTN_CLASSES)
	pinWaypointBtn = pinBtn

	local pinCorner = Instance.new("UICorner")
	pinCorner.CornerRadius = UDim.new(0, 8)
	pinCorner.Parent = pinBtn

	local pinStroke = Instance.new("UIStroke")
	pinStroke.Color = SeaMapBoardMarkers.COL_GOLD
	pinStroke.Thickness = 1.6
	pinStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pinStroke.Parent = pinBtn

	pinBtn.Activated:Connect(function()
		if selectedIslandId then
			pinWaypoint(selectedIslandId, false)
			setInspectMode(false, nil)
		end
	end)

	local toggle = Instance.new("TextButton")
	toggle.Name = "AllyShipsToggle"
	toggle.Size = UDim2.fromOffset(104, 44)
	toggle.AnchorPoint = Vector2.new(1, 0.5)
	toggle.Position = UDim2.new(1, 0, 0.5, 0)
	toggle.BorderSizePixel = 0
	toggle.TextSize = 12
	toggle.TextWrapped = true
	toggle.TextStrokeTransparency = 1
	toggle.Text = "ALLIES: OFF"
	toggle.AutoButtonColor = false
	toggle.Selectable = true
	toggle.Parent = strip
	styleSetClass(toggle, "TarosMapToggleIdle", ALLY_BTN_CLASSES)
	allyToggleBtn = toggle

	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 8)
	tCorner.Parent = toggle

	local tStroke = Instance.new("UIStroke")
	tStroke.Color = SeaMapBoardMarkers.COL_TEAL
	tStroke.Thickness = 1.6
	tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tStroke.Parent = toggle

	toggle.Activated:Connect(function()
		showAllyShips = not showAllyShips
		toggle.Text = if showAllyShips then "ALLIES: ON" else "ALLIES: OFF"
		styleSetClass(toggle, if showAllyShips then "TarosMapToggleActive" else "TarosMapToggleIdle", ALLY_BTN_CLASSES)
		pcall(function()
			Remotes.getEvent("SeaMapBoardAction"):FireServer({
				action = "SetShowAllyShips",
				enabled = showAllyShips,
			})
		end)
	end)
end

local function hookBoardPrompt(model: Instance)
	if not model:IsA("Model") then return end
	local face = model:FindFirstChild("ChartDisplayFace")
	if face and face:IsA("BasePart") then
		local sg = face:FindFirstChild("SeaMapBoardSurface")
		if sg and sg:IsA("SurfaceGui") then
			local rec = SeaMapBoardMarkers.hydrateSurfaceBoard(sg, activeEventText, styleTag)
			if rec then table.insert(surfaceMapRecords, rec) end
		end
		local prompt = face:FindFirstChild("InspectSeaMapPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then prompt.Triggered:Connect(function(triggerPlayer: Player)
			if triggerPlayer == player then
				setInspectMode(not inspecting, model)
				refreshModalDetails()
			end
		end) end
	end
end

buildHud()
setupModalInputContext(function() setInspectMode(false, nil) end, function()
	if selectedIslandId then
		pinWaypoint(selectedIslandId, false)
		setInspectMode(false, nil)
	end
end, function(dir: number) cycleSelection(dir) end)

UserInputService.InputBegan:Connect(function(input: InputObject, _processed: boolean)
	if not inspecting or not activeDollyTween then return end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		setInspectMode(false, nil)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		skipDollyTween(true)
	end
end)

for _, inst in ipairs(CollectionService:GetTagged("SeaMapBoardPavilion")) do
	hookBoardPrompt(inst)
end
CollectionService:GetInstanceAddedSignal("SeaMapBoardPavilion"):Connect(hookBoardPrompt)

-- Remote listeners (state sync & clock radar)
task.spawn(function()
	local syncEv = Remotes.getEvent("SeaMapBoardSync")
	syncEv.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then return end
		if typeof(data.bossAlive) == "table" then bossAlive = data.bossAlive end
		if typeof(data.phenomena) == "table" then phenomenaState = data.phenomena end
		if typeof(data.showAllyShips) == "boolean" then
			showAllyShips = data.showAllyShips
			if allyToggleBtn then
				allyToggleBtn.Text = if showAllyShips then "ALLIES: ON" else "ALLIES: OFF"
				styleSetClass(allyToggleBtn, if showAllyShips then "TarosMapToggleActive" else "TarosMapToggleIdle", ALLY_BTN_CLASSES)
			end
		end
		if typeof(data.allyShips) == "table" then
			local list: { AllyShipEntry } = {}
			for _, itemRaw in ipairs(data.allyShips) do
				if typeof(itemRaw) == "table" then
					local item: { [string]: any } = itemRaw :: any
					if typeof(item.id) == "string" and isFiniteNumber(item.x) and isFiniteNumber(item.z) then
						table.insert(list, {
							id = item.id,
							label = if typeof(item.label) == "string" then item.label elseif typeof(item.name) == "string" then item.name else item.id,
							x = item.x,
							z = item.z,
							seaId = if isFiniteNumber(item.seaId) then item.seaId else nil,
							headingDeg = if isFiniteNumber(item.headingDeg) then item.headingDeg else nil,
							orderName = if typeof(item.orderName) == "string" then item.orderName else nil,
						})
					end
				end
			end
			allyShips = list
		end
		if
			typeof(data.flashpoint) == "table"
			and typeof(data.flashpoint.name) == "string"
			and isFiniteNumber(data.flashpoint.x)
			and isFiniteNumber(data.flashpoint.z)
			and (data.flashpoint.remainingSec == nil or isFiniteNumber(data.flashpoint.remainingSec))
		then
			activeFlashpoint = {
				id = if typeof(data.flashpoint.id) == "string" then data.flashpoint.id else "",
				name = data.flashpoint.name,
				kind = if typeof(data.flashpoint.kind) == "string" then data.flashpoint.kind else "",
				x = data.flashpoint.x,
				z = data.flashpoint.z,
				seaId = if isFiniteNumber(data.flashpoint.seaId) then math.floor(data.flashpoint.seaId) else nil,
				remainingSec = if isFiniteNumber(data.flashpoint.remainingSec) then math.max(0, math.floor(data.flashpoint.remainingSec)) else 0,
				islandId = if typeof(data.flashpoint.islandId) == "string" then data.flashpoint.islandId else nil,
			}
		else
			activeFlashpoint = nil
		end
		if typeof(data.pinnedIslandId) == "string" and data.pinnedIslandId ~= "" then
			pinWaypoint(data.pinnedIslandId, true)
		elseif data.pinnedIslandId == nil and pinnedIslandId ~= nil then
			clearWaypointBeacon(false)
		end
		refreshModalDetails()
	end)

	pcall(function() Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "RequestSync" }) end)
end)

task.spawn(function()
	local stateEv = Remotes.getEvent("StateSync")
	stateEv.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then return end
		if typeof(data.level) == "number" then playerLevel = data.level end
		if typeof(data.currentSeaId) == "number" then currentSeaId = data.currentSeaId end
		if typeof(data.clearedIslands) == "table" then clearedIslands = data.clearedIslands end
	end)
end)

task.spawn(function()
	local clockEv = Remotes.getEvent("ClockSync")
	clockEv.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then return end
		local evName = if typeof(data.activePhenomenonName) == "string" and data.activePhenomenonName ~= ""
			then data.activePhenomenonName
			elseif typeof(data.activeEventName) == "string" and data.activeEventName ~= "" then data.activeEventName
			elseif typeof(data.phenomenonName) == "string" and data.phenomenonName ~= "" then data.phenomenonName
			else ""
		local rawRem = tonumber(data.secondsRemainingInDay)
		if rawRem == nil or not isFiniteNumber(rawRem) then rawRem = tonumber(data.remainingSec) end
		local remSec = if isFiniteNumber(rawRem) then math.max(0, math.floor(rawRem :: number)) else 0
		if evName ~= "" then
			activeEventText = string.format("TIMED EVENT RADAR: %s  (%dm %02ds)", evName, math.floor(remSec / 60), remSec % 60)
		else
			local rawDay = tonumber(data.daySlot)
			if rawDay == nil or not isFiniteNumber(rawDay) then rawDay = tonumber(data.dayIndex) end
			local dayIdx = if isFiniteNumber(rawDay) then math.max(0, math.floor(rawDay :: number)) else 0
			activeEventText = string.format("40-MIN CYCLE · DAY %d · No active rim event", dayIdx)
		end
	end)
end)

local overlayTimer = 0
RunService.RenderStepped:Connect(function(dt: number)
	for _, rose in ipairs(CollectionService:GetTagged("SeaMapCompassRose")) do
		if rose:IsA("BasePart") then rose.CFrame = rose.CFrame * CFrame.Angles(0, dt * 0.55, 0) end
	end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hrpPos = if hrp then hrp.Position else nil

	if pinnedIslandId and hrpPos and bearingLabel and bearingPill then
		local entry = IslandCoordinateAtlas.getById(pinnedIslandId)
		if entry then
			local delta = Vector3.new(entry.center.X - hrpPos.X, 0, entry.center.Z - hrpPos.Z)
			local distStuds = delta.Magnitude
			local distMeters = math.floor(distStuds * 0.28 + 0.5)
			if distStuds <= entry.radius + 90 then
				playBrassBellChime()
				clearWaypointBeacon(true)
			else
				bearingLabel.Text = string.format("%s • %dm [%s]", entry.name, distMeters, SeaMapBoardMarkers.getCompassBearing(delta))
				bearingPill.Visible = true
			end
		end
	end

	overlayTimer += dt
	if overlayTimer < 0.25 then return end
	overlayTimer = 0

	if inspecting then refreshModalDetails() end

	local cam = Workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	local updateCtx: SeaMapBoardMarkers.BoardUpdateContext = {
		playerLevel = playerLevel,
		hrpPos = hrpPos,
		currentSeaId = currentSeaId,
		camPos = if cam then cam.CFrame.Position else nil,
		inspecting = inspecting,
		isCompactViewport = (vpW <= SeaMapBoardMarkers.COMPACT_VP_W or vpH <= SeaMapBoardMarkers.COMPACT_VP_H),
		pulse = 0.5 + 0.5 * math.sin(os.clock() * 4.0),
		activeEventText = activeEventText,
		activeFlashpoint = activeFlashpoint,
		showAllyShips = showAllyShips,
		allyShips = allyShips,
		clearedIslands = clearedIslands,
		bossAlive = bossAlive,
		phenomenaState = phenomenaState,
		selectedIslandId = selectedIslandId,
		pinnedIslandId = pinnedIslandId,
		styleTag = styleTag,
	}

	for _, rec in ipairs(surfaceMapRecords) do
		SeaMapBoardMarkers.updateRecord(rec, updateCtx)
	end
end)
