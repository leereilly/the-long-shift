extends SceneTree

const STEP := 1.0 / 120.0
const STORY_TIMEOUT := FlightStartup.LAUNCH_NEWS_DURATION + FlightStartup.ADRIFT_DURATION \
	+ FlightStartup.RETURN_NEWS_DURATION + FlightStartup.ELIGIBLE_DURATION + FlightStartup.UPDATE_DURATION \
	+ FlightStartup.MISSION_READY + 20.0
const SEED := 1982
const ORBIT_CENTER := Vector2(1300, 700)
const ORBIT_RADIUS := 300.0
const ORBIT_PERIOD := 8.0
const ORBIT_WARMUP := 12.0
const ORBIT_RECORD := 11.0
const SCROLL_PERIOD := 8.0
const SCROLL_SPEED := 240.0
const SCROLL_AMPLITUDE := 140.0
const SCROLL_START := Vector2(220, 500)
const SCROLL_WARMUP := 16.0
const SCROLL_RECORD := 11.0

class CaptureGame:
	extends "res://scripts/main.gd"

	var clean_capture := false

	func _draw_navigation() -> void:
		if not clean_capture:
			super._draw_navigation()

	func _lose_focus() -> void:
		# Offline Movie Maker input belongs to the harness, not the desktop keyboard.
		pass

	func _close_cabinet() -> void:
		push_error("MEDIA CAPTURE: Recording window closed before the take finished.")
		get_tree().quit(1)

var options: Dictionary = {}
var display: CRTDisplay
var game: CaptureGame
var startup: FlightStartup
var phase := "boot"
var phase_time := 0.0
var ticks := 0
var goal_ticks := 0
var started_at := 0
var completing := false
var minimum_clearance := INF
var loading: Label

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	for i in range(0, arguments.size(), 2):
		if i + 1 >= arguments.size():
			_fail("Expected --option value pairs.")
			return
		options[arguments[i].trim_prefix("--")] = arguments[i + 1]
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("MEDIA CAPTURE: " + message)
	quit(1)

