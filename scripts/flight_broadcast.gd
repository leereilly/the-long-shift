class_name FlightBroadcast
extends AspectRatioContainer

const NEWS_LOGO := preload("res://assets/logos/0fux-news-logo.svg")
const BROADCAST_CRT := preload("res://scripts/broadcast_crt.gdshader")
const TICKER_SPEED := 180.0
const TICKER_GAP := 88.0

var palette: FlightPalette
var anchor_texture: Texture2D
var feature: Control
var feature_on_left := false
var headline := ""
var badge := ""
var ticker_followup := ""
var ticker_followup_start := 0.0
var reserve_ticker_space := false
var reduced_motion := false
var crt_enabled := true
var aspect_ratio := 16.0 / 9.0
var _elapsed := 0.0
var _ticker: Label
var _ticker_repeat: Label

func set_feature_photo(texture: Texture2D, description: String) -> void:
	feature = _photo("NewsFeature", texture)
	feature.material = palette.artwork_material(true)
	feature.accessibility_name = description

func _ticker_label() -> Label:
	var label := Label.new()
	label.text = headline if reduced_motion or ticker_followup.is_empty() else headline + "   |   " + ticker_followup
	label.add_theme_font_size_override("font_size", 27)
	label.add_theme_color_override("font_color", palette.color("#ffe1a3"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _ready() -> void:
	ratio = aspect_ratio
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "DejaVu Sans Mono", "monospace"])
	theme = Theme.new()
	theme.default_font = mono

	var broadcast := Control.new()
	broadcast.name = "NewsBroadcast"
	_add_broadcast_cabinet(self).add_child(broadcast)
	var picture := Control.new()
	picture.name = "NewsPicture"
	broadcast.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var strip_top := 0.875 if reserve_ticker_space else 0.882
	if reserve_ticker_space:
		picture.anchor_bottom = strip_top
	var backdrop := _photo("NewsAnchor", anchor_texture)
	if reserve_ticker_space:
		backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	backdrop.material = palette.artwork_material(true)
	picture.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.accessibility_name = "0FUX News anchor"

	var inset := _panel(picture)
	inset.name = "NewsInset"
	inset.anchor_left = 0.034 if feature_on_left else 0.555
	inset.anchor_top = 0.128
	inset.anchor_right = 0.445 if feature_on_left else 0.966
	inset.anchor_bottom = 0.539
	var border := inset.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	border.set_border_width_all(2)
	for edge: String in ["left", "right", "top", "bottom"]:
		border.set("content_margin_" + edge, 2)
	inset.add_theme_stylebox_override("panel", border)
	inset.add_child(feature)
	if not badge.is_empty():
		var tag := _panel(picture, palette.primary)
		tag.name = "NewsBadge"
		tag.anchor_left = 0.555 if feature_on_left else 0.034
		tag.anchor_right = tag.anchor_left
		tag.anchor_top = 0.05
		tag.anchor_bottom = tag.anchor_top
		var tag_text := Label.new()
		tag_text.name = "NewsBadgeText"
		tag_text.text = badge
		tag_text.add_theme_font_size_override("font_size", 22)
		tag_text.add_theme_color_override("font_color", palette.primary)
		tag_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_child(tag_text)

	var strip := _panel(broadcast, palette.primary)
	strip.name = "NewsLowerThird"
	strip.anchor_top = strip_top
	strip.anchor_right = 1.0
	strip.anchor_bottom = 1.0
	var lower_third := HBoxContainer.new()
	lower_third.add_theme_constant_override("separation", 22)
	strip.add_child(lower_third)
	var logo := make_news_logo(palette)
	if reserve_ticker_space:
		logo.custom_minimum_size.x = 180
	lower_third.add_child(logo)
	var divider := VSeparator.new()
	lower_third.add_child(divider)

	var ticker_window := Control.new()
	ticker_window.name = "TickerWindow"
	ticker_window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ticker_window.clip_contents = true
	lower_third.add_child(ticker_window)
	_ticker = _ticker_label()
	_ticker.name = "NewsTicker"
	ticker_window.add_child(_ticker)
	if reduced_motion:
		_ticker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ticker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		_ticker_repeat = _ticker_label()
		_ticker_repeat.name = "NewsTickerRepeat"
		ticker_window.add_child(_ticker_repeat)
		ticker_window.resized.connect(_update_ticker)
	if crt_enabled:
		_add_broadcast_crt(broadcast)

func _add_broadcast_cabinet(parent: Control) -> PanelContainer:
	var cabinet := PanelContainer.new()
	cabinet.name = "BroadcastCabinet"
	cabinet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = palette.background.darkened(0.42)
	style.border_color = palette.background.lerp(palette.primary, 0.38)
	style.set_border_width_all(4)
	style.set_corner_radius_all(64)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	cabinet.add_theme_stylebox_override("panel", style)
	parent.add_child(cabinet)
	return cabinet

func _add_broadcast_crt(broadcast: Control) -> void:
	var glass := ColorRect.new()
	glass.name = "BroadcastCRT"
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = BROADCAST_CRT
	material.set_shader_parameter("case_color", palette.background.darkened(0.42))
	material.set_shader_parameter("phosphor_color", palette.primary)
	material.set_shader_parameter("tracking_enabled", not reduced_motion)
	glass.material = material
	broadcast.add_child(glass)

static func _photo(node_name: String, source: Texture2D) -> TextureRect:
	var photo := TextureRect.new()
	photo.name = node_name
	photo.texture = source
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return photo

func set_elapsed(seconds: float) -> void:
	_elapsed = seconds
	_update_ticker()

func _update_ticker() -> void:
	if reduced_motion and is_instance_valid(_ticker) and not ticker_followup.is_empty():
		var next_text := ticker_followup if _elapsed >= ticker_followup_start else headline
		if _ticker.text != next_text:
			_ticker.text = next_text
		return
	if not is_instance_valid(_ticker_repeat):
		return
	var window := _ticker.get_parent() as Control
	var width := _ticker.get_minimum_size().x
	var cycle := maxf(window.size.x, width + TICKER_GAP)
	var offset := fposmod(_elapsed * TICKER_SPEED, cycle)
	_ticker.size = Vector2(width, window.size.y)
	_ticker_repeat.size = _ticker.size
	_ticker.position.x = -offset
	_ticker_repeat.position.x = cycle - offset

static func make_news_logo(palette: FlightPalette) -> TextureRect:
	var cropped := AtlasTexture.new()
	cropped.atlas = NEWS_LOGO
	cropped.region = Rect2(NEWS_LOGO.get_image().get_used_rect())
	cropped.filter_clip = true
	var logo := TextureRect.new()
	logo.name = "NewsLogo"
	logo.texture = cropped
	logo.material = palette.artwork_material()
	logo.custom_minimum_size.x = 156
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.accessibility_name = "0FUX News"
	return logo

func _panel(parent: Node, border: Variant = null) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = palette.background
	style.border_color = palette.primary if border == null else border
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel
