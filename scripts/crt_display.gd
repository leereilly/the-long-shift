class_name CRTDisplay
extends Control

signal signal_glitch(strength: float)

const CONTENT_SIZE := Vector2(1440, 900)
const HISTORY_SHADER := preload("res://scripts/crt_history.gdshader")
const DISPLAY_SHADER := preload("res://scripts/crt.gdshader")
const BUILD_VERSION := preload("res://scripts/build_version.gd")

var source: SubViewport
var effects_source: SubViewport
var effects_canvas: Node2D
var output: TextureRect
var version_label: Label
var material_crt: ShaderMaterial
var buffers: Array[SubViewport] = []
var history_materials: Array[ShaderMaterial] = []
var settings := CRTProfile.defaults()
var active_screen := "title"
var effects_enabled := true
var history_enabled := false
var _history_valid := false
var _write_index := 0
var _clock := 0.0
var _frame_dt := 0.0
var _empty: ImageTexture
var _warmup_frames := 2
var _history_frame := 0
var _fault_rng := RandomNumberGenerator.new()
var _tear_wait := 0.0
var _tear_elapsed := -1.0
var _impact := 0.0
var _linear_pipeline := false

func _enter_tree() -> void:
	_fault_rng.seed = 1982
	source = $Source
	output = $Output
	_linear_pipeline = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	source.use_hdr_2d = _linear_pipeline
	source.size_2d_override = Vector2i(CONTENT_SIZE)
	source.size_2d_override_stretch = true
	source.handle_input_locally = false
	var black := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	black.fill(Color.TRANSPARENT)
	_empty = ImageTexture.create_from_image(black)
	material_crt = ShaderMaterial.new()
	material_crt.shader = DISPLAY_SHADER
	material_crt.set_shader_parameter("linear_pipeline", _linear_pipeline)
	material_crt.set_shader_parameter("source_texture", source.get_texture())
	material_crt.set_shader_parameter("history_texture", _empty)
	material_crt.set_shader_parameter("burn_texture", _empty)
	effects_source = SubViewport.new()
	effects_source.name = "HDREffects"
	effects_source.disable_3d = true
	effects_source.transparent_bg = true
	effects_source.size_2d_override = Vector2i(CONTENT_SIZE)
	effects_source.size_2d_override_stretch = true
	effects_source.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(effects_source)
	effects_canvas = Node2D.new()
	effects_source.add_child(effects_canvas)
	material_crt.set_shader_parameter("effects_texture", effects_source.get_texture())
	output.texture = source.get_texture()
	output.material = material_crt
	for i in range(2):
		var buffer := SubViewport.new()
		buffer.name = "PhosphorHistory%d" % i
		buffer.disable_3d = true
		buffer.use_hdr_2d = _linear_pipeline
		buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
		buffer.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		add_child(buffer)
		var plate := ColorRect.new()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var feedback := ShaderMaterial.new()
		feedback.shader = HISTORY_SHADER
		feedback.set_shader_parameter("linear_pipeline", _linear_pipeline)
		feedback.set_shader_parameter("source_texture", source.get_texture())
		feedback.set_shader_parameter("previous_texture", _empty)
		plate.material = feedback
		buffer.add_child(plate)
		buffers.append(buffer)
		history_materials.append(feedback)

func _ready() -> void:
	output.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var revision: String = BUILD_VERSION.revision()
	version_label = Label.new()
	version_label.name = "BuildVersion"
	version_label.text = "BUILD " + revision
	version_label.accessibility_name = "Build version " + revision
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_label.add_theme_font_override("font", VectorFont.font())
	version_label.add_theme_font_size_override("font_size", 14)
	add_child(version_label)
	version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version_label.offset_left = -220
	version_label.offset_top = -34
	version_label.offset_right = -24
	version_label.offset_bottom = -12
	_update_version_color()
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window.shiftHappensSetBuildVersion != null:
			window.shiftHappensSetBuildVersion(revision)
	resized.connect(_resize_buffers)
	_resize_buffers()
	RenderingServer.frame_pre_draw.connect(_prepare_frame)
	print("CRT_DISPLAY: Godot %s / %s" % [Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method()])

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_prepare_frame):
		RenderingServer.frame_pre_draw.disconnect(_prepare_frame)

func _resize_buffers() -> void:
	var target := Vector2i(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)))
	source.size = target
	effects_source.size = target
	material_crt.set_shader_parameter("source_size", Vector2(target))
	for buffer: SubViewport in buffers:
		buffer.size = Vector2i(maxi(1, target.x / 2), maxi(1, target.y / 2))
		(buffer.get_child(0) as Control).size = Vector2(buffer.size)
	reset_history()

