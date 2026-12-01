extends SceneTree

# Renders the opening's branded systems update once per colour scheme through the real CRT display.
# Frames are stepped deterministically and written as PNGs; make_theme_gifs.py encodes the GIFs.
# The compatibility renderer makes the CRT shader emit sRGB, so viewport images match the screen
# (the Forward pipeline hands the window linear values that would save almost black).
# Usage: godot --path . --rendering-method gl_compatibility --audio-driver Dummy
#        -s res://tools/theme_capture.gd -- OUTPUT_DIR FPS SECONDS [THEME_ID]

const SIZE := Vector2i(1280, 800)

class CaptureGame:
	extends "res://scripts/main.gd"

	func _lose_focus() -> void:
		pass

func _initialize() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("THEME CAPTURE: " + message)
	quit(1)

func _settle(display: CRTDisplay, dt: float) -> void:
	display._process(dt)
	await process_frame
	# Drawing explicitly keeps the capture going while the window is occluded or unfocused.
	RenderingServer.force_draw(false, dt)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3, 4] or DisplayServer.get_name() == "headless":
		_fail("Use a real renderer and pass OUTPUT_DIR FPS SECONDS [THEME_ID] after --.")
		return
	if args.size() == 4 and not FlightPalette.valid(args[3]):
		_fail("Unknown theme: " + args[3])
		return
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_fail("Run with --rendering-method gl_compatibility so captured frames are sRGB.")
		return
	var output := args[0]
	var fps := int(args[1])
	var seconds := float(args[2])
	var dt := 1.0 / fps
	DirAccess.make_dir_recursive_absolute(output)
	var save_path := output.path_join("capture-save.json")
	if FileAccess.file_exists(save_path):
		_fail("Refusing to overwrite an existing capture save.")
		return
	ProjectSettings.set_setting("scores/environment", "offline")
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var source := display.get_node("Source")
	var original := source.get_node("Game")
	source.remove_child(original)
	original.pilot.free()
	original.free()
	var game := CaptureGame.new()
	game.name = "Game"
	game.progress.save_path = save_path
	source.add_child(game)
	viewport.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	var settings: Dictionary = game.progress.data.settings
	# Match the other marketing captures: SDR output and no random interference.
	for setting in ["hdr_enabled", "noise_enabled", "tear_enabled", "hold_enabled", "jitter_enabled",
			"scan_instability_enabled", "reduced_motion", "contrast"]:
		settings[setting] = false
	settings.music = 0.0
	var report: Array[Dictionary] = []
	for scheme: String in FlightPalette.SCHEMES:
		if args.size() == 4 and scheme != args[3]:
			continue
		settings.color_scheme = scheme
		game._apply_color_scheme()
		game.ui.apply_display_settings(settings)
		# Mirror FlightInterface.startup_view(), but enter the tree already on the update shot so
		# nothing built for earlier scenes can linger in it.
		game.screens = ["title", "startup"]
		game.ui.clear("startup")
		var story := FlightStartup.new()
		story.pilot = game.pilot
		story.touch_controls = false
		story.apply_palette(game.palette)
		story.cutscene = FlightStartup.Scene.UPDATE
		game.ui.root.add_child(story)
		# After _ready, which re-enables processing for scripts that define _process().
		story.set_process(false)
		game.queue_redraw()
		var directory := output.path_join(scheme)
		DirAccess.make_dir_recursive_absolute(directory)
		# A settled empty screen in the theme's ink anchors the loop's fade in and out.
		story.visible = false
		for i in range(4):
			await _settle(display, dt)
		if viewport.get_texture().get_image().save_png(directory.path_join("blank.png")) != OK:
			_fail("Could not save the blank frame.")
			return
		story.visible = true
		display.reset_history()
		for i in range(3):
			await _settle(display, 0.0)
		var count := roundi(seconds * fps)
		for frame in range(count):
			var image := viewport.get_texture().get_image()
			if image.get_size() != SIZE or image.save_png(directory.path_join("%04d.png" % frame)) != OK:
				_fail("Could not save frame %d for %s." % [frame, scheme])
				return
			story._process(dt)
			await _settle(display, dt)
		if story.cutscene != FlightStartup.Scene.UPDATE:
			_fail("The update shot advanced during capture.")
			return
		report.append({"id": scheme, "name": FlightPalette.SCHEMES[scheme][0], "frames": count,
			"background": FlightPalette.new(scheme).background.to_html(false),
			"primary": FlightPalette.new(scheme).primary.to_html(false)})
		print("THEME_CAPTURED: " + scheme)
	var file := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"fps": fps, "seconds": seconds, "size": [SIZE.x, SIZE.y],
		"wake_up_duration": FlightStartup.UPDATE_DURATION,
		"renderer": RenderingServer.get_current_rendering_method(), "themes": report}, "\t") + "\n")
	file.close()
	game.audio.set_process(false)
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("THEME_CAPTURE_OK")
	quit(0)
