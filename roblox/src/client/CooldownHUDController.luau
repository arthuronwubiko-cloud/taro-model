--!strict
-- Client-Side Server-Clock Cooldown HUD Controller (T21 Polish)
--   * Listens to CooldownSync & DevArsenalSync
--   * Renders dual-wedge radial pie cooldown sweeps (zero third-party image assets),
--     [ACTIVE] gold border, crisp matte Oklab-derived ready-flash pulse, and 0.1s countdown
--   * Enforces stun-aware local throttle (0.08s margin, allows Power Bomb 1.75s counter-buffer <= 0.05s)
--   * Generous mobile thumb-arc clearance margins & DeviceSafeInsets safe badge placement
--   * Displays [DEV • 0s CD] badge ONLY when server-verified devExempt == true
--   * Enforces matte RGB <= 217, TextStrokeTransparency = 1, ApplyStrokeMode.Border

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end
local function styleTag(inst: Instance?, cls: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then pcall(TarosStyleSheet.tag, inst, cls) end
end
local function styleSetInk(inst: Instance?, color: Color3?)
	if TarosStyleSheet and type(TarosStyleSheet.setSemanticInk) == "function" then pcall(TarosStyleSheet.setSemanticInk, inst, color) end
end

type TimerEntry = {
	endServerTime: number,
	totalDuration: number,
	isInUse: boolean,
}

type ButtonBinding = {
	btn: TextButton,
	sweep: Frame,
	leftWedgeGrad: UIGradient?,
	rightWedgeGrad: UIGradient?,
	verticalFallback: Frame,
	pulseRing: Frame,
	pulseStroke: UIStroke?,
	cdLabel: TextLabel,
	baseStrokeColor: Color3,
	baseStrokeThickness: number,
	stroke: UIStroke?,
	wasCooling: boolean,
	readyFlashUntil: number,
	shakeUntil: number,
	origLabelPos: UDim2,
}

local CooldownHUDController = {}

local timers: { [string]: TimerEntry } = {}
local bindings: { [string]: ButtonBinding } = {}
local secondaryBindings: { { skillUid: string, binding: ButtonBinding } } = {}
local devExempt = false
local simulatePlayerCooldowns = false
local initialized = false
local lastLockTickAt = -10
local devBadge: TextLabel? = nil
local renderConn: RBXScriptConnection? = nil
local hapticCallback: ((string) -> ())? = nil

-- Matte Oklab-derived palette (strictly RGB <= 217, zero Neon/glow)
local MATTE_TEXT = Color3.fromRGB(214, 214, 216)
local MATTE_GOLD = Color3.fromRGB(214, 186, 98)
local MATTE_OKLAB_READY = Color3.fromRGB(188, 214, 168) -- Perceptually balanced matte sage-gold ready pulse
local MATTE_CRIMSON = Color3.fromRGB(214, 72, 76)

local READY_FLASH_DURATION_SEC = 0.42
local COMPACT_BADGE_MARGIN_RIGHT = 6
local COMPACT_BADGE_Y = 144 -- Strictly inside y:142..163 gap clear of SkillStackFrame & MobileCluster thumb arc
local DESKTOP_BADGE_MARGIN_RIGHT = 16
local DESKTOP_BADGE_Y = 178

local function getServerNow(): number
	if Workspace and type((Workspace :: any).GetServerTimeNow) == "function" then return Workspace:GetServerTimeNow() end
	return os.clock()
end

local function makeBorderStroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function lerpColor(a: Color3, b: Color3, t: number): Color3
	local c = math.clamp(t, 0, 1)
	return Color3.new(a.R + (b.R - a.R) * c, a.G + (b.G - a.G) * c, a.B + (b.B - a.B) * c)
end

local function refreshDevBadge()
	if devBadge then devBadge.Visible = devExempt end
end

function CooldownHUDController.setHapticHandler(fn: (string) -> ()) hapticCallback = fn end

function CooldownHUDController.isDeveloperExempt(): boolean return devExempt end

function CooldownHUDController.isSimulatingCooldowns(): boolean return simulatePlayerCooldowns end

function CooldownHUDController.updateDevState(snap: any)
	if typeof(snap) ~= "table" then return end
	if typeof(snap.devCooldownExempt) == "boolean" then devExempt = snap.devCooldownExempt end
	if typeof(snap.simulatePlayerCooldowns) == "boolean" then simulatePlayerCooldowns = snap.simulatePlayerCooldowns end
	refreshDevBadge()
end

function CooldownHUDController.updateLayout(compact: boolean)
	if not devBadge then return end
	devBadge.AnchorPoint = Vector2.new(1, 0)
	if compact then
		-- Generous mobile thumb-arc clearance: tucked between SkillStackFrame (y:50..142) & MobileCluster (bottom 96px)
		devBadge.Position = UDim2.new(1, -COMPACT_BADGE_MARGIN_RIGHT, 0, COMPACT_BADGE_Y)
		devBadge.Size = UDim2.fromOffset(106, 15)
		devBadge.TextSize = 9
		devBadge.Text = "DEV • 0s CD"
	else
		devBadge.Position = UDim2.new(1, -DESKTOP_BADGE_MARGIN_RIGHT, 0, DESKTOP_BADGE_Y)
		devBadge.Size = UDim2.fromOffset(142, 18)
		devBadge.TextSize = 10
		devBadge.Text = "[DEV • 0s CD]"
	end
end

function CooldownHUDController.clearBindings() table.clear(bindings) end

local function buildRadialHalf(parent: Frame, name: string, isLeft: boolean): UIGradient?
	local clip = Instance.new("Frame")
	clip.Name = name
	clip.Position = if isLeft then UDim2.fromScale(0, 0) else UDim2.fromScale(0.5, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ClipsDescendants = true
	clip.Active = false
	clip.ZIndex = 3
	clip.Parent = parent

	-- Oversized square disc centered on the seam edge so rotated semicircle fills cleanly with zero corner gap
	local wedge = Instance.new("Frame")
	wedge.Name = name .. "Wedge"
	wedge.AnchorPoint = Vector2.new(0.5, 0.5)
	wedge.Position = if isLeft then UDim2.fromScale(1, 0.5) else UDim2.fromScale(0, 0.5)
	wedge.Size = UDim2.fromScale(2.85, 1.45)
	wedge.BackgroundTransparency = 0.28
	wedge.BorderSizePixel = 0
	wedge.Active = false
	styleTag(wedge, "TarosCooldownWedge")
	wedge.ZIndex = 3
	wedge.Parent = clip

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = wedge

	local grad: UIGradient? = nil
	pcall(function()
		local g = Instance.new("UIGradient")
		g.Name = name .. "SweepGradient"
		g.Rotation = 0
		-- Sharp semicircle step mask: opaque on the wedge half, transparent on the swept half
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if isLeft then 1 else 0),
			NumberSequenceKeypoint.new(0.499, if isLeft then 1 else 0),
			NumberSequenceKeypoint.new(0.501, if isLeft then 0 else 1),
			NumberSequenceKeypoint.new(1, if isLeft then 0 else 1),
		})
		g.Parent = wedge
		grad = g
	end)

	return grad
