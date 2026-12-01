extends SceneTree

# Records one uninterrupted viewing of the campaign opening with game audio, for review.
# Usage:
#   godot --path . --write-movie build/qa/opening/opening.avi --fixed-fps 30 \
#     --script res://tools/opening_capture.gd
#   ffmpeg -y -i build/qa/opening/opening.avi -c:v libx264 -pix_fmt yuv420p -crf 18 \
#     -c:a aac -b:a 192k build/qa/opening/opening.mp4
# A fresh, temporary save makes the opening ask for a username; the capture answers as a guest
# after a short pause so the hand-over to player setup is visible.

const IDENTITY_PAUSE := 2.5
const TAIL := 1.5
const TIMEOUT := 120.0

var display: CRTDisplay
var game: Node
var story: FlightStartup
var clock := 0.0
var identity_clock := -1.0
var done_clock := -1.0
var story_finished := false
var save_path := "user://opening-capture-%d.json" % Time.get_ticks_usec()

func _initialize() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	display = (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	game = display.get_node("Source/Game")
	game.progress.save_path = save_path
	root.add_child(display)
	_start.call_deferred()

func _start() -> void:
	game.audio.unlock()
	game._on_action("replay_intro", 0)
	story = game.ui.root.get_child(0) as FlightStartup
	story.finished.connect(func() -> void: story_finished = true)

func _process(dt: float) -> bool:
	clock += dt
	if is_instance_valid(story) and story.editing_identity():
		if identity_clock < 0.0:
			identity_clock = clock
		elif clock - identity_clock >= IDENTITY_PAUSE:
			story.identity_prompt._guest()
	if done_clock < 0.0 and story_finished and game.screens.back() == "title":
		done_clock = clock
	if done_clock >= 0.0 and clock - done_clock >= TAIL:
		_finish(0)
		return true
	if clock >= TIMEOUT:
		push_error("OPENING CAPTURE: the opening did not return to the menu.")
		_finish(1)
		return true
	return false

func _finish(code: int) -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("OPENING_CAPTURE: %.1f seconds" % clock)
	quit(code)
