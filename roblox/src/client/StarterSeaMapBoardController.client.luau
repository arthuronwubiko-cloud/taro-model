--!strict
-- Starter Sea Map Board Client Controller.
-- Hydrates every SeaMapBoardSurface SurfaceGui with a live parchment-and-brass nautical chart,
-- handles [E / Y] inspect camera focus via a flat sibling InputContext (SeaMapBoardModalContext),
-- and renders a purely visual 3D Sailing Waypoint Beacon + HUD compass bearing pill.
-- ZERO fast-travel teleports; uses modern AudioPlayer -> Wire -> AudioEmitter audio.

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
local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then
			TarosStyleSheet = loaded
		end
	end
end

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and math.abs(v) < math.huge
end

local function styleTag(inst: Instance?, cls: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then
		pcall(TarosStyleSheet.tag, inst, cls)
	end
end

local function styleSetClass(inst: Instance?, cls: string, group: { string }?)
	if TarosStyleSheet and type(TarosStyleSheet.setClass) == "function" then
		pcall(TarosStyleSheet.setClass, inst, cls, group)
	end
end

local PIN_BTN_CLASSES = { "TarosMapBrassBtn", "TarosMapPinnedBtn" }
local ALLY_BTN_CLASSES = { "TarosMapToggleIdle", "TarosMapToggleActive" }

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

type AllyShipEntry = {
	id: string,
	label: string,
	x: number,
	z: number,
	headingDeg: number?,
	orderName: string?,
}

type FlashpointEntry = {
	id: string,
	name: string,
	kind: string,
	x: number,
	z: number,
	remainingSec: number,
	islandId: string?,
}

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

-- Palette (matte parchment & brass; zero neon bloom, RGB <= 217)
local COL_PARCHMENT = Color3.fromRGB(204, 188, 152)
local COL_INK = Color3.fromRGB(48, 34, 22)
local COL_BRASS = Color3.fromRGB(168, 132, 54)
local COL_GOLD = Color3.fromRGB(206, 166, 52)
local COL_EMERALD = Color3.fromRGB(58, 148, 86)
local COL_CRIMSON = Color3.fromRGB(168, 48, 52)
local COL_TEAL = Color3.fromRGB(56, 164, 156)
local COL_SEA = Color3.fromRGB(152, 174, 178)

-- Distance-LOD & compact viewport thresholds (for 800x360 mobile legibility)
local LOD_NEAR_DISTANCE = 42
local COMPACT_VP_W = 900
local COMPACT_VP_H = 480

-- Beacon 3D visual & audio nodes
local beaconColumn: Part? = nil
local hudGui: ScreenGui? = nil
local bearingPill: Frame? = nil
local bearingLabel: TextLabel? = nil
local modalOverlay: Frame? = nil
local selectedSummaryStrip: Frame? = nil
local modalDetailLabel: TextLabel? = nil
local pinWaypointBtn: TextButton? = nil
local allyToggleBtn: TextButton? = nil

type SurfaceBoardRecord = {
	sg: SurfaceGui,
	seaBox: Frame,
	seaId: number,
	radarLbl: TextLabel,
	markers: { [string]: Frame },
	pulseStrokes: { [string]: UIStroke },
	youHere: Frame,
	allyDots: { [string]: Frame },
	flashpointPin: Frame,
	flashpointLabel: TextLabel,
	flashpointStroke: UIStroke,
	secondaryCompassLabels: { TextLabel },
}
local surfaceMapRecords: { SurfaceBoardRecord } = {}

-- Cardinal compass bearing helper (N, NE, E, SE, S, SW, W, NW)
local function getCompassBearing(delta: Vector3): string
	local angle = math.deg(math.atan2(delta.X, -delta.Z))
	if angle < 0 then
		angle += 360
	end
	if angle >= 337.5 or angle < 22.5 then return "N"
	elseif angle < 67.5 then return "NE"
	elseif angle < 112.5 then return "E"
	elseif angle < 157.5 then return "SE"
	elseif angle < 202.5 then return "S"
	elseif angle < 247.5 then return "SW"
	elseif angle < 292.5 then return "W"
	else return "NW"
	end
end

-- Modern non-vocal brass bell chime using AudioPlayer -> Wire -> AudioEmitter (zero legacy Sound)
local function playBrassBellChime()
	pcall(function()
		local host = Workspace.CurrentCamera
		if not host then
			return
		end
		local ap = Instance.new("AudioPlayer")
		ap.Name = "SeaMapBellPlayer"
		ap.AssetId = "rbxassetid://9114488953"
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

-- Compute recommended island strictly for current sea & playerLevel
local function getRecommendedIsland(seaId: number, level: number): IslandCoordinateAtlas.AtlasIslandEntry?
	local list = IslandCoordinateAtlas.getBySea(seaId)
	local best: IslandCoordinateAtlas.AtlasIslandEntry? = nil
	local bestScore = math.huge
	for _, entry in ipairs(list) do
		if not entry.isHub and not entry.isPhenomenon then
			if level >= entry.minLevel and level <= entry.maxLevel then
				return entry
			end
			local dist = math.abs(level - entry.minLevel)
			if dist < bestScore then
				bestScore = dist
				best = entry
			end
		end
	end
	return best
end

-- Geometric silhouette glyph per island archetype (purely crisp Frame geometry / ASCII glyphs)
local function getSilhouetteGlyph(sil: IslandCoordinateAtlas.IslandSilhouette): string
	if sil == "sanctuary" then return "◈"
	elseif sil == "harbor" then return "⚓"
	elseif sil == "lighthouse" then return "▲"
	elseif sil == "foundry" then return "■"
	elseif sil == "galley" then return "▰"
	elseif sil == "cathedral" then return "◆"
	elseif sil == "waterfall" then return "║"
	elseif sil == "pagoda" then return "≡"
	elseif sil == "throne" then return "♛"
	elseif sil == "clocktower" then return "◷"
	elseif sil == "glacier" or sil == "iceribbon" then return "◇"
	else return "●"
	end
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
	if bearingPill then
		bearingPill.Visible = false
	end
	if sendServer then
		pcall(function()
			Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "ClearWaypoint" })
		end)
	end
