extends SceneTree

# The same filled profile every time, to compare two versions of Borda's profile page.
# Stills: godot --path <Borda> --fixed-fps 60 -s <this> -- <folder> [language]
# Video: godot --path <Borda> --write-movie out.avi --fixed-fps 60 -s <this>
# Run it with a separate APPDATA, the profile changes.
var shots := ""
var game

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
	if OS.get_cmdline_user_args().size()>1: TranslationServer.set_locale(OS.get_cmdline_user_args()[1])
	var data:Dictionary = game.profile.data
	var rewards = game.profile.Rewards
	data.name = "Kurt"
	data.avatar = 3
	data.xp = 2380
	data.crates = 2
	data.claims = []
	data.weekly_claims = []
	data.medals = [214,61,18,4,1,9,0,37]
	for i in 4:
		var task:Array = rewards.tasks(data)[i]
		data.daily[task[1]] = [task[2],task[2],floori(task[2]*.6),0][i]
	for i in 3:
		var task:Array = rewards.weeks(data)[i]
		data.weekly[task[1]] = [floori(task[2]*.75),floori(task[2]*.6),floori(task[2]*.2)][i]
	data.claims = [1]
	var lobby = game.lobby
	lobby.open_page("home")
	await _wait(70)
	lobby.handle("profile")
	for i in 6: await _shot("giris-%d"%i,8)
	await _shot("profil",110)
	lobby.handle("claim_0")
	for i in 5: await _shot("odul-%d"%i,12)
	await _shot("sonra",70)
	print("DONE")
	quit()

func _wait(frames:int):
	for i in frames: await process_frame

func _shot(label:String,frames:int):
	await _wait(frames)
	if shots=="": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png"%[shots,label])
