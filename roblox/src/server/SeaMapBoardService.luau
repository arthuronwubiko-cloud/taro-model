--!strict
-- Physical Dockside Sea Map Board Pavilion & Live Map State Service.
-- Builds <1,400-tri teak/brass/copper pavilions with 16x10 SurfaceGui nautical charts
-- on #1 North Docks, #0 Tarot Sanctuary, Sea2_01 Grand Port Pier, and Sea3_01 Star Harbor Pier.
-- Handles SeaMapBoardAction (visual waypoint pin validation only — ZERO client-trust teleports)
-- and broadcasts boss/event status snapshots via SeaMapBoardSync.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer: any = nil
do
	local ok, loaded = pcall(function() return require(Shared:WaitForChild("RemoteSanitizer")) end)
	if ok then RemoteSanitizer = loaded end
end
local FrozenMeshArchetypeCache: any = nil
do
	local ok, loaded = pcall(function() return require(Shared:WaitForChild("FrozenMeshArchetypeCache")) end)
	if ok then FrozenMeshArchetypeCache = loaded end
end

export type BoardDefinition = {
	boardId: string,
	seaId: number,
	islandId: string,
	label: string,
	pierNote: string,
	spawnOffsetFromDock: Vector3,
	yawOffsetDeg: number,
}

local SeaMapBoardService = {}

SeaMapBoardService.BOARD_DEFINITIONS = {
	{
		boardId = "board_north_docks",
		seaId = 1,
		islandId = "north_docks",
		label = "North Docks Sea Chart",
		pierNote = "Between Captain Cole & Boat Dealer (~22 studs from spawn)",
		spawnOffsetFromDock = Vector3.new(0, 0, -22),
		yawOffsetDeg = 0,
	},
	{
		boardId = "board_tarot_sanctuary",
		seaId = 1,
		islandId = "tarot_sanctuary",
		label = "Tarot Sanctuary Sea Chart",
		pierNote = "Central Hub Promenade Mirror",
		spawnOffsetFromDock = Vector3.new(18, 0, -20),
		yawOffsetDeg = 180,
	},
	{
		boardId = "board_grand_port",
		seaId = 2,
		islandId = "Sea2_01",
		label = "Grand Port Sea Chart",
		pierNote = "Grand Port Pier (King Victor)",
		spawnOffsetFromDock = Vector3.new(0, 0, -22),
		yawOffsetDeg = 0,
	},
	{
		boardId = "board_star_harbor",
		seaId = 3,
		islandId = "Sea3_01",
		label = "Star Harbor Sea Chart",
		pierNote = "Star Harbor Pier (General Colin)",
		spawnOffsetFromDock = Vector3.new(0, 0, -22),
		yawOffsetDeg = 0,
	},
} :: { BoardDefinition }

-- Additional Sea 2 / Sea 3 Hub Mirror Pavilions so all 3 Seas feature 2 dockside Sea Map Pavilions (6 total)
SeaMapBoardService.HUB_MIRROR_DEFINITIONS = {
	{
		boardId = "board_sea2_hub",
		seaId = 2,
		islandId = "Sea2_00",
		label = "Second Sea Sanctum Chart",
		pierNote = "Sea 2 Hub Dockside Mirror",
		spawnOffsetFromDock = Vector3.new(18, 0, -20),
		yawOffsetDeg = 180,
	},
	{
		boardId = "board_sea3_hub",
		seaId = 3,
		islandId = "Sea3_00",
		label = "Third Sea Sanctum Chart",
		pierNote = "Sea 3 Hub Dockside Mirror",
		spawnOffsetFromDock = Vector3.new(18, 0, -20),
		yawOffsetDeg = 180,
	},
} :: { BoardDefinition }

SeaMapBoardService.ALL_PAVILION_DEFINITIONS = {} :: { BoardDefinition }
for _, d in ipairs(SeaMapBoardService.BOARD_DEFINITIONS) do
	table.insert(SeaMapBoardService.ALL_PAVILION_DEFINITIONS, d)
end
for _, d in ipairs(SeaMapBoardService.HUB_MIRROR_DEFINITIONS) do
	table.insert(SeaMapBoardService.ALL_PAVILION_DEFINITIONS, d)
