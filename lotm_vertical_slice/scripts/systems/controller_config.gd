class_name ControllerConfig
extends RefCounted

## Industry-standard gamepad configuration for Legends of the Taros.
##
## Modelled on the controller menus most modern action / shooter / open-world games share
## (separate horizontal & vertical look sensitivity, per-stick invert, inner + outer radial
## deadzones, response curves, trigger activation threshold, vibration intensity, aim assist
## levels, toggle-or-hold sprint / crouch / aim, Southpaw stick swap, flip bumpers & triggers,
## layout presets, glyph style) and on Xbox Accessibility Guideline 107:
##   * every gameplay action can be remapped in-game (not just preset swaps),
##   * X and Y axes can be inverted independently,
##   * sensitivity can be raised AND lowered by at least 50% of the default,
##   * held inputs (sprint / crouch / aim) can be switched to toggles.
## Start (Options/+) and Back (Share/-) stay reserved for menus so the player can never
## lock themselves out of the settings screen.
##
## This file is pure data + math (no scene access) so it is unit-testable headless.

# --- Remappable gameplay actions ------------------------------------------------------
const ACTIONS: Array[String] = [
	"jump", "crouch", "interact", "parry", "dash", "sprint",
	"hotbar_prev", "hotbar_next", "skill_z", "skill_x", "skill_c", "racial",
	"target_lock", "torch", "ping", "haki_armament", "haki_observation"
]

const ACTION_LABELS := {
	"jump": "Jump / Advance Dialogue",
	"crouch": "Crouch",
	"interact": "Interact",
	"parry": "Parry",
	"dash": "Dodge Roll",
	"sprint": "Sprint",
	"hotbar_prev": "Previous Hotbar Slot",
	"hotbar_next": "Next Hotbar Slot",
	"skill_z": "Mastery Skill Z",
	"skill_x": "Mastery Skill X",
	"skill_c": "Mastery Skill C",
	"racial": "Bloodline Ability V",
	"target_lock": "Target Lock-On",
	"torch": "Toggle Torch",
	"ping": "Place Ping",
	"haki_armament": "Armament Haki",
	"haki_observation": "Observation Haki"
}

const UNBOUND := -1
## Start / Back are reserved for the pause + map menus (cannot be rebound).
const RESERVED_BUTTONS: Array[int] = [int(JOY_BUTTON_START), int(JOY_BUTTON_BACK), int(JOY_BUTTON_GUIDE)]

# --- Option lists (index-stable: saved by name, shown in OptionButtons) ---------------
const LAYOUT_PRESETS: Array[String] = ["Default", "Tactical", "Bumper Jumper", "Souls-like"]
const RESPONSE_CURVES: Array[String] = ["Linear", "Dynamic", "Exponential"]
const AIM_ASSIST_LEVELS: Array[String] = ["Off", "Low", "Standard", "Strong"]
const BUTTON_PROMPTS: Array[String] = ["Auto-Detect", "Xbox", "PlayStation", "Nintendo"]
const INPUT_MODES: Array[String] = ["Toggle", "Hold"]

# --- Defaults (research-backed starting points) ---------------------------------------
## Movement stick commonly ships at 5-10% inner deadzone, aim stick at 3-8%;
## raise only if your pad drifts. Outer deadzone 0.95 so full tilt is reachable on worn sticks.
const DEFAULT_LEFT_DEADZONE := 0.10
const DEFAULT_RIGHT_DEADZONE := 0.08
const DEFAULT_OUTER_DEADZONE := 0.95
const DEFAULT_TRIGGER_THRESHOLD := 0.30
const DEFAULT_LOOK_SENS := 1.0       # multiplier, range 0.25 .. 4.0 (>= +/-50% per XAG 107)
const DEFAULT_ADS_SENS := 0.80       # aim-down-sights multiplier on top of look sensitivity
const DEFAULT_VIBRATION := 0.75
const DEFAULT_AIM_ASSIST := "Standard"
const DEFAULT_CURVE := "Dynamic"

static func default_bindings() -> Dictionary:
	return preset_bindings("Default")

