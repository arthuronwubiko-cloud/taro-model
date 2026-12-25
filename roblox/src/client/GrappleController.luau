--!strict
-- Client-Side Tingen Harbor Grapple Controller:
--   * Pools 7 thin metallic cylinder Parts (zero Instance.new per swing)
--   * 3.5-stud crosshair magnet within 240 studs
--   * Client-predicted pendulum swing + 135..155 slingshot release
--   * Renders GrappleSync cables cleanly for remote casters & local player

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local GrappleConfig = require(Shared:WaitForChild("TingenHarborGrapple"))

local SEGMENT_COUNT = GrappleConfig.pooledCableSegments -- 7

local GrappleController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local segmentPool: { Part } = {}
local cableFolder: Folder? = nil

local isSwinging = false
local anchorPos: Vector3? = nil
local ropeLength = 0
local lastSwingTick = 0
local lastZipTick = 0
local lastSlamTick = 0

type ActiveCable = {
	casterUserId: number,
	targetPos: Vector3,
	expiresAt: number,
}
local remoteCable: ActiveCable? = nil

local function ensureSegmentPool()
	if #segmentPool > 0 then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "GrappleCablePool"
	f.Parent = Workspace
	cableFolder = f

	for i = 1, SEGMENT_COUNT do
		local seg = Instance.new("Part")
		seg.Name = "CableSeg_" .. i
		seg.Shape = Enum.PartType.Cylinder
		seg.Size = Vector3.new(1, 0.16, 0.16)
		seg.Color = GrappleConfig.gauntletColor
		seg.Material = Enum.Material.Metal
		seg.Anchored = true
		seg.CanCollide = false
		seg.CastShadow = false
		seg.Transparency = 1
		seg.Parent = f
		table.insert(segmentPool, seg)
	end
end

local function hidePool()
	for i = 1, #segmentPool do
		segmentPool[i].Transparency = 1
	end
end

local function renderCable(origin: Vector3, target: Vector3, sagAmount: number)
	if #segmentPool == 0 then
		return
	end
	local prev = origin
	for i = 1, #segmentPool do
		local alpha = i / #segmentPool
		local sag = math.sin(alpha * math.pi) * sagAmount
		local nextPt = origin:Lerp(target, alpha) - Vector3.new(0, sag, 0)
		local span = nextPt - prev
		local dist = span.Magnitude
		local seg = segmentPool[i]
		if dist > 0.05 then
			local mid = (prev + nextPt) * 0.5
			local cf = CFrame.lookAt(mid, nextPt) * CFrame.Angles(0, math.pi / 2, 0)
			seg.Size = Vector3.new(dist, 0.16, 0.16)
			seg.CFrame = cf
			seg.Transparency = 0
		else
			seg.Transparency = 1
		end
		prev = nextPt
	end
end

-- Crosshair raycast with 3.5-stud magnet radius within 240 studs
local function acquireTarget(maxRange: number): (Vector3?, number?)
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil, nil
	end
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil, nil
	end

	local ray = Ray.new(cam.CFrame.Position, cam.CFrame.LookVector * maxRange)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if char then table.insert(exclude, char) end
	if cableFolder then table.insert(exclude, cableFolder) end
	params.FilterDescendantsInstances = exclude

	local hit = Workspace:Raycast(ray.Origin, ray.Direction, params)
	if hit and (hit.Position - hrp.Position).Magnitude <= maxRange then
		local m = hit.Instance:FindFirstAncestorOfClass("Model")
		local targetPlr = m and Players:GetPlayerFromCharacter(m)
		return hit.Position, if targetPlr then targetPlr.UserId else nil
	end

	-- Magnet snap: find closest humanoid root inside 3.5-stud perpendicular distance
	local magnetR = GrappleConfig.m1.crosshairMagnetRadius
	local bestPos: Vector3? = nil
	local bestUserId: number? = nil
	local bestPerp = magnetR

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer and plr.Character then
			local targetHrp = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if targetHrp then
				local toTarget = targetHrp.Position - ray.Origin
				local proj = toTarget:Dot(cam.CFrame.LookVector)
				if proj > 4 and proj <= maxRange then
					local closestOnRay = ray.Origin + cam.CFrame.LookVector * proj
					local perp = (targetHrp.Position - closestOnRay).Magnitude
					if perp <= bestPerp and (targetHrp.Position - hrp.Position).Magnitude <= maxRange then
						bestPerp = perp
						bestPos = targetHrp.Position
						bestUserId = plr.UserId
					end
				end
			end
		end
	end

	return bestPos, bestUserId
end

