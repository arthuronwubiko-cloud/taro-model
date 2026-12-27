--!strict
-- Safe Character Spawn & Instance Streaming Guard.
-- Calls RequestStreamAroundAsync, temporarily anchors HumanoidRootPart, waits up to 3.0s
-- for downward ground collision (with temporary fallback safety pad), pivots cleanly above
-- the ground surface, and guarantees unanchoring on completion, death, or character removal.

local Workspace = game:GetService("Workspace")

local SpawnStreamGuard = {}

local STREAM_TIMEOUT_SEC = 5
local GROUND_WAIT_TIMEOUT_SEC = 3.0
local POLL_INTERVAL_SEC = 0.08
local SPAWN_HEIGHT_OFFSET = 3.5
local FALLBACK_PAD_LIFETIME_SEC = 10

local function makeTempSafetyPad(pos: Vector3): Part
	local pad = Instance.new("Part")
	pad.Name = "SpawnStreamSafetyPad"
	pad.Size = Vector3.new(18, 1.5, 18)
	pad.Position = Vector3.new(pos.X, pos.Y - 0.75, pos.Z)
	pad.Anchored = true
	pad.CanCollide = true
	pad.Transparency = 0.45
	pad.Material = Enum.Material.Slate
	pad.Color = Color3.fromRGB(84, 88, 96)
	pad.CastShadow = false
	pad.Parent = Workspace
	return pad
end

local function raycastGroundBelow(originPos: Vector3, character: Model): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true

	local result: RaycastResult? = nil
	local ok = pcall(function()
		result = Workspace:Raycast(originPos + Vector3.new(0, 24, 0), Vector3.new(0, -120, 0), params)
	end)
	if ok then
		return result
	end
	return nil
end

function SpawnStreamGuard.safeSpawnCharacter(player: Player, character: Model, targetCFrame: CFrame): boolean
	if not character or not character.Parent then
		return false
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		hrp = character:WaitForChild("HumanoidRootPart", 2) :: BasePart?
	end
	if not hrp or not character.Parent then
		return false
	end

	local unanchored = false
	local connections: { RBXScriptConnection } = {}

	local function cleanupConnections()
		for _, conn in ipairs(connections) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		table.clear(connections)
	end

	local function releaseAnchor()
		if unanchored then
			return
		end
		unanchored = true
		pcall(function()
			if hrp and hrp.Parent then
				hrp.Anchored = false
			end
		end)
		cleanupConnections()
	end

	-- Guarantee unanchor if character dies or is removed mid-stream
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		table.insert(connections, hum.Died:Connect(releaseAnchor))
	end
	table.insert(connections, character.Destroying:Connect(releaseAnchor))
	table.insert(connections, character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			releaseAnchor()
		end
	end))

	-- 1. Anchor immediately so gravity cannot pull the avatar through unloaded terrain
	pcall(function()
		hrp.Anchored = true
		character:PivotTo(CFrame.new(targetCFrame.Position + Vector3.new(0, SPAWN_HEIGHT_OFFSET, 0)) * (targetCFrame - targetCFrame.Position))
	end)

	-- 2. Ask Instance Streaming to load terrain and pier geometry around target position
	pcall(function()
		player:RequestStreamAroundAsync(targetCFrame.Position, STREAM_TIMEOUT_SEC)
	end)

	-- 3. Verify downward ground collision (up to 3.0s, bounded to 40 iterations for paused/mock clocks)
	local deadline = os.clock() + GROUND_WAIT_TIMEOUT_SEC
	local attempts = 0
	local groundHit: RaycastResult? = nil
	while os.clock() < deadline and attempts < 40 do
		attempts += 1
		if unanchored or not character.Parent then
			releaseAnchor()
			return false
		end
		groundHit = raycastGroundBelow(targetCFrame.Position, character)
		if groundHit then
			break
		end
		task.wait(POLL_INTERVAL_SEC)
	end

	-- 4. Compute safe grounded CFrame (spawn temporary fallback safety pad if streaming timed out)
	local rot = targetCFrame - targetCFrame.Position
	local groundedPos: Vector3
	if groundHit then
		groundedPos = Vector3.new(targetCFrame.Position.X, groundHit.Position.Y, targetCFrame.Position.Z)
	else
		groundedPos = targetCFrame.Position
		local safetyPad = makeTempSafetyPad(groundedPos)
		task.delay(FALLBACK_PAD_LIFETIME_SEC, function()
			if safetyPad and safetyPad.Parent then
				safetyPad:Destroy()
			end
		end)
	end

	-- 5. Pivot cleanly above ground and release anchor safely
	pcall(function()
		if character.Parent and not unanchored then
			character:PivotTo(CFrame.new(groundedPos + Vector3.new(0, SPAWN_HEIGHT_OFFSET, 0)) * rot)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
	end)

	releaseAnchor()
	return groundHit ~= nil
end

return SpawnStreamGuard