end

export type AllyShipMarker = {
	id: string,
	label: string,
	x: number,
	z: number,
	headingDeg: number?,
	orderName: string?,
}

export type FlashpointMarker = {
	id: string,
	name: string,
	kind: string,
	x: number,
	z: number,
	remainingSec: number,
	islandId: string?,
}

local initialized = false
local bossAliveByIsland: { [string]: boolean } = {}
local phenomenaStateByIsland: { [string]: { active: boolean, remainingSec: number } } = {}
local playerPinnedWaypoint: { [number]: string? } = {}
local playerShowAllyShips: { [number]: boolean } = {}
local allyShipsList: { AllyShipMarker } = {}
local activeFlashpoint: FlashpointMarker? = nil

local function isFiniteNumber(v: any): boolean return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

local function getActiveSeaId(): number
	local ok, attr = pcall(function() return Workspace:GetAttribute("TargetSeaId") end)
	if ok and isFiniteNumber(attr) and (attr :: number) >= 1 then return math.floor(attr :: number) end
	return 1
end

local function makeBoardPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetName: string?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local safeCol = PbrPalette.clampAlbedo(color, material == Enum.Material.Metal)
	if presetName then
		PbrPalette.applySurface(p, presetName, safeCol)
	else
		p.Material = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
		p.Color = safeCol
	end
	p.Parent = parent
	return p
end

local function makeBoardWedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetName: string?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	local safeCol = PbrPalette.clampAlbedo(color, material == Enum.Material.Metal)
	if presetName then
		PbrPalette.applySurface(w, presetName, safeCol)
	else
		w.Material = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
		w.Color = safeCol
	end
	w.Parent = parent
	return w
end

-- Attempts FrozenMeshArchetypeCache clone first; falls back to pcall-guarded EditableMesh crest (< 64 tris) + immediate Destroy()
local function tryCreateCompassCrestMesh(parent: Instance, cf: CFrame, brassColor: Color3): Instance?
	if FrozenMeshArchetypeCache and type(FrozenMeshArchetypeCache.spawn) == "function" then
		local okCache, cached = pcall(function() return FrozenMeshArchetypeCache.spawn("SeaMapPavilionCrest_B1", parent, cf, PbrPalette.clampAlbedo(brassColor, true), Enum.Material.Metal) end)
		if okCache and cached and cached:IsA("BasePart") then
			cached.Name = "CompassRoseEditableCrest"
			cached.CanCollide = false
			cached.CastShadow = false
			return cached
		end
	end
	local ok, meshPart = pcall(function()
		local em = (AssetService :: any):CreateEditableMesh()
		if not em then return nil end
		local vTop = em:AddVertex(Vector3.new(0, 1.35, 0))
		local vBot = em:AddVertex(Vector3.new(0, -1.35, 0))
		local vN = em:AddVertex(Vector3.new(0, 0, -0.55))
		local vS = em:AddVertex(Vector3.new(0, 0, 0.55))
		local vE = em:AddVertex(Vector3.new(0.55, 0, 0))
		local vW = em:AddVertex(Vector3.new(-0.55, 0, 0))
		em:AddTriangle(vTop, vN, vE)
		em:AddTriangle(vTop, vE, vS)
		em:AddTriangle(vTop, vS, vW)
		em:AddTriangle(vTop, vW, vN)
		em:AddTriangle(vBot, vE, vN)
		em:AddTriangle(vBot, vS, vE)
		em:AddTriangle(vBot, vW, vS)
		em:AddTriangle(vBot, vN, vW)
		local contentObj: any = nil
		local freezeOk, frozen = pcall(function()
			local assetAny: any = AssetService
			local freezeFn: any = assetAny.CreateDataModelContentAsync
			return if type(freezeFn) == "function" then (freezeFn :: (...any) -> any)(assetAny, em) else nil
		end)
		if freezeOk and frozen ~= nil then
			contentObj = frozen
		else
			contentObj = Content.fromObject(em)
		end
		local mp = (AssetService :: any):CreateMeshPartAsync(contentObj)
		pcall(function() em:Destroy() end)
		if mp and mp:IsA("BasePart") then
			mp.Name = "CompassRoseEditableCrest"
			mp.Size = Vector3.new(1.2, 2.2, 1.2)
			mp.CFrame = cf
			mp.Anchored = true
			mp.CanCollide = false
			mp.CastShadow = false
			mp.Material = Enum.Material.Metal
			mp.Color = PbrPalette.clampAlbedo(brassColor, true)
			mp.Parent = parent
			return mp
		end
		return nil
	end)
	if ok then return meshPart end
	return nil
