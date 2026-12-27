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

-- Beacon 3D visual & audio nodes
local beaconColumn: Part? = nil
local hudGui: ScreenGui? = nil
local bearingPill: Frame? = nil
local bearingLabel: TextLabel? = nil
local modalOverlay: Frame? = nil
local modalDetailLabel: TextLabel? = nil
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
		return
	end
	local statusParts: { string } = {}
	if clearedIslands[entry.id] then
		table.insert(statusParts, "CLEARED")
	end
	if bossAlive[entry.id] then
		table.insert(statusParts, "BOSS ALIVE")
	end
	if entry.minLevel - playerLevel > 75 then
		table.insert(statusParts, "HIGH DANGER")
	end
	local statusStr = if #statusParts > 0 then (" · " .. table.concat(statusParts, " · ")) else ""
	modalDetailLabel.Text = string.format(
		"%s  (Lv %d–%d)%s\n%s  ·  [A / Enter] Pin Sailing Beacon   [B / Esc] Close",
		entry.name, entry.minLevel, entry.maxLevel, statusStr, entry.roleHint
	)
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

-- Build compact HUD compass bearing pill & bottom inspect bar
local function buildHud()
	local existing = playerGui:FindFirstChild("SeaMapBoardHud")
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SeaMapBoardHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = playerGui
	hudGui = gui

	-- Compass bearing pill (only visible while a sailing waypoint is pinned)
	local pill = Instance.new("Frame")
	pill.Name = "WaypointBearingPill"
	pill.Size = UDim2.fromOffset(300, 38)
	pill.Position = UDim2.new(0.5, -150, 0, 56)
	pill.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	pill.BackgroundTransparency = 0.22
	pill.BorderSizePixel = 0
	pill.Visible = false
	pill.Parent = gui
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
	bLbl.Font = Enum.Font.GothamBold
	bLbl.TextSize = 15
	bLbl.TextColor3 = COL_PARCHMENT
	bLbl.TextStrokeTransparency = 1
	bLbl.Text = ""
	bLbl.Parent = pill
	bearingLabel = bLbl

	-- Subtle inspect overlay bar at bottom of screen
	local overlay = Instance.new("Frame")
	overlay.Name = "InspectOverlay"
	overlay.Size = UDim2.new(0.68, 0, 0, 84)
	overlay.Position = UDim2.new(0.16, 0, 1, -106)
	overlay.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	overlay.BackgroundTransparency = 0.14
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.Parent = gui
	modalOverlay = overlay

	local oCorner = Instance.new("UICorner")
	oCorner.CornerRadius = UDim.new(0, 12)
	oCorner.Parent = overlay

	local oStroke = Instance.new("UIStroke")
	oStroke.Color = COL_BRASS
	oStroke.Thickness = 2
	oStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	oStroke.Parent = overlay

	local dLbl = Instance.new("TextLabel")
	dLbl.Name = "DetailText"
	dLbl.Size = UDim2.new(1, -184, 1, -16)
	dLbl.Position = UDim2.fromOffset(16, 8)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.GothamBold
	dLbl.TextScaled = true
	dLbl.TextColor3 = COL_PARCHMENT
	dLbl.TextStrokeTransparency = 1
	dLbl.Text = ""
	dLbl.Parent = overlay
	modalDetailLabel = dLbl

	local toggle = Instance.new("TextButton")
	toggle.Name = "AllyShipsToggle"
	toggle.Size = UDim2.fromOffset(146, 44)
	toggle.AnchorPoint = Vector2.new(1, 0.5)
	toggle.Position = UDim2.new(1, -14, 0.5, 0)
	toggle.BackgroundColor3 = Color3.fromRGB(48, 42, 34)
	toggle.BorderSizePixel = 0
	toggle.Font = Enum.Font.GothamBlack
	toggle.TextSize = 13
	toggle.TextColor3 = COL_PARCHMENT
	toggle.TextStrokeTransparency = 1
	toggle.Text = "ALLIES: OFF"
	toggle.AutoButtonColor = true
	toggle.Parent = overlay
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
		toggle.BackgroundColor3 = if showAllyShips then Color3.fromRGB(38, 86, 84) else Color3.fromRGB(48, 42, 34)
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
	canvas.BackgroundColor3 = COL_PARCHMENT
	canvas.BorderSizePixel = 0
	canvas.Parent = sg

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
	seaBox.BackgroundColor3 = COL_SEA
	seaBox.BackgroundTransparency = 0.55
	seaBox.BorderSizePixel = 0
	seaBox.ClipsDescendants = true
	seaBox.Parent = canvas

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
	header.Font = Enum.Font.GothamBlack
	header.TextScaled = true
	header.TextColor3 = COL_INK
	header.TextStrokeTransparency = 1
	header.Text = string.format("SEA %d NAUTICAL CHART", seaId)
	header.Parent = canvas

	local radar = Instance.new("TextLabel")
	radar.Name = "EventRadarStrip"
	radar.Size = UDim2.new(1, -36, 0, 44)
	radar.Position = UDim2.new(0, 18, 1, -54)
	radar.BackgroundColor3 = Color3.fromRGB(48, 36, 26)
	radar.BackgroundTransparency = 0.12
	radar.BorderSizePixel = 0
	radar.Font = Enum.Font.GothamBold
	radar.TextScaled = true
	radar.TextColor3 = COL_PARCHMENT
	radar.TextStrokeTransparency = 1
	radar.Text = activeEventText
	radar.Parent = canvas

	-- 8-point compass ticks around border
	local compassPoints = {
		{ lbl = "N", x = 0.5, y = 0.04 },
		{ lbl = "NE", x = 0.94, y = 0.06 },
		{ lbl = "E", x = 0.96, y = 0.5 },
		{ lbl = "SE", x = 0.94, y = 0.94 },
		{ lbl = "S", x = 0.5, y = 0.96 },
		{ lbl = "SW", x = 0.06, y = 0.94 },
		{ lbl = "W", x = 0.04, y = 0.5 },
		{ lbl = "NW", x = 0.06, y = 0.06 },
	}
	for _, cp in ipairs(compassPoints) do
		local cLbl = Instance.new("TextLabel")
		cLbl.Size = UDim2.fromOffset(30, 18)
		cLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		cLbl.Position = UDim2.fromScale(cp.x, cp.y)
		cLbl.BackgroundTransparency = 1
		cLbl.Font = Enum.Font.GothamBlack
		cLbl.TextSize = 13
		cLbl.TextColor3 = COL_INK
		cLbl.TextStrokeTransparency = 1
		cLbl.Text = cp.lbl
		cLbl.Parent = seaBox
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
			dot.BackgroundColor3 = COL_INK
			dot.BackgroundTransparency = 0.45
			dot.BorderSizePixel = 0
			dot.Parent = seaBox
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
		card.BackgroundColor3 = if entry.isPhenomenon then Color3.fromRGB(68, 54, 48) else COL_PARCHMENT
		card.BackgroundTransparency = 0.08
		card.BorderSizePixel = 0
		card.Parent = seaBox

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
		txt.Font = Enum.Font.GothamBold
		txt.TextScaled = true
		txt.TextColor3 = if entry.isPhenomenon then COL_PARCHMENT else COL_INK
		txt.TextStrokeTransparency = 1
		txt.Text = string.format("%s %s\nLv %d–%d", getSilhouetteGlyph(entry.silhouette), entry.name, entry.minLevel, entry.maxLevel)
		txt.Parent = card

		markers[entry.id] = card
		pulseStrokes[entry.id] = st
	end

	-- [YOU ARE HERE] marker
	local youHere = Instance.new("Frame")
	youHere.Name = "YouAreHere"
	youHere.AnchorPoint = Vector2.new(0.5, 0.5)
	youHere.Size = UDim2.fromOffset(14, 14)
	youHere.BackgroundColor3 = Color3.fromRGB(48, 128, 186)
	youHere.BorderSizePixel = 0
	youHere.Parent = seaBox
	local yhCorner = Instance.new("UICorner")
	yhCorner.CornerRadius = UDim.new(1, 0)
	yhCorner.Parent = youHere

	-- Live 25m Humanoid Server Flashpoint Marker (Grand-Admiral Convoy / Fortress Siege / Syndicate Ambush)
	local fpPin = Instance.new("Frame")
	fpPin.Name = "ServerFlashpointMarker"
	fpPin.AnchorPoint = Vector2.new(0.5, 0.5)
	fpPin.Size = UDim2.fromOffset(108, 36)
	fpPin.BackgroundColor3 = Color3.fromRGB(98, 28, 32)
	fpPin.BackgroundTransparency = 0.08
	fpPin.BorderSizePixel = 0
	fpPin.Visible = false
	fpPin.ZIndex = 6
	fpPin.Parent = seaBox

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
	fpLbl.Font = Enum.Font.GothamBlack
	fpLbl.TextScaled = true
	fpLbl.TextColor3 = COL_PARCHMENT
	fpLbl.TextStrokeTransparency = 1
	fpLbl.Text = "FLASHPOINT"
	fpLbl.ZIndex = 7
	fpLbl.Parent = fpPin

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
				allyToggleBtn.BackgroundColor3 = if showAllyShips then Color3.fromRGB(38, 86, 84) else Color3.fromRGB(48, 42, 34)
			end
		end
		if typeof(data.allyShips) == "table" then
			local list: { AllyShipEntry } = {}
			for _, item in ipairs(data.allyShips) do
				if typeof(item) == "table" and typeof(item.id) == "string" and typeof(item.x) == "number" and typeof(item.z) == "number" then
					table.insert(list, item)
				end
			end
			allyShips = list
		end
		if data.flashpoint == nil then
			activeFlashpoint = nil
		elseif typeof(data.flashpoint) == "table" and typeof(data.flashpoint.name) == "string" and typeof(data.flashpoint.x) == "number" and typeof(data.flashpoint.z) == "number" then
			activeFlashpoint = data.flashpoint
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
		local evName = tostring(data.activeEventName or data.phenomenonName or "")
		local remSec = math.max(0, math.floor(tonumber(data.remainingSec) or 0))
		if evName ~= "" then
			activeEventText = string.format("TIMED EVENT RADAR: %s  (%dm %02ds)", evName, math.floor(remSec / 60), remSec % 60)
		else
			local dayIdx = math.floor(tonumber(data.dayIndex) or 0)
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

	for _, rec in ipairs(surfaceMapRecords) do
		if rec.sg.Parent then
			if activeFlashpoint then
				local fpRem = math.max(0, math.floor(tonumber(activeFlashpoint.remainingSec) or 0))
				rec.radarLbl.Text = string.format("FLASHPOINT LIVE: %s (%dm %02ds)  |  %s", activeFlashpoint.name, math.floor(fpRem / 60), fpRem % 60, activeEventText)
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

			-- Live 25m Humanoid Server Flashpoint Marker
			if activeFlashpoint then
				local fx = math.clamp(0.10 + ((activeFlashpoint.x - minX) / spanX) * 0.80, 0.06, 0.94)
				local fy = math.clamp(0.12 + ((activeFlashpoint.z - minZ) / spanZ) * 0.76, 0.08, 0.92)
				rec.flashpointPin.Position = UDim2.fromScale(fx, fy)
				rec.flashpointPin.Visible = true
				rec.flashpointStroke.Thickness = 2.0 + pulse * 2.2
				rec.flashpointStroke.Color = if pulse > 0.5 then COL_GOLD else COL_CRIMSON
				local rem = math.max(0, math.floor(tonumber(activeFlashpoint.remainingSec) or 0))
				rec.flashpointLabel.Text = string.format("◆ %s\n%dm %02ds", activeFlashpoint.name, math.floor(rem / 60), rem % 60)
			else
				rec.flashpointPin.Visible = false
			end

			-- Opt-in Live Allied / Secret Order Crew Ship Markers
			local seenAllies: { [string]: boolean } = {}
			if showAllyShips then
				for _, ship in ipairs(allyShips) do
					seenAllies[ship.id] = true
					local dot = rec.allyDots[ship.id]
					if not dot or not dot.Parent then
						dot = Instance.new("Frame")
						dot.Name = "AllyShip_" .. ship.id
						dot.AnchorPoint = Vector2.new(0.5, 0.5)
						dot.Size = UDim2.fromOffset(12, 12)
						dot.Rotation = 45
						dot.BackgroundColor3 = COL_TEAL
						dot.BorderSizePixel = 0
						dot.ZIndex = 5
						dot.Parent = rec.seaBox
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

					if isRec then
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
							tag = " [BOSS ALIVE]"
						elseif isCleared then
							tag = " ✓"
						elseif isRec then
							tag = " ★"
						elseif phInfo and phInfo.active then
							tag = " [LIVE]"
						end
						lbl.Text = string.format("%s %s%s\nLv %d–%d", getSilhouetteGlyph(entry.silhouette), entry.name, tag, entry.minLevel, entry.maxLevel)
					end
				end
			end
		end
	end
end)
