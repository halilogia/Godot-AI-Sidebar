@tool
extends RefCounted

## Ortak mimari denetim aracının (`tools/arch_audit.py`) yerleşik öz-testini çalıştırır.
## Python yoksa test atlanır (`skipped`); varsa çıkış kodu 0 ve `SELF-TEST OK` beklenir.

const SCRIPT_PATH := "res://tools/arch_audit.py"

static func _find_python() -> String:
	for candidate in ["python", "python3"]:
		var probe: Array = []
		if OS.execute(candidate, ["--version"], probe, true) == 0:
			return candidate
	return ""

static func run() -> Dictionary:
	var errors: Array = []
	var passed: int = 0
	var failed: int = 0
	var skipped: int = 0

	var python_bin: String = _find_python()
	if python_bin.is_empty():
		skipped += 1
		return {"name": "ArchAuditTests", "passed": passed, "failed": failed, "skipped": skipped, "errors": errors}

	var script_abs: String = ProjectSettings.globalize_path(SCRIPT_PATH)
	if not FileAccess.file_exists(SCRIPT_PATH):
		failed += 1
		errors.append("tools/arch_audit.py bulunamadı: " + script_abs)
		return {"name": "ArchAuditTests", "passed": passed, "failed": failed, "skipped": skipped, "errors": errors}

	var output: Array = []
	var exit_code: int = OS.execute(python_bin, [script_abs, "--self-test"], output, true)
	var combined: String = "\n".join(PackedStringArray(output))
	if exit_code == 0 and combined.contains("SELF-TEST OK"):
		passed += 1
	else:
		failed += 1
		errors.append("arch_audit.py --self-test başarısız (exit=%d): %s" % [exit_code, combined.strip_edges()])

	return {"name": "ArchAuditTests", "passed": passed, "failed": failed, "skipped": skipped, "errors": errors}
