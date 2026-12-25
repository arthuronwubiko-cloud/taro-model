--!strict
-- Wild Devil Fruit Tree Spawner:
--   * Spawns AT MOST 3 wild Devil Fruits per 40-minute In-Game Day under random "FruitSpawnTree" trees (#1-#20)
--   * Strictly MAX 1 fruit per tree (never 2 under the same tree!)
--   * Despawns unclaimed wild fruits after 20 real minutes (1,200s)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local MAX_FRUITS_PER_DAY = 3
local SPAWN_INTERVAL_SEC = 800   -- 3 spawns across each 2,400s (40-min) in-game day
local DESPAWN_AFTER_SEC = 1200   -- 20 real minutes

local WildFruitTreeService = {}

local occupiedTrees: { [number]: Model } = {}
local spawnedCountThisDay = 0
local lastDayIndex = -1
local wildFolder: Folder

export type OnClaimCallback = (player: Player, fruitDef: any) -> ()

local function buildSwirledFruitModel(fruitDef: any, pos: Vector3, treeIndex: number, onClaim: OnClaimCallback): Model
	local model = Instance.new("Model")
	model.Name = "WildFruit_" .. fruitDef.id

	local body = Instance.new("Part")
	body.Name = "FruitBody"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(2.2, 2.2, 2.2)
	body.Position = pos
	body.Color = fruitDef.color
	body.Material = Enum.Material.Neon
	body.Anchored = true
	body.CanCollide = false
	body.Parent = model

	local stem = Instance.new("Part")
	stem.Name = "SwirlStem"
	stem.Size = Vector3.new(0.35, 1.1, 0.35)
	stem.Position = pos + Vector3.new(0, 1.35, 0)
	stem.Color = fruitDef.accentColor
	stem.Material = Enum.Material.SmoothPlastic
	stem.Anchored = true
	stem.CanCollide = false
	stem.Parent = model

	local light = Instance.new("PointLight")
	light.Color = fruitDef.color
	light.Range = 18
	light.Brightness = 1.8
	light.Parent = body

	-- Subtle swirling aura particles
	local swirl = Instance.new("ParticleEmitter")
	swirl.Name = "FruitSwirl"
	swirl.Color = ColorSequence.new(fruitDef.color, fruitDef.accentColor)
	swirl.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	swirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	swirl.Lifetime = NumberRange.new(0.9, 1.4)
	swirl.Rate = 6
	swirl.Speed = NumberRange.new(0.6, 1.4)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.LightEmission = 0.8
	swirl.Parent = body

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Claim Wild Fruit"
	prompt.ObjectText = string.format("[%s] %s", fruitDef.rarity, fruitDef.name)
	prompt.KeyboardCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	-- Gentle bobbing & rotation animation
	local bobConn: RBXScriptConnection? = nil
	local startTick = os.clock()
	local runService = game:GetService("RunService")
	bobConn = runService.Heartbeat:Connect(function()
		if not model.Parent then
			if bobConn then
				bobConn:Disconnect()
				bobConn = nil
			end
			return
		end
		local elapsed = os.clock() - startTick
		local bobY = math.sin(elapsed * 2.2) * 0.45
		local rotY = elapsed * 0.9
		body.CFrame = CFrame.new(pos + Vector3.new(0, bobY, 0)) * CFrame.Angles(0, rotY, 0)
		stem.CFrame = CFrame.new(pos + Vector3.new(0, 1.35 + bobY, 0)) * CFrame.Angles(0, rotY * 1.4, math.rad(10))
	end)

	local claimed = false
	prompt.Triggered:Connect(function(player: Player)
		if claimed then return end
		claimed = true
		if bobConn then
			bobConn:Disconnect()
			bobConn = nil
		end
		occupiedTrees[treeIndex] = nil
		model:Destroy()
		onClaim(player, fruitDef)
	end)

	model.PrimaryPart = body
	model.Parent = wildFolder
	return model
end

local function rollWildFruitWithFullMoon(): any
	local isFullMoon = Workspace:GetAttribute("IsFullMoon") == true
	if not isFullMoon then
		return DevilFruitRegistry.rollGacha()
	end
	-- During Full Moon, boost Mythical/Legendary weight by ~2.5x via weighted reroll pool
	local best = DevilFruitRegistry.rollGacha()
	local attempts = 3
	for _ = 2, attempts do
		local candidate = DevilFruitRegistry.rollGacha()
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

local function broadcastFruitToast(isFullMoon: boolean)
	local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
	if not remotes then
		return
	end
	local msg = if isFullMoon
		then "A moonlit Devil Fruit has sprouted somewhere in the First Sea!"
		else "A wild Devil Fruit has sprouted under a tree in the First Sea."
	local toast = remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
	if toast then
		toast:FireAllClients({ text = msg, color = if isFullMoon then Color3.fromRGB(168, 212, 255) else Color3.fromRGB(168, 232, 168) })
	end
end

function WildFruitTreeService.spawnOne(onClaim: OnClaimCallback): boolean
	local trees = WorldBuilder.FRUIT_SPAWN_TREES
	if #trees == 0 then
		return false
	end

	-- Collect unoccupied tree indices (strictly max 1 fruit per tree!)
	local freeIndices: { number } = {}
	for i = 1, #trees do
		if not occupiedTrees[i] or not occupiedTrees[i].Parent then
			occupiedTrees[i] = nil
			table.insert(freeIndices, i)
		end
	end
	if #freeIndices == 0 then
		return false
	end

	local pickIdx = freeIndices[math.random(1, #freeIndices)]
	local fruitDef = rollWildFruitWithFullMoon()
	local model = buildSwirledFruitModel(fruitDef, trees[pickIdx], pickIdx, onClaim)
	occupiedTrees[pickIdx] = model
	broadcastFruitToast(Workspace:GetAttribute("IsFullMoon") == true)

	-- Despawn unclaimed wild fruit after 20 minutes
	task.delay(DESPAWN_AFTER_SEC, function()
		if occupiedTrees[pickIdx] == model then
			occupiedTrees[pickIdx] = nil
			if model and model.Parent then
				model:Destroy()
			end
		end
	end)

	return true
end

function WildFruitTreeService.start(getCurrentDayIndex: () -> number, onClaim: OnClaimCallback)
	local old = Workspace:FindFirstChild("WildDevilFruits")
	if old then old:Destroy() end
	wildFolder = Instance.new("Folder")
	wildFolder.Name = "WildDevilFruits"
	wildFolder.Parent = Workspace

	-- Spawn 1 initial wild fruit so players testing in Studio can discover one right away
	lastDayIndex = getCurrentDayIndex()
	if WildFruitTreeService.spawnOne(onClaim) then
		spawnedCountThisDay = 1
	end

	task.spawn(function()
		while true do
			task.wait(SPAWN_INTERVAL_SEC)
			local dayIdx = getCurrentDayIndex()
			if dayIdx ~= lastDayIndex then
				lastDayIndex = dayIdx
				spawnedCountThisDay = 0
			end
			if spawnedCountThisDay < MAX_FRUITS_PER_DAY then
				if WildFruitTreeService.spawnOne(onClaim) then
					spawnedCountThisDay += 1
				end
			end
		end
	end)
end

return WildFruitTreeService
