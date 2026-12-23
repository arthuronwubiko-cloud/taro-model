extends SceneTree

## Modular, isolated headless test runner for Legends of the Taros.
## Discovers all res://tests/suites/test_*.gd files extending TarosTestSuite.
##
## Run from lotm_vertical_slice/:
##   godot --headless --import
##   godot --headless -s res://tests/run_tests.gd
## Optional flags (pass after `--` if needed, or directly):
##   --filter=<substr>   Run only tests whose "suite::test_name" contains <substr>
##   --suite=<substr>    Run only suites whose name contains <substr>
##   --junit=<path>      Write JUnit XML report (default: user://junit_report.xml)

const SUITES_DIR := "res://tests/suites"

var _filter_substr: String = ""
var _suite_substr: String = ""
var _junit_path: String = "user://junit_report.xml"


func _initialize() -> void:
	_parse_cli_args()
	var suite_paths: Array[String] = _discover_suite_paths(SUITES_DIR)
	if suite_paths.is_empty():
		printerr("FAIL: No test suites found under " + SUITES_DIR)
		quit(1)
		return

	var total_suites: int = 0
	var passed_suites: int = 0
	var failed_suites: int = 0
	var total_tests: int = 0
	var passed_tests: int = 0
	var failed_tests: int = 0
	var total_asserts_passed: int = 0
	var total_asserts_failed: int = 0
	var suite_reports: Array[Dictionary] = []
	var run_start_ms: int = Time.get_ticks_msec()

	print("Discovering test suites under %s (%d files)..." % [SUITES_DIR, suite_paths.size()])

	for spath in suite_paths:
		var loaded_res: Resource = load(spath)
		var suite_script: GDScript = loaded_res as GDScript
		if suite_script == null:
			printerr("FAIL: Could not load test suite script: " + spath)
			failed_suites += 1
			failed_tests += 1
			total_tests += 1
			continue

		var probe: Variant = suite_script.new()
		var probe_suite: TarosTestSuite = probe as TarosTestSuite
		if probe_suite == null:
			printerr("FAIL: %s must extend TarosTestSuite" % spath)
			failed_suites += 1
			failed_tests += 1
			total_tests += 1
			continue

		var sname: String = probe_suite.suite_name()
		if sname.is_empty():
			sname = spath.get_file().get_basename()
		probe_suite = null
		probe = null

		if not _suite_substr.is_empty() and not sname.to_lower().contains(_suite_substr.to_lower()):
			continue

		var test_methods: Array[String] = _collect_test_methods(suite_script, sname)
		if test_methods.is_empty():
			continue

		total_suites += 1
		var suite_passed: int = 0
		var suite_failed: int = 0
		var suite_start_ms: int = Time.get_ticks_msec()
		var test_cases: Array[Dictionary] = []

		print("\n[SUITE] %s (%d tests)" % [sname, test_methods.size()])

		for test_name in test_methods:
			var full_name: String = "%s::%s" % [sname, test_name]
			var inst: TarosTestSuite = suite_script.new() as TarosTestSuite
			inst.tree = self
			inst.root = root
			inst.current_test_name = test_name

			var baseline_children: Array[Node] = []
			for c in root.get_children():
				baseline_children.append(c)

			var t0_ms: int = Time.get_ticks_msec()
			await inst.before_each()
			await inst.call(test_name)
			await inst.after_each()
			inst.cleanup_tracked()
			_cleanup_stray_children(baseline_children, inst)
			_reset_global_state()
			var dt_ms: int = Time.get_ticks_msec() - t0_ms

			var a_pass: int = inst._assertions_passed
			var a_fail: int = inst._assertions_failed
			if a_pass + a_fail == 0:
				a_fail += 1
				inst._failure_messages.append("test executed zero assertions")

			total_asserts_passed += a_pass
			total_asserts_failed += a_fail
			total_tests += 1

			var ok: bool = a_fail == 0
			if ok:
				passed_tests += 1
				suite_passed += 1
				print("  [PASS] %s (%dms, %d assertions)" % [full_name, dt_ms, a_pass])
			else:
				failed_tests += 1
				suite_failed += 1
				printerr("  [FAIL] %s (%dms, %d/%d assertions passed)" % [full_name, dt_ms, a_pass, a_pass + a_fail])
				for fmsg in inst._failure_messages:
					printerr("    - " + fmsg)

			test_cases.append({
				"classname": sname,
				"name": test_name,
				"time_sec": float(dt_ms) / 1000.0,
				"passed": ok,
				"failures": inst._failure_messages.duplicate(),
			})

		var suite_dt_ms: int = Time.get_ticks_msec() - suite_start_ms
		if suite_failed == 0:
			passed_suites += 1
		else:
			failed_suites += 1

		suite_reports.append({
			"name": sname,
			"tests": test_cases.size(),
			"failures": suite_failed,
			"time_sec": float(suite_dt_ms) / 1000.0,
			"cases": test_cases,
		})

	var total_dt_ms: int = Time.get_ticks_msec() - run_start_ms
	var junit_written: bool = _write_junit_report(_junit_path, suite_reports, total_tests, failed_tests, float(total_dt_ms) / 1000.0)

	print("\n--- Test Report ---")
	print("Suites:      %d passed, %d failed (%d total)" % [passed_suites, failed_suites, total_suites])
	print("Test cases:  %d passed, %d failed (%d total)" % [passed_tests, failed_tests, total_tests])
	print("Assertions:  %d passed, %d failed (%d total)" % [total_asserts_passed, total_asserts_failed, total_asserts_passed + total_asserts_failed])
	print("Duration:    %d ms" % total_dt_ms)
	if junit_written:
		print("JUnit XML:   %s" % ProjectSettings.globalize_path(_junit_path) if _junit_path.begins_with("user://") or _junit_path.begins_with("res://") else _junit_path)

	if total_tests == 0:
		printerr("FAIL: Zero tests matched the current filter.")
		failed_tests += 1

	print("\n=== %d passed, %d failed ===" % [passed_tests, failed_tests])
	quit(1 if failed_tests > 0 else 0)