end

local function buildButtonBinding(btn: TextButton): ButtonBinding
	local existingStroke = btn:FindFirstChildOfClass("UIStroke") :: UIStroke?
	local baseCol = if existingStroke then existingStroke.Color else Color3.fromRGB(98, 112, 148)
	local baseThick = if existingStroke then existingStroke.Thickness else 1.4

	for _, oldName in ipairs({ "CooldownSweep", "CooldownText", "ReadyFlashRing" }) do
		local old = btn:FindFirstChild(oldName)
		if old then old:Destroy() end
	end

	-- Root overlay retains exact name "CooldownSweep" for backward compatibility with live specs
	local sweep = Instance.new("Frame")
	sweep.Name = "CooldownSweep"
	sweep.AnchorPoint = Vector2.new(0, 0)
	sweep.Position = UDim2.fromScale(0, 0)
	sweep.Size = UDim2.fromScale(1, 1)
	sweep.BackgroundTransparency = 0.72
	styleTag(sweep, "TarosCooldownBg")
	sweep.BorderSizePixel = 0
	sweep.ClipsDescendants = true
	sweep.Active = false
	sweep.ZIndex = 3
	sweep.Visible = false
	sweep.Parent = btn

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = sweep

	-- Dual-wedge radial pie sweep (right semicircle covers 0..180 deg, left covers 180..360 deg)
	local rightGrad = buildRadialHalf(sweep, "RightHalf", false)
	local leftGrad = buildRadialHalf(sweep, "LeftHalf", true)

	-- Subtle vertical progress strip along the bottom edge (doubles as fallback if UIGradient absent)
	local vertBar = Instance.new("Frame")
	vertBar.Name = "VerticalProgressTrim"
	vertBar.AnchorPoint = Vector2.new(0, 1)
	vertBar.Position = UDim2.fromScale(0, 1)
	vertBar.Size = UDim2.new(1, 0, 0, 3)
	vertBar.BackgroundTransparency = 0.25
	styleTag(vertBar, "TarosCooldownBar")
	vertBar.BorderSizePixel = 0
	vertBar.Active = false
	vertBar.ZIndex = 4
	vertBar.Parent = sweep

	-- Matte Oklab-derived ready-flash pulse ring (Border stroke only, zero glow)
	local pulseRing = Instance.new("Frame")
	pulseRing.Name = "ReadyFlashRing"
	pulseRing.AnchorPoint = Vector2.new(0.5, 0.5)
	pulseRing.Position = UDim2.fromScale(0.5, 0.5)
	pulseRing.Size = UDim2.fromScale(1, 1)
	pulseRing.BackgroundTransparency = 1
	pulseRing.BorderSizePixel = 0
	pulseRing.Active = false
	pulseRing.ZIndex = 5
	pulseRing.Visible = false
	pulseRing.Parent = btn
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 7)
	pc.Parent = pulseRing
	local pulseStroke = makeBorderStroke(pulseRing, MATTE_OKLAB_READY, 2.2)

	local cdLabel = Instance.new("TextLabel")
	cdLabel.Name = "CooldownText"
	cdLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	cdLabel.Position = UDim2.fromScale(0.5, 0.5)
	cdLabel.Size = UDim2.fromScale(1, 1)
	cdLabel.BackgroundTransparency = 1
	cdLabel.TextSize = 12
	cdLabel.TextStrokeTransparency = 1
	cdLabel.Text = ""
	styleTag(cdLabel, "TarosTitleInk")
	cdLabel.Active = false
	cdLabel.ZIndex = 6
	cdLabel.Visible = false
	cdLabel.Parent = btn

	return {
		btn = btn,
		sweep = sweep,
		leftWedgeGrad = leftGrad,
		rightWedgeGrad = rightGrad,
		verticalFallback = vertBar,
		pulseRing = pulseRing,
		pulseStroke = pulseStroke,
		cdLabel = cdLabel,
		baseStrokeColor = baseCol,
		baseStrokeThickness = baseThick,
		stroke = existingStroke,
		wasCooling = false,
		readyFlashUntil = 0,
		shakeUntil = 0,
		origLabelPos = cdLabel.Position,
	}
