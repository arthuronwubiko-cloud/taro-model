--!strict
-- Client-Side Server-Clock Cooldown HUD Controller
--   * Listens to CooldownSync & DevArsenalSync
--   * Renders [ACTIVE] gold border, dark vertical sweep overlay, 0.1s countdown label & ready flash
--   * Enforces stun-aware local throttle (0.08s margin, allows Power Bomb 1.75s counter-buffer <= 0.05s)
--   * Displays [DEV • 0s CD] badge ONLY when server-verified devExempt == true

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type TimerEntry = {
	endServerTime: number,
	totalDuration: number,
	isInUse: boolean,
}

type ButtonBinding = {
	btn: TextButton,
	sweep: Frame,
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

local MATTE_SWEEP_BG = Color3.fromRGB(14, 16, 24)
local MATTE_TEXT = Color3.fromRGB(214, 214, 216)
local MATTE_GOLD = Color3.fromRGB(214, 186, 98)
local MATTE_CRIMSON = Color3.fromRGB(214, 72, 76)
local MATTE_DEV_BG = Color3.fromRGB(42, 34, 62)

local function getServerNow(): number
	if Workspace and type((Workspace :: any).GetServerTimeNow) == "function" then
		return Workspace:GetServerTimeNow()
	end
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

local function refreshDevBadge()
	if devBadge then
		devBadge.Visible = devExempt
	end
end

function CooldownHUDController.setHapticHandler(fn: (string) -> ())
	hapticCallback = fn
end

function CooldownHUDController.isDeveloperExempt(): boolean
	return devExempt
end

function CooldownHUDController.isSimulatingCooldowns(): boolean
	return simulatePlayerCooldowns
end

function CooldownHUDController.updateDevState(snap: any)
	if typeof(snap) ~= "table" then
		return
	end
	if typeof(snap.devCooldownExempt) == "boolean" then
		devExempt = snap.devCooldownExempt
	end
	if typeof(snap.simulatePlayerCooldowns) == "boolean" then
		simulatePlayerCooldowns = snap.simulatePlayerCooldowns
	end
	refreshDevBadge()
end

function CooldownHUDController.updateLayout(compact: boolean)
	if not devBadge then
		return
	end
	devBadge.AnchorPoint = Vector2.new(1, 0)
	if compact then
		-- Fits strictly inside the y:142..163 gap between SkillStackFrame and MobileCluster at 712x324 @ 0.75-1.25x
		devBadge.Position = UDim2.new(1, -4, 0, 143)
		devBadge.Size = UDim2.fromOffset(104, 14)
		devBadge.TextSize = 9
		devBadge.Text = "DEV • 0s CD"
	else
		devBadge.Position = UDim2.new(1, -14, 0, 178)
		devBadge.Size = UDim2.fromOffset(140, 18)
		devBadge.TextSize = 10
		devBadge.Text = "[DEV • 0s CD]"
	end
end

function CooldownHUDController.clearBindings()
	table.clear(bindings)
end

local function buildButtonBinding(btn: TextButton): ButtonBinding
	local existingStroke = btn:FindFirstChildOfClass("UIStroke") :: UIStroke?
	local baseCol = if existingStroke then existingStroke.Color else Color3.fromRGB(98, 112, 148)
	local baseThick = if existingStroke then existingStroke.Thickness else 1.4

	local oldSweep = btn:FindFirstChild("CooldownSweep")
	if oldSweep then oldSweep:Destroy() end
	local oldLbl = btn:FindFirstChild("CooldownText")
	if oldLbl then oldLbl:Destroy() end

	local sweep = Instance.new("Frame")
	sweep.Name = "CooldownSweep"
	sweep.AnchorPoint = Vector2.new(0, 1)
	sweep.Position = UDim2.fromScale(0, 1)
	sweep.Size = UDim2.fromScale(1, 0)
	sweep.BackgroundColor3 = MATTE_SWEEP_BG
	sweep.BackgroundTransparency = 0.35
	sweep.BorderSizePixel = 0
	sweep.Active = false
	sweep.ZIndex = 3
	sweep.Visible = false
	sweep.Parent = btn

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = sweep

	local cdLabel = Instance.new("TextLabel")
	cdLabel.Name = "CooldownText"
	cdLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	cdLabel.Position = UDim2.fromScale(0.5, 0.5)
	cdLabel.Size = UDim2.fromScale(1, 1)
	cdLabel.BackgroundTransparency = 1
	cdLabel.Font = Enum.Font.GothamBlack
	cdLabel.TextSize = 12
	cdLabel.TextStrokeTransparency = 1
	cdLabel.TextColor3 = MATTE_TEXT
	cdLabel.Text = ""
	cdLabel.Active = false
	cdLabel.ZIndex = 4
	cdLabel.Visible = false
	cdLabel.Parent = btn

	return {
		btn = btn,
		sweep = sweep,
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

function CooldownHUDController.clearSecondaryBindings()
	table.clear(secondaryBindings)
end

function CooldownHUDController.registerSecondaryButton(skillUid: string, btn: TextButton)
	table.insert(secondaryBindings, {
		skillUid = skillUid,
		binding = buildButtonBinding(btn),
	})
end

function CooldownHUDController.registerButton(skillUid: string, btn: TextButton)
	bindings[skillUid] = buildButtonBinding(btn)
end

function CooldownHUDController.getRemaining(skillUid: string): number
	if devExempt then
		return 0
	end
	local entry = timers[skillUid]
	if not entry then
		return 0
	end
	return math.max(0, entry.endServerTime - getServerNow())
end

function CooldownHUDController.canAttemptUse(skillUid: string, localStunUntilOsClock: number?): boolean
	if devExempt then
		return true
	end
	local entry = timers[skillUid]
	if not entry then
		return true
	end
	local sNow = getServerNow()
	if sNow >= entry.endServerTime - CooldownConfig.LOCAL_THROTTLE_MARGIN_SEC then
		return true
	end
	-- Stun-aware exception: allow tap through during 1.75s Power Bomb stun for Frame-1 [COUNTER QUEUED]
	if localStunUntilOsClock ~= nil then
		local stunRem = localStunUntilOsClock - os.clock()
		if stunRem > 0 then
			local stunEndServer = sNow + stunRem
			if entry.endServerTime <= stunEndServer + CooldownConfig.BUFFER_ALLOWANCE_SEC then
				return true
			end
		end
	end
	-- Debounced lock feedback + light UIClick haptic + crimson countdown micro-shake
	local osNow = os.clock()
	if (osNow - lastLockTickAt) >= CooldownConfig.LOCK_TICK_DEBOUNCE_SEC then
		lastLockTickAt = osNow
		if hapticCallback then
			pcall(hapticCallback, "UIClick")
		end
		local b = bindings[skillUid]
		if b then
			b.shakeUntil = osNow + 0.16
		end
	end
	return false
end

local function updateSingleBinding(uid: string, b: ButtonBinding, sNow: number, osNow: number)
	local entry = timers[uid]
	local rem = if (not devExempt and entry) then math.max(0, entry.endServerTime - sNow) else 0
	local inUse = (not devExempt and entry ~= nil and entry.isInUse == true)

	if inUse then
		b.sweep.Visible = false
		b.cdLabel.Visible = true
		b.cdLabel.TextColor3 = MATTE_GOLD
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
		b.sweep.Size = UDim2.fromScale(1, frac)
		b.cdLabel.Visible = true
		b.cdLabel.Text = string.format("%.1fs", rem)
		if osNow < b.shakeUntil then
			local ox = math.sin(osNow * 85) * 3
			b.cdLabel.Position = UDim2.new(0.5, ox, 0.5, 0)
			b.cdLabel.TextColor3 = MATTE_CRIMSON
		else
			b.cdLabel.Position = b.origLabelPos
			b.cdLabel.TextColor3 = MATTE_TEXT
		end
		if b.stroke then
			b.stroke.Color = b.baseStrokeColor
			b.stroke.Thickness = b.baseStrokeThickness
		end
	else
		if b.wasCooling then
			b.wasCooling = false
			b.readyFlashUntil = osNow + 0.22
		end
		b.sweep.Visible = false
		b.cdLabel.Visible = false
		b.cdLabel.Position = b.origLabelPos
		if b.stroke then
			if osNow < b.readyFlashUntil then
				b.stroke.Color = MATTE_GOLD
				b.stroke.Thickness = 2.0
			else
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
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.devExempt) == "boolean" then
		devExempt = payload.devExempt
	end
	if typeof(payload.simulatePlayerCooldowns) == "boolean" then
		simulatePlayerCooldowns = payload.simulatePlayerCooldowns
	end
	refreshDevBadge()

	local kind = payload.kind
	if kind == "ClearAll" then
		table.clear(timers)
	elseif kind == "Snapshot" and typeof(payload.timers) == "table" then
		table.clear(timers)
		for uid, entry in pairs(payload.timers) do
			if typeof(uid) == "string" and typeof(entry) == "table" then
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
	elseif kind == "Cooldown" and typeof(payload.skillUid) == "string" then
		timers[payload.skillUid] = {
			endServerTime = tonumber(payload.endServerTime) or 0,
			totalDuration = tonumber(payload.totalDuration) or 0,
			isInUse = false,
		}
	elseif kind == "Cancel" and typeof(payload.skillUid) == "string" then
		timers[payload.skillUid] = {
			endServerTime = tonumber(payload.endServerTime) or 0,
			totalDuration = tonumber(payload.totalDuration) or 0,
			isInUse = false,
		}
	end
	stepVisuals()
end

function CooldownHUDController.init(parentScreenGui: ScreenGui?)
	if parentScreenGui and not devBadge then
		local badge = Instance.new("TextLabel")
		badge.Name = "DevZeroCdBadge"
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -14, 0, 178)
		badge.Size = UDim2.fromOffset(140, 18)
		badge.BackgroundColor3 = MATTE_DEV_BG
		badge.BackgroundTransparency = 0.14
		badge.Font = Enum.Font.GothamBlack
		badge.TextSize = 10
		badge.TextStrokeTransparency = 1
		badge.TextColor3 = Color3.fromRGB(214, 206, 174)
		badge.Text = "[DEV • 0s CD]"
		badge.Visible = devExempt
		badge.ZIndex = 6
		badge.Parent = parentScreenGui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = badge
		makeBorderStroke(badge, MATTE_GOLD, 1.2)
		devBadge = badge
	end
	if initialized then
		refreshDevBadge()
		return
	end
	initialized = true
	Remotes.getEvent("CooldownSync").OnClientEvent:Connect(handleCooldownSync)
	Remotes.getEvent("DevArsenalSync").OnClientEvent:Connect(CooldownHUDController.updateDevState)
	if RunService and RunService.RenderStepped then
		renderConn = RunService.RenderStepped:Connect(stepVisuals)
	end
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
