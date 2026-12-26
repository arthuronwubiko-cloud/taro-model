--!strict
-- Shared Easy-to-Use Controller / Gamepad Comfort Configuration & Pure Resolvers
-- Zero runtime RobloxScriptSecurity writes; pure math/sanitizers safe in headless Luau VMs.

export type ControllerSkillMode = "Diamond" | "Radial"
export type ControllerAssistMode = "Assisted" | "Manual"
export type NavalSideFilter = "Bow" | "Port" | "Starboard" | "All"
export type SkillSlotKey = "Z" | "X" | "C" | "V" | "F" | "G"

local GamepadComfortConfig = {}

GamepadComfortConfig.STICK_DEADZONE = 0.14
GamepadComfortConfig.AUTO_SPRINT_TILT = 0.78
GamepadComfortConfig.AUTO_SPRINT_RELEASE_TILT = 0.45
GamepadComfortConfig.HOLD_COMBO_INTERVAL_SEC = 0.24

GamepadComfortConfig.PARRY_TAP_MAX_SEC = 0.22
GamepadComfortConfig.DPAD_HOLD_SEC = 0.32
GamepadComfortConfig.REPAIR_HOLD_SEC = 0.45

GamepadComfortConfig.MELEE_ASSIST_RANGE = 28
GamepadComfortConfig.MELEE_ASSIST_CONE_DEG = 55
GamepadComfortConfig.LOCK_ON_RANGE = 160
GamepadComfortConfig.LOCK_SWAP_DEADZONE = 0.65
GamepadComfortConfig.LOCK_SWAP_COOLDOWN_SEC = 0.28

GamepadComfortConfig.GRAPPLE_SCAN_RANGE = 240
GamepadComfortConfig.GRAPPLE_MAGNET_RADIUS = 6.0
GamepadComfortConfig.SEAWATER_RESCUE_Y_THRESHOLD = 18

GamepadComfortConfig.AIM_SLOWDOWN_MULT = 0.75
GamepadComfortConfig.AIM_SLOWDOWN_RANGE = 150
GamepadComfortConfig.LOCK_MAGNETISM_DEG = 4.0

GamepadComfortConfig.BOW_ARC_DEG = 40
GamepadComfortConfig.WELCOME_STRIP_SEC = 5.0

GamepadComfortConfig.DEFAULT_SKILL_MODE = "Diamond" :: ControllerSkillMode
GamepadComfortConfig.DEFAULT_ASSIST_MODE = "Assisted" :: ControllerAssistMode
GamepadComfortConfig.DEFAULT_HAPTIC_STRENGTH = 1.0

GamepadComfortConfig.HAPTIC_PRESETS = { 0, 25, 50, 75, 100 }
GamepadComfortConfig.CRUISE_CYCLE = { 1.0, 0.5, 0.0 }
GamepadComfortConfig.CRUISE_LABELS = {
	[1.0] = "CRUISE: FULL AHEAD",
	[0.5] = "CRUISE: HALF AHEAD",
	[0.0] = "CRUISE: OFF",
}

GamepadComfortConfig.DIAMOND_ORDER = {
	{ key = "Z" :: SkillSlotKey, buttonName = "ButtonX", label = "X" },
	{ key = "X" :: SkillSlotKey, buttonName = "ButtonY", label = "Y" },
	{ key = "C" :: SkillSlotKey, buttonName = "ButtonB", label = "B" },
	{ key = "V" :: SkillSlotKey, buttonName = "ButtonA", label = "A" },
	{ key = "F" :: SkillSlotKey, buttonName = "ButtonR1", label = "R1" },
	{ key = "G" :: SkillSlotKey, buttonName = "ButtonR2", label = "R2" },
}

-- 6 radial sectors covering 360 deg (60 deg each) starting from top (Y+) going clockwise
local RADIAL_SLICES: { SkillSlotKey } = { "X", "F", "C", "V", "Z", "G" }
GamepadComfortConfig.RADIAL_SLICES = RADIAL_SLICES