end

function CooldownHUDController.clearSecondaryBindings() table.clear(secondaryBindings) end

function CooldownHUDController.registerSecondaryButton(skillUid: string, btn: TextButton)
	table.insert(secondaryBindings, {
		skillUid = skillUid,
		binding = buildButtonBinding(btn),
	})
end

function CooldownHUDController.registerButton(skillUid: string, btn: TextButton) bindings[skillUid] = buildButtonBinding(btn) end

function CooldownHUDController.getRemaining(skillUid: string): number
	if devExempt then return 0 end
	local entry = timers[skillUid]
	if not entry then return 0 end
	return math.max(0, entry.endServerTime - getServerNow())
end

function CooldownHUDController.canAttemptUse(skillUid: string, localStunUntilOsClock: number?): boolean
	if devExempt then return true end
	local entry = timers[skillUid]
	if not entry then return true end
	local sNow = getServerNow()
	if sNow >= entry.endServerTime - CooldownConfig.LOCAL_THROTTLE_MARGIN_SEC then return true end
	-- Stun-aware exception: allow tap through during 1.75s Power Bomb stun for Frame-1 [COUNTER QUEUED]
	if localStunUntilOsClock ~= nil then
		local stunRem = localStunUntilOsClock - os.clock()
		if stunRem > 0 then
			local stunEndServer = sNow + stunRem
			if entry.endServerTime <= stunEndServer + CooldownConfig.BUFFER_ALLOWANCE_SEC then return true end
		end
	end
	-- Debounced lock feedback + light UIClick haptic + crimson countdown micro-shake
	local osNow = os.clock()
	if (osNow - lastLockTickAt) >= CooldownConfig.LOCK_TICK_DEBOUNCE_SEC then
		lastLockTickAt = osNow
		if hapticCallback then pcall(hapticCallback, "UIClick") end
		local b = bindings[skillUid]
		if b then b.shakeUntil = osNow + 0.16 end
	end
	return false
