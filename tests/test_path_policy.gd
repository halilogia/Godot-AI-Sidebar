@tool
extends RefCounted

const AISidebarPathPolicy = preload("res://addons/godot_sidebar_ai/core/security/path_policy.gd")

static func run() -> Dictionary:
	var passed = 0
	var failed = 0
	var errors: Array = []
	
	# Test 1: Path Traversal
	var norm = AISidebarPathPolicy.normalize_path("res://scripts/../scenes/Player.tscn")
	if norm == "res://scenes/Player.tscn":
		passed += 1
	else:
		failed += 1
		errors.append("Path normalization failed: " + norm)
		
	# Test 2: Protected File (project.godot)
	var write_godot = AISidebarPathPolicy.is_safe_to_write("res://project.godot")
	if write_godot["safe"] == false:
		passed += 1
	else:
		failed += 1
		errors.append("Protected project.godot write was allowed!")
		
	# Test 3: Protected Addon Directory
	var write_addon = AISidebarPathPolicy.is_safe_to_write("res://addons/godot_sidebar_ai/plugin.gd")
	if write_addon["safe"] == false:
		passed += 1
	else:
		failed += 1
		errors.append("Protected addon write was allowed!")
		
	# Test 4: Safe Script Write
	var write_script = AISidebarPathPolicy.is_safe_to_write("res://scripts/Enemy.gd")
	if write_script["safe"] == true:
		passed += 1
	else:
		failed += 1
		errors.append("Safe script write was blocked: " + str(write_script))
		
	# Test 5: Adversarial Backslash & Traversal
	var adv_check = AISidebarPathPolicy.is_safe_to_write("res:\\foo\\..\\project.godot")
	if adv_check["safe"] == false:
		passed += 1
	else:
		failed += 1
		errors.append("Adversarial backslash traversal was allowed!")
		
	# Test 6: Protected paths are case-insensitive (Windows/macOS)
	var upper_exact = AISidebarPathPolicy.is_safe_to_write("res://Project.godot")
	var upper_addon = AISidebarPathPolicy.is_safe_to_write("res://ADDONS/godot_sidebar_ai/plugin.gd")
	var upper_godot = AISidebarPathPolicy.is_safe_to_write("res://.GODOT/editor/layout")
	var upper_git_read = AISidebarPathPolicy.is_safe_to_read("res://.GIT/config")
	var upper_delete = AISidebarPathPolicy.is_safe_to_delete("res://SCENES")
	if upper_exact["safe"] == false and upper_addon["safe"] == false and upper_godot["safe"] == false \
			and upper_git_read["safe"] == false and upper_delete["safe"] == false:
		passed += 1
	else:
		failed += 1
		errors.append("Case-insensitive protection failed: exact=%s addon=%s godot=%s git=%s delete=%s" % [str(upper_exact), str(upper_addon), str(upper_godot), str(upper_git_read), str(upper_delete)])
		
	# Test 7: .gitignore readable, .git directory blocked
	var gitignore_read = AISidebarPathPolicy.is_safe_to_read("res://.gitignore")
	var dotgit_read = AISidebarPathPolicy.is_safe_to_read("res://.git/HEAD")
	var dotgit_root_read = AISidebarPathPolicy.is_safe_to_read("res://.git")
	if gitignore_read["safe"] == true and dotgit_read["safe"] == false and dotgit_root_read["safe"] == false:
		passed += 1
	else:
		failed += 1
		errors.append(".gitignore/.git distinction failed: gitignore=%s dotgit=%s root=%s" % [str(gitignore_read), str(dotgit_read), str(dotgit_root_read)])
		
	# Test 8: user://godot_sidebar_ai config/token folder blocked; other user:// paths stay usable
	var user_cfg_read = AISidebarPathPolicy.is_safe_to_read("user://godot_sidebar_ai/config.json")
	var user_cfg_write = AISidebarPathPolicy.is_safe_to_write("user://godot_sidebar_ai/config.json")
	var user_cfg_upper = AISidebarPathPolicy.is_safe_to_write("USER://GODOT_SIDEBAR_AI/config.json")
	var user_cfg_delete = AISidebarPathPolicy.is_safe_to_delete("user://godot_sidebar_ai/config.json")
	var user_other_read = AISidebarPathPolicy.is_safe_to_read("user://my_game/save.json")
	var user_other_write = AISidebarPathPolicy.is_safe_to_write("user://my_game/save.json")
	if user_cfg_read["safe"] == false and user_cfg_write["safe"] == false and user_cfg_upper["safe"] == false \
			and user_cfg_delete["safe"] == false and user_other_read["safe"] == true and user_other_write["safe"] == true:
		passed += 1
	else:
		failed += 1
		errors.append("user:// config protection failed: read=%s write=%s upper=%s delete=%s other_r=%s other_w=%s" % [str(user_cfg_read), str(user_cfg_write), str(user_cfg_upper), str(user_cfg_delete), str(user_other_read), str(user_other_write)])
		
	return {"name": "PathPolicyTests", "passed": passed, "failed": failed, "errors": errors}
