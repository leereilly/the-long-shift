class_name BreathOverlay
extends PanelContainer

signal requested
signal declined

var heading: Label
var instruction: Label
var status: Label
var meter: ProgressBar
var enable: Button
var skip: Button
var selected := 0
var clock := 0.0
var rescue: BreathRescue
var reduced_motion := false
var palette := FlightPalette.new()
var exit_distance := INF
var previous_distance := INF
var message_clock := 0.0
var encouragement := "BLOW HARDER!"

func _ready() -> void:
	position = Vector2(500, 625)
	custom_minimum_size = Vector2(440, 205)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(palette.background, 0.96)
	style.border_color = palette.primary
	style.set_border_width_all(1)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	add_child(column)
	heading = Label.new()
	heading.text = "OUT OF FUEL! / ONE LAST CHANCE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 21)
	column.add_child(heading)
	instruction = Label.new()
	instruction.text = "Blow your ship across the finish line!"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 18)
	column.add_child(instruction)
	status = Label.new()
	status.text = "MIC / Local live analysis only. No recording."
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 14)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 400
	column.add_child(status)
	meter = ProgressBar.new()
	meter.max_value = 1
	meter.show_percentage = false
	meter.custom_minimum_size.y = 14
	var meter_background := StyleBoxFlat.new()
	meter_background.bg_color = Color(palette.primary, 0.12)
	meter.add_theme_stylebox_override("background", meter_background)
	var meter_fill := StyleBoxFlat.new()
	meter_fill.bg_color = palette.primary
	meter.add_theme_stylebox_override("fill", meter_fill)
	column.add_child(meter)
	var row := HBoxContainer.new()
	column.add_child(row)
	enable = Button.new()
	enable.text = "ENABLE MICROPHONE"
	enable.pressed.connect(func(): requested.emit())
	row.add_child(enable)
	skip = Button.new()
	skip.text = "SKIP / RETRY"
	skip.pressed.connect(func(): declined.emit())
	row.add_child(skip)
	enable.grab_focus()

func cycle() -> void:
	selected = 1 - selected
	(skip if selected else enable).grab_focus()

func confirm() -> void:
	if selected == 1 or rescue.state != BreathRescue.State.OFFER:
		declined.emit()
	else:
		requested.emit()

func _process(dt: float) -> void:
	if rescue == null:
		return
	clock += dt
	queue_redraw()
	meter.value = rescue.strength
	if not reduced_motion:
		heading.modulate.a = 0.82 + 0.18 * sin(clock * 5)
	match rescue.state:
		BreathRescue.State.REQUESTING:
			status.text = "MIC / Waiting for permission. Countdown has not started."
			enable.disabled = true
		BreathRescue.State.CALIBRATING:
			status.text = "MIC / Stay quiet briefly. Calibrating ambient noise..."
		BreathRescue.State.ACTIVE:
			enable.hide()
			if is_inf(previous_distance):
				previous_distance = exit_distance
			message_clock += dt
			if message_clock >= 0.5:
				message_clock = 0.0
				encouragement = "BLOW HARDER!" if rescue.strength < 0.2 else \
					"ALMOST THERE!" if exit_distance < 55 else \
					"THAT'S IT! KEEP BLOWING!" if previous_distance - exit_distance > 0.4 else "BLOW HARDER!"
				previous_distance = exit_distance
			status.text = "MIC %02.1fs / %s" % [rescue.remaining, encouragement]

func _draw() -> void:
	var p := Vector2(28, 27)
	var color := palette.primary
	var height := 6.0 + (2.0 * sin(clock * 5) if not reduced_motion else 0.0)
	draw_style_box(_capsule(color), Rect2(p - Vector2(4, height), Vector2(8, height * 2)))
	draw_arc(p, 8, 0, PI, 16, color, 1.5, true)
	draw_line(p + Vector2(0, 8), p + Vector2(0, 13), color, 1.5, true)
	draw_line(p + Vector2(-5, 13), p + Vector2(5, 13), color, 1.5, true)

func _capsule(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box