end

local function updateRadialWedges(b: ButtonBinding, fracRemaining: number)
	local angle = math.clamp(fracRemaining, 0, 1) * 360
	if b.rightWedgeGrad then b.rightWedgeGrad.Rotation = math.clamp(angle, 0, 180) end
	if b.leftWedgeGrad then b.leftWedgeGrad.Rotation = math.clamp(angle - 180, 0, 180) end
	b.verticalFallback.Size = UDim2.new(math.clamp(fracRemaining, 0, 1), 0, 0, 3)
end

local function updateSingleBinding(uid: string, b: ButtonBinding, sNow: number, osNow: number)
	local entry = timers[uid]
	local rem = if not devExempt and entry then math.max(0, entry.endServerTime - sNow) else 0
	local inUse = (not devExempt and entry ~= nil and entry.isInUse == true)

	if inUse then
		b.sweep.Visible = false
		b.pulseRing.Visible = false
		b.cdLabel.Visible = true
		styleSetInk(b.cdLabel, MATTE_GOLD)
		b.cdLabel.Text = "ACTIVE"
		b.cdLabel.Position = b.origLabelPos
		if b.stroke then
			b.stroke.Color = MATTE_GOLD
			b.stroke.Thickness = math.max(b.baseStrokeThickness, 2.0)
		end
		b.wasCooling = false
	elseif rem > 0 and entry then
		b.wasCooling = true
		local frac = if entry.totalDuration > 0 then math.clamp(rem / entry.totalDuration, 0, 1) else 0
		b.sweep.Visible = true
		b.pulseRing.Visible = false
		updateRadialWedges(b, frac)
		b.cdLabel.Visible = true
		b.cdLabel.Text = string.format("%.1fs", rem)
		if osNow < b.shakeUntil then
			local ox = math.sin(osNow * 85) * 3
			b.cdLabel.Position = UDim2.new(0.5, ox, 0.5, 0)
			styleSetInk(b.cdLabel, MATTE_CRIMSON)
		else
			b.cdLabel.Position = b.origLabelPos
			styleSetInk(b.cdLabel, MATTE_TEXT)
		end
		if b.stroke then
			b.stroke.Color = b.baseStrokeColor
			b.stroke.Thickness = b.baseStrokeThickness
		end
	else
		if b.wasCooling then
			b.wasCooling = false
			b.readyFlashUntil = osNow + READY_FLASH_DURATION_SEC
			if hapticCallback then pcall(hapticCallback, "UIClick") end
		end
		b.sweep.Visible = false
		b.cdLabel.Visible = false
		b.cdLabel.Position = b.origLabelPos

		local flashRem = b.readyFlashUntil - osNow
		if flashRem > 0 then
			local progress = 1 - math.clamp(flashRem / READY_FLASH_DURATION_SEC, 0, 1)
			local eased = math.sin(progress * math.pi * 0.5)
			local ringScale = 1.0 + eased * 0.14
			b.pulseRing.Visible = true
			b.pulseRing.Size = UDim2.fromScale(ringScale, ringScale)
			if b.pulseStroke then
				b.pulseStroke.Color = lerpColor(MATTE_OKLAB_READY, MATTE_GOLD, eased)
				b.pulseStroke.Transparency = eased
				b.pulseStroke.Thickness = 2.4 - eased * 1.1
			end
			if b.stroke then
				b.stroke.Color = lerpColor(MATTE_OKLAB_READY, b.baseStrokeColor, eased)
				b.stroke.Thickness = b.baseStrokeThickness + (1 - eased) * 0.9
			end
		else
			b.pulseRing.Visible = false
			if b.stroke then
				b.stroke.Color = b.baseStrokeColor
				b.stroke.Thickness = b.baseStrokeThickness
			end
		end
	end
