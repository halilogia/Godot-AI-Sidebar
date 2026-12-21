@tool
extends RefCounted
class_name AISidebarTestRunnerTools

## `run_headless_tests`: Godot projelerindeki headless test ve doğrulama betiklerini
## (`tests/run_tests.gd`, `tests/**/test_*.gd`, `tools/verify_*.gd`) keşfeder ve çalıştırır.

const AISidebarToolResult = preload("res://addons/godot_sidebar_ai/core/types/tool_result.gd")
const AISidebarPathPolicy = preload("res://addons/godot_sidebar_ai/core/security/path_policy.gd")

const TOOL_NAME := "run_headless_tests"
const ACTIONS: Array[String] = ["discover", "run"]
const DEFAULT_TIMEOUT_SEC := 30
const MIN_TIMEOUT_SEC := 1
const MAX_TIMEOUT_SEC := 300
const MAX_FAILURE_LINES := 50
const MAX_OUTPUT_CHARS := 12000

static func get_schemas() -> Array:
	return [{
		"type": "function",
		"function": {
			"name": TOOL_NAME,
			"description": "Discovers or runs headless Godot test/verification scripts (tests/run_tests.gd, tests/**/test_*.gd, tools/verify_*.gd). Use action='discover' to list available test scripts (read-only). Use action='run' to execute a specific script_path (or the primary discovered runner) via Godot --headless with timeout, returning structured pass/fail counts, exit code, and failure lines.",
			"parameters": {
				"type": "object",
				"properties": {
					"action": {
						"type": "string",
						"enum": ACTIONS,
						"description": "discover: list test/verify scripts; run: execute a headless test script."
					},
					"script_path": {
						"type": "string",
						"description": "Optional res:// path to a .gd test script (for action='run'). Defaults to the primary discovered runner (tests/run_tests.gd or tests/test_runner.gd)."
					},
					"timeout_sec": {
						"type": "integer",
						"description": "Execution timeout in seconds (default 30, clamped 1..300)."
					}
				},
				"required": ["action"]
			}
		}
	}]

static func is_read_only(args: Dictionary) -> bool:
	return str(args.get("action", "")) == "discover"

static func _to_int(val: Variant, fallback: int = 0) -> int:
	if val is int:
		var i: int = val
		return i
	if val is float:
		var f: float = val
		return int(f)
	if val != null:
		var s: String = str(val).strip_edges()
		if s.is_valid_int():
			return s.to_int()
		if s.is_valid_float():
			return int(s.to_float())
	return fallback

static func clamp_timeout(raw_timeout: Variant) -> int:
	return clampi(_to_int(raw_timeout, DEFAULT_TIMEOUT_SEC), MIN_TIMEOUT_SEC, MAX_TIMEOUT_SEC)

static func validate_script_path(raw_path: String) -> Dictionary:
	var trimmed: String = raw_path.strip_edges().replace("\\", "/")
	if trimmed.is_empty():
		return {"valid": false, "reason": "script_path boş olamaz."}
	if not trimmed.begins_with("res://"):
		return {"valid": false, "reason": "script_path 'res://' ile başlamalıdır: " + trimmed}
	if trimmed.contains(".."):
		return {"valid": false, "reason": "script_path '..' içeremez: " + trimmed}
	var safe_chk: Dictionary = AISidebarPathPolicy.is_safe_to_read(trimmed)
	if safe_chk.get("safe", false) != true:
		return {"valid": false, "reason": str(safe_chk.get("reason", "Güvenli olmayan yol."))}
	var norm: String = str(safe_chk.get("path", ""))
	if not norm.begins_with("res://"):
		return {"valid": false, "reason": "Yalnızca res:// yollarına izin verilir: " + norm}
	if norm.begins_with("res://.godot") or norm.begins_with("res://.import"):
		return {"valid": false, "reason": "Sistem klasöründeki betikler çalıştırılamaz: " + norm}
	if not norm.to_lower().ends_with(".gd"):
		return {"valid": false, "reason": "script_path bir .gd dosyası olmalıdır: " + norm}
	var discovered: Array[String] = discover_test_scripts("res://")
	if not (norm in discovered):
		return {"valid": false, "reason": "script_path keşfedilen test/doğrulama betikleri listesinde değil: " + norm}
	return {"valid": true, "path": norm}

