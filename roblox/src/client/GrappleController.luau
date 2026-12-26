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
local MAX_REMOTE_CABLES = 8
local FIXED_SUBSTEP = 1 / 120
local MAX_SUBSTEPS = 4

local GrappleController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local cableFolder: Folder? = nil
local localSegments: { Part } = {}
local remotePools: { { Part } } = {}
local remotePoolOwner: { [number]: number } = {} -- casterUserId -> poolIndex

local isSwinging = false
local anchorPos: Vector3? = nil
local ropeLength = 0
local swingAccum = 0
local lastSwingTick = 0
local lastZipTick = 0
local lastSlamTick = 0

type ActiveCable = {
	casterUserId: number,
	targetPos: Vector3,
	expiresAt: number,
	poolIndex: number,
}
local remoteCables: { [number]: ActiveCable } = {}

local function createSegmentSlice(prefix: string, parent: Folder): { Part }
	local slice: { Part } = {}
	for i = 1, SEGMENT_COUNT do
		local seg = Instance.new("Part")
		seg.Name = prefix .. "_Seg_" .. tostring(i)
		seg.Shape = Enum.PartType.Cylinder
		seg.Size = Vector3.new(1, 0.16, 0.16)
		seg.Color = GrappleConfig.gauntletColor
		seg.Material = Enum.Material.Metal
		seg.Anchored = true
		seg.CanCollide = false
		seg.CastShadow = false
		seg.Transparency = 1
		seg.Parent = parent
		table.insert(slice, seg)
	end
	return slice
end

local function ensureSegmentPools()
	if cableFolder and cableFolder.Parent then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "GrappleCablePool"
	f.Parent = Workspace
	cableFolder = f

	localSegments = createSegmentSlice("Local", f)
	for p = 1, MAX_REMOTE_CABLES do
		table.insert(remotePools, createSegmentSlice("Remote" .. tostring(p), f))
	end
end

local function hideSlice(slice: { Part })
	for i = 1, #slice do
		if slice[i].Transparency ~= 1 then
			slice[i].Transparency = 1
		end
	end
end

local function allocRemotePool(userId: number): number
	local existing = remotePoolOwner[userId]
	if existing then
		return existing
	end
	local used: { [number]: boolean } = {}
	for _, c in pairs(remoteCables) do
		used[c.poolIndex] = true
	end
	for i = 1, MAX_REMOTE_CABLES do
		if not used[i] then
			remotePoolOwner[userId] = i
			return i
		end
	end
	return 1
end

local function freeRemoteCable(userId: number)
	local active = remoteCables[userId]
	if active then
		local slice = remotePools[active.poolIndex]
		if slice then
			hideSlice(slice)
		end
		remoteCables[userId] = nil
	end
	remotePoolOwner[userId] = nil
end

local function appendCableBatch(
	slice: { Part },
	origin: Vector3,
	target: Vector3,
	sagAmount: number,
	moveParts: { BasePart },
	moveCFs: { CFrame }
)
	local prev = origin
	for i = 1, #slice do
		local alpha = i / #slice
		local sag = math.sin(alpha * math.pi) * sagAmount
		local nextPt = origin:Lerp(target, alpha) - Vector3.new(0, sag, 0)
		local span = nextPt - prev
		local dist = span.Magnitude
		local seg = slice[i]
		if dist > 0.05 then
			local mid = (prev + nextPt) * 0.5
			local cf = CFrame.lookAt(mid, nextPt) * CFrame.Angles(0, math.pi / 2, 0)
			if math.abs(seg.Size.X - dist) > 0.05 then
				seg.Size = Vector3.new(dist, 0.16, 0.16)
			end
			if seg.Transparency ~= 0 then
				seg.Transparency = 0
			end
			table.insert(moveParts, seg)
			table.insert(moveCFs, cf)
		else
			if seg.Transparency ~= 1 then
				seg.Transparency = 1
			end
		end
		prev = nextPt
	end
end