end

local function buildLantern(parent: Instance, name: string, cf: CFrame, brassCol: Color3, amberCol: Color3)
	local body = makeBoardPart(parent, name .. "_Cap", Vector3.new(1.2, 0.45, 1.2), cf * CFrame.new(0, 0.9, 0), brassCol, Enum.Material.Metal, "TarosBrushedBrass")
	body.CanCollide = false
	body.CastShadow = false

	local glass = makeBoardPart(parent, name .. "_Glass", Vector3.new(0.85, 1.1, 0.85), cf, amberCol, Enum.Material.SmoothPlastic, "TarosWarmPlaster")
	glass.CanCollide = false
	glass.CastShadow = false
	glass.Reflectance = 0.08
	pcall(function()
		local glassAny: any = glass
		glassAny.EmissiveMaskContent = Content.none
	end)

	local base = makeBoardPart(parent, name .. "_Base", Vector3.new(1.1, 0.35, 1.1), cf * CFrame.new(0, -0.72, 0), brassCol, Enum.Material.Metal, "TarosBrushedBrass")
	base.CanCollide = false
	base.CastShadow = false

	local light = Instance.new("PointLight")
	light.Color = PbrPalette.clampAlbedo(amberCol, false)
	light.Range = 20
	light.Brightness = 0.95
	light.Shadows = false
	light.Parent = glass
end

local function buildSurfaceChartGui(displayFace: BasePart, def: BoardDefinition): SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SeaMapBoardSurface"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 48
	sg.MaxDistance = 160
	sg.LightInfluence = 0.30
	sg.Brightness = 1.0
	sg.AlwaysOnTop = false
	sg.ClipsDescendants = true
	sg.Adornee = displayFace
	sg.Parent = displayFace

	-- Lightweight server-side parchment base so passers-by see clean framing before client hydration
	local bg = Instance.new("Frame")
	bg.Name = "ParchmentCanvas"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(204, 188, 152)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local border = Instance.new("UIStroke")
	border.Color = Color3.fromRGB(98, 72, 36)
	border.Thickness = 6
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = bg

	local header = Instance.new("TextLabel")
	header.Name = "BoardHeader"
	header.Size = UDim2.new(1, -24, 0, 44)
	header.Position = UDim2.fromOffset(12, 8)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.TextScaled = true
	header.TextColor3 = Color3.fromRGB(48, 34, 22)
	header.TextStrokeTransparency = 1
	header.Text = string.upper(def.label)
	header.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Name = "BoardSub"
	sub.Size = UDim2.new(1, -24, 0, 24)
	sub.Position = UDim2.new(0, 12, 1, -30)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(72, 52, 32)
	sub.TextStrokeTransparency = 1
	sub.Text = "PRESS [E / Y] TO INSPECT & PIN SAILING BEACON"
	sub:SetAttribute("LodRole", "secondary")
	sub.Parent = bg

	sg:SetAttribute("BoardId", def.boardId)
	sg:SetAttribute("SeaId", def.seaId)
	sg:SetAttribute("IslandId", def.islandId)
	sg:SetAttribute("LODNearDistance", 42)
	sg:SetAttribute("LODCompactDeclutter", true)
	sg:SetAttribute("SurfaceWidthStuds", 16)
	sg:SetAttribute("SurfaceHeightStuds", 10)
	return sg
end