end

local function pinWaypoint(islandId: string, silent: boolean?)
	local entry = IslandCoordinateAtlas.getById(islandId)
	if not entry then
		return
	end
	pinnedIslandId = entry.id
	ensureBeaconColumn(entry.center, COL_GOLD)
	if bearingPill then
		bearingPill.Visible = true
	end
	if not silent then
		playBrassBellChime()
		pcall(function()
			Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "PinWaypoint", islandId = entry.id })
		end)
		-- Gentle streaming sea-lane pre-fetch hint (no server teleport!)
		pcall(function()
			Workspace:SetAttribute("SeaMapHintTarget", entry.id)
		end)
	end
end

-- Build flat sibling InputContext strictly for inspect mode (ZERO nested InputContexts, ZERO mixed bindings)
local modalContext: Instance? = nil
local function setupModalInputContext(closeFn: () -> (), pinFn: () -> (), cycleFn: (dir: number) -> ())
	local folder = playerGui:FindFirstChild("TarosInputContexts") :: Folder?
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "TarosInputContexts"
		folder.Parent = playerGui
	end
	if folder:FindFirstChild("SeaMapBoardModalContext") then
		modalContext = folder:FindFirstChild("SeaMapBoardModalContext")
		return
	end

	pcall(function()
		local ic = Instance.new("InputContext")
		ic.Name = "SeaMapBoardModalContext"
		ic.Priority = 3000
		ic.Sink = true
		ic.Enabled = false
		ic.Parent = folder
		modalContext = ic

		local function addIsolatedAction(actionName: string, keyCode: Enum.KeyCode, onPressed: () -> ())
			local act = Instance.new("InputAction")
			act.Name = actionName
			act.Parent = ic

			local binding = Instance.new("InputBinding")
			binding.Name = actionName .. "_Binding"
			binding.KeyCode = keyCode
			binding.Parent = act

			act.Pressed:Connect(function()
				if inspecting then
					onPressed()
				end
			end)
		end

		-- Isolated Keyboard & Gamepad leaf actions (no shared/mixed InputBindings)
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
		pcall(function()
			tw:Cancel()
		end)
		if snapToTarget and dollyTargetCF then
			local cam = Workspace.CurrentCamera
			if cam then
				cam.CFrame = dollyTargetCF
			end
		end
	end
	dollyTargetCF = nil
end

local function setInspectMode(enabled: boolean, boardModel: Model?)
	if enabled == inspecting then
		return
	end
	inspecting = enabled
	activeBoardModel = if enabled then boardModel else nil

	if modalContext then
		local ctx: any = modalContext
		pcall(function()
			ctx.Enabled = enabled
		end)
	end

	local cam = Workspace.CurrentCamera
	if enabled then
		local rec = getRecommendedIsland(currentSeaId, playerLevel)
		if rec then
			selectedIslandId = rec.id
		end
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
				local okTw, tw = pcall(function()
					return TweenService:Create(
						cam,
						TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ CFrame = targetCF }
					)
				end)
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
			if prevCameraCF then
				cam.CFrame = prevCameraCF
			end
		end
	end

	if modalOverlay then
		modalOverlay.Visible = enabled
	end
end

local function refreshModalDetails()
	if not modalDetailLabel then
		return
	end
	local entry = if selectedIslandId then IslandCoordinateAtlas.getById(selectedIslandId) else nil
	if not entry then
		modalDetailLabel.Text = "Select an island to pin a sailing beacon."
		if pinWaypointBtn then
			pinWaypointBtn.Text = "PIN 3D WAYPOINT"
		end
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
		distBearingStr = string.format("%dm %s", distMeters, getCompassBearing(delta))
	end

	local statusParts: { string } = {}
	if bossAlive[entry.id] then
		table.insert(statusParts, "BOSS ALIVE")
	end
	local phInfo = phenomenaState[entry.id]
	if phInfo and phInfo.active then
		table.insert(statusParts, "EVENT LIVE")
	end
	if activeFlashpoint and activeFlashpoint.islandId == entry.id then
		table.insert(statusParts, "FLASHPOINT")
	end
	if clearedIslands[entry.id] then
		table.insert(statusParts, "CLEARED")
	end
	if (not entry.isHub) and (entry.minLevel - playerLevel > 75) then
		table.insert(statusParts, "HIGH DANGER")
	end
	local statusStr = if #statusParts > 0 then table.concat(statusParts, " / ") else "Clear Waters"

	modalDetailLabel.Text = string.format(
		"%s · Lv %d–%d · %s · %s",
		entry.name, entry.minLevel, entry.maxLevel, distBearingStr, statusStr
	)
	if pinWaypointBtn then
		local isPinned = (pinnedIslandId == entry.id)
		pinWaypointBtn.Text = if isPinned then "WAYPOINT PINNED" else "PIN 3D WAYPOINT"
		if TarosStyleSheet then
			styleSetClass(pinWaypointBtn, if isPinned then "TarosMapPinnedBtn" else "TarosMapBrassBtn", PIN_BTN_CLASSES)
		else
			pinWaypointBtn.BackgroundColor3 = if isPinned then Color3.fromRGB(48, 124, 72) else Color3.fromRGB(168, 132, 54)
		end
	end