func apply_settings(values: Dictionary) -> void:
	settings = values.duplicate()
	var palette := FlightPalette.new(str(settings.get("color_scheme", "defaultamber")))
	_update_version_color()
	var amber := palette.id == "defaultamber"
	material_crt.set_shader_parameter("monochrome_enabled", not amber)
	material_crt.set_shader_parameter("monochrome_color", palette.primary)
	material_crt.set_shader_parameter("glass_color", Vector3(1.0, 0.87, 0.68) if amber else Vector3.ONE)
	material_crt.set_shader_parameter("reflection_color", Color(0.8, 0.55, 0.28) if amber else palette.primary * 0.8)
	material_crt.set_shader_parameter("bezel_color", Color(0.025, 0.014, 0.008) if amber else palette.background * 0.25)
	material_crt.set_shader_parameter("burn_color", Color(1.0, 0.48, 0.1) if amber else palette.primary)
	material_crt.set_shader_parameter("noise_color", Color(1.0, 0.58, 0.22) if amber else palette.primary)
	for key: String in CRTProfile.PARAMETERS:
		if not settings.has(key):
			settings[key] = CRTProfile.PARAMETERS[key][1]
		if key not in ["persistence_enabled", "persistence_duration", "decay_rate",
			"persistence_cap", "persistence_threshold", "hdr_enabled", "hdr_peak",
			"hdr_thrusters", "hdr_collisions"]:
			material_crt.set_shader_parameter(key, settings[key])
	get_window().hdr_output_requested = _linear_pipeline and bool(settings.hdr_enabled)
	_update_output_range()
	if settings.get("reduced_motion", false):
		material_crt.set_shader_parameter("motion_blur", 0.0)
	_update_mode()
	_reset_interference()
	reset_history()

func _update_version_color() -> void:
	if is_instance_valid(version_label):
		var palette := FlightPalette.new(str(settings.get("color_scheme", "defaultamber")))
		version_label.add_theme_color_override("font_color", Color(palette.color("#c6945d"), 0.7))

func set_burn_texture(texture: Texture2D) -> void:
	material_crt.set_shader_parameter("burn_texture", texture if texture != null else _empty)

func set_screen(next: String) -> void:
	active_screen = next
	_update_mode()
	_reset_interference()
	reset_history()

func _update_mode() -> void:
	material_crt.set_shader_parameter("monochrome_enabled", active_screen != "boot" and settings.get("color_scheme", "defaultamber") != "defaultamber")
	effects_enabled = not settings.get("contrast", false) and active_screen not in ["settings", "crt", "audio"]
	var animated: bool = effects_enabled and active_screen == "game" and not settings.get("reduced_motion", false)
	history_enabled = animated and bool(settings.persistence_enabled) and float(settings.trail_intensity) > 0.0
	material_crt.set_shader_parameter("effects_enabled", effects_enabled)
	material_crt.set_shader_parameter("animated", animated)
	var hdr_effects: bool = (
		_linear_pipeline and effects_enabled and active_screen == "game"
		and settings.get("hdr_enabled", true) and float(settings.phosphor_brightness) > 0.0
		and (settings.get("hdr_thrusters", true) or settings.get("hdr_collisions", true)))
	material_crt.set_shader_parameter("hdr_effects_enabled", hdr_effects)
	effects_source.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hdr_effects else SubViewport.UPDATE_DISABLED
	effects_canvas.queue_redraw()
	# Keep ghost text off the clean title and flight instruments without editing preferences.
	material_crt.set_shader_parameter("burn_in", 0.0 if active_screen in ["boot", "game", "title"] else settings.burn_in)
	if not animated:
		material_crt.set_shader_parameter("motion_vector", Vector2.ZERO)

func reset_history() -> void:
	_history_valid = false
	_warmup_frames = 2
	_frame_dt = 0.0
	material_crt.set_shader_parameter("history_valid", false)
	material_crt.set_shader_parameter("history_texture", _empty)
	for i in range(buffers.size()):
		buffers[i].render_target_update_mode = SubViewport.UPDATE_DISABLED
		history_materials[i].set_shader_parameter("previous_valid", false)
		history_materials[i].set_shader_parameter("previous_texture", _empty)

func update_motion(velocity: Vector2) -> void:
	material_crt.set_shader_parameter("motion_vector", velocity / CONTENT_SIZE / 60.0)

func _process(dt: float) -> void:
	_update_output_range()
	_clock += dt
	_frame_dt += dt
	material_crt.set_shader_parameter("clock", _clock)
	_update_interference(dt)

func _update_output_range() -> void:
	var headroom := 1.0
	if _linear_pipeline and bool(settings.get("hdr_enabled", true)):
		headroom = clampf(get_window().get_output_max_linear_value(), 1.0,
			float(settings.get("hdr_peak", 4.0)))
	material_crt.set_shader_parameter("output_max_linear_value", headroom)

