extends SceneTree

# Walks to Borda's briefing table, through the pages of a new match, then shows the wolf medals.
# Stills: godot --path <Borda> --fixed-fps 60 -s <this> -- <folder>
# Video: godot --path <Borda> --write-movie out.avi --fixed-fps 60 -s <this>
# Run it with a separate APPDATA.
var shots := ""
var game
var count := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()>0: shots = args[0]
	_run()

func _run():
	await process_frame
	var node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(node)
	game = node if "studio" in node else node.find_children("*","",true,false).filter(func(n): return "studio" in n).front()
	await _wait(3)
	var lobby = game.lobby
	lobby.open_page("home")
	await _shot("ana",80)
	lobby.handle("primary")
	await _shot("yol-1",22)
	await _shot("yol-2",26)
	await _shot("oyna",90)
	await _shot("degisim",340)
	await _shot("oyna-2",70)
	lobby.handle("quick")
	await _shot("oylama",80)
	lobby.handle("ballot_1")
	await _wait(90)
	lobby.open_page("play")
	lobby.handle("tactical")
	await _shot("bomba",110)
	lobby.back()
	lobby.handle("custom")
	lobby.handle("mode_1")
	await _shot("ozel",110)
	lobby.handle("mode_0")
	lobby.handle("room")
	await _shot("oda",60)
	lobby.handle("create")
	await _shot("harita",60)
	lobby.open_page("competitive")
	await _shot("ligler",40)
	lobby.open_page("inventory")
	await _shot("envanter",90)
	lobby.open_page("play")
	await _wait(60)
	lobby.back()
	await _shot("ana-son",100)
	await _medals()
	print("TOUR DONE")
	quit()

func _medals():
	var room = game.room
	room.preset()
	room.mode = 0
	room.roster()
	game.start()
	game.rules.intro = 0.
	await _wait(30)
	var tag:String = game.units[4].tag
	var d = game.director
	var rows := [[1,1,false,false],[1,2,true,false],[2,2,false,false],[3,3,true,false],[4,4,false,false],[1,1,false,true],[1,5,false,false]]
	for row in rows:
		d.honour(tag,row[0],row[1],row[2],row[3],100)
		await _shot("rozet-giris",5)
		await _shot("rozet",28)
	d.assisted("+40   ASİST   /   "+tag)
	await _shot("asist-yan",25)
	d.medal_left = 0.
	await _shot("asist",20)

func _wait(frames:int):
	for i in frames: await process_frame

func _shot(label:String,frames:int):
	await _wait(frames)
	if shots=="": return
	count += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d-%s.png"%[shots,count,label])