static func discover_test_scripts(root: String = "res://") -> Array[String]:
	var base: String = root.strip_edges().replace("\\", "/")
	if base.is_empty():
		base = "res://"
	if not base.ends_with("/"):
		base += "/"

	var found: Dictionary = {}
	var tests_dir: String = base.path_join("tests")
	if DirAccess.dir_exists_absolute(tests_dir) or DirAccess.open(tests_dir) != null:
		var run_tests: String = tests_dir.path_join("run_tests.gd")
		if FileAccess.file_exists(run_tests):
			found[run_tests] = true
		_collect_matching_gd(tests_dir, "test_", true, found)

	var tools_dir: String = base.path_join("tools")
	if DirAccess.dir_exists_absolute(tools_dir) or DirAccess.open(tools_dir) != null:
		_collect_matching_gd(tools_dir, "verify_", true, found)

	var result: Array[String] = []
	for key: Variant in found.keys():
		result.append(str(key))
	result.sort()
	return result

static func _collect_matching_gd(dir_path: String, file_prefix: String, recursive: bool, out: Dictionary) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for fname: String in dir.get_files():
		if fname.begins_with(file_prefix) and fname.ends_with(".gd"):
			out[dir_path.path_join(fname)] = true
	if not recursive:
		return
	for dname: String in dir.get_directories():
		if dname.begins_with("."):
			continue
		_collect_matching_gd(dir_path.path_join(dname), file_prefix, true, out)

static func parse_test_output(output: String, exit_code: int) -> Dictionary:
	var tag_pass_count: int = 0
	var tag_fail_count: int = 0
	var has_all_passed_marker: bool = false
	var has_summary_counts: bool = false
	var summary_passed: int = 0
	var summary_failed: int = 0
	var compile_errors: Array[String] = []
	var script_errors: Array[String] = []
	var failure_lines: Array[String] = []

	var tests_kv_re: RegEx = RegEx.create_from_string("TESTS\\s+passed=(\\d+)\\s+failed=(\\d+)")
	var passed_failed_re: RegEx = RegEx.create_from_string("Passed:\\s*(\\d+),\\s*Failed:\\s*(\\d+)")

	for raw_line: String in output.split("\n"):
		var line: String = raw_line.replace("\r", "").strip_edges()
		if line.is_empty():
			continue

		if "ALL TESTS PASSED" in line:
			has_all_passed_marker = true
		if "[PASS]" in line:
			tag_pass_count += 1
		if "[FAIL]" in line:
			tag_fail_count += 1
			_append_capped(failure_lines, line, MAX_FAILURE_LINES)
		if "COMPILE FAIL" in line:
			compile_errors.append(line)
			_append_capped(failure_lines, line, MAX_FAILURE_LINES)
		if "SCRIPT ERROR" in line:
			script_errors.append(line)
			_append_capped(failure_lines, line, MAX_FAILURE_LINES)

		var kv_match: RegExMatch = tests_kv_re.search(line)
		if kv_match != null:
			summary_passed = kv_match.get_string(1).to_int()
			summary_failed = kv_match.get_string(2).to_int()
			has_summary_counts = true
		else:
			var pf_match: RegExMatch = passed_failed_re.search(line)
			if pf_match != null:
				summary_passed = pf_match.get_string(1).to_int()
				summary_failed = pf_match.get_string(2).to_int()
				has_summary_counts = true

	var passed_count: int = summary_passed if has_summary_counts else tag_pass_count
	var failed_count: int = summary_failed if has_summary_counts else tag_fail_count

	if passed_count == 0 and failed_count == 0 and has_all_passed_marker:
		passed_count = 1

	var has_runtime_or_compile_err: bool = not compile_errors.is_empty() or not script_errors.is_empty()
	if has_runtime_or_compile_err and failed_count == 0:
		failed_count = compile_errors.size() + script_errors.size()

	var all_passed: bool = (
		exit_code == 0
		and failed_count == 0
		and not has_runtime_or_compile_err
		and (has_all_passed_marker or passed_count > 0)
	)

	return {
		"passed": passed_count,
		"failed": failed_count,
		"exit_code": exit_code,
		"all_passed": all_passed,
		"has_all_tests_passed_marker": has_all_passed_marker,
		"compile_errors": compile_errors,
		"script_errors": script_errors,
		"failure_lines": failure_lines
	}