local function buildPavilionModel(def: BoardDefinition, pivotCF: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "SeaMapBoard_" .. def.boardId
	model:SetAttribute("BoardId", def.boardId)
	model:SetAttribute("SeaId", def.seaId)
	model:SetAttribute("IslandId", def.islandId)

	local teak = Color3.fromRGB(92, 60, 38)
	local brass = Color3.fromRGB(178, 142, 62)
	local copper = Color3.fromRGB(112, 146, 128)
	local amber = Color3.fromRGB(214, 168, 86)
	local slate = Color3.fromRGB(68, 72, 78)

	-- Stepped plinth base (sits flush at Y = 0 relative to pivotCF)
	local plinth = makeBoardPart(model, "PavilionPlinth", Vector3.new(20.5, 1.2, 5.4), pivotCF * CFrame.new(0, 0.6, 0), slate, Enum.Material.Cobblestone, "TarosCarvedStone")
	model.PrimaryPart = plinth

	-- Twin teak corner posts with riveted brass collars
	for _, side in ipairs({ -1, 1 }) do
		makeBoardPart(model, "TeakPost_" .. (if side < 0 then "L" else "R"), Vector3.new(1.25, 14.5, 1.25), pivotCF * CFrame.new(side * 9.0, 8.2, 0), teak, Enum.Material.WoodPlanks, "TarosAgedTimber")
		makeBoardPart(model, "BrassCollarLow_" .. (if side < 0 then "L" else "R"), Vector3.new(1.5, 0.65, 1.5), pivotCF * CFrame.new(side * 9.0, 2.2, 0), brass, Enum.Material.Metal, "TarosBrushedBrass")
		makeBoardPart(model, "BrassCollarHigh_" .. (if side < 0 then "L" else "R"), Vector3.new(1.5, 0.65, 1.5), pivotCF * CFrame.new(side * 9.0, 14.2, 0), brass, Enum.Material.Metal, "TarosBrushedBrass")
		-- Twin warm-amber matte lanterns hanging off outer brackets
		local bracket = makeBoardPart(model, "LanternBracket_" .. (if side < 0 then "L" else "R"), Vector3.new(1.8, 0.35, 0.35), pivotCF * CFrame.new(side * 10.2, 12.6, -1.0), brass, Enum.Material.Metal, "TarosBrushedBrass")
		bracket.CanCollide = false
		buildLantern(model, "Lantern_" .. (if side < 0 then "L" else "R"), pivotCF * CFrame.new(side * 10.9, 11.4, -1.0), brass, amber)
	end

	-- Main 16 x 10 stud display board housing + front face
	makeBoardPart(model, "BoardBacking", Vector3.new(16.8, 10.8, 0.85), pivotCF * CFrame.new(0, 7.6, 0.25), teak, Enum.Material.WoodPlanks, "TarosAgedTimber")
	makeBoardPart(model, "FrameTop", Vector3.new(17.6, 0.65, 1.25), pivotCF * CFrame.new(0, 13.0, 0), brass, Enum.Material.Metal, "TarosBrushedBrass")
	makeBoardPart(model, "FrameBottom", Vector3.new(17.6, 0.65, 1.25), pivotCF * CFrame.new(0, 2.2, 0), brass, Enum.Material.Metal, "TarosBrushedBrass")

	local displayFace = makeBoardPart(model, "ChartDisplayFace", Vector3.new(16.0, 10.0, 0.2), pivotCF * CFrame.new(0, 7.6, -0.25), Color3.fromRGB(204, 188, 152), Enum.Material.SmoothPlastic, "TarosWarmPlaster")
	displayFace.CastShadow = false
	buildSurfaceChartGui(displayFace, def)

	-- Copper overhang roof (pitched wedges + ridge beam)
	for _, side in ipairs({ -1, 1 }) do
		makeBoardWedge(
			model,
			"CopperRoof_" .. (if side < 0 then "F" else "B"),
			Vector3.new(22.4, 2.4, 4.0),
			pivotCF * CFrame.new(0, 16.0, side * 2.0) * CFrame.Angles(0, if side < 0 then 0 else math.pi, 0),
			copper,
			Enum.Material.Metal,
			"TarosForgedSteel"
		)
	end
	makeBoardPart(model, "RoofRidge", Vector3.new(22.8, 0.55, 0.75), pivotCF * CFrame.new(0, 17.3, 0), brass, Enum.Material.Metal, "TarosBrushedBrass")

	-- Slowly rotating brass compass rose atop the ridge (rotated client-side via CollectionService tag)
	local compassCF = pivotCF * CFrame.new(0, 18.8, 0)
	local editableCrest = tryCreateCompassCrestMesh(model, compassCF, brass)
	if not editableCrest then
		local roseHub = makeBoardPart(model, "CompassRoseHub", Vector3.new(0.45, 2.6, 2.6), compassCF * CFrame.Angles(0, 0, math.rad(90)), brass, Enum.Material.Metal, "TarosBrushedBrass")
		roseHub.Shape = Enum.PartType.Cylinder
		roseHub.CanCollide = false
		roseHub.CastShadow = false
		CollectionService:AddTag(roseHub, "SeaMapCompassRose")
	else
		CollectionService:AddTag(editableCrest, "SeaMapCompassRose")
	end

	-- Camera focus anchor part (client reads this for smooth inspect camera framing)
	local camAnchor = makeBoardPart(model, "InspectCameraAnchor", Vector3.new(0.5, 0.5, 0.5), pivotCF * CFrame.new(0, 7.8, -14.5), slate, Enum.Material.SmoothPlastic)
	camAnchor.Transparency = 1
	camAnchor.CanCollide = false
	camAnchor.CanQuery = false
	camAnchor.CastShadow = false

	-- Interaction prompt (GamepadKeyCode = ButtonY; KeyboardKeyCode = E)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "InspectSeaMapPrompt"
	prompt.ActionText = "Inspect Sea Map"
	prompt.ObjectText = def.label
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 20
	prompt.RequiresLineOfSight = false
	prompt.Parent = displayFace
	prompt:SetAttribute("BoardId", def.boardId)
	prompt:SetAttribute("SeaId", def.seaId)
	prompt:SetAttribute("IslandId", def.islandId)

	CollectionService:AddTag(model, "SeaMapBoardPavilion")
	return model
end

function SeaMapBoardService.buildStarterBoards(worldModel: Model, seaId: number?): { Model }
	local activeSea = if isFiniteNumber(seaId) and (seaId :: number) >= 1 then math.floor(seaId :: number) else 1
	local built: { Model } = {}

	local container = worldModel:FindFirstChild("SeaMapBoards") :: Folder?
	if container then container:Destroy() end
	container = Instance.new("Folder")
	container.Name = "SeaMapBoards"
	container.Parent = worldModel

	for _, def in ipairs(SeaMapBoardService.BOARD_DEFINITIONS) do
		if def.seaId == activeSea then
			local entry = IslandCoordinateAtlas.getById(def.islandId)
			if entry then
				local dockCF = IslandCoordinateAtlas.getDockCFrame(entry)
				local forward = dockCF.LookVector
				local right = dockCF.RightVector
				local groundY = 2.5

				local worldPos: Vector3
				if def.islandId == "north_docks" then
					-- ~22 studs from spawn between Captain Cole and the Boat Dealer pier entrance
					worldPos = Vector3.new(entry.center.X + forward.X * (entry.radius * 0.62) + right.X * 14, groundY, entry.center.Z + forward.Z * (entry.radius * 0.62) + right.Z * 14)
				elseif def.islandId == "tarot_sanctuary" then
					worldPos = Vector3.new(entry.center.X + def.spawnOffsetFromDock.X, groundY, entry.center.Z + def.spawnOffsetFromDock.Z)
				else
					worldPos = Vector3.new(entry.center.X + forward.X * (entry.radius * 0.60), groundY, entry.center.Z + forward.Z * (entry.radius * 0.60))
				end

				local lookTarget = worldPos + forward * 12
				local pivotCF = CFrame.lookAt(worldPos, lookTarget) * CFrame.Angles(0, math.rad(def.yawOffsetDeg), 0)
				local pavilion = buildPavilionModel(def, pivotCF)
				pavilion.Parent = container
				table.insert(built, pavilion)
			end
		end
	end

	return built
end

-- Builds ALL dockside Sea Map Pavilions for the active Sea (2 per Sea across 3 Seas = 6 total)
function SeaMapBoardService.buildAllSeaPavilions(worldModel: Model, seaId: number?): { Model }
	local activeSea = if isFiniteNumber(seaId) and (seaId :: number) >= 1 then math.floor(seaId :: number) else 1
	local built = SeaMapBoardService.buildStarterBoards(worldModel, activeSea)
	local container = worldModel:FindFirstChild("SeaMapBoards") :: Folder?
	if not container then
		container = Instance.new("Folder")
		container.Name = "SeaMapBoards"
		container.Parent = worldModel
	end
	for _, def in ipairs(SeaMapBoardService.HUB_MIRROR_DEFINITIONS) do
		if def.seaId == activeSea then
			local entry = IslandCoordinateAtlas.getById(def.islandId)
			if entry then
				local dockCF = IslandCoordinateAtlas.getDockCFrame(entry)
				local forward = dockCF.LookVector
				local worldPos = Vector3.new(entry.center.X + def.spawnOffsetFromDock.X, 2.5, entry.center.Z + def.spawnOffsetFromDock.Z)
				local pivotCF = CFrame.lookAt(worldPos, worldPos + forward * 12) * CFrame.Angles(0, math.rad(def.yawOffsetDeg), 0)
				local pavilion = buildPavilionModel(def, pivotCF)
				pavilion.Parent = container
				table.insert(built, pavilion)
			end
		end
	end
	return built
end

local function buildSnapshot(targetPlayer: Player?): { [string]: any }
	local pinned = if targetPlayer then playerPinnedWaypoint[targetPlayer.UserId] else nil
	local showAllies = if targetPlayer then (playerShowAllyShips[targetPlayer.UserId] == true) else false
	return {
		type = "Snapshot",
		bossAlive = bossAliveByIsland,
		phenomena = phenomenaStateByIsland,
		pinnedIslandId = pinned,
		showAllyShips = showAllies,
		allyShips = if showAllies then allyShipsList else {},
		flashpoint = activeFlashpoint,
		serverTime = os.time(),
	}
end

function SeaMapBoardService.broadcastSnapshot(targetPlayer: Player?)
	local ev: RemoteEvent? = nil
	pcall(function() ev = Remotes.getEvent("SeaMapBoardSync") end)
	if not ev then return end
	local remoteEv = ev :: RemoteEvent
	if targetPlayer then
		remoteEv:FireClient(targetPlayer, buildSnapshot(targetPlayer))
	else
		for _, p in ipairs(Players:GetPlayers()) do
			remoteEv:FireClient(p, buildSnapshot(p))
		end
	end
end

function SeaMapBoardService.setBossAlive(islandId: string, alive: boolean)
	if typeof(islandId) ~= "string" or islandId == "" then return end
	bossAliveByIsland[islandId] = (alive == true)
	SeaMapBoardService.broadcastSnapshot(nil)
end

function SeaMapBoardService.setPhenomenonState(islandId: string, active: boolean, remainingSec: number)
	if typeof(islandId) ~= "string" or islandId == "" then return end
	local safeRem = if isFiniteNumber(remainingSec) then math.max(0, math.floor(remainingSec)) else 0
	phenomenaStateByIsland[islandId] = {
		active = (active == true),
		remainingSec = safeRem,
	}
	SeaMapBoardService.broadcastSnapshot(nil)
end

-- Opt-in Live Allied / Secret Order Crew Ship Markers (broadcasts only to opted-in players)
function SeaMapBoardService.setAllyShips(shipsList: { AllyShipMarker })
	local clean: { AllyShipMarker } = {}
	if typeof(shipsList) == "table" then
		for i = 1, math.min(24, #shipsList) do
			local item = shipsList[i]
			if typeof(item) == "table" and typeof(item.id) == "string" and isFiniteNumber(item.x) and isFiniteNumber(item.z) then
				table.insert(clean, {
					id = string.sub(item.id, 1, 48),
					label = string.sub(tostring(item.label or "Allied Vessel"), 1, 32),
					x = math.clamp(item.x, -60000, 60000),
					z = math.clamp(item.z, -60000, 60000),
					headingDeg = if isFiniteNumber(item.headingDeg) then ((item.headingDeg :: number) % 360) else 0,
					orderName = if typeof(item.orderName) == "string" then string.sub(item.orderName, 1, 32) else nil,
				})
			end
		end
	end
	allyShipsList = clean
	local ev: RemoteEvent? = nil
	pcall(function() ev = Remotes.getEvent("SeaMapBoardSync") end)
	if not ev then return end
	local remoteEv = ev :: RemoteEvent
	for _, p in ipairs(Players:GetPlayers()) do
		if playerShowAllyShips[p.UserId] then remoteEv:FireClient(p, buildSnapshot(p)) end
	end
end

-- Live 25m Humanoid Server Flashpoint Marker (Grand-Admiral Convoy / Fortress Siege / Syndicate Ambush)
function SeaMapBoardService.setFlashpoint(flashpointData: FlashpointMarker?)
	if flashpointData == nil then
		activeFlashpoint = nil
	elseif
		typeof(flashpointData) == "table"
		and typeof(flashpointData.name) == "string"
		and isFiniteNumber(flashpointData.x)
		and isFiniteNumber(flashpointData.z)
		and (flashpointData.remainingSec == nil or isFiniteNumber(flashpointData.remainingSec))
	then
		local remSec = if isFiniteNumber(flashpointData.remainingSec) then math.max(0, math.floor(flashpointData.remainingSec)) else 0
		activeFlashpoint = {
			id = string.sub(tostring(flashpointData.id or "flashpoint"), 1, 48),
			name = string.sub(flashpointData.name, 1, 48),
			kind = string.sub(tostring(flashpointData.kind or "Flashpoint"), 1, 32),
			x = math.clamp(flashpointData.x, -60000, 60000),
			z = math.clamp(flashpointData.z, -60000, 60000),
			remainingSec = remSec,
			islandId = if typeof(flashpointData.islandId) == "string" then string.sub(flashpointData.islandId, 1, 48) else nil,
		}
	else
		return
	end
	SeaMapBoardService.broadcastSnapshot(nil)
end

function SeaMapBoardService.init(remotesModule: any?)
	if initialized then return end
	initialized = true

	local rem = remotesModule or Remotes
	local getEventFn: any = rem.getEvent
	local actionEvent = getEventFn("SeaMapBoardAction") :: RemoteEvent
	actionEvent.OnServerEvent:Connect(function(player: Player, payload: any)
		local san: any = RemoteSanitizer
		if san then
			if not san.checkRateLimit("SeaMapBoardAction", player.UserId, 8, 1.0) then return end
			if not san.assertSafeTable(payload, 3, 12) then return end
		elseif typeof(payload) ~= "table" then
			return
		end

		local action: string? = if san then san.cleanString(payload.action, 32) elseif typeof(payload.action) == "string" then payload.action else nil
		if not action then return end

		if action == "RequestSync" then
			SeaMapBoardService.broadcastSnapshot(player)
			return
		elseif action == "ClearWaypoint" then
			playerPinnedWaypoint[player.UserId] = nil
			SeaMapBoardService.broadcastSnapshot(player)
			return
		elseif action == "SetShowAllyShips" then
			playerShowAllyShips[player.UserId] = (payload.enabled == true)
			SeaMapBoardService.broadcastSnapshot(player)
			return
		elseif action == "PinWaypoint" then
			-- Visual waypoint ONLY: strictly validate island exists in active TargetSeaId; NEVER teleport player
			local islandId: string? = if san then san.cleanString(payload.islandId, 64) elseif typeof(payload.islandId) == "string" then payload.islandId else nil
			if not islandId then return end
			local entry = IslandCoordinateAtlas.getById(islandId)
			if not entry then return end
			local entrySea = (entry :: any).seaId or (entry :: any).sea or 1
			if entrySea ~= getActiveSeaId() then return end
			playerPinnedWaypoint[player.UserId] = entry.id
			SeaMapBoardService.broadcastSnapshot(player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		playerPinnedWaypoint[player.UserId] = nil
		playerShowAllyShips[player.UserId] = nil
	end)
end

return SeaMapBoardService
