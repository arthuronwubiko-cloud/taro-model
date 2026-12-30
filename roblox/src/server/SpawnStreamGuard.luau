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
local MAX_STEP_UP_STUDS = 6.0
local MAX_CANOPY_SKIPS = 6
local PAD_VERIFY_INTERVAL_SEC = 2.0
local MAX_PAD_VERIFY_CHECKS = 60

local CANOPY_NAME_PATTERNS: { string } = {
	"roof",
	"canopy",
	"leaf",
	"leaves",
	"foliage",
	"awning",
	"beam",
	"arch",
	"ceiling",
	"lantern",
	"sign",
	"banner",
	"beacon",
	"sky",
	"overhead",
	"gable",
	"rafter",
	"chimney",
	"sail",
	"mast",
}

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

local function isOverheadCanopyOrRoof(hit: any, targetY: number): boolean
	local hitPos = hit.Position
	if hitPos and typeof(hitPos) == "Vector3" and hitPos.Y > (targetY + MAX_STEP_UP_STUDS) then return true end
	local inst = hit.Instance
	if inst and typeof(inst) == "Instance" then
		local instTyped: Instance = inst :: any
		if instTyped == Workspace.Terrain or instTyped.ClassName == "Terrain" then return false end
		if instTyped:GetAttribute("IsOverheadCanopy") == true then return true end
		if instTyped:GetAttribute("IsGroundSurface") == true then return false end
		local lower = string.lower(instTyped.Name or "")
		for _, pat in ipairs(CANOPY_NAME_PATTERNS) do
			if string.find(lower, pat, 1, true) ~= nil then return true end
		end
	end
	return false
end

local function raycastGroundBelow(originPos: Vector3, character: Model, extraExclude: Instance?): RaycastResult?
	local exclude: { Instance } = { character }
	if extraExclude then table.insert(exclude, extraExclude) end

	local castOrigin = originPos + Vector3.new(0, 24, 0)
	local castLength = 120

	for _ = 1, MAX_CANOPY_SKIPS do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = exclude
		params.IgnoreWater = true

		local result: RaycastResult? = nil
		local ok = pcall(function() result = Workspace:Raycast(castOrigin, Vector3.new(0, -castLength, 0), params) end)
		if not ok or not result then return nil end
		local hit = result :: any
		if not isOverheadCanopyOrRoof(hit, originPos.Y) then return result end
		-- Overhead roof/canopy hit: exclude it (when Instance exists) and re-cast below it
		local hitInst = hit.Instance
		if hitInst and typeof(hitInst) == "Instance" then
			table.insert(exclude, hitInst)
		else
			-- Headless/synthetic hit without Instance: drop cast origin below MAX_STEP_UP_STUDS
			local retryY = originPos.Y + MAX_STEP_UP_STUDS - 0.5
			if castOrigin.Y <= retryY then return nil end
			castOrigin = Vector3.new(originPos.X, retryY, originPos.Z)
			castLength = 100
		end
	end
	return nil
end