static func _append_capped(target: Array[String], line: String, limit: int) -> void:
	if target.size() < limit and not (line in target):
		target.append(line)

static func execute(tool_name: String, args: Dictionary) -> Dictionary:
	if tool_name != TOOL_NAME:
		return AISidebarToolResult.err("UNKNOWN_TOOL", "Bilinmeyen test aracı: " + tool_name)

	var action: String = str(args.get("action", "")).strip_edges()
	if action == "discover":
		var scripts: Array[String] = discover_test_scripts("res://")
		return AISidebarToolResult.ok({
			"action": "discover",
			"count": scripts.size(),
			"scripts": scripts
		}, "%d headless test/doğrulama betiği bulundu." % scripts.size())

	if action == "run":
		var target_res: Dictionary = _resolve_run_target(args)
		if target_res.has("error"):
			return target_res["error"]
		return AISidebarToolResult.err("ASYNC_REQUIRED", "run_headless_tests 'run' yalnızca execute_tool_async ile çalıştırılabilir.")

	return AISidebarToolResult.err("INVALID_ARGUMENT", "action 'discover' veya 'run' olmalıdır.")

static func execute_async(tool_name: String, args: Dictionary) -> Dictionary:
	if tool_name != TOOL_NAME:
		return AISidebarToolResult.err("UNKNOWN_TOOL", "Bilinmeyen test aracı: " + tool_name)

	var action: String = str(args.get("action", "")).strip_edges()
	if action == "discover":
		return execute(tool_name, args)
	if action == "run":
		return await _execute_run_async(args)

	return AISidebarToolResult.err("INVALID_ARGUMENT", "action 'discover' veya 'run' olmalıdır.")

static func _pick_default_script(scripts: Array[String]) -> String:
	for preferred: String in ["res://tests/run_tests.gd", "res://tests/test_runner.gd"]:
		if preferred in scripts:
			return preferred
	if not scripts.is_empty():
		return scripts[0]
	return ""

static func _resolve_run_target(args: Dictionary) -> Dictionary:
	var raw_path: String = str(args.get("script_path", "")).strip_edges()
	if raw_path.is_empty():
		var discovered: Array[String] = discover_test_scripts("res://")
		var picked: String = _pick_default_script(discovered)
		if picked.is_empty():
			return {"error": AISidebarToolResult.err("FILE_NOT_FOUND", "Çalıştırılacak test/doğrulama betiği bulunamadı (tests/run_tests.gd, tests/**/test_*.gd, tools/verify_*.gd).")}
		return {"path": picked}
	var val_res: Dictionary = validate_script_path(raw_path)
	if val_res.get("valid", false) != true:
		return {"error": AISidebarToolResult.err("PERMISSION_DENIED", str(val_res.get("reason", "Geçersiz script_path.")))}
	var target_path: String = str(val_res.get("path", ""))
	if not FileAccess.file_exists(target_path):
		return {"error": AISidebarToolResult.err("FILE_NOT_FOUND", "Test betiği bulunamadı: " + target_path)}
	return {"path": target_path}

static func _execute_run_async(args: Dictionary) -> Dictionary:
	var target_res: Dictionary = _resolve_run_target(args)
	if target_res.has("error"):
		return target_res["error"]
	var target_path: String = str(target_res.get("path", ""))

	var timeout_sec: int = clamp_timeout(args.get("timeout_sec", DEFAULT_TIMEOUT_SEC))
	var exec_res: Dictionary = await _run_godot_headless(target_path, timeout_sec)
	var exec_err: String = str(exec_res.get("error", ""))
	if not exec_err.is_empty():
		return AISidebarToolResult.err("EXECUTION_FAILED", exec_err)
	var timed_out: bool = exec_res.get("timed_out", false) == true
	var exit_code: int = _to_int(exec_res.get("exit_code", -1), -1)
	var output: String = str(exec_res.get("output", ""))
	var parsed: Dictionary = parse_test_output(output, exit_code)

	var truncated_output: String = output
	if truncated_output.length() > MAX_OUTPUT_CHARS:
		truncated_output = truncated_output.substr(truncated_output.length() - MAX_OUTPUT_CHARS)

	var passed_num: int = _to_int(parsed.get("passed", 0), 0)
	var failed_num: int = _to_int(parsed.get("failed", 0), 0)
	var duration_num: int = _to_int(exec_res.get("duration_ms", 0), 0)
	var all_passed_flag: bool = parsed.get("all_passed", false) == true and not timed_out

	var payload: Dictionary = {
		"action": "run",
		"script_path": target_path,
		"timeout_sec": timeout_sec,
		"timed_out": timed_out,
		"duration_ms": duration_num,
		"exit_code": exit_code,
		"passed": passed_num,
		"failed": failed_num,
		"all_passed": all_passed_flag,
		"compile_errors": parsed.get("compile_errors", []),
		"script_errors": parsed.get("script_errors", []),
		"failure_lines": parsed.get("failure_lines", []),
		"output_tail": truncated_output
	}

	if timed_out:
		return AISidebarToolResult.err("TIMEOUT", "Test betiği zaman aşımına uğradı (%ds): %s" % [timeout_sec, target_path], true, payload)

	var summary: String = "%s -> passed=%d failed=%d exit=%d" % [
		target_path,
		passed_num,
		failed_num,
		exit_code
	]
	return AISidebarToolResult.ok(payload, summary)

