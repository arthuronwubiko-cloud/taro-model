--!strict
-- ThreatArcHUDController — Peripheral 140 px directional off-screen threat arcs.
-- Amber (.TarosThreatParryable) for parryable strikes; Crimson (.TarosThreatUnblockable) for unblockable guard-breaks.
-- Runs strictly on RunService.PreRender (zero PostSimulation visual bindings).
-- Listens safely to ThreatArcSync (optional remote) and CombatFeedback.
-- 100% pure TarosStyleSheet tagging (0 inline BackgroundColor3/TextColor3/Font writes), matte RGB <= 217.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

export type ThreatKind = "parryable" | "unblockable"

type ArcEntry = {
	active: boolean,
	origin: Vector3?,
	direction: Vector3?,
	kind: ThreatKind,
	expiresAt: number,
	duration: number,
	widget: Frame,
	arrow: TextLabel,
	stroke: UIStroke,
}

local MAX_ARCS = 6
local RETICLE_RADIUS_PX = 140
local DEFAULT_DURATION_SEC = 0.72
local THREAT_CLASSES = { "TarosThreatParryable", "TarosThreatUnblockable" }
local COL_AMBER = Color3.fromRGB(214, 158, 48)
local COL_CRIMSON = Color3.fromRGB(204, 58, 62)

local ThreatArcHUDController = {}

local arcs: { ArcEntry } = {}
local screenGui: ScreenGui? = nil
local ringRoot: Frame? = nil
local conns: { RBXScriptConnection } = {}
local initialized = false

local function isFiniteNumber(v: any): boolean return typeof(v) == "number" and v == v and math.abs(v) < math.huge end

local function isReducedMotion(): boolean
	local reduced = false
	pcall(function() reduced = (GuiService :: any).ReducedMotionEnabled == true end)
	return reduced
end

local function buildPool(parentGui: ScreenGui)
	local existing = parentGui:FindFirstChild("ThreatArcRingRoot")
	if existing then existing:Destroy() end
	local root = Instance.new("Frame")
	root.Name = "ThreatArcRingRoot"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(RETICLE_RADIUS_PX * 2 + 48, RETICLE_RADIUS_PX * 2 + 48)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Active = false
	root.ZIndex = 12
	root.Parent = parentGui
	ringRoot = root

	table.clear(arcs)
	for i = 1, MAX_ARCS do
		local chip = Instance.new("Frame")
		chip.Name = "ThreatArc_" .. tostring(i)
		chip.AnchorPoint = Vector2.new(0.5, 0.5)
		chip.Size = UDim2.fromOffset(36, 12)
		chip.Position = UDim2.fromScale(0.5, 0.5)
		chip.BackgroundTransparency = 1
		chip.BorderSizePixel = 0
		chip.Visible = false
		chip.Active = false
		chip.ZIndex = 13
		chip.Parent = root

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = chip

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Transparency = 1
		stroke.Color = COL_AMBER
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = chip

		local arrow = Instance.new("TextLabel")
		arrow.Name = "Chevron"
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Position = UDim2.new(0.5, 0, 0.5, -10)
		arrow.Size = UDim2.fromOffset(20, 14)
		arrow.BackgroundTransparency = 1
		arrow.TextSize = 12
		arrow.TextStrokeTransparency = 1
		arrow.Text = "▲"
		arrow.TextTransparency = 1
		arrow.Active = false
		arrow.ZIndex = 14
		arrow.Parent = chip

		TarosStyleSheet.tag(chip, "TarosThreatParryable")
		TarosStyleSheet.tag(arrow, "TarosThreatParryable")

		table.insert(arcs, {
			active = false,
			origin = nil,
			direction = nil,
			kind = "parryable" :: "parryable" | "unblockable",
			expiresAt = 0,
			duration = DEFAULT_DURATION_SEC,
			widget = chip,
			arrow = arrow,
			stroke = stroke,
		})
	end
end

local function computeScreenAngleRad(origin: Vector3?, direction: Vector3?): number?
	local cam = Workspace.CurrentCamera
	if not cam then return nil end
	local worldDir: Vector3? = nil
	if direction and direction.Magnitude > 0.01 then
		worldDir = direction.Unit
	elseif origin then
		local lp = Players.LocalPlayer
		local char = lp and lp.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local refPos = if hrp then hrp.Position else cam.CFrame.Position
		local delta = Vector3.new(origin.X - refPos.X, 0, origin.Z - refPos.Z)
		if delta.Magnitude > 0.1 then worldDir = delta.Unit end
	end
	if not worldDir then return nil end
	local look = cam.CFrame.LookVector
	local right = cam.CFrame.RightVector
	local fwdFlat = Vector3.new(look.X, 0, look.Z)
	local rightFlat = Vector3.new(right.X, 0, right.Z)
	if fwdFlat.Magnitude < 0.01 or rightFlat.Magnitude < 0.01 then return nil end
	fwdFlat = fwdFlat.Unit
	rightFlat = rightFlat.Unit
	local xDot = worldDir:Dot(rightFlat)
	local yDot = -worldDir:Dot(fwdFlat) -- screen up is negative Y
	return math.atan2(yDot, xDot)
end

local function findSlot(): ArcEntry
	local oldest = arcs[1]
	for _, entry in ipairs(arcs) do
		if not entry.active then return entry end
		if entry.expiresAt < oldest.expiresAt then oldest = entry end
	end
	return oldest
end

