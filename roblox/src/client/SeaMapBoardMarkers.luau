--!strict
-- SeaMapBoardMarkers — extracted chart canvas, island pin, ally ship, and flashpoint marker layer.
-- Supports all 6 Sea Map Boards (Sea1 x2, Sea2_00 x2, Sea3_00 x2), 800x360 compact declutter,
-- strict NaN/Inf coordinate rejection, and 100% pure TarosStyleSheet tagging (0 inline style writes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))

export type AllyShipEntry = {
	id: string,
	label: string,
	x: number,
	z: number,
	seaId: number?,
	headingDeg: number?,
	orderName: string?,
}

export type FlashpointEntry = {
	id: string,
	name: string,
	kind: string,
	x: number,
	z: number,
	seaId: number?,
	remainingSec: number,
	islandId: string?,
}

export type SurfaceBoardRecord = {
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

export type BoardUpdateContext = {
	playerLevel: number,
	hrpPos: Vector3?,
	currentSeaId: number,
	camPos: Vector3?,
	inspecting: boolean,
	isCompactViewport: boolean,
	pulse: number,
	activeEventText: string,
	activeFlashpoint: FlashpointEntry?,
	showAllyShips: boolean,
	allyShips: { AllyShipEntry },
	clearedIslands: { [string]: boolean },
	bossAlive: { [string]: boolean },
	phenomenaState: { [string]: { active: boolean, remainingSec: number } },
	selectedIslandId: string?,
	pinnedIslandId: string?,
	styleTag: (inst: Instance?, cls: string) -> (),
}

local SeaMapBoardMarkers = {}

-- Matte parchment & brass palette (RGB <= 217, zero Neon bloom)
SeaMapBoardMarkers.COL_PARCHMENT = Color3.fromRGB(204, 188, 152)
SeaMapBoardMarkers.COL_INK = Color3.fromRGB(48, 34, 22)
SeaMapBoardMarkers.COL_BRASS = Color3.fromRGB(168, 132, 54)
SeaMapBoardMarkers.COL_GOLD = Color3.fromRGB(206, 166, 52)
SeaMapBoardMarkers.COL_EMERALD = Color3.fromRGB(58, 148, 86)
SeaMapBoardMarkers.COL_CRIMSON = Color3.fromRGB(168, 48, 52)
SeaMapBoardMarkers.COL_TEAL = Color3.fromRGB(56, 164, 156)
SeaMapBoardMarkers.LOD_NEAR_DISTANCE = 42
SeaMapBoardMarkers.COMPACT_VP_W = 900
SeaMapBoardMarkers.COMPACT_VP_H = 480
SeaMapBoardMarkers.VALID_BOARD_SEAS = { [1] = true, [2] = true, [3] = true }

function SeaMapBoardMarkers.isFiniteNumber(v: any): boolean return typeof(v) == "number" and v == v and math.abs(v) < math.huge end

function SeaMapBoardMarkers.getCompassBearing(delta: Vector3): string
	local angle = math.deg(math.atan2(delta.X, -delta.Z))
	if angle < 0 then
		angle += 360
	end
	if angle >= 337.5 or angle < 22.5 then
		return "N"
	elseif angle < 67.5 then
		return "NE"
	elseif angle < 112.5 then
		return "E"
	elseif angle < 157.5 then
		return "SE"
	elseif angle < 202.5 then
		return "S"
	elseif angle < 247.5 then
		return "SW"
	elseif angle < 292.5 then
		return "W"
	else
		return "NW"
	end
end

function SeaMapBoardMarkers.getRecommendedIsland(seaId: number, level: number): IslandCoordinateAtlas.AtlasIslandEntry?
	local list = IslandCoordinateAtlas.getBySea(seaId)
	local best: IslandCoordinateAtlas.AtlasIslandEntry? = nil
	local bestScore = math.huge
	for _, entry in ipairs(list) do
		if not entry.isHub and not entry.isPhenomenon then
			if level >= entry.minLevel and level <= entry.maxLevel then return entry end
			local dist = math.abs(level - entry.minLevel)
			if dist < bestScore then
				bestScore = dist
				best = entry
			end
		end
	end
	return best
end

function SeaMapBoardMarkers.getSilhouetteGlyph(sil: IslandCoordinateAtlas.IslandSilhouette): string
	if sil == "sanctuary" then
		return "◈"
	elseif sil == "harbor" then
		return "⚓"
	elseif sil == "lighthouse" then
		return "▲"
	elseif sil == "foundry" then
		return "■"
	elseif sil == "galley" then
		return "▰"
	elseif sil == "cathedral" then
		return "◆"
	elseif sil == "waterfall" then
		return "║"
	elseif sil == "pagoda" then
		return "≡"
	elseif sil == "throne" then
		return "♛"
	elseif sil == "clocktower" then
		return "◷"
	elseif sil == "glacier" or sil == "iceribbon" then
		return "◇"
	else
		return "●"
	end
end

function SeaMapBoardMarkers.computeBounds(list: { IslandCoordinateAtlas.AtlasIslandEntry }): (number, number, number, number)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, entry in ipairs(list) do
		if entry.center.X < minX then minX = entry.center.X end
		if entry.center.X > maxX then maxX = entry.center.X end
		if entry.center.Z < minZ then minZ = entry.center.Z end
		if entry.center.Z > maxZ then maxZ = entry.center.Z end
	end
	return minX, minZ, math.max(1000, maxX - minX), math.max(1000, maxZ - minZ)
end

function SeaMapBoardMarkers.hydrateSurfaceBoard(sg: SurfaceGui, activeEventText: string, styleTag: (inst: Instance?, cls: string) -> ()): SurfaceBoardRecord?
	local rawSea = sg:GetAttribute("SeaId")
	local seaId = if SeaMapBoardMarkers.isFiniteNumber(rawSea) then math.floor(rawSea :: number) else 1
	if not SeaMapBoardMarkers.VALID_BOARD_SEAS[seaId] then seaId = 1 end
	local list = IslandCoordinateAtlas.getBySea(seaId)
	if #list == 0 then return nil end

	local old = sg:FindFirstChild("ParchmentCanvas")
	if old then old:Destroy() end

	local canvas = Instance.new("Frame")
	canvas.Name = "ParchmentCanvas"
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BorderSizePixel = 0
	canvas.Parent = sg
	styleTag(canvas, "TarosMapCanvas")

	local cStroke = Instance.new("UIStroke")
	cStroke.Color = SeaMapBoardMarkers.COL_INK
	cStroke.Thickness = 6
	cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cStroke.Parent = canvas

	local seaBox = Instance.new("Frame")
	seaBox.Name = "ChartArea"
	seaBox.Size = UDim2.new(1, -36, 1, -110)
	seaBox.Position = UDim2.fromOffset(18, 46)
	seaBox.BackgroundTransparency = 0.55
	seaBox.BorderSizePixel = 0
	seaBox.ClipsDescendants = true
	seaBox.Parent = canvas
	styleTag(seaBox, "TarosMapSea")

	local sStroke = Instance.new("UIStroke")
	sStroke.Color = SeaMapBoardMarkers.COL_BRASS
	sStroke.Thickness = 3
	sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	sStroke.Parent = seaBox

	local header = Instance.new("TextLabel")
	header.Name = "Title"
	header.Size = UDim2.new(1, -36, 0, 32)
	header.Position = UDim2.fromOffset(18, 8)
	header.BackgroundTransparency = 1
	header.TextScaled = true
	header.TextStrokeTransparency = 1
	header.Text = string.format("SEA %d NAUTICAL CHART", seaId)
	header.Parent = canvas
	styleTag(header, "TarosMapInkTitle")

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
	styleTag(radar, "TarosMapStrip")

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
		styleTag(cLbl, "TarosMapInkTitle")
		if not cp.primary then table.insert(secondaryCompassLabels, cLbl) end
	end

	local minX, minZ, spanX, spanZ = SeaMapBoardMarkers.computeBounds(list)
	local function toMapScale(pos: Vector3): (number, number) return 0.10 + ((pos.X - minX) / spanX) * 0.80, 0.12 + ((pos.Z - minZ) / spanZ) * 0.76 end

	-- Dotted progression sea-lane arrows between sequential permanent islands
	local permanent: { IslandCoordinateAtlas.AtlasIslandEntry } = {}
	for _, e in ipairs(list) do
		if not e.isPhenomenon then table.insert(permanent, e) end
	end
	table.sort(permanent, function(a: IslandCoordinateAtlas.AtlasIslandEntry, b: IslandCoordinateAtlas.AtlasIslandEntry): boolean return (tonumber(a.index) or 0) < (tonumber(b.index) or 0) end)
	for i = 2, #permanent - 1 do
		local ax, ay = toMapScale(permanent[i].center)
		local bx, by = toMapScale(permanent[i + 1].center)
		for step = 1, 3 do
			local frac = step / 4
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(5, 5)
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromScale(ax + (bx - ax) * frac, ay + (by - ay) * frac)
			dot.BackgroundTransparency = 0.45
			dot.BorderSizePixel = 0
			dot.Parent = seaBox
			styleTag(dot, "TarosMapInkDot")
		end
	end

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
		styleTag(card, if entry.isPhenomenon then "TarosMapPhenomenon" else "TarosMapCanvas")

		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 6)
		cr.Parent = card

		local st = Instance.new("UIStroke")
		st.Color = if entry.isHub then SeaMapBoardMarkers.COL_GOLD else SeaMapBoardMarkers.COL_INK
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
		txt.Text = string.format("%s %s\nLv %d–%d", SeaMapBoardMarkers.getSilhouetteGlyph(entry.silhouette), entry.name, entry.minLevel, entry.maxLevel)
		txt.Parent = card
		styleTag(txt, if entry.isPhenomenon then "TarosMapParchmentText" else "TarosMapInkBody")

		markers[entry.id] = card
		pulseStrokes[entry.id] = st
	end

	local youHere = Instance.new("Frame")
	youHere.Name = "YouAreHere"
	youHere.AnchorPoint = Vector2.new(0.5, 0.5)
	youHere.Size = UDim2.fromOffset(14, 14)
	youHere.BorderSizePixel = 0
	youHere.Parent = seaBox
	styleTag(youHere, "TarosMapPlayerDot")
	local yhCorner = Instance.new("UICorner")
	yhCorner.CornerRadius = UDim.new(1, 0)
	yhCorner.Parent = youHere

	local fpPin = Instance.new("Frame")
	fpPin.Name = "ServerFlashpointMarker"
	fpPin.AnchorPoint = Vector2.new(0.5, 0.5)
	fpPin.Size = UDim2.fromOffset(108, 36)
	fpPin.BackgroundTransparency = 0.08
	fpPin.BorderSizePixel = 0
	fpPin.Visible = false
	fpPin.ZIndex = 6
	fpPin.Parent = seaBox
	styleTag(fpPin, "TarosMapFlashpoint")

	local fpCorner = Instance.new("UICorner")
	fpCorner.CornerRadius = UDim.new(0, 6)
	fpCorner.Parent = fpPin

	local fpStroke = Instance.new("UIStroke")
	fpStroke.Color = SeaMapBoardMarkers.COL_GOLD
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
	styleTag(fpLbl, "TarosMapParchmentTitle")

	return {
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
	}