class _PipeReader:
	extends RefCounted
	## Pipe'ı kendi okuma thread'inde sabit boyutlu get_buffer döngüsüyle sonuna kadar okur.
	## get_length() pipe'larda güvenilir değildir; thread main loop'u bloklamaz.
	var _fa: FileAccess
	var _thread: Thread
	var _bytes: PackedByteArray = PackedByteArray()

	func start(fa: FileAccess) -> void:
		_fa = fa
		_thread = Thread.new()
		_thread.start(_read_loop)

	func _read_loop() -> void:
		while _fa != null:
			var chunk: PackedByteArray = _fa.get_buffer(4096)
			if chunk.is_empty():
				break
			_bytes.append_array(chunk)

	func finish() -> PackedByteArray:
		if _thread != null and _thread.is_started():
			_thread.wait_to_finish()
		return _bytes

static func _wait_process_frame() -> void:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop
		await tree.process_frame
	else:
		OS.delay_msec(1)

static func _run_godot_headless(script_path: String, timeout_sec: int) -> Dictionary:
	var godot_bin: String = OS.get_executable_path()
	var project_dir: String = ProjectSettings.globalize_path("res://")
	var cmd_args: PackedStringArray = PackedStringArray(["--headless", "--path", project_dir, "-s", script_path])
	var start_ms: int = Time.get_ticks_msec()
	var deadline_ms: int = start_ms + timeout_sec * 1000

	var pipe: Dictionary = OS.execute_with_pipe(godot_bin, cmd_args, true)
	var pipe_stdio: Variant = pipe.get("stdio", null)
	if pipe.is_empty() or not pipe.has("pid") or not (pipe_stdio is FileAccess):
		return {
			"exit_code": -1,
			"output": "",
			"timed_out": false,
			"duration_ms": Time.get_ticks_msec() - start_ms,
			"error": "Headless test süreci başlatılamadı (pipe açılamadı)."
		}

	var pid: int = _to_int(pipe.get("pid", -1), -1)
	var stdout_reader: _PipeReader = _PipeReader.new()
	if pipe_stdio is FileAccess:
		var stdout_fa: FileAccess = pipe_stdio
		stdout_reader.start(stdout_fa)
	var stderr_reader: _PipeReader = _PipeReader.new()
	var stderr_val: Variant = pipe.get("stderr", null)
	if stderr_val is FileAccess:
		var stderr_fa: FileAccess = stderr_val
		stderr_reader.start(stderr_fa)
	var timed_out: bool = false

	while pid > 0 and OS.is_process_running(pid):
		if Time.get_ticks_msec() >= deadline_ms:
			timed_out = true
			OS.kill(pid)
			break
		await _wait_process_frame()

	var stdout_text: String = stdout_reader.finish().get_string_from_utf8()
	var stderr_text: String = stderr_reader.finish().get_string_from_utf8()
	var output_text: String = stdout_text
	if not stderr_text.is_empty():
		if not output_text.is_empty() and not output_text.ends_with("\n"):
			output_text += "\n"
		output_text += stderr_text

	var exit_code: int = -1
	if not timed_out and pid > 0:
		exit_code = OS.get_process_exit_code(pid)

	return {
		"exit_code": exit_code,
		"output": output_text,
		"timed_out": timed_out,
		"duration_ms": Time.get_ticks_msec() - start_ms
	}
