extends "res://tools/action_capture.gd"

# Records the trailer's gameplay cuts with Movie Maker, so the AVI carries the real renderer and
# the game's own sound effects. Music is muted here; make_trailer.py lays the soundtrack under
# the whole edit so it stays continuous across hard cuts.

const MOVIE_FPS := 60
const LEAD_FRAMES := 30
const CUT_SECONDS := 3.0
const CRASH_HOLD := 1.5
const CRASH_RELEASE := 1.0
const CUTS := [
	{"take": "slalom-near-misses", "caption": "THREAD THE GAPS"},
	{"take": "drift-race", "caption": "DRIFT THE CORNERS"},
	{"take": "moving-gauntlet", "caption": "DODGE WHAT MOVES"},
	{"take": "gravity-hairpin", "caption": "SLINGSHOT GRAVITY"},
	{"take": "slalom-near-misses", "caption": "ZERO BRAKES", "crash": true},
]

var shade: ColorRect
var frames := 0

func _take(name: String) -> Dictionary:
	for take: Dictionary in TAKES:
		if take.name == name:
			return take
	return {}

func _crash_plan(take: Dictionary) -> float:
	# Proves full throttle really hits a gate soon after the pilot stops steering.
	var w := FlightWorld.new()
	_reset(w, take, _course(take))
	var layout := _stage(w, take)
	var period_ticks := roundi(float(take.period) / STEP)
	for tick in range(period_ticks * 3):
		var keys := _keys(w, take)
		w.step(STEP, keys.x == 1, keys.y == 1)
	_restore(w, layout)
	for tick in range(roundi(CRASH_RELEASE / STEP)):
		var keys := _keys(w, take)
		w.step(STEP, keys.x == 1, keys.y == 1)
	for tick in range(roundi(2.0 / STEP)):
		w.step(STEP, true, true)
		if w.state == FlightWorld.State.DEAD:
			return CRASH_RELEASE + (tick + 1) * STEP
	return INF

func _silence() -> void:
	var loops: Array = [game_audio().engine, game_audio().jets, game_audio().music]
	loops.append_array(game_audio()._speaker_players)
	for child: Node in game_audio().get_children():
		if child is AudioStreamPlayer and child not in loops:
			child.stop()
	for voice: Dictionary in game_audio()._voice_state:
		voice.remaining = 0.0
		voice.pending = {}

var _game: CaptureGame

func game_audio() -> Node:
	return _game.audio

