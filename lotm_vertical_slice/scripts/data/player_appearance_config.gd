class_name PlayerAppearanceConfig
extends Resource

## Typed appearance and customization state replacing untyped Dictionary .get() lookups.

@export var body_type: String = "male"
@export var race: String = "Human"
@export var culture: String = ""
@export var attire: String = ""
@export var face_key: String = "Face 01 · Noble Balanced"
@export var facial_feature: String = "None"
@export var eye_key: String = ""
@export var skin_key: String = ""
@export var hair_style: String = "Victorian Swept"
@export var hair_col_key: String = ""
@export var build_key: String = ""
@export var palette_key: String = "Midnight Victorian"
@export var headgear: String = "None"

@export var skin_color: Color = Color(0.38, 0.24, 0.16)
@export var hair_color: Color = Color(0.08, 0.08, 0.10)
@export var eye_color: Color = Color(0.95, 0.78, 0.28)
@export var build_scale: Vector3 = Vector3.ONE
@export var coat_color: Color = Color(0.14, 0.17, 0.25)
@export var accent_color: Color = Color(0.78, 0.64, 0.26)
@export var face_head_scale: Vector3 = Vector3.ONE
@export var face_brow_y: float = 1.71
@export var face_eye_size: float = 0.029

static func normalize_body_type(raw_type: String) -> String:
	var low: String = raw_type.strip_edges().to_lower()
	return "female" if low == "female" else "male"

static func from_keys_dict(
	state: Dictionary,
	fallback_body: String = "male",
	fallback_race: String = "Human",
	fallback_culture: String = "",
	fallback_attire: String = ""
) -> PlayerAppearanceConfig:
	var cfg := PlayerAppearanceConfig.new()
	var default_eye_key: String = String(GameCatalog.EYE_COLORS.keys()[0])
	var default_skin_key: String = String(GameCatalog.ARK_ANIME_SKIN_TONES.keys()[0])
	var default_hair_key: String = String(GameCatalog.ARK_ANIME_HAIR_COLORS.keys()[0])
	var default_build_key: String = String(GameCatalog.ARK_ANIME_BUILD_PRESETS.keys()[0])

	cfg.face_key = String(state.get("face_key", "Face 01 · Noble Balanced"))
	cfg.facial_feature = String(state.get("facial_feature", "None"))
	cfg.eye_key = String(state.get("eye_key", default_eye_key))
	cfg.skin_key = String(state.get("skin_key", default_skin_key))
	cfg.hair_style = String(state.get("hair_style", "Victorian Swept"))
	cfg.hair_col_key = String(state.get("hair_col_key", default_hair_key))
	cfg.build_key = String(state.get("build_key", default_build_key))
	cfg.palette_key = String(state.get("palette_key", "Midnight Victorian"))
	cfg.headgear = String(state.get("headgear", "None"))
	cfg.race = String(state.get("race", fallback_race))
	cfg.body_type = normalize_body_type(String(state.get("body_type", fallback_body)))
	cfg.culture = String(state.get("culture", fallback_culture))
	cfg.attire = String(state.get("attire", fallback_attire))
	cfg.resolve_catalog_values()
	return cfg

