extends SceneTree

# Plays Borda's raid mode with a simple automatic player and counts the supports.
# godot --path <Borda> --fixed-fps 60 [--headless] -s <this> -- <folder or -> <map id> <seconds> [level]
# With a folder it stages the supports and saves stills instead. Use a separate APPDATA.
var game
var folder := "-"
var time := 0.
var stills := 0
var tally := {}
# An extra argument gives the bots a strike whenever the sky is free.
var flood := false

func _initialize(): _run()

func _add(key:String): tally[key] = tally.get(key,0)+1

func _run():
	await process_frame
	var node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(node)
	game = node if "studio" in node else node.find_children("*","",true,false).filter(func(n): return "studio" in n).front()
	for i in 3: await process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	seed(5)
	game.room.difficulty = int(args[3]) if args.size()>3 else 1
	game.profile.saved = true
	game.lobby.handle("play")
	if folder!="-":
		for i in 40: await process_frame
		_still("play")
	game.lobby.handle("raid")
	print("page=",game.lobby.page," mode=",game.room.mode," ",game.room.summary())
	game.room.accept_vote(int(args[1]))
	game.lobby._launch(int(args[1]))
	var mode = game.rules.mode
	print("START ",game.arena.title," units=",game.units.size()," goal=",mode.goal)
	mode.earned.connect(func(actor,id): _add(["drone","strike"][id]+" earned"))
	game.stats.takedown.connect(func(a,b,_i):
		_add("kills")
		if mode.airborne: _add("bomb self" if a==b else "bomb kills"))
	game.encounters.downed.connect(func(craft,actor,_n,_p):
		_add("drone hits")
		if craft.falling: print("  %.1f drone of %d shot down by %s after %.1fs"%[time,craft.team,actor.tag,craft.age]))
	flood = args.size()>4
	physics_frame.connect(_play)
	if folder!="-":
		await _stage(mode)
		quit()
		return
	var last := [null,null,null]
	while time<float(args[2]) and game.match_running:
		await process_frame
		for i in 3:
			var now = game.raid.strike if i==2 else game.raid.drones[i]
			if now!=null and now!=last[i]:
				_add("strike called" if i==2 else "drone called")
			last[i] = now
	print("END t=%.0f points=%s %s kids=%d state=%s"%[time,game.points,tally,game.raid.get_child_count(),game.state])
	game.action("menu")
	await process_frame
	print("menu mode=",game.room.mode," hazard=",game.encounters.hazard," aircraft=",game.encounters.aircraft.size())
	quit()

func _still(name:String):
	stills += 1
	root.get_texture().get_image().save_png(folder+"/%02d_%s.png"%[stills,name])

func _play():
	time += 1./60.
	var p = game.player
	if p==null or not game.match_running: return
	if game.state=="overlay": game._set_state("live")
	if folder!="-": return
	game.controls.mouse_fire = false
	if p.hp<=0 or game.rules.intro>0.: return
	if flood and game.raid.strike==null:
		var bot = game.units.filter(func(u): return not u.human).pick_random()
		game.rules.mode.stocks[bot.player_id] = [0,1]
		if not game.raid.commander.waits.has(bot): game.raid.commander.waits[bot] = .1
	for id in 2:
		if game.rules.mode.stock(p,id)>0:
			if id==0: game.raid.launch(p)
			elif game.raid.strike==null and not game.encounters.contacts.is_empty(): game.raid.bomb(p,game.encounters.contacts.values()[0].point,Vector3.RIGHT)
	var foe = null
	var best := 40.
	for u in game.units:
		if u.team==p.team or u.hp<=0 or u.shield>0. or not game.encounters.sees(p,u): continue
		var gap:float = p.position.distance_to(u.position)
		if gap<best:
			best = gap
			foe = u
	if foe==null: return
	var aim:Vector3 = foe.eye()-Vector3.UP*.25-p.eye()
	p.rotation.y = lerp_angle(p.rotation.y,atan2(-aim.x,-aim.z),.12)
	game.view_motion.pitch = atan2(aim.y,Vector2(aim.x,aim.z).length())
	if absf(angle_difference(p.rotation.y,atan2(-aim.x,-aim.z)))<.05: game.controls.mouse_fire = true

func _wait(seconds:float):
	var goal := time+seconds
	while time<goal:
		game.player.hp = 100
		await process_frame

func _look(at:Vector3):
	var aim:Vector3 = at-game.player.eye()
	game.player.rotation.y = atan2(-aim.x,-aim.z)
	game.view_motion.pitch = atan2(aim.y,Vector2(aim.x,aim.z).length())

func _stage(mode):
	await _wait(1.2)
	_still("intro")
	await _wait(3.4)
	mode.stocks[0] = [1,1]
	mode.streaks[0] = 2
	game.raid.fresh = [0.,9.]
	await _wait(.6)
	_still("ready")
	game.raid.request(0)
	await _wait(4.)
	mode.stocks[4] = [1,1]
	game.raid.launch(game.units.filter(func(u): return u.player_id==4)[0])
	for i in 50:
		await _wait(.05)
		_look(game.raid.drones[0].position)
	_still("drone")
	game.raid.request(1)
	await _wait(.3)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	var far:Vector3 = game.player.position*Vector3(.2,0,.45)
	game.raid.aim.cursor = Vector2(far.x,far.z)
	game.raid.aim.handle(press)
	game.raid.aim.cursor += Vector2(9.,-1.)
	await _wait(.2)
	_still("target")
	press.pressed = false
	game.raid.aim.handle(press)
	# The strike from a rooftop, without the screen of the player.
	var lens := Camera3D.new()
	game.add_child(lens)
	lens.fov = 62.
	lens.position = far+Vector3(15.,15.,24.)
	lens.look_at(far+Vector3(-1.,5.,-4.))
	lens.make_current()
	game.hud.hide()
	game.view.arm_display.hide()
	var hit = game.raid.strike
	for step in [["siren",1.8],["jet",2.05],["fall",2.9],["bombs",3.55],["blast",3.95],["after",4.9]]:
		while hit.time<step[1]: await process_frame
		if step[0]=="jet":
			lens.look_at(hit.jet.position)
			lens.fov = 24.
			await process_frame
			_still("jet")
			lens.fov = 62.
			lens.look_at(far+Vector3(-1.,5.,-4.))
			continue
		_still(step[0])
	var drone = game.raid.drones[1]
	if drone!=null:
		drone.damage(200)
		for i in 16:
			await _wait(.05)
			if is_instance_valid(drone): lens.look_at(drone.position)
		_still("falling")
	lens.queue_free()
	game.camera.make_current()
	game.hud.show()
	game.view.arm_display.show()
	while game.raid.strike!=null: await _wait(.1)
	var threat = game.units.filter(func(u): return u.player_id==4)[0]
	mode.stocks[4] = [0,1]
	game.raid.bomb(threat,game.player.position,Vector3.FORWARD)
	await _wait(1.6)
	_still("danger")