local function releaseSwing(castEv: RemoteEvent)
	if not isSwinging then
		return
	end
	isSwinging = false
	anchorPos = nil
	hidePool()

	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = Workspace.CurrentCamera
	if hrp and cam then
		local curVel = hrp.AssemblyLinearVelocity
		local speed = math.clamp(
			curVel.Magnitude * 1.18,
			GrappleConfig.m1.slingshotMinSpeed,
			GrappleConfig.m1.slingshotMaxSpeed
		)
		local launchDir = (cam.CFrame.LookVector + Vector3.new(0, 0.28, 0)).Unit
		hrp.AssemblyLinearVelocity = launchDir * speed
	end

	castEv:FireServer({ action = "SwingEnd" })
end

function GrappleController.init()
	if initialized then
		return
	end
	initialized = true
	ensureSegmentPool()

	local castEv = Remotes.getEvent("GrappleCast")
	local syncEv = Remotes.getEvent("GrappleSync")

	syncEv.OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" then
			return
		end
		if data.casterUserId == localPlayer.UserId then
			return
		end
		if data.active and typeof(data.targetPos) == "Vector3" then
			remoteCable = {
				casterUserId = data.casterUserId,
				targetPos = data.targetPos,
				expiresAt = os.clock() + 1.2,
			}
		else
			if remoteCable and remoteCable.casterUserId == data.casterUserId then
				remoteCable = nil
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return
		end
		local now = os.clock()

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if char:GetAttribute("EquippedSlot") ~= GrappleConfig.slot then
				return
			end
			if (now - lastSwingTick) < GrappleConfig.m1.cooldown then
				return
			end
			local targetPos, targetUserId = acquireTarget(GrappleConfig.m1.maxRange)
			if targetPos then
				lastSwingTick = now
				isSwinging = true
				anchorPos = targetPos
				ropeLength = math.max(12, (targetPos - hrp.Position).Magnitude)
				castEv:FireServer({
					action = "SwingStart",
					targetPos = targetPos,
					targetUserId = targetUserId,
				})
			end

		elseif input.KeyCode == Enum.KeyCode.Z then
			if char:GetAttribute("EquippedSlot") ~= GrappleConfig.slot then
				return
			end
			if (now - lastZipTick) < GrappleConfig.zMove.cooldown then
				return
			end
			local targetPos, targetUserId = acquireTarget(GrappleConfig.m1.maxRange)
			if targetPos then
				lastZipTick = now
				local dir = (targetPos - hrp.Position).Unit
				hrp.AssemblyLinearVelocity = dir * GrappleConfig.zMove.zipSpeed
				castEv:FireServer({
					action = "ZipBlitz",
					targetPos = targetPos,
					targetUserId = targetUserId,
				})
			end

		elseif input.KeyCode == Enum.KeyCode.X then
			if char:GetAttribute("EquippedSlot") ~= GrappleConfig.slot then
				return
			end
			if (now - lastSlamTick) < GrappleConfig.xMove.cooldown then
				return
			end
			local targetPos, targetUserId = acquireTarget(GrappleConfig.xMove.antiAirYankRange)
			if targetPos then
				lastSlamTick = now
				castEv:FireServer({
					action = "SkySlam",
					targetPos = targetPos,
					targetUserId = targetUserId,
				})
			end

		elseif input.KeyCode == Enum.KeyCode.Space and isSwinging then
			releaseSwing(castEv)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and isSwinging then
			releaseSwing(castEv)
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = Workspace.CurrentCamera

		if isSwinging and anchorPos and hrp and cam then
			local toAnchor = anchorPos - hrp.Position
			local dist = toAnchor.Magnitude
			if dist > 0.1 then
				local ropeDir = toAnchor / dist
				local vel = hrp.AssemblyLinearVelocity
				local radial = vel:Dot(ropeDir)
				if dist >= ropeLength and radial < 0 then
					vel = vel - ropeDir * radial
				end
				-- Add subtle camera-forward swing pump
				vel += cam.CFrame.LookVector * (42 * dt)
				hrp.AssemblyLinearVelocity = vel
				renderCable(hrp.Position + Vector3.new(0, 0.8, 0), anchorPos, 0.0)
			end
		elseif remoteCable and os.clock() < remoteCable.expiresAt then
			local caster = Players:GetPlayerByUserId(remoteCable.casterUserId)
			local casterHrp = caster and caster.Character and caster.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if casterHrp then
				renderCable(casterHrp.Position + Vector3.new(0, 0.8, 0), remoteCable.targetPos, 0.8)
			else
				hidePool()
			end
		else
			remoteCable = nil
			hidePool()
		end
	end)
end

return GrappleController