-- Crosshair raycast with native 3.5-stud Workspace:Spherecast magnet fallback within maxRange
-- Works generously on cliffs, ledges, boat masts, buildings, players, AND NPCs!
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

	local origin = cam.CFrame.Position
	local dir = cam.CFrame.LookVector * maxRange
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if char then table.insert(exclude, char) end
	if cableFolder then table.insert(exclude, cableFolder) end
	params.FilterDescendantsInstances = exclude

	-- 1. Exact center raycast first for tight gap accuracy
	local hit = Workspace:Raycast(origin, dir, params)
	if not hit then
		-- 2. Native 3.5-stud Spherecast magnetism on cliffs, ledges, boat masts, and NPCs
		hit = Workspace:Spherecast(origin, GrappleConfig.m1.crosshairMagnetRadius, dir, params)
	end

	if hit and (hit.Position - hrp.Position).Magnitude <= maxRange then
		local m = hit.Instance:FindFirstAncestorOfClass("Model")
		local targetPlr = m and Players:GetPlayerFromCharacter(m)
		return hit.Position, if targetPlr and targetPlr ~= localPlayer then targetPlr.UserId else nil
	end

	return nil, nil
end

local function isGrappleEquipped(char: Model): boolean
	local slot = char:GetAttribute("EquippedSlot") or localPlayer:GetAttribute("EquippedSlot")
	if slot ~= GrappleConfig.slot then
		return false
	end
	local owned = localPlayer:GetAttribute("OwnedGrapple")
	if owned ~= nil and owned ~= true then
		return false
	end
	local eqWeapon = localPlayer:GetAttribute("EquippedWeapon")
	if typeof(eqWeapon) == "string" and eqWeapon ~= "" and eqWeapon ~= GrappleConfig.id then
		return false
	end
	return true
end

local function releaseSwing(castEv: RemoteEvent)
	if not isSwinging then
		return
	end
	isSwinging = false
	anchorPos = nil
	swingAccum = 0
	hideSlice(localSegments)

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
		-- Release-angle slingshot curve: rewards releasing along the ascending/bottom arc
		local velDot = if curVel.Magnitude > 0.5 then math.clamp(curVel.Unit:Dot(Vector3.yAxis), -1, 1) else 0
		local lift = 0.16 + 0.22 * (1 - math.abs(velDot))
		local launchDir = (cam.CFrame.LookVector + Vector3.new(0, lift, 0)).Unit
		hrp.AssemblyLinearVelocity = launchDir * speed
	end

	castEv:FireServer({ action = "SwingEnd" })
end

local castEventRef: RemoteEvent? = nil

local function playGrappleWinchSfx()
	local vfxMod = script.Parent and script.Parent:FindFirstChild("VfxController")
	if vfxMod then
		local ok, vfx = pcall(require, vfxMod)
		if ok and vfx and type(vfx.playFoley) == "function" then
			vfx.playFoley("GrappleWinch")
		end
	end
end

local function startSwing(char: Model, hrp: BasePart, castEv: RemoteEvent): boolean
	if not isGrappleEquipped(char) then
		return false
	end
	local now = os.clock()
	if (now - lastSwingTick) < GrappleConfig.m1.cooldown then
		return false
	end
	local targetPos, targetUserId = acquireTarget(GrappleConfig.m1.maxRange)
	if not targetPos then
		return false
	end
	lastSwingTick = now
	isSwinging = true
	anchorPos = targetPos
	ropeLength = math.max(12, (targetPos - hrp.Position).Magnitude)
	swingAccum = 0
	playGrappleWinchSfx()
	castEv:FireServer({
		action = "SwingStart",
		targetPos = targetPos,
		targetUserId = targetUserId,
	})
	return true
end

local function castZipBlitz(char: Model, hrp: BasePart, castEv: RemoteEvent): boolean
	if not isGrappleEquipped(char) then
		return false
	end
	local now = os.clock()
	if (now - lastZipTick) < GrappleConfig.zMove.cooldown then
		return false
	end
	local targetPos, targetUserId = acquireTarget(GrappleConfig.m1.maxRange)
	if not targetPos then
		return false
	end
	lastZipTick = now
	local dir = (targetPos - hrp.Position).Unit
	hrp.AssemblyLinearVelocity = dir * GrappleConfig.zMove.zipSpeed
	playGrappleWinchSfx()
	castEv:FireServer({
		action = "ZipBlitz",
		targetPos = targetPos,
		targetUserId = targetUserId,
	})
	return true
end

