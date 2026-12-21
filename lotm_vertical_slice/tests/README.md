# Legends of the Taros — Test Harness & CI Guide

## Quick Run (Headless Godot 4.3)

From the repository root:

```bash
docker run --rm --name taros_tests -u $(id -u):$(id -g) -e HOME=/tmp \
  -v "$PWD/lotm_vertical_slice:/p" -w /p barichello/godot-ci:4.3 \
  godot --headless --import

docker run --rm --name taros_tests_run -u $(id -u):$(id -g) -e HOME=/tmp \
  -v "$PWD/lotm_vertical_slice:/p" -w /p barichello/godot-ci:4.3 \
  godot --headless -s res://tests/run_tests.gd -- --junit=/tmp/junit.xml
```

### CLI Options

- `--filter=<substring>` — run only tests whose `suite::test_name` contains `<substring>`.
- `--suite=<substring>` — run only suites whose name contains `<substring>`.
- `--junit=<path>` — output JUnit XML report (defaults to `user://junit_report.xml`, or set `TAROS_JUNIT_PATH`).

---

## Adding New Tests (Zero Merge Conflicts)

The runner (`res://tests/run_tests.gd`) automatically discovers every `res://tests/suites/test_*.gd` script that extends `TarosTestSuite` (`res://tests/test_harness.gd`).
**Do not edit `run_tests.gd` when adding domain tests** — create a new `res://tests/suites/test_<area>.gd` file or add `test_*` methods to the matching suite.

### Template

```gdscript
extends TarosTestSuite

const MySystem := preload("res://scripts/systems/my_system.gd")

var sys: Node = null


func suite_name() -> String:
	return "my_area"


func before_each() -> void:
	sys = track_node(MySystem.new())


func after_each() -> void:
	pass


func test_my_behavior() -> void:
	var result: Dictionary = sys.do_something()
	assert_true(bool(result.get("ok", false)), "operation succeeds")
	assert_eq(int(result.get("value", 0)), 42, "produces expected result")
```

### Rules for High-Signal Tests

1. **Isolation:** Every `test_*` method runs on a **fresh** suite instance with `before_each()`, `after_each()`, `cleanup_tracked()`, and global cache/timescale resets between tests. Never rely on state left behind by another test.
2. **Track allocations:** Use `track_node(node)`, `track_child(node, parent)`, and `track_user_path("user://...")` so every node and temporary file is automatically freed/removed even if an assertion fails. Any untracked child left on `SceneTree.root` fails the test.
3. **One test function = one test case:** Never put assertions inside large loops just to inflate pass counts; aggregate loop diagnostics into an error array and assert `bad.is_empty()`.
4. **Test behavior, not constants:** Avoid comparing a getter directly to the constant it returns or asserting hardcoded catalog array lengths. Assert invariants, transitions, clamping, error paths, and round-trips.
5. **GDScript hygiene:** Use tabs for indentation and avoid uncast `Variant :=` inference (`var x := dict.get(...)`). Verify with `python3 -B lotm_vertical_slice/tools/verify_overhaul_assets_and_gdscript.py`.

---

## Available Assertions (`TarosTestSuite`)

- `check(cond, msg)` / `assert_true(cond, msg)` / `assert_false(cond, msg)`
- `assert_eq(actual, expected, msg)` / `assert_ne(actual, unexpected, msg)`
- `assert_approx(actual, expected, tol, msg)`
- `assert_gt(actual, threshold, msg)` / `assert_lt(actual, threshold, msg)` / `assert_in_range(actual, lo, hi, msg)`
- `assert_not_null(val, msg)` / `assert_null(val, msg)`
- `assert_contains(haystack, needle, msg)`
- `fail(msg)`
- Async helper: `await await_frames(count)`

---

## Engine Error Gate (`tools/check_godot_errors.py`)

CI parses both `import.log` and `test.log` using:

```bash
python3 -B lotm_vertical_slice/tools/check_godot_errors.py \
  --log import.log \
  --log test.log \
  --baseline lotm_vertical_slice/tests/error_baseline.json
```

- **Zero-tolerance fatal patterns:** `SCRIPT ERROR`, `Parse Error`, `Failed to load script`, `Fatal error`, `[FAIL]`, `FAIL:`.
- **Engine `ERROR:` gate:** Any unlisted `ERROR:` line, or any allowlisted `ERROR:` line whose occurrence count exceeds `error_baseline.json` (currently `max_total: 4` for dummy-renderer `Label3D` teardown in `--headless` mode), fails the build. Use `--strict` to require 0 `ERROR:` lines.

## Current Baseline (`v1.7.1` · CI Run `50905781749`)
- **Godot 4.3 headless suite:** `45 / 45` suites, `254 / 254` test cases, `7,172 / 7,172` assertions passed (`0` failed).
- **Related repo-root checks:** `npm run verify`, `npm run verify:assets`, `npm run test:ci`, `npm run verify:release`, `npm run test:packager`.
