class_name BreathMicrophone
extends Node

var running := false
var elapsed := 0.0
var player: AudioStreamPlayer
var capture: AudioEffectCapture
var bus_name := ""
var web_installed := false
var error := ""
var received_samples := false
var sample_wait := 0.0

func start() -> void:
	if running:
		return
	running = true
	elapsed = 0.0
	error = ""
	received_samples = false
	sample_wait = 0.0
	if OS.has_feature("web"):
		if not web_installed:
			JavaScriptBridge.eval(FileAccess.get_file_as_string("res://scripts/breath_capture.js"), true)
			web_installed = true
		JavaScriptBridge.eval("window.shiftHappensBreath.start()", true)
		return
	if DisplayServer.get_name() == "headless" or AudioServer.get_input_device_list().is_empty():
		error = "No microphone is available."
		return
	bus_name = "BreathCapture-%d" % get_instance_id()
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 0.1
	AudioServer.add_bus_effect(index, capture)
	AudioServer.set_bus_mute(index, true)
	player = AudioStreamPlayer.new()
	player.stream = AudioStreamMicrophone.new()
	player.bus = bus_name
	add_child(player)
	player.play()
	if not player.playing:
		error = "Microphone permission denied or input unavailable."

func poll(dt: float, timeout: float) -> Dictionary:
	if not running:
		return {"status": "idle"}
	if not error.is_empty():
		return {"status": "error", "error": error}
	if OS.has_feature("web"):
		var result = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.shiftHappensBreath.read())", true)))
		return result if result is Dictionary else {"status": "error", "error": "Browser microphone unavailable."}
	elapsed += dt
	sample_wait += dt
	if player == null or not player.playing:
		return {"status": "error", "error": "Microphone disconnected."}
	if capture.get_frames_available() < 2048:
		if received_samples and sample_wait > 0.75:
			return {"status": "error", "error": "Microphone input stopped."}
		if elapsed > timeout:
			return {"status": "error", "error": "No microphone input. Check system permission."}
		return {"status": "requesting"}
	var frames := capture.get_buffer(2048)
	capture.clear_buffer()
	return _native_sample(frames, timeout)

func _native_sample(frames: PackedVector2Array, timeout: float) -> Dictionary:
	var mono := PackedFloat32Array()
	var has_input := false
	for frame: Vector2 in frames:
		mono.append((frame.x + frame.y) * 0.5)
		has_input = has_input or absf(frame.x) > 0.0000001 or absf(frame.y) > 0.0000001
	# A running output bus can emit silence even when OS microphone access is denied.
	if has_input:
		received_samples = true
		sample_wait = 0.0
	elif not received_samples:
		return {"status": "error", "error": "No microphone input. Check system permission."} \
			if elapsed > timeout else {"status": "requesting"}
	elif sample_wait > 0.75:
		return {"status": "error", "error": "Microphone input stopped or was muted."}
	var features := BreathDetector.features(mono, AudioServer.get_mix_rate())
	features.status = "live"
	return features

func stop() -> void:
	if OS.has_feature("web") and web_installed:
		JavaScriptBridge.eval("window.shiftHappensBreath.stop()", true)
	if player != null:
		player.stop()
		player.stream = null
		player.queue_free()
		player = null
	if capture != null:
		capture.clear_buffer()
		capture = null
	var index := AudioServer.get_bus_index(bus_name) if not bus_name.is_empty() else -1
	if index >= 0:
		AudioServer.remove_bus(index)
	bus_name = ""
	running = false

func _exit_tree() -> void:
	stop()