static func from_full_dict(raw_cfg: Dictionary, prev: PlayerAppearanceConfig = null) -> PlayerAppearanceConfig:
	var cfg := PlayerAppearanceConfig.new()
	if raw_cfg.has("state") and raw_cfg["state"] is Dictionary:
		var st: Dictionary = raw_cfg["state"] as Dictionary
		cfg = from_keys_dict(
			st,
			prev.body_type if prev != null else "male",
			prev.race if prev != null else "Human",
			prev.culture if prev != null else "",
			prev.attire if prev != null else ""
		)
	elif prev != null:
		cfg.face_key = prev.face_key
		cfg.facial_feature = prev.facial_feature
		cfg.eye_key = prev.eye_key
		cfg.skin_key = prev.skin_key
		cfg.hair_style = prev.hair_style
		cfg.hair_col_key = prev.hair_col_key
		cfg.build_key = prev.build_key
		cfg.palette_key = prev.palette_key
		cfg.headgear = prev.headgear
		cfg.race = prev.race
		cfg.body_type = prev.body_type
		cfg.culture = prev.culture
		cfg.attire = prev.attire

	if raw_cfg.has("race"):
		cfg.race = String(raw_cfg["race"])
	cfg.body_type = normalize_body_type(String(raw_cfg.get("body_type", cfg.body_type)))
	if raw_cfg.has("culture"):
		cfg.culture = String(raw_cfg["culture"])
	if raw_cfg.has("attire"):
		cfg.attire = String(raw_cfg["attire"])

	cfg.skin_color = raw_cfg.get("skin", cfg.skin_color) as Color
	cfg.hair_color = raw_cfg.get("hair_color", cfg.hair_color) as Color
	cfg.hair_style = String(raw_cfg.get("hair_style", cfg.hair_style))
	cfg.eye_color = raw_cfg.get("eye_color", cfg.eye_color) as Color
	cfg.build_scale = raw_cfg.get("build", cfg.build_scale) as Vector3
	cfg.headgear = String(raw_cfg.get("headgear", cfg.headgear))
	cfg.facial_feature = String(raw_cfg.get("facial_feature", cfg.facial_feature))

	var default_face: Dictionary = GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"] as Dictionary
	var face: Dictionary = raw_cfg.get("face", default_face) as Dictionary
	cfg.face_head_scale = face.get("head_scale", Vector3.ONE) as Vector3
	cfg.face_brow_y = float(face.get("brow_y", 1.71))
	cfg.face_eye_size = float(face.get("eye_size", 0.029))

	var default_pal: Dictionary = GameCatalog.OUTFIT_PALETTES["Midnight Victorian"] as Dictionary
	var palette: Dictionary = raw_cfg.get("palette", default_pal) as Dictionary
	cfg.coat_color = Color(palette.get("coat", Color(0.14, 0.17, 0.25)))
	cfg.accent_color = Color(palette.get("accent", Color(0.78, 0.64, 0.26)))
	return cfg

func resolve_catalog_values() -> void:
	var default_face: Dictionary = GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"] as Dictionary
	var face: Dictionary = GameCatalog.HOGWARTS_FACE_PRESETS.get(face_key, default_face) as Dictionary
	face_head_scale = face.get("head_scale", Vector3.ONE) as Vector3
	face_brow_y = float(face.get("brow_y", 1.71))
	face_eye_size = float(face.get("eye_size", 0.029))

	eye_color = GameCatalog.EYE_COLORS.get(eye_key, Color(0.95, 0.78, 0.28)) as Color
	skin_color = GameCatalog.ARK_ANIME_SKIN_TONES.get(skin_key, Color(0.38, 0.24, 0.16)) as Color
	hair_color = GameCatalog.ARK_ANIME_HAIR_COLORS.get(hair_col_key, Color(0.08, 0.08, 0.10)) as Color
	build_scale = GameCatalog.ARK_ANIME_BUILD_PRESETS.get(build_key, Vector3.ONE) as Vector3

	var default_pal: Dictionary = GameCatalog.OUTFIT_PALETTES["Midnight Victorian"] as Dictionary
	var palette: Dictionary = GameCatalog.OUTFIT_PALETTES.get(palette_key, default_pal) as Dictionary
	coat_color = Color(palette.get("coat", Color(0.14, 0.17, 0.25)))
	accent_color = Color(palette.get("accent", Color(0.78, 0.64, 0.26)))

func to_state_dict() -> Dictionary:
	var out := {
		"face_key": face_key,
		"facial_feature": facial_feature,
		"eye_key": eye_key,
		"skin_key": skin_key,
		"hair_style": hair_style,
		"hair_col_key": hair_col_key,
		"build_key": build_key,
		"palette_key": palette_key,
		"headgear": headgear,
		"race": race,
		"body_type": body_type
	}
	if not culture.is_empty():
		out["culture"] = culture
	if not attire.is_empty():
		out["attire"] = attire
	return out

func to_face_dict() -> Dictionary:
	return {
		"head_scale": face_head_scale,
		"brow_y": face_brow_y,
		"eye_size": face_eye_size
	}

func to_full_dict() -> Dictionary:
	return {
		"state": to_state_dict(),
		"body_type": body_type,
		"culture": culture,
		"attire": attire,
		"face": to_face_dict(),
		"facial_feature": facial_feature,
		"eye_color": eye_color,
		"skin": skin_color,
		"hair_style": hair_style,
		"hair_color": hair_color,
		"build": build_scale,
		"palette": {"coat": coat_color, "accent": accent_color},
		"headgear": headgear,
		"race": race
	}
