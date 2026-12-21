@tool
extends RefCounted

const AISidebarTestRunnerTools = preload("res://addons/godot_sidebar_ai/core/tools/primitive/test_runner_tools.gd")
const AISidebarToolManager = preload("res://addons/godot_sidebar_ai/core/tools/tool_manager.gd")
const AISidebarPermissionPolicy = preload("res://addons/godot_sidebar_ai/core/security/permission_policy.gd")

static func _write_dummy(path: String) -> void:
	var dir_path := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("extends SceneTree\n")
		f.close()

static func _rm_recursive(abs_dir: String) -> void:
	var d := DirAccess.open(abs_dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(abs_dir.path_join(f))
	for sub in d.get_directories():
		_rm_recursive(abs_dir.path_join(sub))
	DirAccess.remove_absolute(abs_dir)

static func run() -> Dictionary:
	var passed: int = 0
	var failed: int = 0
	var errors: Array = []

	# 1. discover_test_scripts on controlled temp tree
	var tmp_root := "user://test_headless_discover_tmp"
	var tmp_abs := ProjectSettings.globalize_path(tmp_root)
	_rm_recursive(tmp_abs)
	_write_dummy(tmp_root + "/tests/run_tests.gd")
	_write_dummy(tmp_root + "/tests/unit/test_alpha.gd")
	_write_dummy(tmp_root + "/tests/helper.gd")
	_write_dummy(tmp_root + "/tools/verify_maps.gd")
	_write_dummy(tmp_root + "/tools/build_helper.gd")

	var discovered: Array[String] = AISidebarTestRunnerTools.discover_test_scripts(tmp_root)
	var has_run := (tmp_root + "/tests/run_tests.gd") in discovered
	var has_unit := (tmp_root + "/tests/unit/test_alpha.gd") in discovered
	var has_verify := (tmp_root + "/tools/verify_maps.gd") in discovered
	var has_helper := (tmp_root + "/tests/helper.gd") in discovered
	var has_other_tool := (tmp_root + "/tools/build_helper.gd") in discovered
	_rm_recursive(tmp_abs)

	if has_run and has_unit and has_verify and not has_helper and not has_other_tool and discovered.size() == 3:
		passed += 1
	else:
		failed += 1
		errors.append("discover_test_scripts temp tree mismatch: " + str(discovered))

	# 2. PathPolicy & script_path validation (reject unsafe/non-.gd, accept valid res:// .gd)
	var bad_paths: Array[String] = [
		"",
		"user://tests/test_x.gd",
		"C:/temp/test_x.gd",
		"res://tests/../.git/config.gd",
		"res://.git/hooks/test.gd",
		"res://.godot/exported.gd",
		"res://tests/scene.tscn",
		"res://tests/readme.txt"
	]
	var all_bad_rejected := true
	for bp in bad_paths:
		var chk: Dictionary = AISidebarTestRunnerTools.validate_script_path(bp)
		if bool(chk.get("valid", false)):
			all_bad_rejected = false
			errors.append("Unsafe/non-.gd path accepted: " + bp)
	var good_chk1: Dictionary = AISidebarTestRunnerTools.validate_script_path("res://tests/test_headless_test_runner.gd")
	var good_chk2: Dictionary = AISidebarTestRunnerTools.validate_script_path("res://tests/test_permission_enforcement.gd")
	if all_bad_rejected and bool(good_chk1.get("valid", false)) and bool(good_chk2.get("valid", false)):
		passed += 1
	else:
		failed += 1
		errors.append("validate_script_path failed good/bad checks.")

	# 2b. Discovery allowlist: listede olmayan res://foo.gd reddedilir
	var not_listed_chk: Dictionary = AISidebarTestRunnerTools.validate_script_path("res://foo.gd")
	var non_test_chk: Dictionary = AISidebarTestRunnerTools.validate_script_path("res://addons/godot_sidebar_ai/plugin.gd")
	if not bool(not_listed_chk.get("valid", true)) and not bool(non_test_chk.get("valid", true)):
		passed += 1
	else:
		failed += 1
		errors.append("Discovery allowlist failed: foo=%s plugin=%s" % [not_listed_chk, non_test_chk])

	# 3. clamp_timeout bounds
	if (
		AISidebarTestRunnerTools.clamp_timeout(0) == 1
		and AISidebarTestRunnerTools.clamp_timeout(-5) == 1
		and AISidebarTestRunnerTools.clamp_timeout(999) == 300
		and AISidebarTestRunnerTools.clamp_timeout(45) == 45
		and AISidebarTestRunnerTools.clamp_timeout(null) == 30
	):
		passed += 1
	else:
		failed += 1
		errors.append("clamp_timeout failed.")

	# 4. parse_test_output: ALL TESTS PASSED + [PASS]
	var out_pass := "[PASS] SuiteA (5/5 passed)\n[PASS] SuiteB (3/3 passed)\n🎉 ALL TESTS PASSED! Total: 8 assertions."
	var p1: Dictionary = AISidebarTestRunnerTools.parse_test_output(out_pass, 0)
	if bool(p1.get("all_passed", false)) and int(p1.get("passed", 0)) == 2 and int(p1.get("failed", 0)) == 0:
		passed += 1
	else:
		failed += 1
		errors.append("parse_test_output ALL TESTS PASSED failed: " + str(p1))

	# 5. parse_test_output: TESTS passed=X failed=Y + [FAIL]
	var out_kv_fail := "[PASS] t1\n[FAIL] t2 expected 1 got 2\nTESTS passed=12 failed=2"
	var p2: Dictionary = AISidebarTestRunnerTools.parse_test_output(out_kv_fail, 1)
	if (
		not bool(p2.get("all_passed", true))
		and int(p2.get("passed", 0)) == 12
		and int(p2.get("failed", 0)) == 2
		and (p2.get("failure_lines", []) as Array).size() == 1
	):
		passed += 1
	else:
		failed += 1
		errors.append("parse_test_output TESTS passed/failed failed: " + str(p2))

	# 5b. parse_test_output: birden fazla özet satırında sonuncusu kazanır (Passed/Failed ve TESTS kv)
	var out_multi := "[PASS] suite1\nPassed: 5, Failed: 0\n[FAIL] suite2 hata\nPassed: 2, Failed: 3"
	var p_multi: Dictionary = AISidebarTestRunnerTools.parse_test_output(out_multi, 1)
	var out_then_kv := "Passed: 9, Failed: 0\nTESTS passed=4 failed=1"
	var p_then_kv: Dictionary = AISidebarTestRunnerTools.parse_test_output(out_then_kv, 1)
	var out_kv_then_pf := "TESTS passed=9 failed=0\nPassed: 1, Failed: 2"
	var p_kv_then_pf: Dictionary = AISidebarTestRunnerTools.parse_test_output(out_kv_then_pf, 1)
	if (
		not bool(p_multi.get("all_passed", true))
		and int(p_multi.get("passed", 0)) == 2
		and int(p_multi.get("failed", 0)) == 3
		and int(p_then_kv.get("passed", 0)) == 4
		and int(p_then_kv.get("failed", 0)) == 1
		and int(p_kv_then_pf.get("passed", 0)) == 1
		and int(p_kv_then_pf.get("failed", 0)) == 2
	):
		passed += 1
	else:
		failed += 1
		errors.append("parse_test_output multiple summaries failed: multi=%s then_kv=%s kv_then_pf=%s" % [str(p_multi), str(p_then_kv), str(p_kv_then_pf)])

	# 6. parse_test_output: COMPILE FAIL & SCRIPT ERROR & empty fail-closed
	var p_compile: Dictionary = AISidebarTestRunnerTools.parse_test_output("COMPILE FAIL: res://a.gd:10", 1)
	var p_script: Dictionary = AISidebarTestRunnerTools.parse_test_output("SCRIPT ERROR: Parse Error: Unexpected token", 0)
	var p_empty: Dictionary = AISidebarTestRunnerTools.parse_test_output("", 0)
	if (
		not bool(p_compile.get("all_passed", true))
		and (p_compile.get("compile_errors", []) as Array).size() == 1
		and not bool(p_script.get("all_passed", true))
		and (p_script.get("script_errors", []) as Array).size() == 1
		and not bool(p_empty.get("all_passed", true))
	):
		passed += 1
	else:
		failed += 1
		errors.append("parse_test_output compile/script/empty failed.")

	# 7. ToolManager + PermissionPolicy integration
	var discover_req_approval := AISidebarPermissionPolicy.requires_user_approval(
		"run_headless_tests",
		{"action": "discover"},
		AISidebarPermissionPolicy.AutoApproveMode.MANUAL
	)
	var risk_level := AISidebarPermissionPolicy.get_tool_risk("run_headless_tests")
	var exec_disc := AISidebarToolManager.execute_tool("run_headless_tests", {"action": "discover"}, false)
	var exec_bad := AISidebarToolManager.execute_tool("run_headless_tests", {"action": "run", "script_path": "res://tests/not_a_gd.tscn"}, true)

	var rel_schemas := AISidebarToolManager.get_relevant_schemas("Run headless tests to verify")
	var rel_names: Array[String] = []
	for s in rel_schemas:
		rel_names.append(str(s["function"]["name"]))

	var search_res := AISidebarToolManager.execute_tool("search_tools", {"query": "headless"}, false)
	var search_names: Array[String] = []
	for t in search_res.get("data", {}).get("tools", []):
		search_names.append(str(t.get("name", "")))

	if (
		not discover_req_approval
		and risk_level == AISidebarPermissionPolicy.RiskLevel.EXTERNAL_SENSITIVE
		and AISidebarToolManager.is_async_tool("run_headless_tests")
		and bool(exec_disc.get("success", false))
		and not bool(exec_bad.get("success", true))
		and exec_bad.get("error", {}).get("code", "") == "PERMISSION_DENIED"
		and "run_headless_tests" in rel_names
		and "run_headless_tests" in search_names
	):
		passed += 1
	else:
		failed += 1
		errors.append("ToolManager/PermissionPolicy integration failed.")

	# 7b. run_headless_tests 'run' requires approval in MANUAL and AUTO (discover stays unapproved)
	var run_args: Dictionary = {"action": "run", "script_path": "res://x.gd"}
	var run_manual: bool = AISidebarPermissionPolicy.requires_user_approval(
		"run_headless_tests", run_args, AISidebarPermissionPolicy.AutoApproveMode.MANUAL
	)
	var run_auto: bool = AISidebarPermissionPolicy.requires_user_approval(
		"run_headless_tests", run_args, AISidebarPermissionPolicy.AutoApproveMode.AUTO
	)
	var discover_manual: bool = AISidebarPermissionPolicy.requires_user_approval(
		"run_headless_tests", {"action": "discover"}, AISidebarPermissionPolicy.AutoApproveMode.MANUAL
	)
	var discover_auto: bool = AISidebarPermissionPolicy.requires_user_approval(
		"run_headless_tests", {"action": "discover"}, AISidebarPermissionPolicy.AutoApproveMode.AUTO
	)
	if run_manual and run_auto and not discover_manual and not discover_auto:
		passed += 1
	else:
		failed += 1
		errors.append("run approval MANUAL/AUTO failed: run=%s/%s discover=%s/%s" % [run_manual, run_auto, discover_manual, discover_auto])

	# 8. Large pipe output (~200 KB): fully drained without timeout, counts parsed correctly
	var big_frames_before: int = Engine.get_process_frames()
	var big_res: Dictionary = await AISidebarToolManager.execute_tool_async(
		"run_headless_tests",
		{"action": "run", "script_path": "res://tests/fixtures/test_large_output_fixture.gd", "timeout_sec": 15},
		true
	)
	var big_data: Dictionary = big_res.get("data", {})
	if (
		bool(big_res.get("success", false))
		and not bool(big_data.get("timed_out", true))
		and int(big_data.get("passed", 0)) == 7
		and int(big_data.get("failed", -1)) == 0
		and bool(big_data.get("all_passed", false))
		and "ALL TESTS PASSED" in str(big_data.get("output_tail", ""))
		and Engine.get_process_frames() - big_frames_before >= 5
	):
		passed += 1
	else:
		failed += 1
		errors.append("large output run failed: " + str(big_res).substr(0, 400))

	# 9. Long-running script times out while main loop keeps ticking frames
	var timeout_frames_before: int = Engine.get_process_frames()
	var timeout_res: Dictionary = await AISidebarToolManager.execute_tool_async(
		"run_headless_tests",
		{"action": "run", "script_path": "res://tests/fixtures/test_timeout_fixture.gd", "timeout_sec": 1},
		true
	)
	var timeout_data: Dictionary = timeout_res.get("data", {})
	var timeout_frames: int = Engine.get_process_frames() - timeout_frames_before
	if (
		not bool(timeout_res.get("success", true))
		and timeout_res.get("error", {}).get("code", "") == "TIMEOUT"
		and bool(timeout_data.get("timed_out", false))
		and int(timeout_data.get("duration_ms", 0)) >= 800
		and timeout_frames >= 5
	):
		passed += 1
	else:
		failed += 1
		errors.append("timeout test failed: frames=%d res=%s" % [timeout_frames, str(timeout_res).substr(0, 400)])

	return {"name": "HeadlessTestRunnerTests", "passed": passed, "failed": failed, "errors": errors}
