extends SceneTree

# Walks through the pages of Borda's armoury: inventory, emotes, store, crates and a friends' room.
# Stills: godot --path <Borda> --fixed-fps 60 -s <this> -- <folder>
# Video: godot --path <Borda> --write-movie out.avi --fixed-fps 60 -s <this>
# Run it with a separate APPDATA, crates and emotes change the profile.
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
	await _shot("ana",90)
	lobby.open_page("inventory")
	await _shot("envanter",90)
	lobby.handle("item_6")
	await _shot("kaplama",50)
	lobby.handle("zoom")
	await _shot("yakin",80)
	_expect(game.studio.closeup,"closeup")
	lobby.handle("emotes")
	await _shot("ifade",90)
	lobby.handle("preview_3")
	await _shot("ifade-3",60)
	lobby.handle("preview_8")
	await _shot("ikili",70)
	_expect(game.studio.company.partner!=null and game.studio.company.partner.visible,"partner")
	lobby.open_page("store")
	await _shot("magaza",100)
	_expect(game.studio.company.partner==null,"partner gone")
	lobby.handle("casenext")
	await _shot("magaza-2",60)
	lobby.handle("casefx")
	await _shot("bitiris",70)
	_expect(not game.studio.crate.goods.visible,"empty crate")
	await _wait(120)
	_expect(game.studio.crate.goods.visible,"goods back")
	lobby.handle("trymodel")
	await _shot("model-kapali",60)
	await _shot("model-acik",150)
	await _wait(170)
	_expect(lobby.opening==0. and game.studio.spot=="store","back in store")
	lobby.handle("trycolor")
	await _shot("paket",230)
	await _wait(150)
	lobby.open_page("inventory")
	lobby.show_case(5,false,true)
	await _shot("serit",100)
	await _shot("odul",210)
	await _wait(60)
	_expect(lobby.opening==0. and game.studio.spot=="fitting","back in inventory")
	for page in ["play","profile","custom","friends"]:
		lobby.open_page(page)
		await _wait(20)
	await _shot("arkadaslar",20)
	lobby.open_page("inventory")
	game.action("weapons")
	await _shot("atolye",80)
	game.menus.action("discard")
	await _wait(60)
	_expect(lobby.page=="inventory" and game.studio.spot=="fitting","back from bench")
	lobby.open_page("home")
	await _shot("ana-son",90)
	await _party()
	print("TOUR DONE")
	quit()

# A waiting room without a connection, everybody with another weapon.
func _party():
	var net = game.online
	game.set_physics_process(false)
	net.phase = "waiting"
	net.capacity = 8
	net.epic = true
	net.code = "1A2B3C4D"
	net.names = ["Kaptan","Ayşe","Mert","Deniz","","","",""]
	net.replica.seat = 0
	for i in 4:
		net.replica.looks[i] = {name="",choices=[Vector4i(0,0,0,1),Vector4i(1,1,2,2),Vector4i(2,2,1,0),Vector4i(1,0,1,1)][i],palette=[0,2,4,6][i],variant=0,book={},avatar=i+1,bot=false,weapon=[2,0,8,10][i]}
	game._set_state("online")
	await _shot("oda",100)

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
