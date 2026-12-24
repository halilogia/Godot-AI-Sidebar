extends SceneTree

# Records one weapon's reload in first person, for a before/after video.
# godot --path <Borda> --resolution 960x1080 --write-movie out.avi --fixed-fps 60 -s <this> -- <weapon key> <old|new>
# "old" empties WEIGHTY in memory only, the project files stay untouched.
const RELOAD := "res://src/art/weapons/reload_motion.gd"
var key := "v07"
var old := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()>0: key = args[0]
	old = args.size()>1 and args[1]=="old"
	if old:
		var script:GDScript = load(RELOAD)
		var pattern := RegEx.create_from_string("const WEIGHTY := \\[.*?\\]")
		script.source_code = pattern.sub(script.source_code,"const WEIGHTY := []")
		assert(script.reload()==OK)
	_run()

func _run():
	await process_frame
	var armory = load("res://src/gameplay/combat/armory.gd")
	var id := 0
	for i in armory.WEAPONS.size():
		if armory.WEAPONS[i].key==key: id = i
	var data:Dictionary = armory.WEAPONS[id]
	var back := ColorRect.new()
	back.color = Color("22323f")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var view = load("res://src/art/weapons/first_person.gd").new()
	var style = load("res://src/art/outfit.gd").new(0,Vector4i(0,0,0,1),0)
	view.setup(root,layer,style)
	view.render_height = 1080
	view.resize(Vector2(root.size))
	view.restyle(style,id)
	view.arm_display.show()
	var arms:MeshInstance3D = view.arms
	arms.show()
	var title := Label.new()
	title.text = "ÖNCE" if old else "SONRA"
	title.position = Vector2(220,36)
	title.add_theme_font_size_override("font_size",54)
	layer.add_child(title)
	var note := Label.new()
	note.position = Vector2(222,108)
	note.add_theme_font_size_override("font_size",28)
	layer.add_child(note)
	var player := AudioStreamPlayer.new()
	root.add_child(player)
	var motion = load("res://src/art/weapons/weapon_motion.gd")
	var span:float = data.reload_time
	# label, rounds left, speed, from, to
	for part in [["Dolu değişim",11,1.,0.,1.],["Boş şarjör",0,1.,0.,1.],["Dolu değişim, 5 kat yavaş",11,.2,.38,.75],["Boş şarjör, 5 kat yavaş",0,.2,.32,.88]]:
		note.text = part[0]
		var t:float = part[3]*span
		for i in 24: await _frame(motion,arms,data,t,part[1])
		if part[2]==1.:
			player.stream = load("res://assets/audio/weapons/handling/%s_reload%s_1.wav"%[key,"" if part[1]>0 else "_dry"])
			player.play()
		while t<part[4]*span:
			t += part[2]/60.
			await _frame(motion,arms,data,t,part[1])
		for i in 24: await _frame(motion,arms,data,part[4]*span,data.mag if part[4]==1. else part[1])
	quit()

func _frame(motion,arms:MeshInstance3D,data:Dictionary,t:float,ammo:int):
	arms.position = Vector3(.181,-.098,-.047)
	arms.rotation = Vector3(.036,-.025,-.06)
	motion.reload_pose(arms,0. if t<=0. else maxf(0.,data.reload_time-t),true,ammo,90)
	motion.cycle(arms,0.,true)
	await process_frame