func _reset_interference() -> void:
	_tear_elapsed = -1.0
	_impact = 0.0
	_tear_wait = -log(maxf(0.001, _fault_rng.randf())) / maxf(0.001, float(settings.tear_frequency))
	material_crt.set_shader_parameter("tear_pulse", 0.0)
	material_crt.set_shader_parameter("crash_signal", 0.0)

func impact_glitch(strength: float) -> void:
	if effects_enabled and active_screen == "game" and not settings.get("reduced_motion", false):
		_impact = clampf(strength, 0.0, 1.0)

func _update_interference(dt: float) -> void:
	var animated: bool = effects_enabled and active_screen == "game" and not settings.get("reduced_motion", false)
	var pulse := 0.0
	if animated and settings.tear_enabled and float(settings.tear_frequency) > 0.0 and float(settings.tear_intensity) > 0.0:
		_tear_wait -= dt
		if _tear_wait <= 0.0:
			_tear_elapsed = 0.0
			_tear_wait = float(settings.tear_duration) - log(maxf(0.001, _fault_rng.randf())) / float(settings.tear_frequency)
			material_crt.set_shader_parameter("tear_band_position", _fault_rng.randf_range(0.05, 0.95))
			signal_glitch.emit(clampf(float(settings.tear_intensity) / 0.01, 0.1, 1.0))
		if _tear_elapsed >= 0.0:
			_tear_elapsed += dt
			if _tear_elapsed < float(settings.tear_duration):
				pulse = sin(_tear_elapsed / float(settings.tear_duration) * PI)
			else:
				_tear_elapsed = -1.0
	_impact = _impact * exp(-dt * 18.0) if animated else 0.0
	material_crt.set_shader_parameter("tear_pulse", pulse)
	material_crt.set_shader_parameter("crash_signal", _impact)

func _prepare_frame() -> void:
	if not history_enabled or _frame_dt <= 0.0:
		return
	# Viewport textures can still contain the old screen on the transition frame.
	if _warmup_frames > 0:
		_warmup_frames -= 1
		_frame_dt = 0.0
		return
	var read_index := 1 - _write_index
	# Unbind the old dependency before swapping; there is never a viewport cycle.
	buffers[read_index].render_target_update_mode = SubViewport.UPDATE_DISABLED
	history_materials[read_index].set_shader_parameter("previous_texture", _empty)
	var feedback := history_materials[_write_index]
	feedback.set_shader_parameter("previous_texture", buffers[read_index].get_texture() if _history_valid else _empty)
	feedback.set_shader_parameter("previous_valid", _history_valid)
	feedback.set_shader_parameter("decay", CRTProfile.decay(_frame_dt,
		float(settings.persistence_duration), float(settings.decay_rate)))
	feedback.set_shader_parameter("threshold", float(settings.persistence_threshold))
	feedback.set_shader_parameter("brightness_cap", float(settings.persistence_cap))
	_history_frame += 1
	feedback.set_shader_parameter("frame_index", float(_history_frame % 4096))
	buffers[_write_index].render_target_update_mode = SubViewport.UPDATE_ONCE
	material_crt.set_shader_parameter("history_texture", buffers[_write_index].get_texture())
	material_crt.set_shader_parameter("history_valid", true)
	_history_valid = true
	_write_index = read_index
	_frame_dt = 0.0

func display_to_content(position: Vector2) -> Vector2:
	var p := position / size * 2.0 - Vector2.ONE
	if effects_enabled:
		if settings.curvature_enabled:
			var p2 := p * p
			p *= Vector2.ONE + float(settings.curvature) * (
				Vector2(settings.curvature_x, settings.curvature_y) * p.length_squared()
				+ Vector2.ONE * float(settings.corner_distortion) * p2.x * p2.y)
			p *= 1.0 - float(settings.edge_stretch) * pow(maxf(absf(p.x), absf(p.y)), 2.0)
			p *= 1.0 - float(settings.overscan)
		if settings.alignment_enabled:
			p.x *= size.x / size.y
			p = p.rotated(deg_to_rad(float(settings.image_rotation)))
			p.x /= size.x / size.y
			p /= Vector2(settings.scale_x, settings.scale_y)
			p -= Vector2(settings.offset_x, settings.offset_y) * 2.0
	return (p + Vector2.ONE) * 0.5 * CONTENT_SIZE

func _input(event: InputEvent) -> void:
	var forwarded := event
	if event is InputEventMouse:
		var pointer := event.duplicate() as InputEventMouse
		pointer.position = display_to_content(event.position)
		pointer.global_position = pointer.position
		if pointer is InputEventMouseMotion:
			pointer.relative = pointer.position - display_to_content(event.position - event.relative)
		forwarded = pointer
	source.push_input(forwarded, true)
	if source.is_input_handled():
		get_viewport().set_input_as_handled()
