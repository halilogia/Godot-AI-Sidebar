extends SceneTree

# Drives the weapon workshop inside the real game and records or photographs it.
# Video: godot --path <Borda> --write-movie out.avi --fixed-fps 60 -s <this>
# Stills: godot --path <Borda> --fixed-fps 60 -s <this> -- <folder>
# Nothing is saved: the draft is dropped at the end.
var shots := ""
var game
var count := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()>0: shots = args[0]
	_run()

func _run():
	await process_frame
	var main:PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var node := main.instantiate()
	root.add_child(node)
	game = node if "studio" in node else node.find_children("*","",true,false).filter(func(n): return "studio" in n).front()
	await _wait(30)
	game.lobby.open_page("inventory")
	await _wait(4)
	game.menus.action("weapons")
	await _wait(75)
	await _shot("genel")
	for step in [["skin_slot_1",40,""],["skin_set_1",52,"optik-gidiyor"],["",38,"optik-oturuyor"],["",30,"tornavida"],["",50,""],
			["skin_slot_3",40,""],["skin_set_2",90,"ugurluk"],["skin_slot_4",45,""],["skin_set_1",60,"cikartma"],["skin_done",50,""],
			["skin_strip",75,"parcali"],["skin_strip",65,""],["skin_fps",60,"fps"],["skin_fps",20,""],
			["skin_pick_0",50,"orijinal"],["skin_strip",70,"v07-parcali"],["skin_gun_6",60,""],["skin_strip",70,"m60-parcali"],["skin_gun_11",70,"l5"],["skin_gun_0",70,"p12"],["skin_gun_17",70,"d30"]]:
		if step[0]!="": game.menus.action(step[0])
		await _wait(step[1])
		if step[2]!="": await _shot(step[2])
	game.studio.orbit.goal_yaw += 2.6
	await _wait(60)
	await _shot("arka")
	game.menus.action("discard")
	quit()

func _wait(frames:int):
	for i in frames: await process_frame

func _shot(label:String):
	if shots=="": return
	count += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d-%s.png"%[shots,count,label])