func _parse_cli_args() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for raw in all_args:
		var arg: String = String(raw)
		if arg.begins_with("--filter="):
			_filter_substr = arg.substr("--filter=".length())
		elif arg.begins_with("--suite="):
			_suite_substr = arg.substr("--suite=".length())
		elif arg.begins_with("--junit="):
			_junit_path = arg.substr("--junit=".length())
	var env_junit: String = OS.get_environment("TAROS_JUNIT_PATH")
	if not env_junit.is_empty():
		_junit_path = env_junit


func _discover_suite_paths(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var da := DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir() and fn.begins_with("test_") and fn.ends_with(".gd"):
			out.append(dir_path.path_join(fn))
		fn = da.get_next()
	da.list_dir_end()
	out.sort()
	return out


func _collect_test_methods(suite_script: GDScript, sname: String) -> Array[String]:
	var methods: Array[String] = []
	var seen: Dictionary = {}
	for m_var in suite_script.get_script_method_list():
		var m: Dictionary = m_var as Dictionary
		var mname: String = String(m.get("name", ""))
		if not mname.begins_with("test_") or seen.has(mname):
			continue
		seen[mname] = true
		var full_name: String = "%s::%s" % [sname, mname]
		if not _filter_substr.is_empty() and not full_name.to_lower().contains(_filter_substr.to_lower()):
			continue
		methods.append(mname)
	return methods


func _cleanup_stray_children(baseline_children: Array[Node], inst: TarosTestSuite) -> void:
	var current_children: Array[Node] = root.get_children()
	for i in range(current_children.size() - 1, -1, -1):
		var c: Node = current_children[i]
		if not baseline_children.has(c) and is_instance_valid(c):
			inst.free_mesh_instances_recursive(c)
			root.remove_child(c)
			var cname: String = String(c.name)
			c.free()
			inst.fail("test leaked child node '%s' on SceneTree.root" % cname)


func _reset_global_state() -> void:
	Engine.time_scale = 1.0
	var reset_targets: Array[Array] = [
		["res://scripts/ui/item_3d_viewport_card.gd", "clear_viewport_pool"],
		["res://scripts/rendering/model_3d_loader.gd", "clear_material_cache"],
		["res://scripts/core/glb_asset_library.gd", "clear_cache"],
		["res://scripts/rendering/billboard_label_helper.gd", "clear_registry"],
		["res://scripts/core/event_bus.gd", "clear_for_shutdown"],
		["res://scripts/systems/combat_squad_director.gd", "clear_for_shutdown"],
	]
	for pair in reset_targets:
		var scr: GDScript = load(String(pair[0])) as GDScript
		var fn: String = String(pair[1])
		if scr != null and scr.can_instantiate() and scr.has_method(fn):
			scr.call(fn)


func _xml_escape(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&apos;")


func _write_junit_report(out_path: String, suite_reports: Array[Dictionary], tests: int, failures: int, time_sec: float) -> bool:
	if out_path.is_empty():
		return false
	var abs_dir: String = out_path.get_base_dir()
	if not abs_dir.is_empty() and not abs_dir.begins_with("user://") and not abs_dir.begins_with("res://"):
		DirAccess.make_dir_recursive_absolute(abs_dir)
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		printerr("WARN: Could not open JUnit report path for writing: " + out_path)
		return false
	f.store_line("<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
	f.store_line("<testsuites tests=\"%d\" failures=\"%d\" time=\"%.3f\">" % [tests, failures, time_sec])
	for sr in suite_reports:
		f.store_line("  <testsuite name=\"%s\" tests=\"%d\" failures=\"%d\" time=\"%.3f\">" % [
			_xml_escape(String(sr["name"])),
			int(sr["tests"]),
			int(sr["failures"]),
			float(sr["time_sec"]),
		])
		var cases: Array = sr["cases"] as Array
		for tc_var in cases:
			var tc: Dictionary = tc_var as Dictionary
			var cname: String = _xml_escape(String(tc["classname"]))
			var tname: String = _xml_escape(String(tc["name"]))
			var tsec: float = float(tc["time_sec"])
			if bool(tc["passed"]):
				f.store_line("    <testcase classname=\"%s\" name=\"%s\" time=\"%.3f\"/>" % [cname, tname, tsec])
			else:
				var fmsgs: Array = tc["failures"] as Array
				var joined: String = "\n".join(PackedStringArray(fmsgs))
				f.store_line("    <testcase classname=\"%s\" name=\"%s\" time=\"%.3f\">" % [cname, tname, tsec])
				f.store_line("      <failure message=\"%s\">%s</failure>" % [_xml_escape(String(fmsgs[0]) if not fmsgs.is_empty() else "failed"), _xml_escape(joined)])
				f.store_line("    </testcase>")
		f.store_line("  </testsuite>")
	f.store_line("</testsuites>")
	f.close()
	return true