end

local function cycleSelection(dir: number)
	local list = IslandCoordinateAtlas.getBySea(currentSeaId)
	if #list == 0 then
		return
	end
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
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SeaMapBoardHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = playerGui
	hudGui = gui

	-- Compass bearing pill (only visible while a sailing waypoint is pinned)
	local pill = Instance.new("Frame")
	pill.Name = "WaypointBearingPill"
	pill.Size = UDim2.fromOffset(300, 38)
	pill.Position = UDim2.new(0.5, -150, 0, 56)
	pill.BackgroundTransparency = 0.22
	pill.BorderSizePixel = 0
	pill.Visible = false
	pill.Parent = gui
	if TarosStyleSheet then
		styleTag(pill, "TarosMapPill")
	else
		pill.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	end
	bearingPill = pill

	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UDim.new(0, 10)
	pCorner.Parent = pill

	local pStroke = Instance.new("UIStroke")
	pStroke.Color = COL_BRASS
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
	if TarosStyleSheet then
		styleTag(bLbl, "TarosMapParchmentText")
	else
		bLbl.Font = Enum.Font.GothamBold
		bLbl.TextColor3 = COL_PARCHMENT
	end
	bearingLabel = bLbl

	-- Bottom-docked inspect overlay housing SelectedIslandSummaryStrip
	local overlay = Instance.new("Frame")
	overlay.Name = "InspectOverlay"
	overlay.AnchorPoint = Vector2.new(0.5, 1)
	overlay.Size = UDim2.new(0.94, 0, 0, 76)
	overlay.Position = UDim2.new(0.5, 0, 1, -12)
	overlay.BackgroundTransparency = 0.12
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.Parent = gui
	if TarosStyleSheet then
		styleTag(overlay, "TarosMapOverlay")
	else
		overlay.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	end
	modalOverlay = overlay

	local oSizeCap = Instance.new("UISizeConstraint")
	oSizeCap.MaxSize = Vector2.new(760, 84)
	oSizeCap.MinSize = Vector2.new(280, 64)
	oSizeCap.Parent = overlay

	local oCorner = Instance.new("UICorner")
	oCorner.CornerRadius = UDim.new(0, 12)
	oCorner.Parent = overlay

	local oStroke = Instance.new("UIStroke")
	oStroke.Color = COL_BRASS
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
	selectedSummaryStrip = strip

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
	if TarosStyleSheet then
		styleTag(dLbl, "TarosMapParchmentText")
	else
		dLbl.Font = Enum.Font.GothamBold
		dLbl.TextColor3 = COL_PARCHMENT
	end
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
	pinBtn.AutoButtonColor = true
	pinBtn.Selectable = true
	pinBtn:SetAttribute("GamepadPrimaryAction", true)
	pinBtn.Parent = strip
	if TarosStyleSheet then
		styleSetClass(pinBtn, "TarosMapBrassBtn", PIN_BTN_CLASSES)
	else
		pinBtn.BackgroundColor3 = COL_BRASS
		pinBtn.Font = Enum.Font.GothamBlack
		pinBtn.TextColor3 = Color3.fromRGB(22, 18, 14)
	end
	pinWaypointBtn = pinBtn

	local pinCorner = Instance.new("UICorner")
	pinCorner.CornerRadius = UDim.new(0, 8)
	pinCorner.Parent = pinBtn

	local pinStroke = Instance.new("UIStroke")
	pinStroke.Color = COL_GOLD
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
	toggle.AutoButtonColor = true
	toggle.Selectable = true
	toggle.Parent = strip
	if TarosStyleSheet then
		styleSetClass(toggle, "TarosMapToggleIdle", ALLY_BTN_CLASSES)
	else
		toggle.BackgroundColor3 = Color3.fromRGB(48, 42, 34)
		toggle.Font = Enum.Font.GothamBlack
		toggle.TextColor3 = COL_PARCHMENT
	end
	allyToggleBtn = toggle

	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 8)
	tCorner.Parent = toggle

	local tStroke = Instance.new("UIStroke")
	tStroke.Color = COL_TEAL
	tStroke.Thickness = 1.6
	tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tStroke.Parent = toggle

	toggle.Activated:Connect(function()
		showAllyShips = not showAllyShips
		toggle.Text = if showAllyShips then "ALLIES: ON" else "ALLIES: OFF"
		if TarosStyleSheet then
			styleSetClass(toggle, if showAllyShips then "TarosMapToggleActive" else "TarosMapToggleIdle", ALLY_BTN_CLASSES)
		else
			toggle.BackgroundColor3 = if showAllyShips then Color3.fromRGB(38, 86, 84) else Color3.fromRGB(48, 42, 34)
		end
		pcall(function()
			Remotes.getEvent("SeaMapBoardAction"):FireServer({
				action = "SetShowAllyShips",
				enabled = showAllyShips,
			})
		end)
	end)