function ThreatArcHUDController.pushThreat(origin: Vector3?, direction: Vector3?, kind: ThreatKind?, durationSec: number?)
	if #arcs == 0 then return end
	local resolvedKind: ThreatKind = if kind == "unblockable" then "unblockable" else "parryable"
	local dur = if durationSec and isFiniteNumber(durationSec) then math.clamp(durationSec, 0.25, 2.5) else DEFAULT_DURATION_SEC
	local slot = findSlot()
	slot.active = true
	slot.origin = origin
	slot.direction = direction
	slot.kind = resolvedKind
	slot.duration = dur
	slot.expiresAt = os.clock() + dur

	local cls = if resolvedKind == "unblockable" then "TarosThreatUnblockable" else "TarosThreatParryable"
	TarosStyleSheet.setClass(slot.widget, cls, THREAT_CLASSES)
	TarosStyleSheet.setClass(slot.arrow, cls, THREAT_CLASSES)
	slot.stroke.Color = if resolvedKind == "unblockable" then COL_CRIMSON else COL_AMBER
	slot.arrow.Text = if resolvedKind == "unblockable" then "◆" else "▲"
	slot.widget.Visible = true
end

function ThreatArcHUDController.handlePayload(payload: any)
	if typeof(payload) ~= "table" then return end
	local evType = payload.eventType or payload.type or payload.kind
	local hasThreat = (evType == "ThreatArc") or (payload.threatOrigin ~= nil) or (payload.threatDir ~= nil) or (payload.isThreatTelegraph == true)
	if not hasThreat then return end

	local origin: Vector3? = nil
	if typeof(payload.threatOrigin) == "Vector3" then
		origin = payload.threatOrigin
	elseif typeof(payload.origin) == "Vector3" then
		origin = payload.origin
	end

	local dir: Vector3? = nil
	if typeof(payload.threatDir) == "Vector3" then
		dir = payload.threatDir
	elseif typeof(payload.direction) == "Vector3" then
		dir = payload.direction
	end

	local isUnblockable = (payload.unblockable == true) or (payload.guardBreak == true) or (payload.threatKind == "unblockable")
	local kind: ThreatKind = if isUnblockable then "unblockable" else "parryable"
	local dur = if isFiniteNumber(payload.durationSec) then payload.durationSec :: number else DEFAULT_DURATION_SEC
	ThreatArcHUDController.pushThreat(origin, dir, kind, dur)
end

local function step(_dt: number)
	local now = os.clock()
	local reduced = isReducedMotion()
	local radius = RETICLE_RADIUS_PX
	for _, entry in ipairs(arcs) do
		if not entry.active then continue end
		local rem = entry.expiresAt - now
		if rem <= 0 then
			entry.active = false
			entry.widget.Visible = false
			entry.widget.BackgroundTransparency = 1
			entry.stroke.Transparency = 1
			entry.arrow.TextTransparency = 1
			continue
		end

		local alpha = math.clamp(rem / entry.duration, 0, 1)
		local pulse = if reduced then 1.0 else (0.78 + 0.22 * math.abs(math.sin(now * 14)))
		local angle = computeScreenAngleRad(entry.origin, entry.direction)
		if angle then
			local px = math.cos(angle) * radius
			local py = math.sin(angle) * radius
			entry.widget.Position = UDim2.new(0.5, math.floor(px + 0.5), 0.5, math.floor(py + 0.5))
			entry.widget.Rotation = math.deg(angle) + 90
		end
		local vis = math.clamp(alpha * pulse, 0, 1)
		entry.widget.BackgroundTransparency = 1 - (vis * 0.85)
		entry.stroke.Transparency = 1 - vis
		entry.arrow.TextTransparency = 1 - vis
		entry.widget.Visible = true
	end
end

local function connectRemoteSafe(remoteName: string)
	local ok, ev = pcall(Remotes.getEvent, remoteName)
	if ok and ev and ev.OnClientEvent then table.insert(conns, ev.OnClientEvent:Connect(ThreatArcHUDController.handlePayload)) end
end

function ThreatArcHUDController.init(parentOverride: ScreenGui?)
	if initialized then return end
	initialized = true

	local targetGui = parentOverride
	if not targetGui then
		local lp = Players.LocalPlayer
		local pg = lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 3))
		if pg then
			local existing = pg:FindFirstChild("ThreatArcHUD") :: ScreenGui?
			if existing then
				targetGui = existing
			else
				local sg = Instance.new("ScreenGui")
				sg.Name = "ThreatArcHUD"
				sg.ResetOnSpawn = false
				sg.IgnoreGuiInset = true
				sg.DisplayOrder = 18
				sg.Parent = pg
				targetGui = sg
			end
		end
	end
	screenGui = targetGui
	if targetGui then buildPool(targetGui) end

	connectRemoteSafe("ThreatArcSync")
	connectRemoteSafe("CombatFeedback")

	local renderSig = RunService.PreRender or RunService.RenderStepped
	if renderSig then table.insert(conns, renderSig:Connect(step)) end
end

function ThreatArcHUDController.getActiveCount(): number
	local n = 0
	for _, entry in ipairs(arcs) do
		if entry.active then
			n += 1
		end
	end
	return n
end

function ThreatArcHUDController.getRadiusPx(): number return RETICLE_RADIUS_PX end

function ThreatArcHUDController.destroy()
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	table.clear(arcs)
	if ringRoot then
		ringRoot:Destroy()
		ringRoot = nil
	end
	if screenGui and screenGui.Name == "ThreatArcHUD" then
		screenGui:Destroy()
		screenGui = nil
	end
	initialized = false
end

-- Auto-init only when running inside a live LocalScript environment (Players.LocalPlayer present)
if Players.LocalPlayer then task.defer(function() ThreatArcHUDController.init(nil) end) end

return ThreatArcHUDController