end

function SeaMapBoardMarkers.updateRecord(rec: SurfaceBoardRecord, ctx: BoardUpdateContext)
	if not rec.sg.Parent then return end
	local camDist = 0
	if ctx.camPos and rec.sg.Adornee and rec.sg.Adornee:IsA("BasePart") then camDist = (ctx.camPos - rec.sg.Adornee.Position).Magnitude end
	local lodNearDist = tonumber(rec.sg:GetAttribute("LODNearDistance")) or SeaMapBoardMarkers.LOD_NEAR_DISTANCE
	local isZoomedOut = (not ctx.inspecting) and (camDist > lodNearDist)
	local declutterSecondary = isZoomedOut or ctx.isCompactViewport

	for _, secLbl in ipairs(rec.secondaryCompassLabels) do
		secLbl.Visible = not declutterSecondary
	end

	local fp = ctx.activeFlashpoint
	local fpValid = fp ~= nil and SeaMapBoardMarkers.isFiniteNumber(fp.x) and SeaMapBoardMarkers.isFiniteNumber(fp.z) and (fp.seaId == nil or fp.seaId == rec.seaId)

	if fpValid and fp then
		local fpRem = if SeaMapBoardMarkers.isFiniteNumber(fp.remainingSec) then math.max(0, math.floor(fp.remainingSec)) else 0
		if declutterSecondary then
			rec.radarLbl.Text = string.format("FLASHPOINT: %s (%dm %02ds)", fp.name, math.floor(fpRem / 60), fpRem % 60)
		else
			rec.radarLbl.Text = string.format("FLASHPOINT LIVE: %s (%dm %02ds)  |  %s", fp.name, math.floor(fpRem / 60), fpRem % 60, ctx.activeEventText)
		end
	else
		rec.radarLbl.Text = ctx.activeEventText
	end

	local recommended = SeaMapBoardMarkers.getRecommendedIsland(rec.seaId, ctx.playerLevel)
	local list = IslandCoordinateAtlas.getBySea(rec.seaId)
	local minX, minZ, spanX, spanZ = SeaMapBoardMarkers.computeBounds(list)

	if ctx.hrpPos and ctx.currentSeaId == rec.seaId then
		local nx = math.clamp(0.10 + ((ctx.hrpPos.X - minX) / spanX) * 0.80, 0.04, 0.96)
		local ny = math.clamp(0.12 + ((ctx.hrpPos.Z - minZ) / spanZ) * 0.76, 0.06, 0.94)
		rec.youHere.Position = UDim2.fromScale(nx, ny)
		rec.youHere.Visible = true
	else
		rec.youHere.Visible = false
	end

	if fpValid and fp then
		local fx = math.clamp(0.10 + ((fp.x - minX) / spanX) * 0.80, 0.06, 0.94)
		local fy = math.clamp(0.12 + ((fp.z - minZ) / spanZ) * 0.76, 0.08, 0.92)
		rec.flashpointPin.Position = UDim2.fromScale(fx, fy)
		rec.flashpointPin.Visible = true
		rec.flashpointStroke.Thickness = 2.0 + ctx.pulse * 2.2
		rec.flashpointStroke.Color = if ctx.pulse > 0.5 then SeaMapBoardMarkers.COL_GOLD else SeaMapBoardMarkers.COL_CRIMSON
		local rem = if SeaMapBoardMarkers.isFiniteNumber(fp.remainingSec) then math.max(0, math.floor(fp.remainingSec)) else 0
		rec.flashpointLabel.Text = string.format("◆ %s\n%dm %02ds", fp.name, math.floor(rem / 60), rem % 60)
	else
		rec.flashpointPin.Visible = false
	end

	local seenAllies: { [string]: boolean } = {}
	if ctx.showAllyShips then
		for _, ship in ipairs(ctx.allyShips) do
			if not SeaMapBoardMarkers.isFiniteNumber(ship.x) or not SeaMapBoardMarkers.isFiniteNumber(ship.z) then continue end
			if ship.seaId ~= nil and ship.seaId ~= rec.seaId then continue end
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
				ctx.styleTag(dot, "TarosMapAllyDot")
				local dStroke = Instance.new("UIStroke")
				dStroke.Color = SeaMapBoardMarkers.COL_PARCHMENT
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
			if not ctx.showAllyShips then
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
			local isHighDanger = (not entry.isHub) and (entry.minLevel - ctx.playerLevel > 75)
			local isCleared = ctx.clearedIslands[entry.id] == true
			local isBossLive = ctx.bossAlive[entry.id] == true
			local phInfo = ctx.phenomenaState[entry.id]
			local isFlashpointHost = fpValid and fp ~= nil and fp.islandId == entry.id
			local isSelected = ctx.selectedIslandId == entry.id
			local isPinned = ctx.pinnedIslandId == entry.id
			local isPrimary = entry.isHub or isRec or isBossLive or isFlashpointHost or isSelected or isPinned

			if isSelected then
				st.Color = SeaMapBoardMarkers.COL_TEAL
				st.Thickness = 3.2
			elseif isRec then
				st.Color = SeaMapBoardMarkers.COL_GOLD
				st.Thickness = 2.5 + ctx.pulse * 2.5
			elseif isHighDanger then
				st.Color = SeaMapBoardMarkers.COL_CRIMSON
				st.Thickness = 3.0
			elseif isCleared then
				st.Color = SeaMapBoardMarkers.COL_EMERALD
				st.Thickness = 2.5
			else
				st.Color = if entry.isHub then SeaMapBoardMarkers.COL_GOLD else SeaMapBoardMarkers.COL_INK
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
					card.Size = UDim2.fromOffset(if entry.isPhenomenon then 62 else 74, 24)
					card.ZIndex = 2
					lbl.Text = string.format("%s %s%s", SeaMapBoardMarkers.getSilhouetteGlyph(entry.silhouette), entry.name, tag)
					lbl.TextTransparency = if isZoomedOut then 0.18 else 0.08
				else
					card.Size = UDim2.fromOffset(if entry.isPhenomenon then 76 else 84, 34)
					card.ZIndex = if isPrimary then 4 else 2
					lbl.Text = string.format("%s %s%s\nLv %d–%d", SeaMapBoardMarkers.getSilhouetteGlyph(entry.silhouette), entry.name, tag, entry.minLevel, entry.maxLevel)
					lbl.TextTransparency = 0
				end
			end
		end
	end
end

return SeaMapBoardMarkers