function GamepadComfortConfig.sanitizeSkillMode(raw: any): ControllerSkillMode
	if raw == "Radial" then
		return "Radial"
	end
	return "Diamond"
end

function GamepadComfortConfig.sanitizeAssistMode(raw: any): ControllerAssistMode
	if raw == "Manual" then
		return "Manual"
	end
	return "Assisted"
end

function GamepadComfortConfig.sanitizeHapticStrength(raw: any): number
	local n = tonumber(raw)
	if not n or n ~= n then
		return GamepadComfortConfig.DEFAULT_HAPTIC_STRENGTH
	end
	if n > 1.0 then
		-- Accept integer percent values (0..100) safely if ever passed
		n = n / 100
	end
	return math.clamp(n, 0, 1)
end

function GamepadComfortConfig.sanitizeCruiseMode(raw: any): number
	local n = tonumber(raw)
	if not n or n ~= n then
		return 0
	end
	if n >= 0.75 then
		return 1.0
	elseif n >= 0.25 then
		return 0.5
	end
	return 0
end

function GamepadComfortConfig.nextCruiseMode(current: number): number
	local cur = GamepadComfortConfig.sanitizeCruiseMode(current)
	if cur <= 0 then
		return 1.0
	elseif cur >= 0.99 then
		return 0.5
	end
	return 0
end

function GamepadComfortConfig.applyRadialDeadzone(x: number, y: number, deadzone: number?): (number, number)
	local dz = deadzone or GamepadComfortConfig.STICK_DEADZONE
	local mag = math.sqrt(x * x + y * y)
	if mag <= dz or mag < 1e-6 then
		return 0, 0
	end
	local scaled = math.clamp((mag - dz) / math.max(1e-4, 1 - dz), 0, 1)
	local nx = (x / mag) * scaled
	local ny = (y / mag) * scaled
	return nx, ny
end

-- Camera-smart one-trigger gunnery: -40..+40 deg of bow -> Bow, < -40 -> Port, > +40 -> Starboard
function GamepadComfortConfig.resolveCameraSideFilter(shipForward: Vector3, shipRight: Vector3, camLook: Vector3): NavalSideFilter
	local f = Vector3.new(shipForward.X, 0, shipForward.Z)
	local r = Vector3.new(shipRight.X, 0, shipRight.Z)
	local c = Vector3.new(camLook.X, 0, camLook.Z)
	if f.Magnitude < 1e-4 or c.Magnitude < 1e-4 then
		return "Bow"
	end
	f = f.Unit
	c = c.Unit
	if r.Magnitude < 1e-4 then
		r = Vector3.new(-f.Z, 0, f.X)
	else
		r = r.Unit
	end
	local fwdDot = math.clamp(c:Dot(f), -1, 1)
	local rightDot = math.clamp(c:Dot(r), -1, 1)
	local angleDeg = math.deg(math.atan2(rightDot, fwdDot))
	if math.abs(angleDeg) <= GamepadComfortConfig.BOW_ARC_DEG then
		return "Bow"
	elseif angleDeg < 0 then
		return "Port"
	end
	return "Starboard"
end

-- 6-slice radial wheel resolver from right-stick (x, y); nil inside deadzone
function GamepadComfortConfig.resolveRadialSlice(x: number, y: number): SkillSlotKey?
	local dx, dy = GamepadComfortConfig.applyRadialDeadzone(x, y, 0.28)
	if dx == 0 and dy == 0 then
		return nil
	end
	-- Angle clockwise from top (+Y)
	local deg = math.deg(math.atan2(dx, dy))
	if deg < 0 then
		deg += 360
	end
	local idx = (math.floor((deg + 30) / 60) % 6) + 1
	return RADIAL_SLICES[idx]
end

return GamepadComfortConfig