## Layout presets. Every preset keeps the same face-button "language" players expect
## (bottom = jump, left = interact) and only moves the actions each genre convention moves.
static func preset_bindings(preset: String) -> Dictionary:
	var b := {
		"jump": int(JOY_BUTTON_A),
		"crouch": int(JOY_BUTTON_B),
		"interact": int(JOY_BUTTON_X),
		"parry": int(JOY_BUTTON_Y),
		"dash": int(JOY_BUTTON_RIGHT_STICK),
		"sprint": int(JOY_BUTTON_LEFT_STICK),
		"hotbar_prev": int(JOY_BUTTON_LEFT_SHOULDER),
		"hotbar_next": int(JOY_BUTTON_RIGHT_SHOULDER),
		"skill_z": int(JOY_BUTTON_DPAD_LEFT),
		"skill_x": int(JOY_BUTTON_DPAD_UP),
		"skill_c": int(JOY_BUTTON_DPAD_RIGHT),
		"racial": int(JOY_BUTTON_DPAD_DOWN),
		"target_lock": UNBOUND,
		"torch": UNBOUND,
		"ping": UNBOUND,
		"haki_armament": int(JOY_BUTTON_PADDLE1),
		"haki_observation": int(JOY_BUTTON_PADDLE2)
	}
	match preset:
		"Tactical":
			# Shooter convention: crouch on R3 so the right thumb never leaves the aim stick.
			b["crouch"] = int(JOY_BUTTON_RIGHT_STICK)
			b["dash"] = int(JOY_BUTTON_B)
		"Bumper Jumper":
			# Jump on LB keeps the right thumb on the camera while airborne.
			b["jump"] = int(JOY_BUTTON_LEFT_SHOULDER)
			b["hotbar_prev"] = int(JOY_BUTTON_A)
		"Souls-like":
			# Action-RPG convention: roll on B/Circle, lock-on on R3.
			b["dash"] = int(JOY_BUTTON_B)
			b["crouch"] = UNBOUND
			b["target_lock"] = int(JOY_BUTTON_RIGHT_STICK)
	return b

## Assign `button` to `action`. If another action already uses that button the two are
## swapped (the convention used by most console games) so nothing silently becomes unbound.
static func rebind(bindings: Dictionary, action: String, button: int) -> Dictionary:
	var out := bindings.duplicate()
	if not ACTIONS.has(action) or RESERVED_BUTTONS.has(button):
		return out
	var previous := int(out.get(action, UNBOUND))
	if button != UNBOUND:
		for other in ACTIONS:
			if other != action and int(out.get(other, UNBOUND)) == button:
				out[other] = previous
	out[action] = button
	return out

static func action_for_button(bindings: Dictionary, button: int) -> String:
	for a in ACTIONS:
		if int(bindings.get(a, UNBOUND)) == button:
			return a
	return ""

## Sanitize a dictionary loaded from disk: unknown actions dropped, reserved buttons
## cleared, missing actions filled from the Default preset.
static func sanitize_bindings(raw: Variant) -> Dictionary:
	var out := default_bindings()
	if raw is Dictionary:
		for a in ACTIONS:
			if (raw as Dictionary).has(a):
				var btn := int((raw as Dictionary)[a])
				out[a] = UNBOUND if (RESERVED_BUTTONS.has(btn) or btn < UNBOUND or btn >= int(JOY_BUTTON_MAX)) else btn
	return out

# --- Stick math ------------------------------------------------------------------------

## Scaled radial deadzone: ignores input inside `inner`, reaches 1.0 at `outer`, and
## rescales in between so there is no "jump" when leaving the deadzone (no axial snapping).
static func apply_radial_deadzone(v: Vector2, inner: float, outer: float) -> Vector2:
	var mag := v.length()
	if mag <= inner or mag <= 0.0001:
		return Vector2.ZERO
	var hi := maxf(outer, inner + 0.01)
	var t := clampf((mag - inner) / (hi - inner), 0.0, 1.0)
	return v / mag * t

## Response curve applied to stick magnitude (direction preserved).
## Linear = 1:1, Dynamic = S-curve (fine control near centre, fast flicks at the edge),
## Exponential = squared (maximum precision for small corrections).
static func apply_response_curve(v: Vector2, curve: String) -> Vector2:
	var mag := v.length()
	if mag <= 0.0001:
		return Vector2.ZERO
	var out_mag := mag
	match curve:
		"Dynamic":
			out_mag = mag * mag * (3.0 - 2.0 * mag)
		"Exponential":
			out_mag = mag * mag
	return v / mag * clampf(out_mag, 0.0, 1.0)