end

-- Populate a physical board SurfaceGui with the live spatial nautical chart
local function hydrateSurfaceBoard(sg: SurfaceGui)
	local seaId = (sg:GetAttribute("SeaId") :: number?) or 1
	local list = IslandCoordinateAtlas.getBySea(seaId)
	if #list == 0 then
		return
	end

	-- Clear old dynamic chart
	local old = sg:FindFirstChild("ParchmentCanvas")
	if old then
		old:Destroy()
	end

	local canvas = Instance.new("Frame")
	canvas.Name = "ParchmentCanvas"
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BorderSizePixel = 0
	canvas.Parent = sg
	if TarosStyleSheet then
		styleTag(canvas, "TarosMapCanvas")
	else
		canvas.BackgroundColor3 = COL_PARCHMENT
	end

	local cStroke = Instance.new("UIStroke")
	cStroke.Color = COL_INK
	cStroke.Thickness = 6
	cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cStroke.Parent = canvas

	-- Subtle sea field wash
	local seaBox = Instance.new("Frame")
	seaBox.Name = "ChartArea"
	seaBox.Size = UDim2.new(1, -36, 1, -110)
	seaBox.Position = UDim2.fromOffset(18, 46)
	seaBox.BackgroundTransparency = 0.55
	seaBox.BorderSizePixel = 0
	seaBox.ClipsDescendants = true
	seaBox.Parent = canvas
	if TarosStyleSheet then
		styleTag(seaBox, "TarosMapSea")
	else
		seaBox.BackgroundColor3 = COL_SEA
	end

	local sStroke = Instance.new("UIStroke")
	sStroke.Color = COL_BRASS
	sStroke.Thickness = 3
	sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	sStroke.Parent = seaBox

	-- Title & Timed Event Radar strip
	local header = Instance.new("TextLabel")
	header.Name = "Title"
	header.Size = UDim2.new(1, -36, 0, 32)
	header.Position = UDim2.fromOffset(18, 8)
	header.BackgroundTransparency = 1
	header.TextScaled = true
	header.TextStrokeTransparency = 1
	header.Text = string.format("SEA %d NAUTICAL CHART", seaId)
	header.Parent = canvas
	if TarosStyleSheet then
		styleTag(header, "TarosMapInkTitle")
	else
		header.Font = Enum.Font.GothamBlack
		header.TextColor3 = COL_INK
	end

	local radar = Instance.new("TextLabel")
	radar.Name = "EventRadarStrip"
	radar.Size = UDim2.new(1, -36, 0, 44)
	radar.Position = UDim2.new(0, 18, 1, -54)
	radar.BackgroundTransparency = 0.12
	radar.BorderSizePixel = 0
	radar.TextScaled = true
	radar.TextStrokeTransparency = 1
	radar.Text = activeEventText
	radar.Parent = canvas
	if TarosStyleSheet then
		styleTag(radar, "TarosMapStrip")
	else
		radar.BackgroundColor3 = Color3.fromRGB(48, 36, 26)
		radar.Font = Enum.Font.GothamBold
		radar.TextColor3 = COL_PARCHMENT
	end

	-- 8-point compass ticks around border (diagonal points tagged secondary for distance/mobile LOD)
	local secondaryCompassLabels: { TextLabel } = {}
	local compassPoints = {
		{ lbl = "N", x = 0.5, y = 0.04, primary = true },
		{ lbl = "NE", x = 0.94, y = 0.06, primary = false },
		{ lbl = "E", x = 0.96, y = 0.5, primary = true },
		{ lbl = "SE", x = 0.94, y = 0.94, primary = false },
		{ lbl = "S", x = 0.5, y = 0.96, primary = true },
		{ lbl = "SW", x = 0.06, y = 0.94, primary = false },
		{ lbl = "W", x = 0.04, y = 0.5, primary = true },
		{ lbl = "NW", x = 0.06, y = 0.06, primary = false },
	}
	for _, cp in ipairs(compassPoints) do
		local cLbl = Instance.new("TextLabel")
		cLbl.Size = UDim2.fromOffset(30, 18)
		cLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		cLbl.Position = UDim2.fromScale(cp.x, cp.y)
		cLbl.BackgroundTransparency = 1
		cLbl.TextSize = 13
		cLbl.TextStrokeTransparency = 1
		cLbl.Text = cp.lbl
		cLbl:SetAttribute("LodRole", if cp.primary then "primary" else "secondary")
		cLbl.Parent = seaBox
		if TarosStyleSheet then
			styleTag(cLbl, "TarosMapInkTitle")
		else
			cLbl.Font = Enum.Font.GothamBlack
			cLbl.TextColor3 = COL_INK
		end
		if not cp.primary then
			table.insert(secondaryCompassLabels, cLbl)
		end
	end

	-- Compute normalized world bounds
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, entry in ipairs(list) do
		if entry.center.X < minX then minX = entry.center.X end
		if entry.center.X > maxX then maxX = entry.center.X end
		if entry.center.Z < minZ then minZ = entry.center.Z end
		if entry.center.Z > maxZ then maxZ = entry.center.Z end
	end
	local spanX = math.max(1000, maxX - minX)
	local spanZ = math.max(1000, maxZ - minZ)

	local function toMapScale(pos: Vector3): (number, number)
		local nx = 0.10 + ((pos.X - minX) / spanX) * 0.80
		local ny = 0.12 + ((pos.Z - minZ) / spanZ) * 0.76
		return nx, ny
	end

	-- Dotted progression sea-lane arrows between sequential permanent islands
	local permanent: { IslandCoordinateAtlas.AtlasIslandEntry } = {}
	for _, e in ipairs(list) do
		if not e.isPhenomenon then
			table.insert(permanent, e)
		end
	end
	table.sort(permanent, function(a, b)
		return a.index < b.index
	end)
	for i = 2, #permanent - 1 do
		local a, b = permanent[i], permanent[i + 1]
		local ax, ay = toMapScale(a.center)
		local bx, by = toMapScale(b.center)
		for step = 1, 3 do
			local frac = step / 4
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(5, 5)
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromScale(ax + (bx - ax) * frac, ay + (by - ay) * frac)
			dot.BackgroundTransparency = 0.45
			dot.BorderSizePixel = 0
			dot.Parent = seaBox
			if TarosStyleSheet then
				styleTag(dot, "TarosMapInkDot")
			else
				dot.BackgroundColor3 = COL_INK
			end
		end
	end

	-- Island markers with plain-English names, silhouettes, and live overlays
	local markers: { [string]: Frame } = {}
	local pulseStrokes: { [string]: UIStroke } = {}
	for _, entry in ipairs(list) do
		local nx, ny = toMapScale(entry.center)
		local card = Instance.new("Frame")
		card.Name = "IslandMarker_" .. entry.id
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(nx, ny)
		card.Size = UDim2.fromOffset(if entry.isPhenomenon then 76 else 84, 34)
		card.BackgroundTransparency = 0.08
		card.BorderSizePixel = 0
		card.Parent = seaBox
		if TarosStyleSheet then
			styleTag(card, if entry.isPhenomenon then "TarosMapPhenomenon" else "TarosMapCanvas")
		else
			card.BackgroundColor3 = if entry.isPhenomenon then Color3.fromRGB(68, 54, 48) else COL_PARCHMENT
		end

		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 6)
		cr.Parent = card

		local st = Instance.new("UIStroke")
		st.Color = if entry.isHub then COL_GOLD else COL_INK
		st.Thickness = 2
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = card

		local txt = Instance.new("TextLabel")
		txt.Name = "Label"
		txt.Size = UDim2.new(1, -6, 1, -4)
		txt.Position = UDim2.fromOffset(3, 2)
		txt.BackgroundTransparency = 1
		txt.TextScaled = true
		txt.TextStrokeTransparency = 1
		txt.Text = string.format("%s %s\nLv %d–%d", getSilhouetteGlyph(entry.silhouette), entry.name, entry.minLevel, entry.maxLevel)
		txt.Parent = card
		if TarosStyleSheet then
			styleTag(txt, if entry.isPhenomenon then "TarosMapParchmentText" else "TarosMapInkBody")
		else
			txt.Font = Enum.Font.GothamBold
			txt.TextColor3 = if entry.isPhenomenon then COL_PARCHMENT else COL_INK
		end

		markers[entry.id] = card
		pulseStrokes[entry.id] = st
	end

	-- [YOU ARE HERE] marker
	local youHere = Instance.new("Frame")
	youHere.Name = "YouAreHere"
	youHere.AnchorPoint = Vector2.new(0.5, 0.5)
	youHere.Size = UDim2.fromOffset(14, 14)
	youHere.BorderSizePixel = 0
	youHere.Parent = seaBox
	if TarosStyleSheet then
		styleTag(youHere, "TarosMapPlayerDot")
	else
		youHere.BackgroundColor3 = Color3.fromRGB(48, 128, 186)
	end
	local yhCorner = Instance.new("UICorner")
	yhCorner.CornerRadius = UDim.new(1, 0)
	yhCorner.Parent = youHere

	-- Live 25m Humanoid Server Flashpoint Marker (Grand-Admiral Convoy / Fortress Siege / Syndicate Ambush)
	local fpPin = Instance.new("Frame")
	fpPin.Name = "ServerFlashpointMarker"
	fpPin.AnchorPoint = Vector2.new(0.5, 0.5)
	fpPin.Size = UDim2.fromOffset(108, 36)
	fpPin.BackgroundTransparency = 0.08
	fpPin.BorderSizePixel = 0
	fpPin.Visible = false
	fpPin.ZIndex = 6
	fpPin.Parent = seaBox
	if TarosStyleSheet then
		styleTag(fpPin, "TarosMapFlashpoint")
	else
		fpPin.BackgroundColor3 = Color3.fromRGB(98, 28, 32)
	end

	local fpCorner = Instance.new("UICorner")
	fpCorner.CornerRadius = UDim.new(0, 6)
	fpCorner.Parent = fpPin

	local fpStroke = Instance.new("UIStroke")
	fpStroke.Color = COL_GOLD
	fpStroke.Thickness = 2.5
	fpStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	fpStroke.Parent = fpPin

	local fpLbl = Instance.new("TextLabel")
	fpLbl.Name = "FlashpointLabel"
	fpLbl.Size = UDim2.new(1, -6, 1, -4)
	fpLbl.Position = UDim2.fromOffset(3, 2)
	fpLbl.BackgroundTransparency = 1
	fpLbl.TextScaled = true
	fpLbl.TextStrokeTransparency = 1
	fpLbl.Text = "FLASHPOINT"
	fpLbl.ZIndex = 7
	fpLbl.Parent = fpPin
	if TarosStyleSheet then
		styleTag(fpLbl, "TarosMapParchmentTitle")
	else
		fpLbl.Font = Enum.Font.GothamBlack
		fpLbl.TextColor3 = COL_PARCHMENT
	end

	table.insert(surfaceMapRecords, {
		sg = sg,
		seaBox = seaBox,
		seaId = seaId,
		radarLbl = radar,
		markers = markers,
		pulseStrokes = pulseStrokes,
		youHere = youHere,
		allyDots = {},
		flashpointPin = fpPin,
		flashpointLabel = fpLbl,
		flashpointStroke = fpStroke,
		secondaryCompassLabels = secondaryCompassLabels,
	})
