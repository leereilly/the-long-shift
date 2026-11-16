extends SceneTree

# Review screenshots of the real renderer: title, launch, flight, crash, results.
#   godot --path . --script res://tools/festival_capture.gd -- /absolute/output/dir

const STEP := 1.0 / 120.0

class CaptureGame extends "res://scripts/main.gd":
	func _lose_focus() -> void:
		pass

var output := ""
var viewport: SubViewport
var display: CRTDisplay
var game: Node

func _initialize() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("FESTIVAL CAPTURE: " + message)
	quit(1)

func _pilot(w: FlightWorld, target: Vector2) -> Vector2i:
	var delta := target - w.position
	var velocity := delta.normalized() * minf(200.0, delta.length() * 0.65)
	var acceleration := (velocity - w.velocity) * 1.8
	for well: Dictionary in w.level.gravity:
		var to_well: Vector2 = well.position - w.position
		if to_well.length() < float(well.get("range", 600)):
			acceleration -= to_well.normalized() * float(well.strength) / maxf(to_well.length_squared(), 6400)
	if acceleration.length() < 13.0:
		return Vector2i.ZERO
	var difference := wrapf(acceleration.angle() - w.angle, -PI, PI)
	if absf(difference) <= 0.09:
		return Vector2i.ONE
	return Vector2i(1, 0) if difference < 0 else Vector2i(0, 1)

func _shot(name: String, frames := 8) -> void:
	game.queue_redraw()
	for frame in range(frames):
		game._process(1.0 / 60.0)
		await process_frame
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image.save_png(output.path_join(name + ".png")) != OK:
		_fail("Cannot save " + name)
	print("FESTIVAL_CAPTURED: " + name)

func _tick(left: bool, right: bool) -> void:
	game.left_down = left
	game.right_down = right
	game._physics_process(STEP)
	game._process(STEP)

# Flies the authored star route until the cue returns true; false if the flight ends first.
func _fly(cue: Callable, limit := 20000) -> bool:
	var waypoint := 0
	for tick in range(limit):
		var w: FlightWorld = game.world
		var route: Array = w.level.star_route
		var target: Vector2 = route[waypoint]
		var star: int = w.level.stars.find(target)
		if star >= 0:
			target = w.star_position(star)
		var keys := _pilot(w, target)
		_tick(keys.x == 1, keys.y == 1)
		if w.state != FlightWorld.State.FLYING:
			return w.state == FlightWorld.State.COMPLETE and cue.call(w, tick)
		var orbit_collected: bool = star >= 0 and w.level.get("star_orbits", {}).has(star) and w.stars_taken[star]
		if (orbit_collected or (w.position.distance_to(target) < 20 and w.velocity.length() < 95)) and waypoint < route.size() - 1:
			waypoint += 1
		if cue.call(w, tick):
			return true
	return false

func _begin(index: int, endless := false) -> void:
	game._launch(index, endless, 1982)
	game.flight_started = true
	game.input_armed = true

