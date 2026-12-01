extends SceneTree

const STEP := 1.0 / 120.0
const TAKES := [
	{"flight": 4, "stars": 2, "name": "01-thread-the-needle"},
	{"flight": 9, "stars": 2, "name": "02-orbital-etiquette"},
	{"flight": 13, "stars": 1, "name": "03-wide-load"},
	{"flight": 16, "stars": 2, "name": "04-rush-hour"},
	{"flight": 19, "stars": 2, "name": "05-shift-happens"},
]

class CaptureGame:
	extends "res://scripts/main.gd"

	func _lose_focus() -> void:
		pass

var output := ""

func _initialize() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("MARKETING: " + message)
	quit(1)

func _pilot(w: FlightWorld, target: Vector2) -> Vector2i:
	var delta := target - w.position
	var velocity := delta.normalized() * minf(180.0, delta.length() * 0.65)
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

func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1 or DisplayServer.get_name() == "headless":
		_fail("Use a real renderer and pass one absolute output directory after --.")
		return
	output = arguments[0]
	ProjectSettings.set_setting("scores/environment", "offline")
	DirAccess.make_dir_recursive_absolute(output)
	var logo := Image.new()
	if logo.load_svg_from_string(FileAccess.get_file_as_string(output + "/logo.svg"), 8.0) != OK:
		_fail("Cannot rasterize logo.svg.")
		return
	logo.resize(3840, 1436, Image.INTERPOLATE_LANCZOS)
	if logo.save_png(output + "/logo-3840.png") != OK:
		_fail("Cannot save logo.")
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(3840, 2400)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.pilot.free()
	game.set_script(CaptureGame)
	var save_path := output.path_join("capture-save.json")
	if FileAccess.file_exists(save_path):
		_fail("Refusing to overwrite an existing capture save.")
		return
	game.progress.save_path = save_path
	viewport.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.hdr_enabled = false
	game.progress.data.settings.color_scheme = "defaultamber"
	game._apply_color_scheme()
	game.ui.apply_display_settings(game.progress.data.settings)
	var report: Array[Dictionary] = []
	for take: Dictionary in TAKES:
		game._launch(int(take.flight), false, 1982)
		game.flight_started = true
		game.input_armed = true
		game.tutorial_step = 6
		var waypoint := 0
		var after_star := -1
		var captured := false
		for tick in range(16000):
			var w: FlightWorld = game.world
			var route: Array = w.level.star_route
			var target: Vector2 = route[waypoint]
			var star: int = w.level.stars.find(target)
			if star >= 0:
				target = w.star_position(star)
			var keys := _pilot(w, target)
			game.left_down = keys.x == 1
			game.right_down = keys.y == 1
			game._physics_process(STEP)
			game._process(STEP)
			if w.state != FlightWorld.State.FLYING:
				_fail("Flight %d stopped before its shot at %.2fs." % [int(take.flight) + 1, w.elapsed])
				return
			var orbit_collected: bool = star >= 0 and w.level.get("star_orbits", {}).has(star) and w.stars_taken[star]
			if (orbit_collected or (w.position.distance_to(target) < 20 and w.velocity.length() < 95)) and waypoint < route.size() - 1:
				waypoint += 1
			if after_star < 0 and w.collected_count() >= int(take.stars):
				after_star = tick
			if after_star >= 0 and tick - after_star > 12 and w.thrusting and w.velocity.length() > 125:
				game._emit_hud()
				game.queue_redraw()
				display.reset_history()
				for frame in range(8):
					await process_frame
					await RenderingServer.frame_post_draw
				if game.ui.screen != "game" or game.screens != ["game"]:
					_fail("Screenshot capture left active gameplay.")
					return
				var path := output.path_join(str(take.name) + ".png")
				var image := viewport.get_texture().get_image()
				if image.get_size() != Vector2i(3840, 2400) or image.save_png(path) != OK:
					_fail("Screenshot dimensions or save failed.")
					return
				report.append({"file": str(take.name) + ".png", "flight": int(take.flight) + 1,
					"title": w.level.name, "seed": 1982, "seconds": w.elapsed,
					"stars": w.collected_count(), "speed": w.velocity.length(), "thrusting": w.thrusting,
					"cargo_attached": w.cargo_attached, "position": [w.position.x, w.position.y],
					"renderer": RenderingServer.get_current_rendering_method(), "screen": game.ui.screen})
				print("MARKETING_CAPTURED: " + str(take.name))
				captured = true
				break
		if not captured:
			_fail("Timed out reaching the screenshot cue.")
			return
	var file := FileAccess.open(output.path_join("captures.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	quit(0)