end

local function hookBoardPrompt(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local face = model:FindFirstChild("ChartDisplayFace")
	if face and face:IsA("BasePart") then
		local sg = face:FindFirstChild("SeaMapBoardSurface")
		if sg and sg:IsA("SurfaceGui") then
			hydrateSurfaceBoard(sg)
		end
		local prompt = face:FindFirstChild("InspectSeaMapPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(triggerPlayer: Player)
				if triggerPlayer == player then
					setInspectMode(not inspecting, model)
					refreshModalDetails()
				end
			end)
		end
	end
end

-- Init HUD & flat modal InputContext
buildHud()
setupModalInputContext(
	function()
		setInspectMode(false, nil)
	end,
	function()
		if selectedIslandId then
			pinWaypoint(selectedIslandId, false)
			setInspectMode(false, nil)
		end
	end,
	function(dir: number)
		cycleSelection(dir)
	end
)

-- Instant skip/cancel camera dolly zoom on tap / click / Escape / ButtonB
UserInputService.InputBegan:Connect(function(input: InputObject, _processed: boolean)
	if not inspecting or not activeDollyTween then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		setInspectMode(false, nil)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		skipDollyTween(true)
	end
end)

-- Bind existing & future physical boards
for _, inst in ipairs(CollectionService:GetTagged("SeaMapBoardPavilion")) do
	hookBoardPrompt(inst)
end
CollectionService:GetInstanceAddedSignal("SeaMapBoardPavilion"):Connect(hookBoardPrompt)

-- Remote listeners (state sync & clock radar)
task.spawn(function()
	local syncEv = Remotes.getEvent("SeaMapBoardSync")
	syncEv.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if typeof(data.bossAlive) == "table" then
			bossAlive = data.bossAlive
		end
		if typeof(data.phenomena) == "table" then
			phenomenaState = data.phenomena
		end
		if typeof(data.showAllyShips) == "boolean" then
			showAllyShips = data.showAllyShips
			if allyToggleBtn then
				allyToggleBtn.Text = if showAllyShips then "ALLIES: ON" else "ALLIES: OFF"
				if TarosStyleSheet then
					styleSetClass(allyToggleBtn, if showAllyShips then "TarosMapToggleActive" else "TarosMapToggleIdle", ALLY_BTN_CLASSES)
				else
					allyToggleBtn.BackgroundColor3 = if showAllyShips then Color3.fromRGB(38, 86, 84) else Color3.fromRGB(48, 42, 34)
				end
			end
		end
		if typeof(data.allyShips) == "table" then
			local list: { AllyShipEntry } = {}
			for _, item in ipairs(data.allyShips) do
				if typeof(item) == "table" and typeof(item.id) == "string" and isFiniteNumber(item.x) and isFiniteNumber(item.z) then
					table.insert(list, item)
				end
			end
			allyShips = list
		end
		if data.flashpoint == nil then
			activeFlashpoint = nil
		elseif typeof(data.flashpoint) == "table"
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

	pcall(function()
		Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "RequestSync" })
	end)
