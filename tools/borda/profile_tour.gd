extends SceneTree

# Walks to Borda's trophy wall with a filled profile, claims tasks and plays the sniper rule for a moment.
# Stills: godot --path <Borda> --fixed-fps 60 -s <this> -- <folder>
# Run it with a separate APPDATA, the profile changes.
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
	var data:Dictionary = game.profile.data
	_expect(data.medals.size()==8 and data.week!="","new fields")
	lobby.open_page("home")
	await _shot("ana",80)
	lobby.handle("profile")
	await _shot("yol-1",18)
	await _shot("yol-2",22)
	await _shot("bos",80)
	data.xp = 2380
	data.medals = [214,61,18,4,1,9,0,37]
	for task in game.profile.Rewards.tasks(data): data.daily[task[1]] = task[2]
	for task in game.profile.Rewards.weeks(data): data.weekly[task[1]] = floori(task[2]*.6)
	data.weekly[game.profile.Rewards.weeks(data)[0][1]] = 999
	data.claims = []
	data.weekly_claims = []
	var before := [data.xp,data.crates]
	lobby.handle("claim_1")
	lobby.handle("claim_4")
	lobby.handle("claim_4")
	lobby.handle("claim_5")
	_expect(data.xp==before[0]+600 and data.crates==before[1]+3+int(data.xp>=2500 and before[0]<2000),"claims %d %d"%[data.xp,data.crates])
	lobby.handle("medal_4")
	await _shot("dolu",20)
	await _shot("dolu-2",80)
	for page in ["career","friends","avatars"]:
		lobby.open_page(page)
		await _shot(page,20)
	lobby.back()
	lobby.back()
	await _wait(60)
	lobby.open_page("inventory")
	await _wait(40)
	lobby.handle("tasks")
	await _shot("envanterden",30)
	await _wait(60)
	lobby.open_page("play")
	await _shot("oyna",120)
	lobby.handle("snipers")
	_expect(game.room.marksmen and lobby.page=="vote","snipers vote")
	lobby.handle("vote_1")
	game.rules.intro = 1.
	await _shot("nisanci",20)
	await _wait(60)
	var top := 0.
	var bots := {}
	for i in 900:
		await physics_frame
		if i%150==0: game.controls.jump = true
		top = maxf(top,game.player.position.y)
		for u in game.units:
			if u!=game.player and u.position.y>1.5: bots[u] = true
		if i==40: await _shot("havada",1)
	_expect(top>2.2 and top<5.6,"jump %.2f"%top)
	_expect(bots.size()>=4,"bots jump %d"%bots.size())
	_expect(game.units.all(func(u): return absf(u.position.x)<game.arena.bounds.x+1. and absf(u.position.z)<game.arena.bounds.y+1.),"inside")
	print("score ",game.rules.points," title ",game.rules.mode.title())
	game.director.haul = [2,1,1,0,0,0,0,0]
	game.profile.collect(game.director.haul)
	_expect(data.medals[0]==216 and game.director.haul[0]==0,"collect")
	# Stands still with one point of health until somebody hits.
	var seen := false
	for i in 3600:
		await physics_frame
		if game.player.hp>0:
			game.player.hp = 1
			game.player.shield = 0.
		seen = game.replay.active
		if seen: break
	await _shot("olum",12)
	_expect(seen,"death camera")
	await _wait(100)
	_expect(not game.replay.active and game.player.hp>0,"back in the match")
	print("TOUR DONE")
	quit()

func _expect(ok:bool,label:String):
	print("ok   " if ok else "FAIL ",label)

func _wait(frames:int):
	for i in frames: await process_frame

func _shot(label:String,frames:int):
	await _wait(frames)
	if shots=="": return
	count += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d-%s.png"%[shots,count,label])
