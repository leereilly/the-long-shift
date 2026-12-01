extends SceneTree

var passed := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

func _measure(capture: AudioEffectCapture, duration := 0.12) -> Dictionary:
	capture.clear_buffer()
	await create_timer(duration).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var peak := 0.0
	var left := 0.0
	var right := 0.0
	for frame: Vector2 in frames:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
		left += frame.x * frame.x
		right += frame.y * frame.y
	var divisor := maxi(1, frames.size())
	return {"peak": peak, "left": sqrt(left / divisor), "right": sqrt(right / divisor), "frames": frames.size()}

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run audio mixer checks with a real audio driver, without --headless.")
		quit(1)
		return
	var watchdog := Timer.new()
	watchdog.one_shot = true
	root.add_child(watchdog)
	watchdog.start(45.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Audio mixer checks timed out.")
		quit(1))
	var synth := FlightSynth.new()
	var values := FlightProgress.default_settings()
	values.music = 0.0
	values.speaker_hiss = 0.0
	values.speaker_hum = 0.0
	values.speaker_crackle = 0.0
	values.stereo_separation = 1.0
	synth.settings = values
	root.add_child(synth)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.5
	AudioServer.add_bus_effect(AudioServer.get_bus_index(FlightSynth.MIX), capture)
	values.music = 0.6
	synth.apply_settings(values)
	synth.begin_boot()
	var boot_quiet := await _measure(capture)
	check(boot_quiet.peak < 0.002, "title music stays silent behind the opening logo cards")
	for effect: String in FlightSynth.BOOT_EVENTS:
		check(synth.play_event(effect), "play the independently tunable opening cue: " + effect)
		var cue := await _measure(capture)
		check(cue.frames > 0 and cue.peak > 0.002 and cue.peak < 0.92,
			"opening cue reaches the real mixer with headroom: " + effect)
		await create_timer((synth.sounds[effect] as AudioStreamWAV).get_length()).timeout
	values.sound_boot_godot_enabled = false
	synth.apply_settings(values)
	check(not synth.play_event("boot_godot"), "an opening cue can be individually disabled")
	var boot_output := AudioEffectCapture.new()
	boot_output.buffer_length = 0.5
	var boot_output_index := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, boot_output)
	values.mute = true
	synth.apply_settings(values)
	synth.play_event("boot_static")
	var muted_boot := await _measure(boot_output)
	check(muted_boot.peak < 0.002, "saved master mute silences opening cues at the actual output")
	values.mute = false
	values.music = 0.0
	synth.apply_settings(values)
	synth.end_boot()
	await create_timer(0.15).timeout
	var skipped_boot := await _measure(capture)
	check(skipped_boot.peak < 0.002, "finishing the opening does not leak sound effects onto the title")
	AudioServer.remove_bus_effect(0, boot_output_index)
	synth.update_flight(true, false, 0.8)
	await create_timer(0.15).timeout
	var left := await _measure(capture)
	check(left.frames > 0 and left.left > 0.001, "native audio driver receives non-silent synthesized thrust")
	check(left.left > left.right * 1.05, "left thruster stereo position reaches the actual mixer")
	synth.update_flight(false, true, 0.8)
	await create_timer(0.3).timeout
	var right := await _measure(capture)
	check(right.right > right.left * 1.05, "right thruster has independent opposite stereo positioning")
	synth.update_flight(true, true, 1.0)
	await create_timer(0.15).timeout
	var both := await _measure(capture)
	check(both.peak > 0.01 and both.peak < 0.92, "dual thrusters remain audible and below the limiter ceiling")
	synth.update_flight(false, false, 0.0)
	await create_timer(0.5).timeout
	var quiet := await _measure(capture)
	check(quiet.peak < 0.002, "releasing both Shift inputs produces a silent tail rather than a stuck engine")
	synth.play_event("star")
	var pickup := await _measure(capture)
	check(pickup.peak > 0.01, "pickup arpeggio is audible through the cabinet buses")
	values.music = 0.6
	synth.apply_settings(values)
	for track: AudioStreamWAV in FlightSynth.CAMPAIGN_LOOPS + [FlightSynth.MENU_MUSIC]:
		synth.set_flight_music(track)
		synth.music.seek(10.0)
		await create_timer(0.3).timeout
		var campaign_music := await _measure(capture, 0.35)
		check(campaign_music.peak > 0.002 and campaign_music.peak < 0.92,
			"campaign WAV reaches the native mixer with headroom: " + track.resource_path)
		synth.music.seek(track.get_length() - 0.1)
		await create_timer(0.25).timeout
		var looped_music := await _measure(capture)
		check(synth.music.playing and looped_music.peak > 0.002,
			"campaign WAV stays audible after looping: " + track.resource_path)
	synth.stop_music()
	await create_timer(0.15).timeout
	var stopped_music := await _measure(capture)
	check(not synth.music.playing and stopped_music.peak < 0.002,
		"death stops the music at the real mixer")
	synth.apply_settings(values)
	check(not synth.music.playing, "settings changes do not restart death-stopped music")
	synth.play_event("impact_heavy")
	var crash_sound := await _measure(capture)
	check(crash_sound.peak > 0.002, "crash effects still play with the music stopped")
	synth.begin_flight()
	check(synth.music.playing and synth.music.get_playback_position() < 0.15,
		"retry restarts the selected music from the beginning")
	values.music = 0.0
	synth.apply_settings(values)
	await create_timer(0.4).timeout
	for effect: String in FlightSynth.STORY_LOOPS:
		synth.set_story_levels({effect: 0.6})
		await create_timer(0.3).timeout
		var bridge := await _measure(capture, 0.3)
		check(bridge.peak > 0.002 and bridge.peak < 0.92, "story sound reaches the mixer with headroom: " + effect)
	var story_output := AudioEffectCapture.new()
	story_output.buffer_length = 0.5
	var story_output_index := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, story_output)
	values.mute = true
	synth.apply_settings(values)
	await create_timer(0.15).timeout
	var muted_story := await _measure(story_output)
	check(muted_story.peak < 0.002, "master mute silences the opening's story sound")
	values.mute = false
	synth.apply_settings(values)
	AudioServer.remove_bus_effect(0, story_output_index)
	synth.stop_story_audio()
	await create_timer(0.3).timeout
	var story_stopped := await _measure(capture)
	check(story_stopped.peak < 0.002, "stopping the opening leaves no story sound behind")
	ArcadeAudioProfile.use_preset(values, 2)
	synth.apply_settings(values)
	synth.collision(440.0, true)
	for i in range(12):
		synth.play_event("impact_heavy")
	var crash := await _measure(capture)
	check(crash.peak > 0.01 and crash.peak < 0.92,
		"Broken Speaker crash saturation and overlapping voices do not clip the output")
	synth.set_paused(true)
	values.music = 0.6
	values.sfx = 0.0
	synth.apply_settings(values)
	synth.set_flight_music(FlightSynth.ENDLESS_MUSIC)
	synth.music.seek(30.0)
	# Cabinet effects run before its bus mute; capture downstream to test mute.
	var output_capture := AudioEffectCapture.new()
	output_capture.buffer_length = 0.5
	var output_index := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, output_capture)
	await create_timer(0.3).timeout
	var soundtrack := await _measure(output_capture)
	check(soundtrack.peak > 0.002 and soundtrack.peak < 0.92,
		"bundled endless MP3 decodes to audible music through the cabinet mixer")
	values.mute = true
	synth.apply_settings(values)
	await create_timer(0.15).timeout
	var muted_music := await _measure(output_capture)
	check(muted_music.peak < 0.002, "master mute silences the endless soundtrack")
	AudioServer.remove_bus_effect(0, output_index)
	DirAccess.make_dir_recursive_absolute("res://build/qa/audio")
	for key: String in ArcadeAudioProfile.PATCHES:
		check((synth.sounds[key] as AudioStreamWAV).save_to_wav("res://build/qa/audio/%s.wav" % key) == OK,
			"write audition PCM: " + key)
	synth.free()
	watchdog.queue_free()
	await create_timer(0.15).timeout
	print("Audio mixer results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
