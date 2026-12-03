extends SceneTree
## Scripted devlog clips, one per release, recorded with Godot's movie writer:
##   godot --path . --resolution 1280x720 --write-movie <dir>/f.png --fixed-fps 60 \
##         --script res://tools/devlog/record_version_clips.gd -- <clip id>
## Clip ids match tools/devlog/clips.json (arena 0.2.0, roguelite 0.3.0, feel 0.4.0).
## The run is deterministic: fixed seed, fixed fps, scripted input. Orchestrated by make_devlog.ps1.

const BASE := Vector2i(640, 360)
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var _game: Game
var _ai := true
## Clip 1 predates gems and chests, clip 3 must not be interrupted by them.
var _sweep_loot := true


func _initialize() -> void:
	seed(20261110)
	root.content_scale_size = BASE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	# The [REC] overlay would be burned into the frames.
	var rec := root.get_node_or_null(^"MovieRecorder")
	if rec:
		rec.queue_free()
	var args := OS.get_cmdline_user_args()
	_run(args[0] if args.size() > 0 else "arena")


func _run(clip: String) -> void:
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await process_frame
	_game = Game.instance
	_game.waves.auto_start = false
	_game.player.invuln = 9999.0
	process_frame.connect(_tick)
	match clip:
		"arena":
			await _arena()
		"roguelite":
			_sweep_loot = false
			await _roguelite()
		"feel":
			await _feel()
		_:
			push_error("[devlog] unknown clip id '%s'" % clip)
	_steer(Vector2.ZERO)
	print("[devlog] clip '%s' done" % clip)
	quit()


# ------------------------------------------------------------------ clips

## 0.2.0: hero movement, dash and the four spells against a mixed crowd.
func _arena() -> void:
	_ring(["slime", "slime", "skeleton", "slime", "imp", "skeleton", "slime"], 120.0)
	await _walk(Vector2(1, -0.3), 1.2)
	_dash(Vector2(-1, 0.4))
	await _wait(0.8)
	_cast(0)
	await _walk(Vector2(0.3, 1), 1.0)
	_ring(["skeleton", "imp", "slime", "slime", "skeleton", "imp"], 150.0)
	await _wait(1.4)
	_cast(1)
	await _wait(0.5)
	_cast(0)
	await _walk(Vector2(-1, -0.2), 1.2)
	_cast(2)
	await _wait(1.0)
	_ring(["slime", "slime", "slime", "skeleton", "skeleton", "imp", "imp", "slime"], 130.0)
	await _wait(1.0)
	_aim_crowd()
	_cast(3)
	# Net drift stays inside the camera limits, so the hero stays centred for the 9:16 zoom crop.
	await _walk(Vector2(1, -0.5), 1.4)
	_dash(Vector2(-0.8, 0.6))
	await _wait(0.6)
	_cast(2)
	await _wait(1.0)
	_cast(1)
	await _wait(0.4)
	_cast(0)
	await _wait(2.0)


## 0.3.0: gems magnet to the hero, a level-up three-card pick, a gold chest bounces in and opens.
func _roguelite() -> void:
	_ring(["slime", "skeleton", "slime", "imp", "slime", "skeleton"], 110.0)
	await _wait(1.6)
	_cast(0)
	await _wait(1.2)
	_cast(2)
	await _wait(1.2)
	var at := _game.player.global_position
	for i in 16:
		var kind: String = ["blue", "blue", "green", "purple"][i % 4]
		XpGem.drop(_game.entities, at + Vector2.from_angle(float(i) * 0.8) * (95.0 + 10.0 * (i % 3)), kind)
	await _wait(1.2)
	# Three MIKNATIS stacks' worth of range for one beat: the whole ring recoils and rushes in at once.
	var stats := _game.player.stats
	stats.magnet_range = 2.2
	await _wait(1.6)
	stats.magnet_range = 1.0
	var prog := _game.progression
	if prog.pending == 0 and not _game.flow.busy:
		prog.add_xp(prog.need() - prog.xp + 1.0)
	var cards := await _modal("CardSelection") as CardSelection
	if cards:
		await _wait(1.4)
		for i in [0, 1, 2, 1]:
			cards._cards[i]._set_hover(true)
			await _wait(0.4)
			cards._cards[i]._set_hover(false)
		cards._cards[1]._set_hover(true)
		# Gems may have filled several bars; one pick is the story, drop the rest of the queue.
		prog.pending = 1
		cards._on_chosen(cards._cards[1])
	await _wait(1.8)
	var spot := _game.safe_spot(_game.player.global_position + Vector2(64, 6))
	Chest.drop(_game.entities, spot, Chest.Tier.GOLD)
	await _wait(1.2)
	await _walk(Vector2(1, 0.1), 0.6)
	var chest := await _modal("ChestOpening") as ChestOpening
	if chest:
		await _wait(7.6)
		for c in chest.get_children():
			if c is PixelButton:
				c.pressed.emit()
	await _wait(0.8)
	_ring(["imp", "slime", "skeleton", "slime"], 120.0)
	await _wait(1.0)
	_cast(1)
	await _wait(1.6)


