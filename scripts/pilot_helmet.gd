class_name PilotHelmet
extends Control

var palette: FlightPalette
var avatar: Texture2D:
	set(value):
		avatar = value
		if is_instance_valid(_portrait):
			_portrait.texture = value
			_portrait.visible = value != null
		queue_redraw()
var _portrait: TextureRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait = TextureRect.new()
	_portrait.name = "PilotPortrait"
	_portrait.texture = avatar
	_portrait.visible = avatar != null
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.material = palette.artwork_material(true)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	resized.connect(_layout_portrait)
	_layout_portrait()

func _layout_portrait() -> void:
	var scale_factor := minf(size.x, size.y) / 250.0
	_portrait.size = Vector2(142, 142) * scale_factor
	_portrait.position = size * 0.5 + Vector2(-71, -84) * scale_factor
	queue_redraw()

func _draw() -> void:
	var ink := palette.background
	var phosphor := palette.primary
	var shell := ink.lerp(phosphor, 0.32)
	var trim := ink.lerp(phosphor, 0.67)
	var visor := ink.darkened(0.48)
	draw_rect(Rect2(Vector2.ZERO, size), ink.darkened(0.27))
	var scale_factor := minf(size.x, size.y) / 250.0
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * scale_factor)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-138, 118), Vector2(-122, 94), Vector2(-73, 77), Vector2(73, 77),
		Vector2(122, 94), Vector2(138, 118)]), shell)
	draw_line(Vector2(-112, 94), Vector2(-71, 82), trim, 2.0, true)
	draw_line(Vector2(71, 82), Vector2(112, 94), trim, 2.0, true)
	for side: float in [-1.0, 1.0]:
		var earpiece := Vector2(87.0 * side, -12.0)
		draw_circle(earpiece, 20.0, trim, true, -1.0, true)
		draw_circle(earpiece, 14.0, shell, true, -1.0, true)
		draw_line(earpiece + Vector2(0, -7), earpiece + Vector2(0, 7), ink, 3.0, true)
	draw_circle(Vector2(0, -13), 90.0, trim, true, -1.0, true)
	draw_circle(Vector2(0, -13), 87.0, shell, true, -1.0, true)
	draw_arc(Vector2(0, -13), 83.0, deg_to_rad(197.0), deg_to_rad(315.0), 32, phosphor, 2.0, true)
	draw_circle(Vector2(0, -13), 75.0, visor, true, -1.0, true)
	draw_arc(Vector2(0, -13), 75.0, deg_to_rad(14.0), deg_to_rad(162.0), 24, trim, 2.0, true)
	draw_rect(Rect2(-56, 78, 112, 16), trim)
	draw_rect(Rect2(-52, 82, 104, 8), ink)
	if avatar == null:
		draw_circle(Vector2(0, -28), 28.0, shell, true, -1.0, true)
		draw_rect(Rect2(-15, -7, 30, 29), shell)
		draw_set_transform(size * 0.5 + Vector2(0, 45) * scale_factor, 0.0,
			Vector2(scale_factor, scale_factor * 0.54))
		draw_arc(Vector2.ZERO, 43.0, PI, TAU, 24, shell, 7.0, true)