func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1 or DisplayServer.get_name() == "headless":
		_fail("Use a real renderer and pass one absolute output directory after --.")
		return
	output = arguments[0]
	ProjectSettings.set_setting("scores/environment", "offline")
	DirAccess.make_dir_recursive_absolute(output)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1440, 900)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	display = (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var placeholder := display.get_node("Source/Game")
	placeholder.set_script(CaptureGame)
	game = placeholder
	game.progress.save_path = "user://festival-capture-%d.json" % Time.get_ticks_usec()
	viewport.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.hdr_enabled = false
	game.ui.apply_display_settings(game.progress.data.settings)

	await _shot("01-title", 20)
	for frame in range(60 * 8 + 20):
		game._process(1.0 / 60.0)
	await _shot("01b-title-flyby", 2)

	game._launch(0, false, 1982)
	await _shot("02-launch-pad", 12)

	_begin(0)
	await _fly(func(w: FlightWorld, _t: int) -> bool: return w.thrusting and w.velocity.length() > 150.0)
	await _shot("03-first-burn", 3)

	_begin(0)
	for tick in range(2000):
		_tick(true, true)
		if game.world.velocity.length() > 300.0:
			break
	for tick in range(600):
		_tick(false, true)
		if absf(game.world.angle - PI * 0.5) < 0.1:
			break
	for tick in range(4000):
		_tick(true, true)
		if game.world.state == FlightWorld.State.DEAD:
			break
	for frame in range(9):
		game._process(1.0 / 60.0)
	await _shot("04-crash", 2)

	_begin(8)
	game.tutorial_step = 6
	await _fly(func(w: FlightWorld, _t: int) -> bool:
		return w.collected_count() >= 1 and w.thrusting and w.velocity.length() > 120.0)
	await _shot("05-gravity", 3)

	_begin(4)
	game.tutorial_step = 6
	await _fly(func(w: FlightWorld, _t: int) -> bool:
		return w.collected_count() >= 2 and w.thrusting and w.velocity.length() > 120.0)
	await _shot("06-needle", 3)

	_begin(0, true)
	for tick in range(120 * 9):
		var w: FlightWorld = game.world
		var keys := _pilot(w, Vector2(w.position.x + 400.0, 500.0))
		_tick(keys.x == 1, keys.y == 1)
		if w.state != FlightWorld.State.FLYING:
			break
	await _shot("07-endless", 3)

	_begin(0)
	game.tutorial_step = 6
	await _fly(func(w: FlightWorld, _t: int) -> bool: return w.state == FlightWorld.State.COMPLETE)
	await _shot("08-results", 20)

	await _gags()
	await _menus()
	if FileAccess.file_exists(game.progress.save_path):
		DirAccess.remove_absolute(game.progress.save_path)
	quit(0)

func _aim(angle: float) -> void:
	for tick in range(900):
		var difference := wrapf(angle - game.world.angle, -PI, PI)
		if absf(difference) < 0.03:
			break
		_tick(difference < 0, difference > 0)

func _gags() -> void:
	# A long powerslide across the first flight: skid marks, callouts, brake lights.
	_begin(0)
	game.tutorial_step = 6
	for tick in range(220):
		_tick(true, true)
	_aim(-PI * 0.5)
	for tick in range(150):
		_tick(true, true)
	await _shot("09-powerslide", 2)
	for tick in range(120):
		_tick(false, false)
	_aim(game.world.velocity.angle())
	for tick in range(40):
		_tick(false, false)
	await _shot("10-style-callout", 2)

	# Straight into the first asteroid, twice, to leave wreck markers behind.
	for attempt in range(2):
		_begin(0) if attempt == 0 else game._restart_after_death()
		game.tutorial_step = 6
		_aim(Vector2(220, 550).angle_to_point(Vector2(1160 + attempt * 60, 250)))
		for tick in range(3000):
			_tick(true, true)
			if game.world.state == FlightWorld.State.DEAD:
				break
		for frame in range(14):
			game._process(1.0 / 60.0)
		if attempt == 0:
			await _shot("11-wreck", 2)
			for frame in range(30):
				game._process(1.0 / 60.0)
	game._restart_after_death()
	_aim(Vector2(220, 550).angle_to_point(Vector2(1000, 420)))
	for tick in range(330):
		_tick(true, true)
	for tick in range(170):
		_tick(false, false)
	await _shot("12-crash-sites", 2)

	game.teslop.post(TeslopOS.ADS[0])
	game.teslop.age = 3.0
	game.teslop.sticky = 4.2
	await _shot("13-teslop-os", 2)

	game.teslop.session_deaths = 12
	game.teslop.sticky = 0.0
	_aim(-PI * 0.5)
	for tick in range(3000):
		_tick(true, true)
		if game.world.state == FlightWorld.State.DEAD:
			break
	for frame in range(120):
		game._process(1.0 / 60.0)
	await _shot("14-driver-fault", 1)

	game._launch(0, false, 1982)
	for frame in range(60 * 14):
		game._process(1.0 / 60.0)
	game.visual_time = 0.05
	await _shot("15-idle-hazards", 1)

func _menus() -> void:
	game._on_action("title", 0)
	game._on_action("levels", 0)
	await _shot("16-flight-log", 6)
	game._on_action("back", 0)
	game._on_action("settings", 0)
	await _shot("17-settings", 6)
	game._on_action("back", 0)
	game._on_action("credits", 0)
	await _shot("18-credits", 6)
	game._on_action("back", 0)
	_begin(0)
	for tick in range(200):
		_tick(true, true)
	game._on_action("pause", 0)
	await _shot("19-pause", 6)
	game._on_action("title", 0)
	_begin(0, true)
	for tick in range(2000):
		_tick(true, true)
		if game.world.state == FlightWorld.State.DEAD:
			break
	for frame in range(60):
		game._process(1.0 / 60.0)
	await _shot("20-endless-results", 8)
