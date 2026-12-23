class_name FeatureFlagsSystem
extends Node

## Phase 4: Offline-First Feature Flags & Balance Config System.
## Works 100% offline with safe defaults. Optionally supports loading a static
## JSON manifest hosted for free on Vercel (site/config/flags.json) when online
## sync is explicitly enabled—zero backend credentials or servers required.

signal flags_updated(source: String, active_flags: Dictionary)

const DEFAULT_VERCEL_FLAGS_URL := "https://taro-model.vercel.app/config/flags.json"

const DEFAULT_FLAGS := {
	"schema_version": 1,
	"offline_only": true,
	"progressive_disclosure_enabled": true,
	"boss_hp_mult": 1.0,
	"xp_gain_mult": 1.0,
	"posture_damage_mult": 1.0,
	"squad_max_tokens": 2,
	"seasonal_event": "none",
}

var flags: Dictionary = {}
var last_source: String = "offline_defaults"


func _init() -> void:
	reset_to_defaults()


func reset_to_defaults() -> void:
	flags = DEFAULT_FLAGS.duplicate(true)
	last_source = "offline_defaults"


func get_flag(key: String, fallback: Variant = null) -> Variant:
	if flags.has(key):
		return flags[key]
	if DEFAULT_FLAGS.has(key):
		return DEFAULT_FLAGS[key]
	return fallback


func get_float(key: String, fallback: float = 1.0) -> float:
	return float(get_flag(key, fallback))


func get_int(key: String, fallback: int = 0) -> int:
	return int(get_flag(key, fallback))


func get_bool(key: String, fallback: bool = false) -> bool:
	return bool(get_flag(key, fallback))


func apply_remote_json(json_text: String, source_label: String = "vercel_static_flags") -> bool:
	if json_text.strip_edges().is_empty():
		return false
	var parser := JSON.new()
	if parser.parse(json_text) != OK:
		return false
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return false
	var raw: Dictionary = parsed as Dictionary
	var next_flags: Dictionary = DEFAULT_FLAGS.duplicate(true)

	if raw.has("progressive_disclosure_enabled"):
		next_flags["progressive_disclosure_enabled"] = bool(raw["progressive_disclosure_enabled"])
	if raw.has("boss_hp_mult"):
		next_flags["boss_hp_mult"] = clampf(float(raw["boss_hp_mult"]), 0.5, 3.0)
	if raw.has("xp_gain_mult"):
		next_flags["xp_gain_mult"] = clampf(float(raw["xp_gain_mult"]), 0.5, 5.0)
	if raw.has("posture_damage_mult"):
		next_flags["posture_damage_mult"] = clampf(float(raw["posture_damage_mult"]), 0.5, 2.5)
	if raw.has("squad_max_tokens"):
		next_flags["squad_max_tokens"] = clampi(int(raw["squad_max_tokens"]), 1, 4)
	if raw.has("seasonal_event"):
		var ev: String = String(raw["seasonal_event"]).strip_edges().to_lower()
		if ev in ["none", "starfall_festival", "solstice_hunt", "harvest_moon"]:
			next_flags["seasonal_event"] = ev

	flags = next_flags
	last_source = source_label
	CombatSquadDirector.get_director().max_tokens = get_int("squad_max_tokens", 2)
	flags_updated.emit(last_source, flags.duplicate(true))
	return true
