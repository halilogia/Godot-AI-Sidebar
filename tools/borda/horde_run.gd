extends SceneTree

# Plays Borda's zombie mode with a simple automatic player.
# godot --path <Borda> --fixed-fps 60 [--headless] -s <this> -- <folder or -> <first wave> <seconds> <skill 0..1> [level] [gallery]
# Prints one line per wave. With a folder it also saves stills. Use a separate APPDATA.
var game
var folder := "-"
var skill := 1.
var time := 0.
var limit := 60.
var stills := 0
var downs := 0
var moved := 0
var begun := 0.
var peak := 0

func _initialize(): _run()

func _run():
	await process_frame
	var node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(node)
	game = node if "studio" in node else node.find_children("*","",true,false).filter(func(n): return "studio" in n).front()
	for i in 3: await process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	limit = float(args[2])
	skill = float(args[3])
	seed(7)
	game.room.difficulty = int(args[4]) if args.size()>4 else 1
	game.profile.saved = true
	game.lobby.handle("play")
	game.lobby.handle("zombies")
	var mode = game.rules.mode
	print("START map=",game.map_id," units=",game.units.size()," state=",game.state)
	mode.wave = int(args[1])-1
	mode.dropped_down.connect(func(actor):
		downs += 1
		print("  %5.1f down %s"%[time,actor.tag]))
	mode.perished.connect(func(actor): print("  %5.1f dead %s"%[time,actor.tag]))
	mode.lifted.connect(func(actor,helper): print("  %5.1f lifted %s by %s"%[time,actor.tag,helper.tag if helper else "wave"]))
	mode.wave_started.connect(func(n):
		begun = time
		peak = 0
		print("%5.1f wave %d total %d"%[time,n,mode.waiting.size()]))
	mode.wave_cleared.connect(func(n):
		print("%5.1f cleared %d in %.1fs peak %d | "%[time,n,time-begun,peak]+", ".join(game.shop.team.map(func(a): return "%s hp%d k%d %d₡ %s"%[a.tag,a.hp,a.kills,a.credits,a.weapon.title]))))
	# A later first wave starts with roughly the money earned until then.
	if mode.wave>0:
		for actor in game.shop.team: actor.credits += 700*mode.wave
		game.siege._cleared(mode.wave)
	if args.size()>5: await _gallery()
	physics_frame.connect(_play)
	var next := 4.
	if args.size()>5: return
	while time<limit and game.match_running:
		await process_frame
		if folder!="-" and time>=next:
			next += limit/8.
			_still()
	print("END t=%.1f state=%s wave=%d points=%s left=%d downs=%d kills=%s"%[time,game.state,mode.wave,mode.points,mode.left(),downs,game.shop.team.map(func(a): return a.kills)])
	for u in game.units:
		if u.undead and u.hp>0: print("   alive kind%d at %s idle %.1f"%[u.brain.kind,u.position.snapped(Vector3.ONE*.1),u.brain.idle])
	if game.state=="end":
		for i in 90: await process_frame
		if folder!="-": _still()
	quit()

func _still():
	stills += 1
	root.get_texture().get_image().save_png(folder+"/%02d.png"%stills)

func _play():
	time += 1./60.
	var p = game.player
	var mode = game.rules.mode
	if p==null or not game.match_running: return
	# Another window may take the focus, which opens the pause menu.
	if game.state=="overlay": game._set_state("live")
	peak = maxi(peak,mode.alive)
	game.controls.mouse_fire = false
	if p.hp<=0 or game.rules.intro>0.: return
	if mode.rest>0. and mode.rest<15.:
		if p.primary<0:
			for i in [11,1,18,0]:
				if game.shop.buy(p,i): break
		elif p.reserve<60: game.shop.buy(p,25)
	var foe = null
	var best := 40.
	for u in game.units:
		if not u.undead or u.hp<=0 or not game.encounters.sees(p,u): continue
		var gap:float = p.position.distance_to(u.position)
		if gap<best:
			best = gap
			foe = u
	if foe==null: return
	var aim:Vector3 = foe.eye()-Vector3.UP*lerpf(.6,.1,skill)-p.eye()
	p.rotation.y = lerp_angle(p.rotation.y,atan2(-aim.x,-aim.z),.05+.2*skill)
	game.view_motion.pitch = atan2(aim.y,Vector2(aim.x,aim.z).length())
	if skill>0. and absf(angle_difference(p.rotation.y,atan2(-aim.x,-aim.z)))<.05: game.controls.mouse_fire = true

# The three kinds side by side: standing, walking and striking.
func _gallery():
	for i in 12: await process_frame
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = Vector3(300,0,0)
	var world := WorldEnvironment.new()
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.fov = 38.
	var light := OmniLight3D.new()
	light.position = Vector3(1.5,3.,-4.)
	light.omni_range = 14.
	light.light_energy = 9.
	stage.add_child(light)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4.,2.,-2.)
	fill.light_color = Color("7aa2d8")
	fill.omni_range = 12.
	fill.light_energy = 5.
	stage.add_child(fill)
	var bodies:Array = game.units.filter(func(u): return u.undead)
	var chosen := [bodies[0],bodies[1],bodies[2],bodies[9],bodies[10],bodies[-1]]
	game.set_physics_process(false)
	game.set_process(false)
	game.hud.hide()
	game.view.arm_display.hide()
	for frame in 4:
		for i in chosen.size():
			var u = chosen[i]
			u.global_position = stage.position+Vector3((i-2.5)*1.25,0,0)
			u.rotation.y = [0.,.5,PI*.5,PI][frame]
			u.show()
			u.brain.rising = 0.
			u.brain.strike = -1. if frame<2 else [.75,1.15,.8,1.1,.7,.85][i]
			var pose = game.actors.poses[u]
			pose.reset()
			u.motor.speed = 0. if frame==0 else [1.5,1.5,1.5,4.5,4.5,2.3][i]
			u.motor.gait = 1.1+i*.8
			for k in 40: pose.animate(u,.03)
		cam.global_position = stage.position+Vector3(0,1.3,-7.2)
		cam.look_at(stage.position+Vector3(0,1.02,0))
		cam.make_current()
		for k in 4: await process_frame
		_still()
	quit()