end)

task.spawn(function()
	local stateEv = Remotes.getEvent("StateSync")
	stateEv.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if typeof(data.level) == "number" then
			playerLevel = data.level
		end
		if typeof(data.currentSeaId) == "number" then
			currentSeaId = data.currentSeaId
		end
		if typeof(data.clearedIslands) == "table" then
			clearedIslands = data.clearedIslands
		end
	end)
end)

task.spawn(function()
	local clockEv = Remotes.getEvent("ClockSync")
	clockEv.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		local evName = if typeof(data.activePhenomenonName) == "string" and data.activePhenomenonName ~= ""
			then data.activePhenomenonName
			elseif typeof(data.activeEventName) == "string" and data.activeEventName ~= "" then data.activeEventName
			elseif typeof(data.phenomenonName) == "string" and data.phenomenonName ~= "" then data.phenomenonName
			else ""
		local rawRem = tonumber(data.secondsRemainingInDay)
		if rawRem == nil or not isFiniteNumber(rawRem) then
			rawRem = tonumber(data.remainingSec)
		end
		local remSec = if isFiniteNumber(rawRem) then math.max(0, math.floor(rawRem :: number)) else 0
		if evName ~= "" then
			activeEventText = string.format("TIMED EVENT RADAR: %s  (%dm %02ds)", evName, math.floor(remSec / 60), remSec % 60)
		else
			local rawDay = tonumber(data.daySlot)
			if rawDay == nil or not isFiniteNumber(rawDay) then
				rawDay = tonumber(data.dayIndex)
			end
			local dayIdx = if isFiniteNumber(rawDay) then math.max(0, math.floor(rawDay :: number)) else 0
			activeEventText = string.format("40-MIN CYCLE · DAY %d · No active rim event", dayIdx)
		end
	end)