## Full pipeline for one stick.
static func process_stick(raw: Vector2, inner: float, outer: float, curve: String) -> Vector2:
	return apply_response_curve(apply_radial_deadzone(raw, inner, outer), curve)

static func aim_assist_strength(level: String) -> float:
	match level:
		"Low":
			return 0.25
		"Standard":
			return 0.5
		"Strong":
			return 0.8
	return 0.0

# --- Glyphs ------------------------------------------------------------------------------

static func detect_prompt_style(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for key in ["ps3", "ps4", "ps5", "dualsense", "dualshock", "sony", "playstation"]:
		if n.contains(key):
			return "PlayStation"
	for key in ["nintendo", "switch", "pro controller", "joy-con"]:
		if n.contains(key):
			return "Nintendo"
	return "Xbox"

static func button_name(button: int, style: String) -> String:
	if button == UNBOUND:
		return "Unbound"
	var xbox := {
		int(JOY_BUTTON_A): "A", int(JOY_BUTTON_B): "B", int(JOY_BUTTON_X): "X", int(JOY_BUTTON_Y): "Y",
		int(JOY_BUTTON_LEFT_SHOULDER): "LB", int(JOY_BUTTON_RIGHT_SHOULDER): "RB",
		int(JOY_BUTTON_LEFT_STICK): "LS (L3)", int(JOY_BUTTON_RIGHT_STICK): "RS (R3)",
		int(JOY_BUTTON_BACK): "View", int(JOY_BUTTON_START): "Menu"
	}
	var ps := {
		int(JOY_BUTTON_A): "Cross", int(JOY_BUTTON_B): "Circle", int(JOY_BUTTON_X): "Square", int(JOY_BUTTON_Y): "Triangle",
		int(JOY_BUTTON_LEFT_SHOULDER): "L1", int(JOY_BUTTON_RIGHT_SHOULDER): "R1",
		int(JOY_BUTTON_LEFT_STICK): "L3", int(JOY_BUTTON_RIGHT_STICK): "R3",
		int(JOY_BUTTON_BACK): "Create", int(JOY_BUTTON_START): "Options", int(JOY_BUTTON_TOUCHPAD): "Touchpad"
	}
	# Nintendo labels follow physical position (bottom face button is printed "B").
	var nin := {
		int(JOY_BUTTON_A): "B", int(JOY_BUTTON_B): "A", int(JOY_BUTTON_X): "Y", int(JOY_BUTTON_Y): "X",
		int(JOY_BUTTON_LEFT_SHOULDER): "L", int(JOY_BUTTON_RIGHT_SHOULDER): "R",
		int(JOY_BUTTON_LEFT_STICK): "L-Stick", int(JOY_BUTTON_RIGHT_STICK): "R-Stick",
		int(JOY_BUTTON_BACK): "-", int(JOY_BUTTON_START): "+"
	}
	var shared := {
		int(JOY_BUTTON_DPAD_UP): "D-Pad Up", int(JOY_BUTTON_DPAD_DOWN): "D-Pad Down",
		int(JOY_BUTTON_DPAD_LEFT): "D-Pad Left", int(JOY_BUTTON_DPAD_RIGHT): "D-Pad Right",
		int(JOY_BUTTON_PADDLE1): "Paddle 1", int(JOY_BUTTON_PADDLE2): "Paddle 2",
		int(JOY_BUTTON_PADDLE3): "Paddle 3", int(JOY_BUTTON_PADDLE4): "Paddle 4",
		int(JOY_BUTTON_MISC1): "Share/Capture", int(JOY_BUTTON_TOUCHPAD): "Touchpad"
	}
	var table: Dictionary = ps if style == "PlayStation" else (nin if style == "Nintendo" else xbox)
	if table.has(button):
		return String(table[button])
	if shared.has(button):
		return String(shared[button])
	return "Button %d" % button

static func trigger_names(style: String) -> PackedStringArray:
	match style:
		"PlayStation":
			return PackedStringArray(["L2", "R2"])
		"Nintendo":
			return PackedStringArray(["ZL", "ZR"])
	return PackedStringArray(["LT", "RT"])
