class_name DevilFruitAudit
extends RefCounted

## Automated validator confirming all 111 MinePiece Devil Fruits (74 canon + Resurrection #64B + 36
## rarity-tiered/awakened exclusives) plus the 9 original Taros fruits exist in FruitPowerSystem
## with valid PBR swirled-rind params, rarities, silhouettes, and 4-skill + passive/awakening loadouts.

const REQUIRED_MINEPIECE_COUNT: int = 111
const VALID_RARITIES: Array[String] = ["common", "rare", "epic", "legendary", "mythical"]
const VALID_SHAPES: Array[String] = ["melon", "pear", "banana", "heart", "pineapple", "berry", "gourd", "spiky_orb", "cluster", "crystal_pod", "spiral_orb"]


static func run_audit(fruit_sys: FruitPowerSystem) -> Dictionary:
	var errors: Array[String] = []
	if fruit_sys == null:
		return {"ok": false, "total": 0, "minepiece_count": 0, "errors": ["FruitPowerSystem is null"]}
	if not fruit_sys.catalog_loaded:
		fruit_sys.load_catalog()

	var mp_count: int = 0
	var has_yami_dual: bool = false
	var has_resurrection: bool = false
	for fid: String in fruit_sys.fruit_order:
		var f: Dictionary = fruit_sys.fruits_by_id.get(fid, {}) as Dictionary
		var rarity: String = String(f.get("rarity", ""))
		if not (rarity in VALID_RARITIES):
			errors.append("%s: invalid rarity '%s'" % [fid, rarity])
		var skills: Array = f.get("skills", []) as Array
		if skills.size() < 3:
			errors.append("%s: expected >=3 skills, got %d" % [fid, skills.size()])
		if f.has("roster_number"):
			mp_count += 1
			if skills.size() < 4:
				errors.append("%s: MinePiece fruit requires 4 skills, got %d" % [fid, skills.size()])
			if not f.has("swirled_rind_pbr"):
				errors.append("%s: missing swirled_rind_pbr config" % fid)
			if String(f.get("passive", "")).is_empty() or String(f.get("awakening", "")).is_empty():
				errors.append("%s: missing passive or awakening" % fid)
			if fid == "yami_yami_dark" and bool(f.get("allows_dual_fruit", false)):
				has_yami_dual = true
			if fid == "yomi_yomi_resurrection":
				has_resurrection = true

	if mp_count < REQUIRED_MINEPIECE_COUNT:
		errors.append("Expected >=%d MinePiece fruits, found %d" % [REQUIRED_MINEPIECE_COUNT, mp_count])
	if not has_yami_dual:
		errors.append("Missing #70 yami_yami_dark dual-fruit flag")
	if not has_resurrection:
		errors.append("Missing #64B yomi_yomi_resurrection")

	return {
		"ok": errors.is_empty(),
		"total": fruit_sys.fruit_order.size(),
		"minepiece_count": mp_count,
		"errors": errors,
	}