func _frame() -> void:
	_game._process(1.0 / MOVIE_FPS)
	await process_frame
	RenderingServer.force_draw.call_deferred(false, 1.0 / MOVIE_FPS)
	frames += 1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("Pass REPORT_PATH SAVE_PATH after --.")
		return
	var plan := _plan()
	if plan.is_empty():
		return
	var crash_seconds := _crash_plan(_take("slalom-near-misses"))
	if crash_seconds > CRASH_RELEASE + 1.0:
		_fail("The zero-brakes cut does not crash soon enough after full throttle.")
		return
	if DisplayServer.get_name() == "headless" or not OS.has_feature("movie"):
		_fail("Recording requires a real renderer and --write-movie.")
		return
	if Engine.physics_ticks_per_second != roundi(1.0 / STEP):
		_fail("Capture requires the project's 120 Hz physics rate.")
		return
	var save_path := args[1]
	if FileAccess.file_exists(save_path):
		_fail("Refusing to overwrite an existing capture save.")
		return
	ProjectSettings.set_setting("scores/environment", "offline")
	root.mode = Window.MODE_WINDOWED
	root.show()
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	var display := load("res://scenes/main.tscn").instantiate() as CRTDisplay
	var source := display.get_node("Source")
	var original := source.get_node("Game")
	source.remove_child(original)
	original.pilot.free()
	original.free()
	_game = CaptureGame.new()
	_game.name = "Game"
	_game.progress.save_path = save_path
	source.add_child(_game)
	root.add_child(display)
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.set_process_input(false)
	_game.set_process_unhandled_input(false)
	var settings: Dictionary = _game.progress.data.settings
	for setting in ["hdr_enabled", "noise_enabled", "tear_enabled", "hold_enabled", "jitter_enabled", "scan_instability_enabled"]:
		settings[setting] = false
	settings.color_scheme = "defaultamber"
	settings.music = 0.0
	_game._apply_color_scheme()
	_game.ui.apply_display_settings(settings)
	_game.audio.apply_settings(settings)
	shade = ColorRect.new()
	shade.color = Color("#120b08")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	for i in range(LEAD_FRAMES):
		await _frame()
	var reports: Array[Dictionary] = []
	var first_frame := frames
	for cut: Dictionary in CUTS:
		var take := _take(str(cut.take))
		_game._launch(0, false, SEED)
		_game.audio.unlock()
		_reset(_game.world, take, _course(take))
		var layout := _stage(_game.world, take)
		_game.flight_started = true
		_game.input_armed = true
		_game.tutorial_step = 6
		_game.ui.root.hide()
		var warmup := roundi(float(take.period) * 3 / STEP)
		for tick in range(warmup):
			var keys := _keys(_game.world, take)
			_game.left_down = keys.x == 1
			_game.right_down = keys.y == 1
			_game._physics_process(STEP)
			_game._process(STEP)
		if _game.world.state != FlightWorld.State.FLYING:
			_fail("Trailer warmup collided in " + str(take.name))
			return
		_restore(_game.world, layout)
		_silence()
		shade.hide()
		var start := frames
		var crashed := false
		var crash_camera := Vector2.ZERO
		var near_misses := 0
		var length := roundi((CRASH_RELEASE + CRASH_HOLD + 1.0 if cut.get("crash", false) else CUT_SECONDS) * MOVIE_FPS)
		for frame in range(length):
			var throttle: bool = cut.get("crash", false) and frame >= roundi(CRASH_RELEASE * MOVIE_FPS)
			for substep in range(roundi(1.0 / (STEP * MOVIE_FPS))):
				var keys := Vector2i.ONE if throttle else _keys(_game.world, take)
				_game.left_down = keys.x == 1
				_game.right_down = keys.y == 1
				_game._physics_process(STEP)
				for event: Dictionary in _game.world.events:
					if event.type == "near":
						near_misses += 1
				if _game.world.state == FlightWorld.State.DEAD and not crashed:
					crashed = true
					crash_camera = _game.world.position
				if _game.world.state != FlightWorld.State.FLYING and not cut.get("crash", false):
					_fail("Trailer cut collided: " + str(take.name))
					return
			if crashed:
				# Hold on the wreck instead of restarting the level.
				_game.death_timer = maxf(_game.death_timer, 2.0 / MOVIE_FPS)
				_game.camera_center = crash_camera
				_game.camera_focus = crash_camera
			else:
				_camera(_game, take)
			await _frame()
			if crashed and frames - start >= roundi((crash_seconds + CRASH_HOLD) * MOVIE_FPS):
				break
		if cut.get("crash", false) and not crashed:
			_fail("The zero-brakes cut never crashed.")
			return
		reports.append({"take": take.name, "caption": cut.caption, "start_frame": start - first_frame,
			"frames": frames - start, "crash": crashed, "near_misses": near_misses})
		print("TRAILER_CUT_OK " + str(take.name))
	var report := {"fps": MOVIE_FPS, "lead_frames": first_frame, "total_frames": frames - first_frame,
		"cuts": reports, "renderer": RenderingServer.get_current_rendering_method(),
		"music_muted_in_capture": true}
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		_fail("Could not write the trailer capture report.")
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("TRAILER_CAPTURE_OK")
	_game.audio.set_process(false)
	for child: Node in _game.audio.get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	await process_frame
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	quit()
