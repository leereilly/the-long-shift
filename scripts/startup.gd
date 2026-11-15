class_name FlightStartup
extends Control

signal finished()

var INK := Color("#120b08")
var AMBER := Color("#ffb32e")
var TEXT := Color("#ffe1a3")
var MUTED := Color("#c6945d")
var palette := FlightPalette.new()
const NEWS_PHOTO := preload("res://assets/story/bubble.webp")
const STARMAN_PHOTO := preload("res://assets/story/starman.webp")
const SPACE_DURATION := 8.0
const NEWS_DURATION := 8.0
const UPDATE_DURATION := 9.0
const DOWNLOAD_DURATION := 6.0
const INSTALL_DURATION := 26.0
const SKIP_HOLD := 0.8
const SKIP_HINT := "HOLD BOTH SHIFT KEYS TO SKIP TO NEXT CUTSCENE / ESC TO LEAVE STORY"
const HOME_MESSAGE := "Your SHIFT is up, Starman. Come home.\nCollect space debris and put our Starlunk satellites back into orbit on the way. Return postage not included."

class SpaceDrift extends Control:
	const CAR := preload("res://assets/story/drifting-roadster.webp")
	var background := Color("#080705")
	var starlight := Color("#ffe1a3")
	var animated := true
	var car: TextureRect
	var artwork_material: ShaderMaterial
	var _time := 0.0
	var _stars: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 1982
		for index in range(180):
			_stars.append({"position": Vector2(rng.randf(), rng.randf()),
				"speed": rng.randf_range(1.5, 5.5), "radius": rng.randf_range(0.6, 1.5),
				"phase": rng.randf_range(0, TAU), "rate": rng.randf_range(0.3, 0.8)})
		car = TextureRect.new()
		car.name = "FloatingRoadster"
		car.texture = CAR
		car.material = artwork_material
		car.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		car.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		car.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(car)
		resized.connect(_place_car)
		_place_car()
		set_process(animated)

	func _place_car() -> void:
		var aspect := float(CAR.get_width()) / CAR.get_height()
		var width := minf(size.x * 0.82, size.y * 0.58 * aspect)
		car.size = Vector2(width, width / aspect)
		car.pivot_offset = car.size * 0.5
		car.position = (size - car.size) * 0.5 + Vector2(sin(_time * 0.22) * 14, sin(_time * 0.35) * 9)
		car.rotation = sin(_time * 0.26) * 0.018
		queue_redraw()

	func _process(dt: float) -> void:
		if not animated:
			return
		_time += dt
		_place_car()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), background)
		for star: Dictionary in _stars:
			var position: Vector2 = star.position * size
			position.x = fposmod(position.x - _time * float(star.speed), maxf(1, size.x))
			position.y = fposmod(position.y + _time * float(star.speed) * 0.15, maxf(1, size.y))
			var alpha := 0.42 + 0.12 * sin(_time * float(star.rate) + float(star.phase))
			draw_circle(position, float(star.radius), Color(starlight, alpha))

class RadioWave extends Control:
	var animated := true
	var color := Color("#ffe1a3")
	var _phase := 0.0

	func _ready() -> void:
		custom_minimum_size.y = 38
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(animated)

	func _process(dt: float) -> void:
		_phase += dt * 3.0
		queue_redraw()

	func _draw() -> void:
		for index in range(80):
			var x := float(index) / 80.0
			var envelope := 0.15 + 0.85 * pow(sin(x * PI), 2.0)
			var height := (0.12 + absf(sin(index * 1.7 + _phase))) * envelope * size.y
			draw_rect(Rect2(x * size.x, (size.y - height) * 0.5,
				maxf(1.0, size.x / 100.0), height), color)

var reduced_motion := false
var touch_controls := false
var stage := "space"
var cutscene := -1
var clock: Label
var output: Label
var skip_hint: Label
var download_status: Label
var download_progress: ProgressBar
var mission_message: VBoxContainer
var adrift_label: Label
var _adrift_second := -1
var _page: Control
var _elapsed := 0.0
var _held := 0.0
var _left := false
var _right := false
var _skip_latched := false
var _mono := SystemFont.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mono.font_names = PackedStringArray(["Menlo", "DejaVu Sans Mono", "monospace"])
	var theme_resource := Theme.new()
	theme_resource.default_font = _mono
	theme = theme_resource
	_show_cutscene()

func apply_palette(value: FlightPalette) -> void:
	palette = value
	INK = palette.background
	AMBER = palette.primary
	TEXT = palette.color("#ffe1a3")
	MUTED = palette.color("#c6945d")

func _label(value: String, font_size: int, color: Variant = null) -> Label:
	var label := Label.new()
	label.text = FlightInterface.control_text(value, touch_controls)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT if color == null else color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _story_label(parent: Node, node_name: String, value: String, font_size: int) -> Label:
	var label := _label(value, font_size)
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _panel(parent: Node, border: Variant = null) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = AMBER if border == null else border
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _row(parent: Node, left: String, right: String, font_size := 16) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(_label(left, font_size, AMBER))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_label(right, font_size, MUTED))
	return row

func _show_cutscene() -> void:
	if is_instance_valid(_page):
		remove_child(_page)
		_page.queue_free()
	clock = null
	output = null
	download_status = null
	download_progress = null
	mission_message = null
	adrift_label = null
	_adrift_second = -1
	_elapsed = 0.0
	_held = 0.0
	_page = MarginContainer.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right"]:
		_page.add_theme_constant_override("margin_" + edge, 54)
	for edge: String in ["top", "bottom"]:
		_page.add_theme_constant_override("margin_" + edge, 32)
	add_child(_page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	_page.add_child(column)
	skip_hint = _label(SKIP_HINT, 15, MUTED)
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if cutscene == -1:
		stage = "space"
		_build_space(column)
	elif cutscene == 0:
		stage = "news"
		_build_news(column)
	elif cutscene == 1:
		stage = "transmission"
		_build_update(column)
	else:
		stage = "terminal"
		_build_installation(column)
	column.add_child(skip_hint)
	_update_clock()

func _build_space(column: VBoxContainer) -> void:
	var header := _row(column, "STARMAN / ADRIFT", "FLIGHT SYSTEMS / STANDBY")
	header.add_theme_constant_override("separation", 18)
	clock = _label("", 14, MUTED)
	header.add_child(clock)
	_story_label(column, "LaunchStory",
		"2018. ANAL MUSK launches a TESLOP roadster into space. A one-way publicity stunt.\nIts driver, Starman, is sentient. Nobody remembered to tell him it was one-way.", 22)
	var space := SpaceDrift.new()
	space.artwork_material = palette.artwork_material()
	space.background = Color("#080705") if palette.id == "defaultamber" else INK
	space.starlight = Color("#ffe1a3") if palette.id == "defaultamber" else palette.reward
	space.name = "SpaceDrift"
	space.animated = not reduced_motion
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	adrift_label = _label("", 24, TEXT)
	adrift_label.name = "AdriftCounter"
	adrift_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	adrift_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(adrift_label)
	_row(column, "DESTINATION / NONE", "STARMAN / SLEEP MODE", 14)

func _build_news(column: VBoxContainer) -> void:
	_row(column, "0FUX NEWS / INCOMING SIGNAL", "FICTIONAL BROADCAST / REAL BAD IDEAS")
	var frame := _panel(column)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var broadcast := VBoxContainer.new()
	broadcast.add_theme_constant_override("separation", 8)
	frame.add_child(broadcast)
	_row(broadcast, "LIVE", "BREAKING / NEWS ALERT", 20)
	var photo := TextureRect.new()
	photo.name = "BroadcastPhoto"
	photo.texture = NEWS_PHOTO
	photo.material = palette.artwork_material()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	broadcast.add_child(photo)
	_row(broadcast, "SIGNAL / STABLE", "HOVER-TEST / ONLINE", 14)
	var headline := HBoxContainer.new()
	headline.add_theme_constant_override("separation", 30)
	column.add_child(headline)
	var logo := _panel(headline)
	var logo_text := VBoxContainer.new()
	logo.add_child(logo_text)
	logo_text.add_child(_label("0FUX", 64, TEXT))
	logo_text.add_child(_label("NEWS channel", 22, AMBER))
	var story := VBoxContainer.new()
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_theme_constant_override("separation", 4)
	headline.add_child(story)
	story.add_child(_label("YEARS LATER / EVERYWHERE ON YOUR FEED", 14, AMBER))
	var title := _label("ANAL MUSK UNVEILS\nTESLOP FLYING CAR", 34)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.add_child(title)
	_story_label(story, "NewsSummary", "Rocket boosters fire. Social media loses its mind.", 22)
	_story_label(column, "NewsReaction",
		"The signal wakes Starman. \"Wait. They get rocket boosters? I'm still up here.\"", 22)
	var ticker := _panel(column, MUTED)
	var ticker_row := _row(ticker, "0FUX ALERT", "", 17)
	ticker_row.add_theme_constant_override("separation", 18)
	var alert := _label("FLYING CAR STUNT GOES VIRAL / BRAKES SOLD SEPARATELY", 17)
	ticker_row.add_child(alert)
	ticker_row.move_child(alert, 1)
	clock = _label("", 17, AMBER)
	ticker_row.add_child(clock)

func _build_update(column: VBoxContainer) -> void:
	_row(column, "STARMAN / CONSCIOUSNESS RESTORED", "TESLOP / LEGACY VEHICLE DETECTED")
	var frame := _panel(column)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var broadcast := VBoxContainer.new()
	broadcast.add_theme_constant_override("separation", 8)
	frame.add_child(broadcast)
	_row(broadcast, "RX / LISTENING", "TESLOP / SECURE UPLINK", 18)
	var picture := Control.new()
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	broadcast.add_child(picture)
	var photo := TextureRect.new()
	photo.name = "StarmanPhoto"
	photo.texture = STARMAN_PHOTO
	photo.material = palette.artwork_material()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_SCALE
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(photo)
	var audio_tag := PanelContainer.new()
	audio_tag.anchor_left = 0.40
	audio_tag.anchor_top = 0.58
	audio_tag.anchor_right = 0.47
	audio_tag.anchor_bottom = 0.64
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = palette.color("#20190c")
	audio_tag.add_theme_stylebox_override("panel", tag_style)
	picture.add_child(audio_tag)
	var audio_label := _label("AUDIO", 14)
	audio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	audio_tag.add_child(audio_label)
	var transmission := _panel(picture)
	transmission.anchor_left = 0.51
	transmission.anchor_top = 0.0
	transmission.anchor_right = 0.99
	transmission.anchor_bottom = 0.43
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	transmission.add_child(content)
	var title := _label("AUTOMATIC UPDATE / NO CONSENT REQUIRED", 22, AMBER)
	title.name = "UpdateHeading"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(title)
	content.add_child(_label("ROADSTERV1 / FLIGHT FIRMWARE FOUND", 14, MUTED))
	var quote := _label('"Finally. A way home."\n[ AUTO-UPDATE ENABLED SINCE 2018 ]', 20)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(quote)
	_row(broadcast, "RETURN ROUTE / POSSIBLE", "PILOT IDENTITY / NOT FOUND", 14)
	var update := _panel(column)
	var update_row := HBoxContainer.new()
	update_row.add_theme_constant_override("separation", 32)
	update.add_child(update_row)
	var messages := VBoxContainer.new()
	messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	update_row.add_child(messages)
	messages.add_child(_label("Your car is now a rocket. You're welcome.", 26, AMBER))
	output = _label("Starman sees a way home. TESLOP sees an outdated customer.\nFlight firmware will download automatically.\nNext: restore your pilot identity. No account required.", 18)
	output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	output.custom_minimum_size.y = 78
	output.add_theme_constant_override("line_spacing", 4)
	messages.add_child(output)
	var signal_wave := RadioWave.new()
	signal_wave.color = TEXT
	signal_wave.animated = not reduced_motion
	signal_wave.custom_minimum_size.x = 180
	signal_wave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	update_row.add_child(signal_wave)
	var ticker := _panel(column, MUTED)
	var ticker_row := _row(ticker, "TESLOP UPDATE", "RX 100%", 14)
	ticker_row.add_theme_constant_override("separation", 18)
	var alert := _label("OPTING OUT WAS NOT INCLUDED IN THIS UPDATE", 14)
	ticker_row.add_child(alert)
	ticker_row.move_child(alert, 1)
	clock = _label("", 14, AMBER)
	ticker_row.add_child(clock)

func _build_installation(column: VBoxContainer) -> void:
	_row(column, "TESLOP / FLIGHT SYSTEMS", "ROADSTERV1 / SOFTWARE UPDATE  /  003")
	var terminal := _panel(column, MUTED)
	terminal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	terminal.add_child(content)
	_row(content, "starman@roadsterv1:~$", "TESLOP / SECURE UPLINK", 22)
	clock = _label("", 16, MUTED)
	content.add_child(clock)
	download_status = _label("", 32, AMBER)
	content.add_child(download_status)
	download_progress = ProgressBar.new()
	download_progress.custom_minimum_size.y = 24
	download_progress.show_percentage = false
	download_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = INK
	background.border_color = MUTED
	background.set_border_width_all(1)
	download_progress.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = AMBER
	download_progress.add_theme_stylebox_override("fill", fill)
	content.add_child(download_progress)
	_story_label(content, "FlightInstructions",
		"FLIGHT CONTROLS / PLEASE READ WHILE YOUR CAR REBOOTS\nLEFT SHIFT: rotate left. RIGHT SHIFT: rotate right. BOTH: thrust.\nRelease both to coast. Momentum stays. Turn around and counter-thrust to slow down.", 18)
	output = _label("", 19)
	output.custom_minimum_size.y = 210
	output.add_theme_constant_override("line_spacing", 6)
	content.add_child(output)
	mission_message = VBoxContainer.new()
	mission_message.add_theme_constant_override("separation", 12)
	content.add_child(mission_message)
	mission_message.add_child(_label("Message from @analmusk:", 22, AMBER))
	var message := _label(HOME_MESSAGE, 22)
	message.name = "HomeMessage"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_message.add_child(message)
	_update_installation()

static func local_timestamp(now: Dictionary) -> String:
	var hour := int(now.hour)
	return "%02d:%02d:%02d %s / LOCAL" % [
		12 if hour % 12 == 0 else hour % 12, int(now.minute), int(now.second),
		"AM" if hour < 12 else "PM"]

static func adrift_duration(now: Dictionary) -> String:
	var timestamp := Time.get_unix_time_from_datetime_dict(now)
	var elapsed_months := maxi(0, (int(now.year) - 2018) * 12 + int(now.month) - 2)
	# Count completed calendar months, then split the remaining UTC seconds.
	var anchor_month := 2018 * 12 + 1 + elapsed_months
	var anchor := {"year": anchor_month / 12, "month": anchor_month % 12 + 1,
		"day": 6, "hour": 20, "minute": 45, "second": 0}
	var anchor_time := Time.get_unix_time_from_datetime_dict(anchor)
	if timestamp < anchor_time and elapsed_months > 0:
		elapsed_months -= 1
		anchor_month -= 1
		anchor.year = anchor_month / 12
		anchor.month = anchor_month % 12 + 1
		anchor_time = Time.get_unix_time_from_datetime_dict(anchor)
	var remainder := maxi(0, timestamp - anchor_time)
	return "You've been adrift in space for %d years, %d months, %d days, %d hours, %d minutes and %d seconds." % [
		elapsed_months / 12, elapsed_months % 12, remainder / 86400,
		remainder % 86400 / 3600, remainder % 3600 / 60, remainder % 60]

func _update_clock() -> void:
	if is_instance_valid(clock):
		clock.text = local_timestamp(Time.get_datetime_dict_from_system())
	if is_instance_valid(adrift_label):
		var second := int(Time.get_unix_time_from_system())
		if second != _adrift_second:
			_adrift_second = second
			adrift_label.text = adrift_duration(Time.get_datetime_dict_from_system(true))

func _update_installation() -> void:
	var time := INSTALL_DURATION if reduced_motion else _elapsed
	var percent := clampi(int(time / DOWNLOAD_DURATION * 100.0), 0, 100)
	download_status.text = "Downloading... %d%%" % percent
	download_progress.value = percent
	var lines: Array[String] = []
	if time >= DOWNLOAD_DURATION:
		var notes: Array[String] = [
			"[ OK ] Package checksum verified",
			"[ .. ] Installing TESLOP flight-control firmware",
			"[ .. ] Calibrating paired Shift-key thrusters",
			"[ .. ] Preparing debris collection and Starlunk orbital deployment"]
		var count := clampi(1 + int((time - DOWNLOAD_DURATION) / 0.65), 1, notes.size())
		lines.append_array(notes.slice(0, count))
	if time >= 9.0:
		lines.append("[ OK ] Thrusters installed")
	if time >= 10.0:
		lines.append("[ OK ] Thrusters configured")
	if time >= 11.0:
		lines.append("[ OK ] Thrusters enabled")
	output.text = FlightInterface.control_text("\n".join(lines), touch_controls)
	mission_message.visible = time >= 12.0

func shift_changed(side: int, down: bool) -> void:
	if side == 0:
		_left = down
	else:
		_right = down
	if not _left and not _right:
		_skip_latched = false
	if not (_left and _right):
		_held = 0.0

func release_keys() -> void:
	_left = false
	_right = false
	_held = 0.0
	_skip_latched = false

func _advance() -> void:
	if stage == "complete":
		return
	cutscene += 1
	if cutscene == 3:
		stage = "complete"
		set_process(false)
		finished.emit()
	else:
		_show_cutscene()

func _process(dt: float) -> void:
	if stage == "complete":
		return
	_elapsed += dt
	_update_clock()
	if stage == "terminal":
		_update_installation()
	if _left and _right and not _skip_latched:
		_held += dt
		skip_hint.text = "SKIPPING... %d%%" % mini(100, int(_held / SKIP_HOLD * 100))
		if _held >= SKIP_HOLD:
			_skip_latched = true
			_advance()
			return
	else:
		skip_hint.text = FlightInterface.control_text(
			"RELEASE SHIFT KEYS TO SKIP AGAIN / ESC TO LEAVE STORY" if _skip_latched else SKIP_HINT, touch_controls)
	var duration := SPACE_DURATION if stage == "space" else (NEWS_DURATION if stage == "news" else (UPDATE_DURATION if stage == "transmission" else INSTALL_DURATION))
	if _elapsed >= duration:
		_advance()