function SpawnStreamGuard.safeSpawnCharacter(player: Player, character: Model, targetCFrame: CFrame): boolean
	if not character or not character.Parent then return false end

	local hrp: BasePart? = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then hrp = character:WaitForChild("HumanoidRootPart", 2) :: BasePart? end
	if not hrp or not character.Parent then return false end
	local rootPart: BasePart = hrp

	local unanchored = false
	local connections: { RBXScriptConnection } = {}

	local function cleanupConnections()
		for _, conn in ipairs(connections) do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(connections)
	end

	local function releaseAnchor()
		if unanchored then return end
		unanchored = true
		pcall(function()
			if hrp and hrp.Parent then hrp.Anchored = false end
		end)
		cleanupConnections()
	end

	-- Guarantee unanchor if character dies or is removed mid-stream
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then table.insert(connections, hum.Died:Connect(releaseAnchor)) end
	table.insert(connections, character.Destroying:Connect(releaseAnchor))
	table.insert(
		connections,
		character.AncestryChanged:Connect(function(_, parent)
			if parent == nil then releaseAnchor() end
		end)
	)

	-- 1. Anchor immediately so gravity cannot pull the avatar through unloaded terrain
	pcall(function()
		rootPart.Anchored = true
		character:PivotTo(CFrame.new(targetCFrame.Position + Vector3.new(0, SPAWN_HEIGHT_OFFSET, 0)) * (targetCFrame - targetCFrame.Position))
	end)

	-- 2. Ask Instance Streaming to load terrain and pier geometry around target position
	pcall(function() player:RequestStreamAroundAsync(targetCFrame.Position, STREAM_TIMEOUT_SEC) end)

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
		groundHit = raycastGroundBelow(targetCFrame.Position, character, nil)
		if groundHit then break end
		task.wait(POLL_INTERVAL_SEC)
	end

	-- 4. Compute safe grounded CFrame (spawn fallback safety pad if streaming timed out)
	local rot = targetCFrame - targetCFrame.Position
	local groundedPos: Vector3
	if groundHit then
		groundedPos = Vector3.new(targetCFrame.Position.X, groundHit.Position.Y, targetCFrame.Position.Z)
	else
		groundedPos = targetCFrame.Position
		local safetyPad = makeTempSafetyPad(groundedPos)
		-- Only remove the safety pad AFTER verified ground contact beneath it (never unconditionally at 10s)
		task.spawn(function()
			for _ = 1, MAX_PAD_VERIFY_CHECKS do
				task.wait(PAD_VERIFY_INTERVAL_SEC)
				if not safetyPad or not safetyPad.Parent then return end
				local verified = raycastGroundBelow(groundedPos, character, safetyPad)
				if verified then
					pcall(function() safetyPad:Destroy() end)
					return
				end
			end
		end)
	end

	-- 5. +4.2 Spherecast headroom verification (avoid spawning inside low arches/eaves)
	local safeSpawnPos = groundedPos + Vector3.new(0, SPAWN_HEIGHT_OFFSET, 0)
	pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		params.IgnoreWater = true
		local headHit = Workspace:Spherecast(safeSpawnPos, 1.5, Vector3.new(0, 4.2, 0), params)
		if headHit and headHit.Position then
			local clearY = math.max(groundedPos.Y + 2.2, headHit.Position.Y - 2.4)
			safeSpawnPos = Vector3.new(groundedPos.X, clearY, groundedPos.Z)
		end
	end)

	-- 6. Pivot cleanly above ground and release anchor safely
	pcall(function()
		if character.Parent and not unanchored then
			character:PivotTo(CFrame.new(safeSpawnPos) * rot)
			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero
		end
	end)

	releaseAnchor()
	return groundHit ~= nil
end

-- Optional pre-teleport dock replication focus helper (3-5s window, strictly pcall-guarded)
function SpawnStreamGuard.preTeleportDockFocus(player: Player, dockPos: Vector3, durationSec: number?): boolean
	local holdSec = math.clamp(durationSec or 4.0, 3.0, 5.0)
	local focusPart = Instance.new("Part")
	focusPart.Name = "PreTeleportDockFocus_" .. tostring(player.UserId)
	focusPart.Size = Vector3.new(2, 2, 2)
	focusPart.Position = dockPos
	focusPart.Anchored = true
	focusPart.CanCollide = false
	focusPart.CanQuery = false
	focusPart.CanTouch = false
	focusPart.Transparency = 1
	focusPart.CastShadow = false
	focusPart.Parent = Workspace

	local added = false
	pcall(function()
		(player :: any):AddReplicationFocus(focusPart)
		added = true
	end)
	task.delay(holdSec, function()
		if added then pcall(function() (player :: any):RemoveReplicationFocus(focusPart) end) end
		if focusPart.Parent then pcall(function() focusPart:Destroy() end) end
	end)
	return added
end

return SpawnStreamGuard
