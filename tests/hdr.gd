extends SceneTree

var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error("FAIL: " + message)

func frames(display: CRTDisplay) -> void:
	for i in range(4):
		display._process(1.0 / 60.0)
		await process_frame
		RenderingServer.force_draw(false)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("HDR pixel checks require a graphical renderer.")
		quit(1)
		return
	var display := load("res://scenes/main.tscn").instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.pilot.free()
	game.free()
	root.add_child(display)
	display.set_process(false)
	var marker := ColorRect.new()
	marker.size = CRTDisplay.CONTENT_SIZE
	marker.color = Color(1.0, 0.65, 0.25)
	display.source.add_child(marker)
	var probe := SubViewport.new()
	probe.size = Vector2i(64, 64)
	probe.disable_3d = true
	var linear := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	probe.use_hdr_2d = linear
	probe.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(probe)
	var plate := ColorRect.new()
	plate.size = Vector2(probe.size)
	plate.material = display.material_crt
	probe.add_child(plate)
	var values := FlightProgress.default_settings()
	values.reduced_motion = true
	for key: String in ["curvature_enabled", "alignment_enabled", "rounded_corners",
		"vignette_enabled", "reflection_enabled", "glow_enabled", "burn_enabled",
		"scanlines_enabled", "ghost_enabled", "persistence_enabled"]:
		values[key] = false
	for key: String in ["corner_darkness", "edge_shadow", "bezel_shadow", "glass_tint"]:
		values[key] = 0.0
	display.apply_settings(values)
	display.set_screen("game")
	await frames(display)
	check(display.source.use_hdr_2d == linear and display.buffers[0].use_hdr_2d == linear,
		"source and history use floating-point HDR only on supported renderers")
	var material := display.material_crt
	var mask := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	mask.fill_rect(Rect2i(0, 0, 32, 64), Color.WHITE)
	material.set_shader_parameter("effects_texture", ImageTexture.create_from_image(mask))
	material.set_shader_parameter("output_max_linear_value", 1.0)
	RenderingServer.force_draw(false)
	var sdr := probe.get_texture().get_image().get_pixel(16, 32)
	material.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	var hdr := probe.get_texture().get_image().get_pixel(16, 32)
	var ordinary := probe.get_texture().get_image().get_pixel(48, 32)
	check(absf(ordinary.r - sdr.r) < 0.01 and absf(ordinary.g - sdr.g) < 0.01,
		"unmarked scenery and HUD retain their SDR response when HDR headroom changes")
	var hud := probe.get_texture().get_image().get_pixel(16, 4)
	check(absf(hud.r - sdr.r) < 0.01 and absf(hud.g - sdr.g) < 0.01,
		"the instrument area stays SDR even when a thruster mask crosses behind it")
	if linear:
		check(hdr.r > 1.5 and hdr.r <= 4.01 and hdr.r > hdr.g and hdr.g > hdr.b,
			"HDR phosphor exceeds SDR white without clipping or losing its warm hue: %s" % hdr)
		check(hdr.r > sdr.r * 1.5, "HDR headroom visibly expands highlight energy")
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		check(probe.get_texture().get_image().save_exr("res://build/qa/hdr-phosphor.exr") == OK,
			"retain floating-point HDR pixel evidence")
	else:
		check(hdr.is_equal_approx(sdr) and hdr.r <= 1.0,
			"Compatibility ignores HDR headroom and retains bounded SDR output")
	values.hdr_enabled = false
	display.apply_settings(values)
	await frames(display)
	check(not root.hdr_output_requested
		and float(material.get_shader_parameter("output_max_linear_value")) == 1.0,
		"the saved HDR switch disables the request and restores SDR headroom")
	values.hdr_enabled = true
	display.apply_settings(values)
	display._process(0.0)
	check(root.hdr_output_requested == linear
		and is_equal_approx(float(material.get_shader_parameter("output_max_linear_value")),
			minf(root.get_output_max_linear_value(), float(values.hdr_peak))),
		"brightness tracks the actual screen rather than assuming HDR is available")
	display.set_screen("settings")
	material.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	var clean := probe.get_texture().get_image().get_pixel(32, 32)
	var expected := marker.color.srgb_to_linear() if linear else marker.color
	check(absf(clean.g - expected.g) < 0.02 and clean.r <= 1.01,
		"unfiltered settings stay at reference white, even with HDR headroom")
	display.set_screen("game")
	marker.color = Color("#120b08")
	await frames(display)
	material.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	var shadow := probe.get_texture().get_image().get_pixel(32, 32)
	expected = marker.color.srgb_to_linear() if linear else marker.color
	check(absf(shadow.r - expected.r) < 0.01, "bright phosphor preserves deep shadows")
	marker.color = Color(0.2, 0.6, 1.0)
	await frames(display)
	material.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	var blue := probe.get_texture().get_image().get_pixel(16, 32)
	check(blue.b > blue.g and blue.g > blue.r and (not linear or blue.b > 1.5),
		"HDR effects support cool palettes, not just amber")
	marker.color = Color(0.2, 0.4, 0.65)
	values.phosphor_brightness = 0.0
	display.apply_settings(values)
	await frames(display)
	material.set_shader_parameter("output_max_linear_value", 1.0)
	RenderingServer.force_draw(false)
	var original := probe.get_texture().get_image().get_pixel(32, 32)
	values.phosphor_brightness = 0.65
	display.apply_settings(values)
	await frames(display)
	material.set_shader_parameter("output_max_linear_value", 1.0)
	RenderingServer.force_draw(false)
	var bright := probe.get_texture().get_image().get_pixel(32, 32)
	check(absf(bright.b - original.b) < 0.01 and absf(bright.g - original.g) < 0.01,
		"HDR effect intensity does not change the old SDR visual style")
	values.contrast = true
	display.apply_settings(values)
	await frames(display)
	material.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	var accessible := probe.get_texture().get_image().get_pixel(32, 32)
	check(absf(accessible.b - original.b) < 0.01,
		"high contrast bypasses brightness and HDR expansion without erasing preferences")
	probe.queue_free()
	display.queue_free()
	await process_frame
	print("HDR render results: %d failed (%s, display headroom %.2f)" % [
		failed, RenderingServer.get_current_rendering_method(), root.get_output_max_linear_value()])
	quit(1 if failed else 0)
