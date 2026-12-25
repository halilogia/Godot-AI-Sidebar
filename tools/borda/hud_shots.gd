extends SceneTree

# Stills of the match screen in fixed situations, to compare two versions.
# godot --path <Borda> --fixed-fps 60 -s <this> -- <folder>. Use a separate APPDATA.
var game
var folder := ""

func _initialize(): _run()

func _go(frames:int):
	for i in frames:
		if game.player!=null and game.player.hp>0:
			game.player.shield = 1.
			game.player.velocity = Vector3.ZERO
		await process_frame
		if game.state=="overlay": game._set_state("live")

func _still(name:String):
	await process_frame
	root.get_texture().get_image().save_png(folder+"/"+name+".png")

func _begin(mode:int):
	seed(5)
	if game.state!="menu": game.action("menu")
	await _go(3)
	game.room.preset()
	game.room.mode = mode
	game.room.roster()
	game._select_map(1)
	game.start()
	await _go(200)
	# The scene stands still, only the screen is of interest.
	for unit in game.units:
		if not unit.human: unit.brain.scan = 9999.
	game.rules.mode.points[0] = 2 if mode in [2,4] else 12
	game.rules.mode.points[1] = 1 if mode in [2,4] else 9

func _feed():
	var u:Array = game.units
	game.feedback.feed.clear()
	for row in [[0,5,true],[6,2,false],[1,4,false]]: game.feedback.feed.append({"a":u[row[0]],"b":u[row[1]],"head":row[2],"air":false,"ttl":3.8})

func _run():
	await process_frame
	var node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(node)
	game = node if "studio" in node else node.find_children("*","",true,false).filter(func(n): return "studio" in n).front()
	for i in 3: await process_frame
	folder = OS.get_cmdline_user_args()[0]
	game.profile.saved = true
	game.social.learned = true
	await _begin(8)
	var mode = game.rules.mode
	mode.stocks[0] = [0,1]
	mode.streaks[0] = 2
	mode.stocks[4] = [1,0]
	game.raid.launch(game.units[4])
	_feed()
	await _go(40)
	await _still("raid")
	mode.stocks[0] = [1,1]
	game.raid.fresh = [2.,2.]
	game.player.hp = 24
	game.player.ammo = 5
	await _go(4)
	await _still("low")
	game.controls.mobile = true
	game.player.hp = 100
	game.player.ammo = 22
	await _go(4)
	await _still("touch")
	game.controls.mobile = false
	game.raid.request(1)
	await _go(4)
	await _still("map")
	game.raid.aim.close()
	await _begin(2)
	await _go(5)
	game.buy_left = .02
	await _go(30)
	game.player.vest = 50
	game.player.helmet = 40
	game.player.grenades.assign(["frag","smoke"])
	_feed()
	await _go(4)
	await _still("bomb")
	game.controls.mobile = true
	await _go(4)
	await _still("bomb_touch")
	game.controls.mobile = false
	for m in [6,4]:
		await _begin(m)
		await _still("race" if m==6 else "flags")
	game.action("menu")
	await _go(3)
	game.lobby.handle("play")
	game.lobby.handle("zombies")
	await _go(300)
	await _still("horde")
	quit()