end)

-- Live frame update: rotate brass compass roses, update bearing pill & board overlays
local overlayTimer = 0
RunService.RenderStepped:Connect(function(dt: number)
	-- Smoothly spin brass compass rose atop every pavilion
	for _, rose in ipairs(CollectionService:GetTagged("SeaMapCompassRose")) do
		if rose:IsA("BasePart") then
			rose.CFrame = rose.CFrame * CFrame.Angles(0, dt * 0.55, 0)
		end
	end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- Update pinned 3D sailing waypoint bearing pill & auto-clear on harbor arrival
	if pinnedIslandId and hrp and bearingLabel and bearingPill then
		local entry = IslandCoordinateAtlas.getById(pinnedIslandId)
		if entry then
			local delta = Vector3.new(entry.center.X - hrp.Position.X, 0, entry.center.Z - hrp.Position.Z)
			local distStuds = delta.Magnitude
			local distMeters = math.floor(distStuds * 0.28 + 0.5)
			if distStuds <= entry.radius + 90 then
				playBrassBellChime()
				clearWaypointBeacon(true)
			else
				local dirStr = getCompassBearing(delta)
				bearingLabel.Text = string.format("%s • %dm [%s]", entry.name, distMeters, dirStr)
				bearingPill.Visible = true
			end
		end
	end

	-- Throttle SurfaceGui overlay updates (~4 Hz for crisp mobile/desktop FPS)
	overlayTimer += dt
	if overlayTimer < 0.25 then
		return
	end
	overlayTimer = 0
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4.0)

	if inspecting then
		refreshModalDetails()
	end

	local cam = Workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	local isCompactViewport = (vpW <= COMPACT_VP_W or vpH <= COMPACT_VP_H)

	for _, rec in ipairs(surfaceMapRecords) do
		if rec.sg.Parent then
			local camDist = 0
			if cam and rec.sg.Adornee and rec.sg.Adornee:IsA("BasePart") then
				camDist = (cam.CFrame.Position - rec.sg.Adornee.Position).Magnitude
			end
			local lodNearDist = tonumber(rec.sg:GetAttribute("LODNearDistance")) or LOD_NEAR_DISTANCE
			local isZoomedOut = (not inspecting) and (camDist > lodNearDist)
			local declutterSecondary = isZoomedOut or isCompactViewport

			for _, secLbl in ipairs(rec.secondaryCompassLabels) do
				secLbl.Visible = not declutterSecondary
			end

			if activeFlashpoint then
				local fpRem = if isFiniteNumber(activeFlashpoint.remainingSec) then math.max(0, math.floor(activeFlashpoint.remainingSec)) else 0
				if declutterSecondary then
					rec.radarLbl.Text = string.format("FLASHPOINT: %s (%dm %02ds)", activeFlashpoint.name, math.floor(fpRem / 60), fpRem % 60)
				else
					rec.radarLbl.Text = string.format("FLASHPOINT LIVE: %s (%dm %02ds)  |  %s", activeFlashpoint.name, math.floor(fpRem / 60), fpRem % 60, activeEventText)
				end
			else
				rec.radarLbl.Text = activeEventText
			end
			local recommended = getRecommendedIsland(rec.seaId, playerLevel)
			local list = IslandCoordinateAtlas.getBySea(rec.seaId)

			local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
			for _, e in ipairs(list) do
				if e.center.X < minX then minX = e.center.X end
				if e.center.X > maxX then maxX = e.center.X end
				if e.center.Z < minZ then minZ = e.center.Z end
				if e.center.Z > maxZ then maxZ = e.center.Z end
			end
			local spanX = math.max(1000, maxX - minX)
			local spanZ = math.max(1000, maxZ - minZ)

			if hrp then
				local nx = math.clamp(0.10 + ((hrp.Position.X - minX) / spanX) * 0.80, 0.04, 0.96)
				local ny = math.clamp(0.12 + ((hrp.Position.Z - minZ) / spanZ) * 0.76, 0.06, 0.94)
				rec.youHere.Position = UDim2.fromScale(nx, ny)
				rec.youHere.Visible = true
			else
				rec.youHere.Visible = false
			end

			-- Live 25m Humanoid Server Flashpoint Marker (always crisp primary priority)
			if activeFlashpoint and isFiniteNumber(activeFlashpoint.x) and isFiniteNumber(activeFlashpoint.z) then
				local fx = math.clamp(0.10 + ((activeFlashpoint.x - minX) / spanX) * 0.80, 0.06, 0.94)
				local fy = math.clamp(0.12 + ((activeFlashpoint.z - minZ) / spanZ) * 0.76, 0.08, 0.92)
				rec.flashpointPin.Position = UDim2.fromScale(fx, fy)
				rec.flashpointPin.Visible = true
				rec.flashpointStroke.Thickness = 2.0 + pulse * 2.2
				rec.flashpointStroke.Color = if pulse > 0.5 then COL_GOLD else COL_CRIMSON
				local rem = if isFiniteNumber(activeFlashpoint.remainingSec) then math.max(0, math.floor(activeFlashpoint.remainingSec)) else 0
				rec.flashpointLabel.Text = string.format("◆ %s\n%dm %02ds", activeFlashpoint.name, math.floor(rem / 60), rem % 60)
			else
				rec.flashpointPin.Visible = false
			end

			-- Opt-in Live Allied / Secret Order Crew Ship Markers
			local seenAllies: { [string]: boolean } = {}
			if showAllyShips then
				for _, ship in ipairs(allyShips) do
					if not isFiniteNumber(ship.x) or not isFiniteNumber(ship.z) then
						continue
					end
					seenAllies[ship.id] = true
					local dot = rec.allyDots[ship.id]
					if not dot or not dot.Parent then
						dot = Instance.new("Frame")
						dot.Name = "AllyShip_" .. ship.id
						dot.AnchorPoint = Vector2.new(0.5, 0.5)
						dot.Size = UDim2.fromOffset(12, 12)
						dot.Rotation = 45
						dot.BorderSizePixel = 0
						dot.ZIndex = 5
						dot.Parent = rec.seaBox
						if TarosStyleSheet then
							styleTag(dot, "TarosMapAllyDot")
						else
							dot.BackgroundColor3 = COL_TEAL
						end
						local dStroke = Instance.new("UIStroke")
						dStroke.Color = COL_PARCHMENT
						dStroke.Thickness = 1.4
						dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						dStroke.Parent = dot
						rec.allyDots[ship.id] = dot
					end
					local ax = math.clamp(0.10 + ((ship.x - minX) / spanX) * 0.80, 0.04, 0.96)
					local ay = math.clamp(0.12 + ((ship.z - minZ) / spanZ) * 0.76, 0.06, 0.94)
					dot.Position = UDim2.fromScale(ax, ay)
					dot.Visible = true
				end
			end
			for id, dot in pairs(rec.allyDots) do
				if not seenAllies[id] then
					if not showAllyShips then
						dot.Visible = false
					else
						dot:Destroy()
						rec.allyDots[id] = nil
					end
				end
			end

			for _, entry in ipairs(list) do
				local card = rec.markers[entry.id]
				local st = rec.pulseStrokes[entry.id]
				if card and st then
					local isRec = recommended ~= nil and recommended.id == entry.id
					local isHighDanger = (not entry.isHub) and (entry.minLevel - playerLevel > 75)
					local isCleared = clearedIslands[entry.id] == true
					local isBossLive = bossAlive[entry.id] == true
					local phInfo = phenomenaState[entry.id]
					local isFlashpointHost = activeFlashpoint ~= nil and activeFlashpoint.islandId == entry.id
					local isSelected = selectedIslandId == entry.id
					local isPinned = pinnedIslandId == entry.id
					local isPrimary = entry.isHub or isRec or isBossLive or isFlashpointHost or isSelected or isPinned

					if isSelected then
						st.Color = COL_TEAL
						st.Thickness = 3.2
					elseif isRec then
						st.Color = COL_GOLD
						st.Thickness = 2.5 + pulse * 2.5
					elseif isHighDanger then
						st.Color = COL_CRIMSON
						st.Thickness = 3.0
					elseif isCleared then
						st.Color = COL_EMERALD
						st.Thickness = 2.5
					else
						st.Color = if entry.isHub then COL_GOLD else COL_INK
						st.Thickness = 2.0
					end

					local lbl = card:FindFirstChild("Label") :: TextLabel?
					if lbl then
						local tag = ""
						if isBossLive then
							tag = if declutterSecondary then " [BOSS]" else " [BOSS ALIVE]"
						elseif isCleared then
							tag = " ✓"
						elseif isRec then
							tag = " ★"
						elseif phInfo and phInfo.active then
							tag = " [LIVE]"
						end

						if declutterSecondary and not isPrimary then
							-- Suppress low-priority secondary level-bracket text when zoomed out or on compact mobile
							card.Size = UDim2.fromOffset(if entry.isPhenomenon then 62 else 74, 24)
							card.ZIndex = 2
							lbl.Text = string.format("%s %s%s", getSilhouetteGlyph(entry.silhouette), entry.name, tag)
							lbl.TextTransparency = if isZoomedOut then 0.18 else 0.08
						else
							card.Size = UDim2.fromOffset(if entry.isPhenomenon then 76 else 84, 34)
							card.ZIndex = if isPrimary then 4 else 2
							lbl.Text = string.format("%s %s%s\nLv %d–%d", getSilhouetteGlyph(entry.silhouette), entry.name, tag, entry.minLevel, entry.maxLevel)
							lbl.TextTransparency = 0
						end
					end
				end
			end
		end
	end
end)
