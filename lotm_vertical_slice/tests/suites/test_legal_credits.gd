extends TarosTestSuite


func suite_name() -> String:
	return "legal_credits"


func test_credits_json_valid_and_populated() -> void:
	assert_true(FileAccess.file_exists("res://data/credits.json"), "res://data/credits.json exists")
	var txt: String = FileAccess.get_file_as_string("res://data/credits.json")
	assert_gt(txt.length(), 40, "credits.json is non-empty")
	var parsed: Variant = JSON.parse_string(txt)
	assert_true(parsed is Dictionary, "credits.json parses as Dictionary")
	var data: Dictionary = parsed as Dictionary
	assert_true(data.has("core_credits"), "credits.json has core_credits")
	assert_true(data.has("third_party_assets"), "credits.json has third_party_assets")
	assert_true(data.get("third_party_assets") is Array, "third_party_assets is Array")
	var assets: Array = data.get("third_party_assets", []) as Array
	assert_eq(int(data.get("third_party_count", -1)), assets.size(), "third_party_count matches array length")
	for item in assets:
		assert_true(item is Dictionary, "each credit entry is Dictionary")
		var d: Dictionary = item as Dictionary
		assert_gt(String(d.get("asset_id", "")).length(), 0, "credit entry has asset_id")
		assert_gt(String(d.get("website_name", "")).length(), 0, "credit entry has website_name")
		assert_gt(String(d.get("license_name", "")).length(), 0, "credit entry has license_name")
		assert_gt(String(d.get("attribution_text", "")).length(), 0, "credit entry has attribution_text")


func test_legal_docs_exist_and_no_false_zero_claim() -> void:
	assert_true(FileAccess.file_exists("res://LEGAL_AND_ATTRIBUTION.md"), "LEGAL_AND_ATTRIBUTION.md exists")
	assert_true(FileAccess.file_exists("res://docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md"), "THIRD_PARTY_ASSET_LICENSE_REGISTER.md exists")
	var legal_txt: String = FileAccess.get_file_as_string("res://LEGAL_AND_ATTRIBUTION.md").to_lower()
	assert_false(legal_txt.contains("zero external assets"), "LEGAL_AND_ATTRIBUTION.md does not claim zero external assets")
	assert_false(legal_txt.contains("zero unlicensed external assets"), "LEGAL_AND_ATTRIBUTION.md does not claim zero unlicensed external assets")
