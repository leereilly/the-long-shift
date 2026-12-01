extends SceneTree

# Review screenshots of the campaign finale with the real renderer.
#   godot --path . --script res://tools/finale_capture.gd -- /absolute/output/dir

const STEP := 1.0 / 120.0

class CaptureGame extends "res://scripts/main.gd":
	func _lose_focus() -> void:
		pass

var output := ""
var viewport: SubViewport
var game: Node
var finale: FlightReentry

func _initialize() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("FINALE CAPTURE: " + message)
	quit(1)

func _shot(name: String) -> void:
	for frame in range(3):
		if is_instance_valid(finale):
			finale.queue_redraw()
		game._process(0.0)
		await process_frame
		await RenderingServer.frame_post_draw
	if viewport.get_texture().get_image().save_png(output.path_join(name + ".png")) != OK:
		_fail("Cannot save " + name)
	print("FINALE_CAPTURED: " + name)

func _start(seed_value: int) -> void:
	if game.screens.back() == "finale":
		game._finish_finale()
	game._start_finale()
	finale = game.finale
	finale.set_process(false)
	finale.set_physics_process(false)
	finale.course_seed = seed_value
	finale.sim = null
	finale.prepare()

func _run_to(stage: String, seconds: float) -> void:
	while finale.stage != stage or finale.clock < seconds:
		finale.advance(STEP)
		if finale.stage == "complete":
			return

# Flies the landing with a steady two-button pilot until the cue returns true.
func _descend(cue: Callable, steady := true) -> void:
	while finale.stage == "descent" and not cue.call():
		var error := -finale.sim.tilt - 0.45 * finale.sim.spin
		finale.shift_changed(0, steady and error < -0.002)
		finale.shift_changed(1, steady and error > 0.002)
		finale.tick(STEP)
		finale.advance(STEP)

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
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var placeholder := display.get_node("Source/Game")
	placeholder.set_script(CaptureGame)
	game = placeholder
	game.progress.save_path = "user://finale-capture-%d.json" % Time.get_ticks_usec()
	viewport.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.hdr_enabled = false
	game.ui.apply_display_settings(game.progress.data.settings)
	game._launch(game.levels.size() - 1, false, 1982)

	_start(11)
	for cut: Array in [["dock", 2.6, "01-approach"], ["dock", 4.6, "02-docked"], ["dock", 5.9, "03-ignition"],
			["orbit", 2.0, "04-ascent"], ["orbit", 4.4, "05-orbit"], ["orbit", 7.6, "06-deorbit"],
			["descent", 1.0, "07-you-have-the-rocket"]]:
		_run_to(cut[0], cut[1])
		await _shot(cut[2])
	await _descend(func() -> bool: return not finale.dialog.is_empty() and float(finale.dialog.age) > 1.0)
	await _shot("08-dialog")
	await _descend(func() -> bool: return finale.sim.time > 16.0 and not finale.dialog.is_empty() and float(finale.dialog.age) > 1.0)
	await _shot("09-clouds")
	await _descend(func() -> bool: return finale.sim.altitude < 900.0)
	await _shot("10-landing-burn")
	await _descend(func() -> bool: return finale.sim.altitude < 170.0)
	await _shot("11-tower")
	await _descend(func() -> bool: return false)
	_run_to("outcome", 2.4)
	await _shot("12-caught-straight")
	finale.release_keys()
	finale.shift_changed(1, true)
	finale.shift_changed(1, false)
	finale.shift_changed(1, true)
	_run_to("broadcast", 0.7)
	await _shot("12b-starman-unmasked")
	_run_to("broadcast", FlightReentry.OUTCOME_MIN)
	finale.shift_changed(1, false)
	finale.shift_changed(1, true)
	finale = null
	await _shot("13-results")

	_start(12)
	_run_to("descent", 0.1)
	await _descend(func() -> bool: return finale.sim.altitude < 40.0)
	finale.sim.tilt = deg_to_rad(8.0)
	finale.sim.spin = 0.0
	await _descend(func() -> bool: return false, false)
	_run_to("outcome", 2.4)
	await _shot("14-caught-crooked")

	_start(13)
	_run_to("descent", 0.1)
	await _descend(func() -> bool: return finale.sim.time > 9.0)
	await _descend(func() -> bool: return false, false)
	_run_to("outcome", 0.5)
	await _shot("15-disassembly")
	_run_to("outcome", 2.6)
	await _shot("16-disassembly-verdict")
	print("FINALE_CAPTURE_COMPLETE")
	quit()