local function castSkySlam(char: Model, _hrp: BasePart, castEv: RemoteEvent): boolean
	if not isGrappleEquipped(char) then
		return false
	end
	local now = os.clock()
	if (now - lastSlamTick) < GrappleConfig.xMove.cooldown then
		return false
	end
	local targetPos, targetUserId = acquireTarget(GrappleConfig.xMove.antiAirYankRange)
	if not targetPos then
		return false
	end
	lastSlamTick = now
	playGrappleWinchSfx()
	castEv:FireServer({
		action = "SkySlam",
		targetPos = targetPos,
		targetUserId = targetUserId,
	})
	return true
end

function GrappleController.isEquipped(): boolean
	local char = localPlayer.Character
	if not char then
		return false
	end
	return isGrappleEquipped(char)
end

function GrappleController.triggerMobile(mode: "M1" | "Z" | "X"): boolean
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hrp then
		return false
	end
	local castEv = castEventRef or Remotes.getEvent("GrappleCast")
	castEventRef = castEv
	if mode == "M1" then
		return startSwing(char, hrp, castEv)
	elseif mode == "Z" then
		return castZipBlitz(char, hrp, castEv)
	elseif mode == "X" then
		return castSkySlam(char, hrp, castEv)
	end
	return false
end

function GrappleController.findSmartTarget(magnetRadius: number?, biasAboveWater: boolean?): (Vector3?, number?)
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil, nil
	end
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil, nil
	end

	local maxRange = GrappleConfig.m1.maxRange
	local radius = magnetRadius or 6.0
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	if look.Magnitude < 1e-4 then
		look = Vector3.new(0, 0, -1)
	else
		look = look.Unit
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if char then table.insert(exclude, char) end
	if cableFolder then table.insert(exclude, cableFolder) end
	params.FilterDescendantsInstances = exclude

	local function castAlong(unitDir: Vector3): (Vector3?, number?)
		local rayVec = unitDir.Unit * maxRange
		local hit = Workspace:Raycast(origin, rayVec, params)
		if not hit then
			hit = Workspace:Spherecast(origin, radius, rayVec, params)
		end
		if hit and (hit.Position - hrp.Position).Magnitude <= maxRange then
			local m = hit.Instance:FindFirstAncestorOfClass("Model")
			local targetPlr = m and Players:GetPlayerFromCharacter(m)
			return hit.Position, if targetPlr and targetPlr ~= localPlayer then targetPlr.UserId else nil
		end
		return nil, nil
	end

	local bestPos, bestUid = castAlong(look)
	if biasAboveWater and (not bestPos or bestPos.Y < 16) then
		local elevatedDirs = {
			(look + Vector3.new(0, 0.35, 0)),
			(look + Vector3.new(0, 0.65, 0)),
			Vector3.new(hrp.CFrame.LookVector.X, 0.55, hrp.CFrame.LookVector.Z),
		}
		for _, d in ipairs(elevatedDirs) do
			if d.Magnitude > 1e-4 then
				local p, uid = castAlong(d)
				if p and p.Y >= 14 and (not bestPos or p.Y > bestPos.Y) then
					bestPos = p
					bestUid = uid
				end
			end
		end
	end
	return bestPos, bestUid
end

function GrappleController.triggerGamepadSmartLatch(overrideTargetPos: Vector3?, overrideUserId: number?): boolean
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hrp then
		return false
	end
	if not isGrappleEquipped(char) then
		return false
	end
	local now = os.clock()
	if (now - lastSwingTick) < GrappleConfig.m1.cooldown then
		return false
	end
	local targetPos = overrideTargetPos
	local targetUserId = overrideUserId
	if not targetPos then
		local hasFruit = typeof(localPlayer:GetAttribute("ActiveDevilFruitId")) == "string"
			and localPlayer:GetAttribute("ActiveDevilFruitId") ~= ""
		local fallingToWater = hasFruit and hrp.Position.Y <= 18 and hrp.AssemblyLinearVelocity.Y < -4
		targetPos, targetUserId = GrappleController.findSmartTarget(6.0, fallingToWater)
	end
	if not targetPos then
		return false
	end
	local castEv = castEventRef or Remotes.getEvent("GrappleCast")
	castEventRef = castEv
	lastSwingTick = now
	isSwinging = true
	anchorPos = targetPos
	ropeLength = math.max(12, (targetPos - hrp.Position).Magnitude)
	swingAccum = 0
	playGrappleWinchSfx()
	castEv:FireServer({
		action = "SwingStart",
		targetPos = targetPos,
		targetUserId = targetUserId,
	})
	return true