end

local function stepVisuals()
	local sNow = getServerNow()
	local osNow = os.clock()

	for uid, b in pairs(bindings) do
		if not b.btn.Parent then
			bindings[uid] = nil
			continue
		end
		updateSingleBinding(uid, b, sNow, osNow)
	end

	for i = #secondaryBindings, 1, -1 do
		local rec = secondaryBindings[i]
		if not rec.binding.btn.Parent then
			table.remove(secondaryBindings, i)
			continue
		end
		updateSingleBinding(rec.skillUid, rec.binding, sNow, osNow)
	end
end

local function handleCooldownSync(payload: any)
	if typeof(payload) ~= "table" then return end
	if typeof(payload.devExempt) == "boolean" then devExempt = payload.devExempt end
	if typeof(payload.simulatePlayerCooldowns) == "boolean" then simulatePlayerCooldowns = payload.simulatePlayerCooldowns end
	refreshDevBadge()

	local kind = payload.kind
	if kind == "ClearAll" then
		table.clear(timers)
	elseif kind == "Snapshot" and typeof(payload.timers) == "table" then
		table.clear(timers)
		for uid, entryRaw in pairs(payload.timers) do
			if typeof(uid) == "string" and typeof(entryRaw) == "table" then
				local entry = entryRaw :: { [string]: any }
				timers[uid] = {
					endServerTime = tonumber(entry.endServerTime) or 0,
					totalDuration = tonumber(entry.totalDuration) or 0,
					isInUse = entry.isInUse == true,
				}
			end
		end
	elseif kind == "InUse" and typeof(payload.skillUid) == "string" then
		local prev = timers[payload.skillUid]
		timers[payload.skillUid] = {
			endServerTime = if prev then prev.endServerTime else 0,
			totalDuration = if prev then prev.totalDuration else 0,
			isInUse = true,
		}
	elseif (kind == "Cooldown" or kind == "Cancel") and typeof(payload.skillUid) == "string" then
		timers[payload.skillUid] = {
			endServerTime = tonumber(payload.endServerTime) or 0,
			totalDuration = tonumber(payload.totalDuration) or 0,
			isInUse = false,
		}
	end
	stepVisuals()
end

function CooldownHUDController.init(parentScreenGui: ScreenGui?)
	if parentScreenGui then
		pcall(function() parentScreenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end)
		if not devBadge then
			local badge = Instance.new("TextLabel")
			badge.Name = "DevZeroCdBadge"
			badge.AnchorPoint = Vector2.new(1, 0)
			badge.Position = UDim2.new(1, -DESKTOP_BADGE_MARGIN_RIGHT, 0, DESKTOP_BADGE_Y)
			badge.Size = UDim2.fromOffset(142, 18)
			badge.BackgroundTransparency = 0.14
			badge.TextSize = 10
			badge.TextStrokeTransparency = 1
			badge.Text = "[DEV • 0s CD]"
			badge.Visible = devExempt
			badge.ZIndex = 6
			styleTag(badge, "TarosBannerDark")
			styleTag(badge, "TarosTitleGold")
			styleSetInk(badge, Color3.fromRGB(214, 206, 174))
			badge.Parent = parentScreenGui
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 4)
			corner.Parent = badge
			makeBorderStroke(badge, MATTE_GOLD, 1.2)
			devBadge = badge
		end
	end
	if initialized then
		refreshDevBadge()
		return
	end
	initialized = true
	Remotes.getEvent("CooldownSync").OnClientEvent:Connect(handleCooldownSync)
	Remotes.getEvent("DevArsenalSync").OnClientEvent:Connect(CooldownHUDController.updateDevState)
	if RunService and RunService.RenderStepped then renderConn = RunService.RenderStepped:Connect(stepVisuals) end
end

function CooldownHUDController.destroy()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	table.clear(bindings)
	table.clear(secondaryBindings)
end

return CooldownHUDController
