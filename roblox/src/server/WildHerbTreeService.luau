--!strict
-- Wild Spirit Herb Tree Spawner:
--   * Spawns AT MOST 3 wild Spirit Herbs per 40-minute In-Game Day under random "HerbSpawnTree" trees (#1-#20)
--   * Strictly MAX 1 herb per tree (never 2 under the same tree!)
--   * Despawns unclaimed wild herbs after 20 real minutes (1,200s)
--   * Faceted/ribbed herb pod silhouette (clean botanical geometry, matte RGB <= 217)
--   * Automatic occupiedTrees cleanup on model Destroying, PlayerRemoving, and despawn

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local MAX_HERBS_PER_DAY = 3
local SPAWN_INTERVAL_SEC = 800   -- 3 spawns across each 2,400s (40-min) in-game day
local DESPAWN_AFTER_SEC = 1200   -- 20 real minutes

local WildHerbTreeService = {}

local occupiedTrees: { [number]: Model } = {}
local activeConnections: { [number]: RBXScriptConnection } = {}
local claimedByPlayer: { [number]: number } = {}
local spawnedCountThisDay = 0
local lastDayIndex = -1
local wildFolder: Folder? = nil
local playerRemovingConn: RBXScriptConnection? = nil

export type OnClaimCallback = (player: Player, herbDef: any) -> ()

local function releaseTreeSlot(treeIndex: number, expectedModel: Model?)
	if expectedModel ~= nil and occupiedTrees[treeIndex] ~= expectedModel then
		return
	end
	occupiedTrees[treeIndex] = nil
	local conn = activeConnections[treeIndex]
	if conn then
		activeConnections[treeIndex] = nil
		pcall(function()
			conn:Disconnect()
		end)
	end
end

local function buildFacetedHerbModel(herbDef: any, pos: Vector3, treeIndex: number, onClaim: OnClaimCallback): Model
	local model = Instance.new("Model")
	model.Name = "WildSpiritHerb_" .. tostring(herbDef.id)

	local mainCol = PbrPalette.clampAlbedo(herbDef.color, false)
	local accentCol = PbrPalette.clampAlbedo(herbDef.accentColor, false)

	-- Faceted/ribbed central botanical pod (matte SmoothPlastic, angular bracts)
	local pod = Instance.new("Part")
	pod.Name = "HerbPodCore"
	pod.Size = Vector3.new(1.5, 2.2, 1.5)
	pod.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(45), 0)
	PbrPalette.applySurface(pod, "TarosWarmPlaster", mainCol)
	pod.Anchored = true
	pod.CanCollide = false
	pod.CastShadow = false
	pod.Parent = model

	-- 4 vertical botanical ribs wrapping the faceted pod
	for i = 1, 4 do
		local ang = ((i - 1) / 4) * math.pi * 2
		local rib = Instance.new("WedgePart")
		rib.Name = "HerbRib_" .. tostring(i)
		rib.Size = Vector3.new(0.45, 1.9, 0.55)
		rib.CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 0.68, -0.05, math.sin(ang) * 0.68))
			* CFrame.Angles(0, -ang + math.pi * 0.5, 0)
		PbrPalette.applySurface(rib, "TarosBiomeLeaf", accentCol)
		rib.Anchored = true
		rib.CanCollide = false
		rib.CastShadow = false
		rib.Parent = model
	end

	-- 4 angled ribbed leaf bracts at the crown + straight tapered stem
	for i = 1, 4 do
		local ang = ((i - 1) / 4) * math.pi * 2 + math.rad(45)
		local leaf = Instance.new("WedgePart")
		leaf.Name = "HerbBract_" .. tostring(i)
		leaf.Size = Vector3.new(0.55, 0.35, 1.35)
		leaf.CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 0.72, 0.95, math.sin(ang) * 0.72))
			* CFrame.Angles(math.rad(-24), -ang + math.pi * 0.5, 0)
		PbrPalette.applySurface(leaf, "TarosBiomeLeaf", accentCol)
		leaf.Anchored = true
		leaf.CanCollide = false
		leaf.CastShadow = false
		leaf.Parent = model
	end

	local stem = Instance.new("Part")
	stem.Name = "HerbStem"
	stem.Size = Vector3.new(0.28, 0.95, 0.28)
	stem.CFrame = CFrame.new(pos + Vector3.new(0, 1.35, 0))
	PbrPalette.applySurface(stem, "TarosAgedTimber", Color3.fromRGB(92, 118, 68))
	stem.Anchored = true
	stem.CanCollide = false
	stem.CastShadow = false
	stem.Parent = model

	-- Gentle matte lantern glow (zero Neon blowout)
	local light = Instance.new("PointLight")
	light.Color = mainCol
	light.Range = 16
	light.Brightness = 1.15
	light.Shadows = false
	light.Parent = pod

	-- Subtle rising pollen motes
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "HerbPollen"
	motes.Color = ColorSequence.new(mainCol, accentCol)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.38),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Lifetime = NumberRange.new(0.8, 1.3)
	motes.Rate = 4
	motes.Speed = NumberRange.new(0.5, 1.2)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(28, 28)
	motes.LightEmission = 0.25
	motes.Brightness = 1.0
	motes.Parent = pod

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Claim Spirit Herb"
	prompt.ObjectText = string.format("[%s] %s", tostring(herbDef.rarity), tostring(herbDef.name))
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = pod

	model:SetAttribute("BasePos", pos)
	CollectionService:AddTag(model, "WildSpiritHerbPickup")

	local claimed = false
	prompt.Triggered:Connect(function(player: Player)
		if claimed then
			return
		end
		claimed = true
		claimedByPlayer[player.UserId] = (claimedByPlayer[player.UserId] or 0) + 1
		releaseTreeSlot(treeIndex, model)
		model:Destroy()
		onClaim(player, herbDef)
	end)

	-- Guarantee occupiedTrees entry is cleared whenever the model is destroyed externally
	activeConnections[treeIndex] = model.Destroying:Connect(function()
		releaseTreeSlot(treeIndex, model)
	end)

	model.PrimaryPart = pod
	if wildFolder and wildFolder.Parent then
		model.Parent = wildFolder
	else
		model.Parent = Workspace
	end
	return model
