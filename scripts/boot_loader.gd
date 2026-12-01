class_name BootLoader
extends Control

# Startup scene: the roadster and percentage reach 100% together when loading completes.
# Scripts compile on the main thread within a per-frame budget, one resource at a time.
# Web builds skip this screen; the HTML shell already shows the same loader while downloading.

signal loaded(scene: PackedScene)

const TARGET := "res://scenes/main.tscn"
# The car never crosses faster than this, so an instant load still reads as a boost.
const MIN_CROSSING := 0.9
const HOLD := 0.2
const FRAME_BUDGET_USEC := 12000
const SCRIPT_DIR := "res://scripts/"
const TRACK_LEFT := 260.0
const TRACK_RIGHT := 1180.0
const TRACK_Y := 450.0
const CAR_SIZE := 3.0
# The nose, not the car's center, touches the right end of the track at 100%.
const NOSE := 18.0 * CAR_SIZE
const INK := Color("#120b08")
const AMBER := Color("#ffb32e")
const CREAM := Color("#ffe1a3")
const ORANGE := Color("#ff8c24")
const CAR_COLORS := {"ink": Color("#302010"), "line": CREAM, "body": AMBER, "accent": ORANGE}

@export var target := TARGET
@export var switch_scene := true

@onready var percentage: Label = $LoadingPercentage

var shown := 0.0
var loaded_scene: PackedScene
var _queue: PackedStringArray = []
var _total := 1
# Keeps compiled scripts cached until the game scene takes them over.
var _kept: Array[Resource] = []
var _held := 0.0
var _time := 0.0
var _done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if OS.has_feature("web") and switch_scene:
		get_tree().change_scene_to_file.call_deferred(target)
		set_process(false)
		return
	percentage.add_theme_font_override("font", VectorFont.font())
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var path := String(entry.path)
		if path.begins_with(SCRIPT_DIR) and path != get_script().resource_path:
			_queue.append(path)
	_queue.sort()
	_queue.append(target)
	_total = _queue.size()

func actual_progress() -> float:
	return 1.0 - float(_queue.size()) / float(_total)

func percent() -> int:
	return floori(shown * 100.0 + 0.0001)

func _process(delta: float) -> void:
	_time += delta
	if loaded_scene == null:
		_load_step()
	# Hold at 99% until the scene is actually ready, so 100% always means loaded.
	var ceiling := 1.0 if loaded_scene != null else minf(actual_progress(), 0.99)
	shown = move_toward(shown, maxf(shown, ceiling), delta / MIN_CROSSING)
	percentage.text = "%d%%" % percent()
	if loaded_scene != null and shown >= 1.0 and not _done:
		_held += delta
		if _held >= HOLD:
			_done = true
			loaded.emit(loaded_scene)
			if switch_scene:
				get_tree().change_scene_to_packed(loaded_scene)
	queue_redraw()

func _load_step() -> void:
	var start := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - start < FRAME_BUDGET_USEC:
		var path := _queue[0]
		_queue.remove_at(0)
		var resource := load(path)
		if path == target:
			loaded_scene = resource as PackedScene
			if loaded_scene == null:
				push_error("Boot loader could not load %s" % target)
		elif resource != null:
			_kept.append(resource)

func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), INK)
	var car := Vector2(lerpf(TRACK_LEFT, TRACK_RIGHT - NOSE, shown), TRACK_Y)
	_draw_plume(car)
	VectorArt.roadster(self, car, 0.0, CAR_SIZE, CAR_COLORS, {"time": _time})

func _draw_plume(car: Vector2) -> void:
	var nozzles := VectorArt.nozzles(car, 0.0, CAR_SIZE)
	var back := (nozzles[0] + nozzles[1]) * 0.5 + Vector2(2.7 * CAR_SIZE, 0)
	var flutter := 0.8 + 0.2 * sin(_time * 83.0)
	var length := (22.0 + 14.0 * flutter) * CAR_SIZE
	draw_colored_polygon(PackedVector2Array([back + Vector2(0, 5.8 * CAR_SIZE),
		back - Vector2(length, 0), back - Vector2(0, 5.8 * CAR_SIZE)]), Color(ORANGE, 0.6))
	for nozzle: Vector2 in nozzles:
		draw_line(nozzle, nozzle - Vector2(15.0 * flutter * CAR_SIZE, 0), CREAM, 2.2 * CAR_SIZE, true)
