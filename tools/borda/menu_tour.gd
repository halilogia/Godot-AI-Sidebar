extends SceneTree

# Stills of every Borda menu, to compare two versions of the interface.
# godot --path <Borda> --fixed-fps 60 -s <this> -- <folder> <part: 0, 1 or all> [language]
# Run it with a separate APPDATA.
var game
var shots := ""
var count := 0

func _initialize(): _run()

func _run():
	await process_frame
	var node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(node)
	game = node if "studio" in node else node.find_children("*","",true,false).filter(func(n): return "studio" in n).front()
	await _wait(3)
	var args := OS.get_cmdline_user_args()
	shots = args[0]
	var part:String = args[1]
	if args.size()>2: TranslationServer.set_locale(args[2])
	var data:Dictionary = game.profile.data
	data.name = "Kurt"
	data.xp = 2380
	data.crates = 2
	data.claims = []
	data.daily[game.profile.Rewards.tasks(data)[0][1]] = 99
	var lobby = game.lobby
	if part!="1":
		lobby.open_page("home")
		await _shot("ana",60)
		for page in ["play","ballot","custom","room","vote","competitive","guide"]:
			if page=="ballot": lobby.handle("quick")
			elif page=="vote":
				lobby.open_page("custom")
				lobby.handle("ready")
			else: lobby.open_page(page)
			await _shot(page,75)
		for tab in 3:
			lobby.open_page("friends")
			lobby.handle("people_%d"%tab)
			await _shot("arkadas",40)
		lobby.open_page("career")
		await _shot("kariyer",30)
	if part!="0":
		for page in ["inventory","emotes","store"]:
			lobby.open_page(page)
			await _shot(page,75)
		lobby.open_page("home")
		game.menus.action("wardrobe")
		await _shot("karakter",70)
		game.menus.action("skin_toggle")
		await _shot("atolye",90)
		game.menus.action("discard")
		game.menus.action("settings")
		for tab in [0,1,4]:
			game.menus.action("tab_%d"%tab)
			await _shot("ayarlar",20)
		game.menus.action("close_settings")
		game.room.preset()
		game.room.mode = 0
		game.room.roster()
		game.start()
		game.rules.intro = 0.
		await _wait(60)
		await _shot("mac",10)
		game._set_state("overlay")
		await _shot("mac-menu",30)
		game._set_state("live")
		game._finish()
		await _wait(200)
		game.finale.skip() if game.finale.has_method("skip") else game.finale.advance(60.)
		await _shot("sonuc",200)
	print("MENUS DONE")
	quit()

func _wait(frames:int):
	for i in frames: await process_frame

func _shot(label:String,frames:int):
	await _wait(frames)
	count += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d-%s.png"%[shots,count,label])
