class_name CabinetBoot
extends Control

signal cue_requested(effect: String)
signal title_requested
signal title_hidden
signal finished

const TITLE_TIME := 8.5
const DURATION := 9.0
const GLITCH_TIME := 0.18
const GLITCH_SHADER := preload("res://scripts/credit_glitch.gdshader")
const LOGOS := [preload("res://assets/logos/boot-godot.svg"),
	preload("res://assets/logos/game-off-wordmark-grayscale.svg"), preload("res://assets/logos/boot-panda-and-tuna.png"),
	preload("res://assets/logos/boot-copilot.png")]
const STARTS := [0.3, 2.1, 3.9, 6.2]
const ENDS := [2.1, 3.9, 6.2, 8.5]
# Each change of logo cuts through a burst of static.
const CUES := [[0.3, "boot_godot"], [2.1, "boot_static"],
	[3.9, "boot_static"], [6.2, "boot_static"], [8.1, "boot_launch"]]

var palette := FlightPalette.new()
var settings: Dictionary = {}
var cards: Array[Control] = []
var elapsed := 0.0
var _reveal: Control
var _made: Label
var _transition: ColorRect
var _transition_material: ShaderMaterial
var _title_shown := false
var _finished := false

func _ready() -> void:
	size = CRTDisplay.CONTENT_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_made = _label(self, "MADE", 26, 150.0)
	_made.name = "PersistentMade"
	_made.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_made.offset_left = -200.0
	_made.offset_right = 200.0
	_made.offset_top = 100.0
	_made.offset_bottom = 142.0
	var boxes := [Rect2(340, 300, 760, 310), Rect2(430, 215, 580, 580),
		Rect2(330, 215, 780, 520), Rect2(490, 240, 460, 460)]
	for index in range(LOGOS.size()):
		var card := Control.new()
		card.size = size
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		cards.append(card)
		var relation := _label(card, ["WITH", "FOR", "BY", "ALONGSIDE"][index], 26, 150.0)
		relation.name = "CreditRelation"
		relation.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		relation.offset_left = -200.0
		relation.offset_right = 200.0
		relation.offset_top = 150.0
		relation.offset_bottom = 192.0
		var holder := Control.new()
		holder.position = boxes[index].position
		holder.size = boxes[index].size
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(holder)
		var logo := TextureRect.new()
		logo.name = "BootLogo"
		logo.texture = LOGOS[index]
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.size = boxes[index].size
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.material = palette.artwork_material(true)
		if index == 3:
			logo.accessibility_name = "GitHub Copilot"
			_label(card, "GITHUB COPILOT", 30, 735.0)
		holder.add_child(logo)
		if index == 1:
			_reveal = holder
	_transition = ColorRect.new()
	_transition.name = "CreditGlitch"
	_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_transition)
	_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_material = ShaderMaterial.new()
	_transition_material.shader = GLITCH_SHADER
	_transition_material.set_shader_parameter("phosphor", palette.primary)
	_transition.material = _transition_material
	_update_visuals()
	cue_requested.emit("boot_warm")

func _label(parent: Control, text: String, font_size: int, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(80, y)
	label.size = Vector2(1280, 42)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", VectorFont.font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", palette.color("#ffe1a3"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _process(dt: float) -> void:
	if _finished:
		return
	var previous := elapsed
	elapsed = minf(DURATION, elapsed + maxf(0.0, dt))
	for cue: Array in CUES:
		var time := float(cue[0])
		# Discard stale cues after a suspended tab rather than playing a burst.
		if previous < time and elapsed >= time and elapsed - time < 0.25:
			cue_requested.emit(str(cue[1]))
	if elapsed >= TITLE_TIME and not _title_shown:
		_title_shown = true
		title_requested.emit()
	_update_visuals()
	if elapsed >= DURATION:
		_finish()

func navigate(direction: int) -> void:
	if _finished or direction == 0:
		return
	var current := STARTS.size()
	for index in range(ENDS.size()):
		if elapsed < float(ENDS[index]):
			current = index
			break
	var target := clampi(current + signi(direction), 0, STARTS.size())
	if target == current:
		return
	if target == STARTS.size():
		_process(TITLE_TIME - elapsed)
		return
	if _title_shown:
		_title_shown = false
		title_hidden.emit()
	elapsed = float(STARTS[target]) + 0.22
	cue_requested.emit(str(CUES[target][1]))
	_update_visuals()

func _update_visuals() -> void:
	var quiet: bool = settings.get("reduced_motion", false) or settings.get("contrast", false)
	var pulse := 0.0
	_made.visible = elapsed >= float(STARTS[0]) and elapsed < TITLE_TIME
	_made.modulate.a = smoothstep(float(STARTS[0]), float(STARTS[0]) + 0.22, elapsed)
	for index in range(cards.size()):
		var local_time := elapsed - float(STARTS[index])
		var duration := float(ENDS[index]) - float(STARTS[index])
		cards[index].visible = local_time >= 0.0 and local_time < duration
		var fade_in := smoothstep(0.0, 0.08 if quiet else 0.025, local_time)
		var fade_out := 1.0 - smoothstep(duration - 0.1, duration, local_time) if index == cards.size() - 1 else 1.0
		cards[index].modulate.a = fade_in * fade_out
		if index > 0 and local_time >= 0.0 and local_time < GLITCH_TIME:
			pulse = sin(PI * local_time / GLITCH_TIME)
	var tearing := float(settings.get("tear_intensity", 0.003)) * size.x * 4.0 if settings.get("tear_enabled", true) else 0.0
	var noise := float(settings.get("noise_intensity", 0.008)) * 30.0 if settings.get("noise_enabled", true) else 0.0
	_transition.visible = not quiet and pulse > 0.001 and (tearing > 0.0 or noise > 0.0)
	_transition_material.set_shader_parameter("strength", pulse if not quiet else 0.0)
	_transition_material.set_shader_parameter("clock", elapsed)
	_transition_material.set_shader_parameter("tear_pixels", clampf(tearing, 0.0, 28.0))
	_transition_material.set_shader_parameter("noise_amount", clampf(noise, 0.0, 0.4))
	_reveal.clip_contents = not quiet and bool(settings.get("scanlines_enabled", true)) and float(settings.get("scanlines", 0.5)) > 0.0
	_reveal.size.y = 580.0 * (smoothstep(0.0, 0.12, elapsed - 2.1) if _reveal.clip_contents else 1.0)
	queue_redraw()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	set_process(false)
	finished.emit()

func _draw() -> void:
	var warm := smoothstep(0.0, 0.3, elapsed)
	var background := Color.BLACK.lerp(palette.background, warm)
	background.a = 1.0 - smoothstep(TITLE_TIME, DURATION, elapsed)
	draw_rect(Rect2(Vector2.ZERO, size), background)