func _write_report(report: Dictionary) -> bool:
	var file := FileAccess.open(str(options["report"]), FileAccess.WRITE)
	if file == null:
		_fail("Cannot write report: " + error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		_fail("Cannot finish report: " + error_string(error))
		return false
	return true

func _run() -> void:
	if not options.has("mode") or not options.has("report"):
		_fail("Pass --mode plan|endless|orbit|scroll and --report PATH.")
		return
	var seconds := float(options.get("seconds", "15"))
	if seconds < 10.0 or seconds > 20.0:
		_fail("Endless survival must be between 10 and 20 seconds.")
		return
	if options.mode == "plan":
		_plan(seconds)
		return
	if options.mode not in ["endless", "orbit", "scroll"] or not options.has("save"):
		_fail("Recording requires --mode endless|orbit|scroll and an isolated --save PATH.")
		return
	if DisplayServer.get_name() == "headless" or not OS.has_feature("movie"):
		_fail("Recording requires a real renderer and --write-movie.")
		return
	if FileAccess.file_exists(str(options.save)):
		_fail("The capture save path must not already exist.")
		return
	root.mode = Window.MODE_WINDOWED
	root.show()
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	started_at = Time.get_ticks_msec()
	display = load("res://scenes/main.tscn").instantiate() as CRTDisplay
	var source := display.get_node("Source")
	var original := source.get_node("Game")
	source.remove_child(original)
	original.pilot.free()
	original.free()
	game = CaptureGame.new()
	game.name = "Game"
	game.progress.save_path = str(options.save)
	source.add_child(game)
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	if game.progress.data.settings != FlightProgress.default_settings():
		_fail("Capture must use fresh, unmodified default settings.")
		return
	game._on_action("replay_intro", 0)
	startup = game.ui.root.get_child(0) as FlightStartup
	startup.set_process(false)
	if options.mode in ["orbit", "scroll"]:
		_begin_demo()
	else:
		goal_ticks = roundi(seconds / STEP)
		startup.hide()
		loading = Label.new()
		loading.text = "INITIALIZING AMBER DISPLAY..."
		loading.position = Vector2(300, 370)
		loading.add_theme_font_size_override("font_size", 26)
		loading.add_theme_color_override("font_color", Color("#ffb32e"))
		game.ui.root.add_child(loading)

func _steer(w: FlightWorld, acceleration: Vector2) -> Vector2i:
	if acceleration.length() < 13.0:
		return Vector2i.ZERO
	var difference := wrapf(acceleration.angle() - w.angle, -PI, PI)
	if absf(difference) <= 0.09:
		return Vector2i.ONE
	return Vector2i(1, 0) if difference < 0 else Vector2i(0, 1)

func _endless_keys(w: FlightWorld) -> Vector2i:
	var target := Vector2(w.position.x + 240.0, 500)
	var nearest_x := INF
	for i in range(0, w.level.walls.size(), 2):
		var top: Rect2 = w.level.walls[i]
		var bottom: Rect2 = w.level.walls[i + 1]
		if top.position.x + top.size.x + 85.0 > w.position.x and top.position.x < nearest_x:
			nearest_x = top.position.x
			target = Vector2(top.position.x + top.size.x + 85.0,
				(top.end.y + bottom.position.y) * 0.5)
	var velocity := Vector2(225, clampf((target.y - w.position.y) * 1.5, -115, 115))
	return _steer(w, (velocity - w.velocity) * 1.8)

func _reset_orbit(w: FlightWorld) -> void:
	w.reset(Campaign.all()[9], false, false, SEED)
	w.position = ORBIT_CENTER + Vector2(ORBIT_RADIUS, 0)
	w.previous_position = w.position
	w.velocity = Vector2(0, ORBIT_RADIUS * TAU / ORBIT_PERIOD)
	w.angle = PI

func _orbit_keys(w: FlightWorld) -> Vector2i:
	var omega := TAU / ORBIT_PERIOD
	var radial := Vector2.from_angle(omega * (w.elapsed + STEP))
	var target := ORBIT_CENTER + radial * ORBIT_RADIUS
	var velocity := Vector2(-radial.y, radial.x) * ORBIT_RADIUS * omega
	var acceleration := -radial * ORBIT_RADIUS * omega * omega
	acceleration += (target - w.position) * 2.4 + (velocity - w.velocity) * 2.8
	acceleration += w.velocity * FlightWorld.DRAG
	for well: Dictionary in w.level.gravity:
		var delta: Vector2 = well.position - w.position
		if delta.length() < float(well.get("range", 600)):
			acceleration -= delta.normalized() * float(well.strength) / maxf(delta.length_squared(), 6400)
	return _steer(w, acceleration)

func _reset_scroll(w: FlightWorld) -> void:
	var level := Campaign.endless_level()
	level.name = "The repeating shift"
	level.bounds = Rect2(0, 0, 20000, 1000)
	level.start = SCROLL_START
	level.exit = Vector2(19000, 500)
	var wavelength := SCROLL_PERIOD * SCROLL_SPEED
	for index in range(1, 30):
		var x := index * 640.0
		var center := SCROLL_START.y + SCROLL_AMPLITUDE * sin(TAU * (x - SCROLL_START.x) / wavelength)
		level.walls.append(Rect2(x, 0, 34, center - 150))
		level.walls.append(Rect2(x, center + 150, 34, 1000 - center - 150))
		var hazard_y := 170.0 if index % 3 != 1 else 830.0
		level.circles.append({"position": Vector2(x + 320, hazard_y), "radius": 55.0})
		if index % 3 == 0:
			level.movers.append({"position": Vector2(x + 440, 810),
				"travel": Vector2(0, 40), "radius": 27.0, "speed": TAU / SCROLL_PERIOD})
		level.stars.append(Vector2(x + 17, center))
	w.reset(level, false, false, SEED)
	w.velocity = Vector2(SCROLL_SPEED, SCROLL_AMPLITUDE * TAU / SCROLL_PERIOD)

func _scroll_keys(w: FlightWorld) -> Vector2i:
	var omega := TAU / SCROLL_PERIOD
	var time := w.elapsed + STEP
	var target := SCROLL_START + Vector2(SCROLL_SPEED * time, SCROLL_AMPLITUDE * sin(omega * time))
	var velocity := Vector2(SCROLL_SPEED, SCROLL_AMPLITUDE * omega * cos(omega * time))
	var acceleration := Vector2(0, -SCROLL_AMPLITUDE * omega * omega * sin(omega * time))
	acceleration += (target - w.position) * 2.4 + (velocity - w.velocity) * 2.8
	return _steer(w, acceleration + w.velocity * FlightWorld.DRAG)

func _flight_keys(w: FlightWorld) -> Vector2i:
	match options.mode:
		"scroll":
			return _scroll_keys(w)
		"orbit":
			return _orbit_keys(w)
		_:
			return _endless_keys(w)

func _flight_report(w: FlightWorld) -> Dictionary:
	return {"seconds": w.elapsed, "distance": w.distance, "score": w.points,
		"state": FlightWorld.State.keys()[w.state], "fuel": w.fuel,
		"position": [w.position.x, w.position.y], "minimum_clearance": minimum_clearance}

func _plan(seconds: float) -> void:
	var w := FlightWorld.new()
	w.reset(Campaign.endless_level(), false, true, SEED)
	minimum_clearance = INF
	for i in range(roundi(seconds / STEP)):
		var keys := _endless_keys(w)
		w.step(STEP, keys.x == 1, keys.y == 1)
		minimum_clearance = minf(minimum_clearance, w.clearance(w.position, FlightWorld.RADIUS, w.elapsed))
		if w.state != FlightWorld.State.FLYING:
			_fail("Endless pilot failed at %.3fs: %s" % [w.elapsed, str(w.events)])
			return
	var endless := _flight_report(w)
	_reset_orbit(w)
	minimum_clearance = INF
	for i in range(roundi((ORBIT_WARMUP + ORBIT_RECORD) / STEP)):
		var keys := _orbit_keys(w)
		w.step(STEP, keys.x == 1, keys.y == 1)
		minimum_clearance = minf(minimum_clearance, w.clearance(w.position, FlightWorld.RADIUS, w.elapsed))
		if w.state != FlightWorld.State.FLYING:
			_fail("Orbital pilot failed at %.3fs: %s" % [w.elapsed, str(w.events)])
			return
	var orbit := _flight_report(w)
	_reset_scroll(w)
	minimum_clearance = INF
	var loop_start := Vector2.ZERO
	var loop_error := INF
	var min_y := INF
	var max_y := -INF
	for i in range(roundi((SCROLL_WARMUP + SCROLL_RECORD) / STEP)):
		var keys := _scroll_keys(w)
		w.step(STEP, keys.x == 1, keys.y == 1)
		minimum_clearance = minf(minimum_clearance, w.clearance(w.position, FlightWorld.RADIUS, w.elapsed))
		if w.state != FlightWorld.State.FLYING or w.velocity.x <= 0.0:
			_fail("Scrolling pilot stopped flying right at %.3fs: %s" % [w.elapsed, str(w.events)])
			return
		if i + 1 == roundi((SCROLL_WARMUP + 2.0) / STEP):
			loop_start = w.position
		if i + 1 == roundi((SCROLL_WARMUP + 2.0 + SCROLL_PERIOD) / STEP):
			loop_error = (w.position - loop_start - Vector2(SCROLL_SPEED * SCROLL_PERIOD, 0)).length()
		if w.elapsed > SCROLL_WARMUP:
			min_y = minf(min_y, w.position.y)
			max_y = maxf(max_y, w.position.y)
	if loop_error > 15.0 or max_y - min_y < 180.0:
		_fail("Scrolling flight did not establish a repeatable weaving path: error %.2f, travel %.2f."
			% [loop_error, max_y - min_y])
		return
	var scroll := _flight_report(w)
	scroll.merge({"loop_position_error": loop_error, "vertical_travel": max_y - min_y})
	if not _write_report({"seed": SEED, "endless": endless, "orbit": orbit,
			"orbit_period": ORBIT_PERIOD, "orbit_record": ORBIT_RECORD,
			"scroll": scroll, "scroll_period": SCROLL_PERIOD,
			"scroll_wavelength": SCROLL_SPEED * SCROLL_PERIOD}):
		return
	print("MEDIA_PLAN_OK")
	quit()

func _begin_demo() -> void:
	var scrolling: bool = options.mode == "scroll"
	game._finish_startup()
	game._launch(0 if scrolling else 9, false)
	if scrolling:
		_reset_scroll(game.world)
		game.clean_capture = true
	else:
		_reset_orbit(game.world)
	game.flight_seed = SEED
	game.input_armed = true
	game.flight_started = true
	game.ui.root.hide()
	# Establish the flight physically, without spending rendered frames on the approach.
	var warmup := SCROLL_WARMUP if scrolling else ORBIT_WARMUP
	for i in range(roundi(warmup / STEP)):
		var keys := _flight_keys(game.world)
		game.left_down = keys.x == 1
		game.right_down = keys.y == 1
		game._physics_process(STEP)
		game._process(STEP)
		if game.world.state != FlightWorld.State.FLYING:
			_fail("Demo flight warmup failed.")
			return
	_lock_camera()
	goal_ticks = roundi((SCROLL_RECORD if scrolling else ORBIT_RECORD) / STEP)
	phase = "flight"
	phase_time = 0.0

func _lock_camera() -> void:
	var center := ORBIT_CENTER
	if options.mode == "scroll":
		var time := game.world.elapsed
		center = Vector2(SCROLL_START.x + SCROLL_SPEED * time + 220 + 70 * cos(TAU * time / SCROLL_PERIOD), 500)
	game.camera_focus = center
	game.camera_center = center
	game.zoom = 0.9

func _shift(side: int) -> void:
	game._key_changed(side, true)
	game._key_changed(side, false)

func _next(next_phase: String) -> void:
	phase = next_phase
	phase_time = 0.0

func _process(dt: float) -> bool:
	if not is_instance_valid(game):
		return false
	if Time.get_ticks_msec() - started_at > 240000:
		_fail("Recording exceeded the four-minute wall-clock watchdog.")
		return false
	if completing:
		return false
	phase_time += dt
	game._process(dt)
	# Occluded macOS windows otherwise record stale frames despite advancing physics.
	RenderingServer.force_draw.call_deferred(false, dt)
	if options.mode in ["orbit", "scroll"]:
		_lock_camera()
	match phase:
		"boot":
			if phase_time >= 1.2:
				game.ui.root.remove_child(loading)
				loading.queue_free()
				startup.show()
				game.audio.unlock()
				_next("story")
		"story":
			startup._process(dt)
			# The opening runs on its own; answer the optional identity prompt as a guest.
			if startup.editing_identity():
				startup.identity_prompt._guest()
			if game.screens.back() == "title":
				_next("title")
			elif phase_time > STORY_TIMEOUT:
				_fail("Story sequence did not reach the menu.")
		"title":
			if phase_time >= 2.5:
				_shift(0)
				_next("select")
		"select":
			if phase_time >= 1.0:
				_shift(1)
				if game.screens.back() != "game" or not game.world.endless:
					_fail("Shift menu input did not launch endless mode.")
					return false
				game.flight_seed = SEED
				game.world.reset(Campaign.endless_level(), false, true, SEED)
				game.input_armed = true
				game.camera_focus = game.world.position
				game._snap_camera()
				_next("flight")
		"flight":
			if game.world.state != FlightWorld.State.FLYING or game.screens.back() != "game":
				_fail("Flight interrupted: " + str(game.world.events))
			elif ticks >= goal_ticks:
				_complete()
	return false

func _physics_process(dt: float) -> bool:
	if not is_instance_valid(game) or phase != "flight" or completing or ticks >= goal_ticks:
		return false
	if absf(dt - STEP) > 0.000001:
		_fail("Capture requires the project's 120 Hz physics rate.")
		return false
	var keys := _flight_keys(game.world)
	game._key_changed(0, keys.x == 1)
	game._key_changed(1, keys.y == 1)
	game._physics_process(dt)
	minimum_clearance = minf(minimum_clearance,
		game.world.clearance(game.world.position, FlightWorld.RADIUS, game.world.elapsed))
	ticks += 1
	return false

func _complete() -> void:
	completing = true
	await process_frame
	var report := _flight_report(game.world)
	report.merge({"mode": options.mode, "seed": SEED, "ticks": ticks,
		"recorded_flight_seconds": ticks * STEP, "username": game.pilot.login,
		"avatar_loaded": game.pilot.avatar != null,
		"music": game.audio.music.stream.resource_path,
		"settings": game.progress.data.settings})
	if not _write_report(report):
		return
	print("MEDIA_CAPTURE_OK " + str(options.mode))
	game.audio.set_process(false)
	for child: Node in game.audio.get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	# Movie Maker needs another mix before playback references can be released.
	await process_frame
	await process_frame
	quit()
