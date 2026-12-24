extends SceneTree

# Walks through Borda's armoury: home screen, workbench, lockers and a friends' room.
# Video: godot --path <Borda> --write-movie out.avi --fixed-fps 60 -s <this>
# Stills: godot --path <Borda> --fixed-fps 60 -s <this> -- <folder>
# The friends are made up for the picture. Nothing is saved and nothing is sent.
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
	await _wait(3)
	game.lobby.open_page("home")
	await _wait(90)
	await _shot("ana")
	for step in [["weapons",16,"yolda"],["",24,"yolda"],["",90,"tezgah"],["discard",30,"donus"],["",90,"ana"],["wardrobe",25,"yolda"],["",85,"dolap"],
			["style_0_1",70,"baslik"],["style_1_2",70,"uniforma"],["style_2_1",70,"eldiven"],["style_3_2",90,"donanim"],["zoom_style",80,"tumu"],["skin_toggle",110,"tezgah"],["skin_toggle",90,"dolap"],["discard",90,"ana"]]:
		if step[0]!="": game.menus.action(step[0])
		await _wait(step[1])
		await _shot(step[2])
	await _party()
	quit()

# A waiting room without a connection.
func _party():
	var net = game.online
	var look := {name="",choices=Vector4i(1,1,2,2),palette=0,variant=0,book={},avatar=1,bot=false}
	game.set_physics_process(false)
	net.phase = "waiting"
	net.capacity = 8
	net.epic = true
	net.code = "1A2B3C4D"
	net.names = ["Kaptan","Ayşe","Mert","Deniz","","","",""]
	net.replica.seat = 0
	for i in 4:
		var mine := look.duplicate(true)
		mine.choices = [Vector4i(0,0,0,1),Vector4i(1,1,2,2),Vector4i(2,2,1,0),Vector4i(1,0,1,1)][i]
		mine.palette = [0,2,4,6][i]
		mine.avatar = i+1
		net.replica.looks[i] = mine
	game._set_state("online")
	await _wait(100)
	await _shot("oda")

func _wait(frames:int):
	for i in frames: await process_frame

func _shot(label:String):
	if shots=="": return
	count += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d-%s.png"%[shots,count,label])
