extends SceneTree

## Dock'taki "Ekran görüntüsü" düğmesinin çalıştırdığı betik: projenin ana sahnesini (veya verilen sahneyi) açar,
## bekler ve oyunun kendi viewport görüntüsünü PNG yazar (eklenti içinde olduğu için her projede çalışır).
##   godot --path <proje> -s res://addons/godot_sidebar_ai/core/capture/capture_shot.gd -- <çıktı.png> [bekleme_sn=3] [sahne_yolu] [--touch]

func _initialize() -> void:
	var raw_args := OS.get_cmdline_user_args()
	var touch_mode := false
	var args: Array[String] = []
	for a in raw_args:
		if a == "--touch":
			touch_mode = true
		else:
			args.append(a)
	var out := args[0] if args.size() > 0 else "user://game_shot.png"
	var wait_sec := float(args[1]) if args.size() > 1 else 3.0
	var main_path := args[2] if args.size() > 2 else str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if touch_mode and ResourceLoader.exists("res://scripts/core/settings_manager.gd"):
		var sm := load("res://scripts/core/settings_manager.gd")
		if sm != null:
			sm.set("touch_mode", 1)
	var packed := load(main_path) as PackedScene
	if packed == null:
		printerr("[capture_shot] Ana sahne yüklenemedi: ", main_path)
		quit(1)
		return
	root.add_child(packed.instantiate())
	await create_timer(wait_sec).timeout
	if touch_mode:
		_enable_touch_controls()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var err := root.get_texture().get_image().save_png(out)
	print("[capture_shot] ", out, " err=", err)
	quit(0 if err == OK else 1)


func _enable_touch_controls() -> void:
	var sm_path := "res://%s" % "scripts/core/settings_manager.gd"
	if ResourceLoader.exists(sm_path):
		var sm := load(sm_path)
		if sm != null:
			sm.set("touch_mode", 1)
	for tc in root.find_children("*", "TouchControls", true, false):
		if tc.has_method("update_activation"):
			tc.call("update_activation")
		if tc.has_method("_update_layout"):
			tc.call("_update_layout")
	var players := get_nodes_in_group("player")
	if not players.is_empty():
		var p := players[0]
		var sb: Variant = p.get("spells")
		if sb != null and sb is Object and (sb as Object).has_method("unlock_all"):
			(sb as Object).call("unlock_all")
			var cds: Variant = (sb as Object).get("cooldowns")
			if cds is Array and cds.size() > 1:
				cds[1] = 2.4
