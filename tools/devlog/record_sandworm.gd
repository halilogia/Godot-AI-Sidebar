extends SceneTree
## Records a 7 second close-up (168 frames @ 24 FPS, camera zoom 2.4, no auto-attack) of Dune Sandworm burrowing, erupting, and leaping in Kızıl Çöl.
## Run: godot --path . --write-movie <dir>/f.png --fixed-fps 24 --script res://tools/record_sandworm.gd

const MAX_FRAMES := 168
var _frame := 0
var _g: Game


func _initialize() -> void:
	root.use_hdr_2d = false
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var rec := root.get_node_or_null(^"MovieRecorder")
	if rec:
		rec.queue_free()
	_run.call_deferred()


func _run() -> void:
	BiomeManager.reset()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	_g = Game.instance
	_g.waves.auto_start = false
	_g.waves._fighting = false
	_g.waves._queue.clear()
	_g.player.god_mode = true
	BiomeManager.enter(BiomeManager.Biome.MOSAIC)
	_g.set_biome(BiomeManager.Biome.MOSAIC, 0.0)
	for n in get_nodes_in_group(&"enemies"):
		n.queue_free()
	await process_frame
	SettingsManager.auto_attack = false
	var ppos := _g.player.global_position
	var w1 := _g.waves.spawn_enemy("sandworm", ppos + Vector2(-60, -10), false, false, true)
	w1._grace = 0.0
	w1._attack_cd = 0.4
	var w2 := _g.waves.spawn_enemy("sandworm_eng", ppos + Vector2(60, -10), false, false, true)
	w2._grace = 0.0
	w2._attack_cd = 0.4
	for n in get_nodes_in_group(&"enemies"):
		if n != w1 and n != w2:
			n.queue_free()
	for n in root.find_children("*", "ShakeCamera", true, false):
		n.zoom = Vector2(1.9, 1.9)
	process_frame.connect(_tick)


func _tick() -> void:
	_frame += 1
	if _frame >= MAX_FRAMES:
		quit(0)
