extends SceneTree
## Records the shipped intro cutscene to a PNG sequence, so the video is what a player sees:
##   godot --path . --write-movie <dir>/f.png --fixed-fps 30 \
##         --script res://tools/record_cutscene.gd
## The scene keeps its own timing; a stand-in "player" only advances the dialogue after a page
## finishes typing. ffmpeg turns the frames into MP4 and GIF (see tools/make_cutscene_clip.ps1).

const SCENE := "res://scenes/cutscene/intro.tscn"
## Seconds a finished page stays up before the stand-in advances.
const HOLD := 1.4
const LIMIT := 120.0

var _player: CutscenePlayer
var _t := 0.0
var _hold := 0.0


func _initialize() -> void:
	# The project renders 2D in HDR and tonemaps on screen; the movie writer skips that step, so an
	# HDR capture comes out several stops warmer than the game. Record the tonemapped path instead.
	root.use_hdr_2d = false
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	# The [REC] overlay would be burned into the frames.
	var rec := root.get_node_or_null(^"MovieRecorder")
	if rec:
		rec.queue_free()
	_run.call_deferred()


func _run() -> void:
	_player = (load(SCENE) as PackedScene).instantiate()
	_player.autoplay = false
	_player.next_scene = ""
	root.add_child(_player)
	_player.finished.connect(_done)
	_player.play()
	process_frame.connect(_tick)


func _tick() -> void:
	var delta := root.get_process_delta_time()
	_t += delta
	if _t > LIMIT:
		push_error("record_cutscene: still running after %.0f s" % LIMIT)
		quit(1)
		return
	var box: DialogueBox = _player.get_node("DialogueBox")
	if not box.is_open():
		_hold = 0.0
		return
	if box.is_typing():
		_hold = 0.0
		return
	_hold += delta
	if _hold >= HOLD:
		_hold = 0.0
		box.advance()


func _done() -> void:
	print("[record] cutscene finished at %.1f s" % _t)
	quit(0)