end

local function rollWildHerbWithFullMoon(): any
	local isFullMoon = Workspace:GetAttribute("IsFullMoon") == true
	if not isFullMoon then
		return SpiritHerbRegistry.rollGacha()
	end
	-- During Full Moon, boost Mythical/Legendary weight by ~2.5x via weighted reroll pool
	local best = SpiritHerbRegistry.rollGacha()
	for _ = 2, 3 do
		local candidate = SpiritHerbRegistry.rollGacha()
		local r = candidate.rarity
		if (r == "Mythical" or r == "Legendary") and math.random() < 0.85 then
			return candidate
		end
		if best.rarity == "Common" and r ~= "Common" then
			best = candidate
		end
	end
	return best
end

local function broadcastHerbToast(isFullMoon: boolean)
	local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
	if not remotes then
		return
	end
	local msg = if isFullMoon
		then "A moonlit Spirit Herb has sprouted somewhere in the First Sea!"
		else "A wild Spirit Herb has sprouted under a tree in the First Sea."
	local toast = remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
	if toast then
		toast:FireAllClients({
			text = msg,
			color = if isFullMoon then Color3.fromRGB(168, 204, 217) else Color3.fromRGB(142, 196, 148),
		})
	end
end

function WildHerbTreeService.spawnOne(onClaim: OnClaimCallback): boolean
	local wbAny: any = WorldBuilder
	local trees: { Vector3 } = wbAny.HERB_SPAWN_TREES or WorldBuilder.FRUIT_SPAWN_TREES
	if #trees == 0 then
		return false
	end

	-- Collect unoccupied tree indices (strictly max 1 herb per tree, purging stale refs)
	local freeIndices: { number } = {}
	for i = 1, #trees do
		local existing = occupiedTrees[i]
		if not existing or not existing.Parent then
			releaseTreeSlot(i, existing)
			table.insert(freeIndices, i)
		end
	end
	if #freeIndices == 0 then
		return false
	end

	local pickIdx = freeIndices[math.random(1, #freeIndices)]
	local herbDef = rollWildHerbWithFullMoon()
	local model = buildFacetedHerbModel(herbDef, trees[pickIdx], pickIdx, onClaim)
	occupiedTrees[pickIdx] = model
	broadcastHerbToast(Workspace:GetAttribute("IsFullMoon") == true)

	-- Despawn unclaimed wild herb after 20 minutes
	task.delay(DESPAWN_AFTER_SEC, function()
		if occupiedTrees[pickIdx] == model then
			releaseTreeSlot(pickIdx, model)
			if model and model.Parent then
				model:Destroy()
			end
		end
	end)

	return true
end

function WildHerbTreeService.start(getCurrentDayIndex: () -> number, onClaim: OnClaimCallback)
	-- Clear any previous occupied tree slots & connections before rebuild
	for idx, conn in pairs(activeConnections) do
		pcall(function()
			conn:Disconnect()
		end)
		activeConnections[idx] = nil
	end
	table.clear(occupiedTrees)

	if not playerRemovingConn then
		playerRemovingConn = Players.PlayerRemoving:Connect(function(player: Player)
			claimedByPlayer[player.UserId] = nil
		end)
	end

	local old = Workspace:FindFirstChild("WildSpiritHerbs")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WildSpiritHerbs"
	folder.Parent = Workspace
	wildFolder = folder

	-- Spawn 1 initial wild herb so players testing in Studio can discover one right away
	lastDayIndex = getCurrentDayIndex()
	if WildHerbTreeService.spawnOne(onClaim) then
		spawnedCountThisDay = 1
	end

	task.spawn(function()
		while wildFolder == folder and folder.Parent do
			task.wait(SPAWN_INTERVAL_SEC)
			if wildFolder ~= folder or not folder.Parent then
				break
			end
			local dayIdx = getCurrentDayIndex()
			if dayIdx ~= lastDayIndex then
				lastDayIndex = dayIdx
				spawnedCountThisDay = 0
			end
			if spawnedCountThisDay < MAX_HERBS_PER_DAY then
				if WildHerbTreeService.spawnOne(onClaim) then
					spawnedCountThisDay += 1
				end
			end
		end
	end)
end

return WildHerbTreeService