## 0.4.0: crested elites, a slow-motion hit-frame telegraph, the wave-5 boss, the run summary.
func _feel() -> void:
	_ring(["skeleton!", "slime", "imp!", "slime", "slime!", "skeleton"], 115.0)
	await _wait(2.4)
	_cast(2)
	await _wait(1.4)
	for e in _game.enemies():
		e.queue_free()
	_ai = false
	var foe := _game.waves.spawn_enemy("skeleton", _game.player.global_position + Vector2(20, 0))
	_game.player.aim_override = foe.global_position
	await physics_frame
	foe._grace = 0.0
	foe._attack_cd = 0.0
	Engine.time_scale = 0.3
	await _wait(1.3)
	Engine.time_scale = 1.0
	_ai = true
	_cast(0)
	await _wait(1.2)
	_game.waves.start_wave(5)
	await _wait(3.4)
	_cast(1)
	await _walk(Vector2(-1, 0.3), 1.2)
	_cast(2)
	await _wait(1.4)
	_aim_crowd()
	_cast(3)
	await _walk(Vector2(1, -0.4), 1.2)
	_cast(0)
	await _wait(2.4)
	_ai = false
	_game.player.invuln = 0.0
	_game.player.hurt(99999.0, _game.player.global_position + Vector2(10, 0))
	await _wait(5.5)


# ------------------------------------------------------------------ hero driver

## Per frame: keep the hero alive and topped up, aim at the nearest foe and hold fire.
func _tick() -> void:
	var p := _game.player
	if p.dead:
		return
	p.hp = p.max_hp
	p.mana = p.max_mana
	if _sweep_loot:
		for n in get_nodes_in_group(&"gems") + get_nodes_in_group(&"chests"):
			n.queue_free()
	if not _ai:
		return
	var best: Enemy = null
	for e in _game.enemies():
		if best == null or e.global_position.distance_squared_to(p.global_position) < best.global_position.distance_squared_to(p.global_position):
			best = e
	if best:
		p.aim_override = best.global_position + Vector2(0, -8)
		p.fire_bolt()


## Points the aim at the densest spot, for the trap.
func _aim_crowd() -> void:
	var foes := _game.enemies()
	if foes.is_empty():
		return
	var sum := Vector2.ZERO
	for e in foes:
		sum += e.global_position
	_game.player.aim_override = sum / foes.size()


func _ring(kinds: Array, radius: float) -> void:
	var at := _game.player.global_position
	for i in kinds.size():
		var dir := Vector2.from_angle(TAU * float(i) / kinds.size() + 0.3)
		_game.waves.spawn_enemy(kinds[i], _game.safe_spot(at + dir * radius))


func _cast(i: int) -> void:
	_game.player.spells.cooldowns[i] = 0.0
	_game.player.spells.cast(i)


func _dash(dir: Vector2) -> void:
	_game.player.stamina = _game.player.max_stamina
	_game.player.try_dash(dir)


func _walk(dir: Vector2, seconds: float) -> void:
	_steer(dir)
	await _wait(seconds)
	_steer(Vector2.ZERO)


## Feeds the input map, so the hero accelerates and animates exactly as with a keyboard.
func _steer(dir: Vector2) -> void:
	var d := dir.normalized()
	var amounts := [-d.x, d.x, -d.y, d.y]
	for i in MOVES.size():
		if amounts[i] > 0.01:
			Input.action_press(MOVES[i], amounts[i])
		else:
			Input.action_release(MOVES[i])


## Waits up to 6 s for a modal of class `type` under RogueFlow; logs and returns null if none came.
func _modal(type: String) -> Node:
	for _i in 360:
		for c in _game.flow.get_children():
			if c.get_script() and c.get_script().get_global_name() == type:
				return c
		await process_frame
	push_warning("[devlog] %s never opened; clip continues without it" % type)
	return null


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