end

function GrappleController.releaseGamepadSwing()
	if not isSwinging then
		return
	end
	local castEv = castEventRef or Remotes.getEvent("GrappleCast")
	castEventRef = castEv
	releaseSwing(castEv)
end

function GrappleController.releaseMobile()
	if not isSwinging then
		return
	end
	local castEv = castEventRef or Remotes.getEvent("GrappleCast")
	castEventRef = castEv
	releaseSwing(castEv)
end

function GrappleController.init()
	if initialized then
		return
	end
	initialized = true
	ensureSegmentPools()

	local castEv = Remotes.getEvent("GrappleCast")
	local syncEv = Remotes.getEvent("GrappleSync")
	castEventRef = castEv

	Players.PlayerRemoving:Connect(function(plr: Player)
		freeRemoteCable(plr.UserId)
	end)

	syncEv.OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" then
			return
		end
		local casterId = data.casterUserId
		if type(casterId) ~= "number" or casterId == localPlayer.UserId then
			return
		end
		if data.active and typeof(data.targetPos) == "Vector3" then
			local poolIdx = allocRemotePool(casterId)
			remoteCables[casterId] = {
				casterUserId = casterId,
				targetPos = data.targetPos,
				expiresAt = os.clock() + 1.4,
				poolIndex = poolIdx,
			}
		else
			freeRemoteCable(casterId)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not char or not hrp then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			startSwing(char, hrp, castEv)

		elseif input.KeyCode == Enum.KeyCode.Z then
			castZipBlitz(char, hrp, castEv)

		elseif input.KeyCode == Enum.KeyCode.X then
			castSkySlam(char, hrp, castEv)

		elseif input.KeyCode == Enum.KeyCode.Space and isSwinging then
			releaseSwing(castEv)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and isSwinging then
			releaseSwing(castEv)
		end
	end)

	-- Fixed-timestep pendulum velocity projection & tangential swing pump
	RunService.PreSimulation:Connect(function(dt: number)
		if not isSwinging or not anchorPos then
			return
		end
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = Workspace.CurrentCamera
		if not hrp or not cam then
			return
		end

		swingAccum = math.min(swingAccum + dt, FIXED_SUBSTEP * MAX_SUBSTEPS)
		local steps = 0
		while swingAccum >= FIXED_SUBSTEP and steps < MAX_SUBSTEPS do
			swingAccum -= FIXED_SUBSTEP
			steps += 1

			local toAnchor = anchorPos - hrp.Position
			local dist = toAnchor.Magnitude
			if dist > 0.1 then
				local nHat = toAnchor / dist
				local vel = hrp.AssemblyLinearVelocity
				local radial = vel:Dot(nHat)
				if dist >= ropeLength and radial < 0 then
					local stretch = dist - ropeLength
					vel = vel - nHat * (radial - stretch * 14)
				end
				-- Tangential swing pump projected onto rope tangent plane
				local look = cam.CFrame.LookVector
				local tangentLook = look - nHat * look:Dot(nHat)
				vel += tangentLook * (42 * FIXED_SUBSTEP)
				hrp.AssemblyLinearVelocity = vel
			end
		end
	end)

	-- Batched multi-player cable rendering via single BulkMoveTo call
	RunService.RenderStepped:Connect(function()
		local moveParts: { BasePart } = {}
		local moveCFs: { CFrame } = {}

		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if isSwinging and anchorPos and hrp then
			local dist = (anchorPos - hrp.Position).Magnitude
			local slack = math.max(0, 1 - dist / math.max(1, ropeLength)) * 2.2
			appendCableBatch(localSegments, hrp.Position + Vector3.new(0, 0.8, 0), anchorPos, slack, moveParts, moveCFs)
		else
			hideSlice(localSegments)
		end

		local now = os.clock()
		for userId, active in pairs(remoteCables) do
			if now >= active.expiresAt then
				freeRemoteCable(userId)
			else
				local caster = Players:GetPlayerByUserId(userId)
				local casterHrp = caster and caster.Character and caster.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local slice = remotePools[active.poolIndex]
				if casterHrp and slice then
					appendCableBatch(slice, casterHrp.Position + Vector3.new(0, 0.8, 0), active.targetPos, 0.8, moveParts, moveCFs)
				elseif slice then
					hideSlice(slice)
				end
			end
		end

		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return GrappleController
