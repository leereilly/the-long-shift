class_name FlightSynth
extends Node

const VOICE_LIMIT := 12
const MIX := "SH Cabinet"
const SFX := "SH SFX"
const UI_BUS := "SH UI"
const MUSIC := "SH Music"
const THRUST := "SH Thrusters"
const LEFT := "SH Left"
const RIGHT := "SH Right"
const SPEAKER := "SH Speaker"
const UI_EVENTS := ["ui_nav", "ui_select", "pause", "resume", "power_on", "power_off"]
const BOOT_EVENTS := ["boot_warm", "boot_godot", "boot_static", "boot_launch"]
const STORY_LOOPS := ["story_broadcast", "story_static", "story_hum"]
const STORY_EVENTS := ["story_news", "story_signal", "story_eligible"]
const COOLDOWNS := {"ui_nav": 0.035, "ui_select": 0.05, "glitch": 0.12,
	"scrape": 0.18, "near": 0.15, "low_fuel": 8.0, "ignition": 0.08}
const CAMPAIGN_LOOPS: Array[AudioStreamWAV] = [
	preload("res://assets/audio/casualty-loop-1.wav"),
	preload("res://assets/audio/casualty-loop-2.wav"),
]
const MENU_MUSIC := preload("res://assets/audio/casualty-loop-3.wav")
const ENDLESS_MUSIC := preload("res://assets/audio/pondering-the-cosmos.mp3")

var settings := ArcadeAudioProfile.defaults()
var enabled := false
var engine: AudioStreamPlayer
var jets: AudioStreamPlayer
var music: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var _music_cache: Dictionary = {}
var _cabinet_music: AudioStreamSynchronized
var star_combo := 0
var last_event: Dictionary = {}
var generation_count := 0
var dropped_voices := 0
var left_level := 0.0
var right_level := 0.0
var _left_target := 0.0
var _right_target := 0.0
var _intensity := 0.0
var _paused := false
var _flight_music: AudioStream
var _music_stopped := false
var _clock := 0.0
var _last_star := -10.0
var _low_fuel_warned := false
var _cooldowns: Dictionary = {}
var _voice_state: Array[Dictionary] = []
var _cache_lengths: Dictionary = {}
var _rate := 0
var _music_cache_length := 0.0
var _music_layer_targets := Vector2.ZERO
var _music_layer_mix := Vector2.ZERO
var _owned_buses: Array[String] = []
var _cabinet_drive: AudioEffectDistortion
var _crusher: AudioEffectDistortion
var _lowpass: AudioEffectLowPassFilter
var _highpass: AudioEffectHighPassFilter
var _left_pan: AudioEffectPanner
var _right_pan: AudioEffectPanner
var _thruster_drive: AudioEffectDistortion
var _speaker_players: Array[AudioStreamPlayer] = []
var _shock := 0.0
var _preview_side := -1
var _preview_remaining := 0.0
var _crackle_wait := 3.0
var _rng := RandomNumberGenerator.new()
var _boot_active := false
var _boot_music_mix := 1.0
var _boot_music_target := 1.0
var _story_players: Dictionary = {}
var _story_levels: Dictionary = {}
var _story_music := 1.0
var _story_music_target := 1.0

func _ready() -> void:
	_rng.seed = 1982
	_bus(MIX, "Master")
	for name_value: String in [SFX, UI_BUS, MUSIC, THRUST, SPEAKER]:
		_bus(name_value, MIX)
	_bus(LEFT, THRUST)
	_bus(RIGHT, THRUST)
	_highpass = AudioEffectHighPassFilter.new()
	_highpass.cutoff_hz = 45.0
	_effect(MIX, _highpass)
	_lowpass = AudioEffectLowPassFilter.new()
	_effect(MIX, _lowpass)
	_cabinet_drive = AudioEffectDistortion.new()
	_cabinet_drive.mode = AudioEffectDistortion.MODE_OVERDRIVE
	_effect(MIX, _cabinet_drive)
	_crusher = AudioEffectDistortion.new()
	_crusher.mode = AudioEffectDistortion.MODE_LOFI
	_effect(MIX, _crusher)
	var compressor := AudioEffectCompressor.new()
	compressor.threshold = -10.0
	compressor.ratio = 3.0
	compressor.attack_us = 2000.0
	compressor.release_ms = 90.0
	_effect(MIX, compressor)
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.threshold_db = -3.0
	_effect(MIX, limiter)
	_thruster_drive = AudioEffectDistortion.new()
	_thruster_drive.mode = AudioEffectDistortion.MODE_OVERDRIVE
	_effect(THRUST, _thruster_drive)
	_left_pan = AudioEffectPanner.new()
	_right_pan = AudioEffectPanner.new()
	_effect(LEFT, _left_pan)
	_effect(RIGHT, _right_pan)
	for i in range(VOICE_LIMIT):
		var player := _player(SFX)
		voices.append(player)
		_voice_state.append({"player": player, "remaining": 0.0, "priority": 0, "gain": 0.0,
			"pending": {}, "fade": 0.0, "fade_span": 0.006})
	engine = _player(LEFT)
	jets = _player(RIGHT)
	music = _player(MUSIC)
	for i in range(2):
		_speaker_players.append(_player(SPEAKER))
	for effect: String in STORY_LOOPS:
		_story_players[effect] = _player(SFX)
	apply_settings(settings)

func _bus(bus_name: String, send: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		push_error("Arcade audio bus is already in use: " + bus_name)
		return
	# Growing the tree avoids Web sample playback's broken add_bus(-1) ordering.
	AudioServer.bus_count += 1
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, send)
	_owned_buses.append(bus_name)

func _effect(bus_name: String, effect: AudioEffect) -> void:
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus_name), effect)

func _player(bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	player.volume_db = -80.0
	add_child(player)
	return player

func _volume(bus_name: String, value: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), linear_to_db(maxf(0.0001, value)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(bus_name), value <= 0.0)

func apply_settings(value: Dictionary) -> void:
	settings = ArcadeAudioProfile.defaults().merged(value, true)
	_volume(MIX, float(settings.audio_master))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MIX), bool(settings.mute) or float(settings.audio_master) <= 0.0)
	_volume(SFX, float(settings.sfx))
	_volume(UI_BUS, float(settings.ui_volume))
	_volume(MUSIC, float(settings.music))
	_volume(THRUST, float(settings.thruster_volume))
	_volume(SPEAKER, 0.5)
	_left_pan.pan = float(settings.left_pan) * float(settings.stereo_separation)
	_right_pan.pan = float(settings.right_pan) * float(settings.stereo_separation)
	_crusher.drive = float(settings.bitcrusher) * 0.65
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(MIX), 3, float(settings.bitcrusher) > 0.0)
	_lowpass.cutoff_hz = lerpf(18000.0, 1800.0, sqrt(float(settings.speaker_filter)))
	_highpass.cutoff_hz = lerpf(30.0, 160.0, float(settings.speaker_filter))
	_refresh_cache()
	_update_levels(0.0)

func _refresh_cache() -> void:
	var rate := int(ArcadeAudioProfile.RATES[int(settings.audio_quality)])
	var changed := rate != _rate
	_rate = rate
	var index := 0
	for key: String in ArcadeAudioProfile.PATCHES:
		var length_value := float(settings["sound_%s_length" % key])
		if changed or not sounds.has(key) or _cache_lengths.get(key, 0.0) != length_value:
			var patch: Dictionary = ArcadeAudioProfile.PATCHES[key].duplicate(true)
			patch.duration = float(patch.duration) * length_value
			sounds[key] = ArcadeSoundGenerator.generate(patch, rate, 1982 + index * 173)
			_cache_lengths[key] = length_value
			generation_count += 1
		index += 1
	if changed:
		sounds.hiss_loop = ArcadeSoundGenerator.generate({"duration": 1.0, "noise": 0.5, "cutoff": 6000.0, "loop": true}, rate, 1983)
		sounds.hum_loop = ArcadeSoundGenerator.generate({"duration": 1.0, "frequency": 60.0, "sine": 0.5, "triangle": 0.1, "loop": true}, rate, 1984)
	var music_length := float(settings.sound_music_loop_length)
	if changed or not is_equal_approx(_music_cache_length, music_length):
		var streams := AudioStreamSynchronized.new()
		streams.stream_count = ArcadeAudioProfile.MUSIC_LAYERS.size() + 1
		streams.set_sync_stream(0, sounds.music_loop)
		var layer_index := 1
		for key: String in ArcadeAudioProfile.MUSIC_LAYERS:
			var patch: Dictionary = ArcadeAudioProfile.MUSIC_LAYERS[key].duplicate(true)
			patch.duration = float(patch.duration) * music_length
			_music_cache[key] = ArcadeSoundGenerator.generate(patch, rate, 21611 + layer_index * 173)
			streams.set_sync_stream(layer_index, _music_cache[key])
			layer_index += 1
		_cabinet_music = streams
		_music_cache_length = music_length
		_apply_music_layer_mix()
	_bind_loop(engine, sounds.thruster_left)
	_bind_loop(jets, sounds.thruster_right)
	_bind_loop(music, _flight_music if _flight_music != null else _cabinet_music)
	_bind_loop(_speaker_players[0], sounds.hiss_loop)
	_bind_loop(_speaker_players[1], sounds.hum_loop)
	for effect: String in STORY_LOOPS:
		_bind_loop(_story_players[effect], sounds[effect])

func _bind_loop(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if player.stream != stream:
		player.stream = stream
		if enabled and not (player == music and _music_stopped):
			player.play()

func set_flight_music(track: AudioStream) -> void:
	_music_stopped = false
	_flight_music = track
	_bind_loop(music, track if track != null else _cabinet_music)
	if enabled and not music.playing:
		music.play()
	_update_levels(0.0)

func stop_music() -> void:
	_music_stopped = true
	music.stop()

func update_music_progress(elapsed: float, flight_index: int, endless: bool) -> void:
	var elapsed_progress := clampf(maxf(0.0, elapsed) / (180.0 if endless else 90.0), 0.0, 1.0)
	var campaign_progress := clampf(float(maxi(0, flight_index)) / 21.0, 0.0, 1.0)
	var progress := elapsed_progress if endless else maxf(elapsed_progress, campaign_progress)
	var bass := clampf(progress / 0.8, 0.0, 1.0)
	bass *= bass * (3.0 - 2.0 * bass)
	var signal_progress := clampf((progress - 0.18) / 0.82, 0.0, 1.0)
	signal_progress *= signal_progress * (3.0 - 2.0 * signal_progress)
	_music_layer_targets = Vector2(bass * 0.24, signal_progress * 0.17)

func _apply_music_layer_mix() -> void:
	if _cabinet_music == null:
		return
	_cabinet_music.set_sync_stream_volume(0, 1.0)
	_cabinet_music.set_sync_stream_volume(1, _music_layer_mix.x)
	_cabinet_music.set_sync_stream_volume(2, _music_layer_mix.y)

func _update_music_layers(dt: float) -> void:
	var blend := 1.0 - exp(-maxf(dt, 0.0) * 0.35)
	_music_layer_mix = _music_layer_mix.lerp(_music_layer_targets, blend)
	_apply_music_layer_mix()

func unlock() -> void:
	if enabled or DisplayServer.get_name() == "headless":
		return
	enabled = true
	for player: AudioStreamPlayer in [engine, jets, music, _speaker_players[0], _speaker_players[1]]:
		if player != music or not _music_stopped:
			player.play()
	for player: AudioStreamPlayer in _story_players.values():
		player.play()
	if not _boot_active:
		play_event("power_on")

func begin_boot() -> void:
	_boot_active = true
	_boot_music_mix = 0.0
	_boot_music_target = 0.0
	_update_levels(0.0)
	if not OS.has_feature("web"):
		unlock()

func reveal_boot_title() -> void:
	_boot_music_target = 1.0
	if enabled:
		music.play()

func end_boot() -> void:
	_boot_active = false
	_boot_music_mix = 1.0
	_boot_music_target = 1.0
	for voice: Dictionary in _voice_state:
		if voice.get("effect", "") in BOOT_EVENTS and voice.remaining > 0.0:
			voice.pending = {}
			voice.fade_span = minf(float(voice.remaining), 0.12)
			voice.fade = voice.fade_span
	_update_levels(0.0)

# Story loops are mixed by the cutscene each frame; music is a 0..1 duck under the story.
func set_story_levels(levels: Dictionary, music_level := 1.0) -> void:
	for effect: String in STORY_LOOPS:
		_story_levels[effect] = clampf(float(levels.get(effect, 0.0)), 0.0, 1.0)
	_story_music_target = clampf(music_level, 0.0, 1.0)
	_update_levels(0.0)

func story_level(effect: String) -> float:
	return float(_story_levels.get(effect, 0.0)) if _allowed(effect) else 0.0

func stop_story_audio() -> void:
	_story_levels.clear()
	_story_music_target = 1.0
	for voice: Dictionary in _voice_state:
		if voice.get("effect", "") in STORY_EVENTS and voice.remaining > 0.0:
			voice.pending = {}
			voice.fade_span = minf(float(voice.remaining), 0.08)
			voice.fade = voice.fade_span
	_update_levels(0.0)

func begin_flight() -> void:
	set_flight_music(_flight_music)
	set_paused(false)
	star_combo = 0
	_last_star = -10.0
	_low_fuel_warned = false
	play_event("level_start")

func set_paused(value: bool) -> void:
	_paused = value
	if value:
		_left_target = 0.0
		_right_target = 0.0
		_shock = 0.0
		for voice: Dictionary in _voice_state:
			if voice.get("bus", SFX) == SFX and voice.remaining > 0.0:
				voice.fade = 0.006
				voice.fade_span = 0.006
				voice.pending = {}

func update_flight(left: bool, right: bool, intensity: float) -> void:
	_left_target = float(left and not _paused)
	_right_target = float(right and not _paused)
	_intensity = clampf(intensity, 0.0, 1.0)

func update_fuel(fuel: float, unlimited: bool) -> void:
	if not unlimited and fuel <= 20.0 and fuel > 0.0 and not _low_fuel_warned:
		if play_event("low_fuel"):
			_low_fuel_warned = true

func _allowed(effect: String) -> bool:
	return bool(settings["sound_%s_enabled" % effect]) and float(settings["sound_%s_volume" % effect]) > 0.0

func play_event(effect: String, gain := 1.0, pitch := 1.0, priority := 1, previewing := false) -> bool:
	if not ArcadeAudioProfile.PATCHES.has(effect):
		push_error("Unknown arcade sound: " + effect)
		return false
	if not enabled or not _allowed(effect):
		return false
	var bus_name := UI_BUS if effect in UI_EVENTS or effect in BOOT_EVENTS else SFX
	if effect in UI_EVENTS or effect in BOOT_EVENTS or effect == "low_fuel":
		priority = maxi(priority, 3)
	if _paused and bus_name == SFX and not previewing:
		return false
	if not previewing and _clock < float(_cooldowns.get(effect, -1.0)):
		return false
	_cooldowns[effect] = _clock + float(COOLDOWNS.get(effect, 0.0))
	if effect == "star" and not previewing:
		star_combo = mini(7, star_combo + 1) if _clock - _last_star < 1.3 else 0
		_last_star = _clock
		pitch *= pow(2.0, star_combo / 12.0)
		gain *= 1.0 + star_combo * 0.025
		priority = 3
	if effect in ["destruction", "complete", "record", "failed"]:
		priority = 4
	var stream: AudioStreamWAV = sounds[effect]
	var request := {"effect": effect, "stream": stream, "bus": MUSIC if effect == "music_loop" else bus_name,
		"gain": clampf(gain, 0.0, 1.5) * float(settings["sound_%s_volume" % effect]) * 0.55,
		"pitch": clampf(pitch * float(settings["sound_%s_pitch" % effect]), 0.35, 2.0),
		"priority": priority}
	last_event = request.duplicate()
	for voice: Dictionary in _voice_state:
		if voice.remaining <= 0.0:
			_start_voice(voice, request)
			return true
	var candidate: Dictionary = _voice_state[0]
	for voice: Dictionary in _voice_state:
		if voice.priority < candidate.priority or (voice.priority == candidate.priority and voice.remaining < candidate.remaining):
			candidate = voice
	if candidate.priority >= priority or not candidate.pending.is_empty():
		dropped_voices += 1
		return false
	candidate.pending = request
	candidate.fade = 0.006
	candidate.fade_span = 0.006
	return true

func _start_voice(voice: Dictionary, request: Dictionary) -> void:
	var player: AudioStreamPlayer = voice.player
	player.stop()
	player.stream = request.stream
	player.bus = request.bus
	player.pitch_scale = request.pitch
	player.volume_db = linear_to_db(maxf(0.0001, request.gain))
	voice.remaining = minf(1.0, player.stream.get_length()) / player.pitch_scale if (player.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED else player.stream.get_length() / player.pitch_scale
	voice.priority = request.priority
	voice.effect = request.effect
	voice.gain = request.gain
	voice.bus = request.bus
	voice.pending = {}
	voice.fade = 0.0
	voice.fade_span = 0.006
	player.play()

func collision(speed: float, destroyed := false) -> void:
	if _clock < float(_cooldowns.get("collision", -1.0)):
		return
	_cooldowns.collision = _clock + 0.12
	var severity := clampf(speed / 440.0, 0.0, 1.0)
	var effect := "impact_small" if speed < 95.0 else "impact_medium" if speed < 220.0 else "impact_heavy"
	var pitch := lerpf(1.2, 0.65, severity)
	var duration_pitch := pitch / lerpf(0.85, 1.15, severity)
	play_event(effect, lerpf(0.3, 1.0, severity), duration_pitch, 3)
	if destroyed:
		play_event("destruction", lerpf(0.5, 1.0, severity), pitch, 4)
	if speed >= 220.0 and settings.crt_audio_sync and not _paused:
		_shock = severity

func crt_glitch(strength: float) -> void:
	if settings.crt_audio_sync and float(settings.speaker_crackle) > 0.0:
		play_event("glitch", float(settings.speaker_crackle) * clampf(strength, 0.1, 1.0) * 4.0)

func preview(effect: String) -> void:
	unlock()
	if effect in ["thruster_left", "thruster_right"]:
		if _allowed(effect):
			_preview_side = 0 if effect == "thruster_left" else 1
			_preview_remaining = 1.0
	else:
		play_event(effect, 1.0, 1.0, 5, true)

func _process(dt: float) -> void:
	_clock += dt
	_boot_music_mix = move_toward(_boot_music_mix, _boot_music_target, maxf(0.0, dt) * 2.0)
	_story_music = move_toward(_story_music, _story_music_target, maxf(0.0, dt) * 1.5)
	_update_music_layers(dt)
	_shock *= exp(-dt * 18.0)
	_preview_remaining = maxf(0.0, _preview_remaining - dt)
	_update_levels(dt)
	for voice: Dictionary in _voice_state:
		if voice.remaining <= 0.0:
			continue
		voice.remaining -= dt
		if voice.fade > 0.0:
			voice.fade = maxf(0.0, float(voice.fade) - dt)
			(voice.player as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.0001,
				float(voice.gain) * float(voice.fade) / float(voice.fade_span)))
			if voice.fade <= 0.0:
				var pending: Dictionary = voice.pending
				(voice.player as AudioStreamPlayer).stop()
				voice.remaining = 0.0
				if not pending.is_empty():
					_start_voice(voice, pending)
		elif voice.remaining <= 0.0:
			(voice.player as AudioStreamPlayer).stop()
	_crackle_wait -= dt
	if _crackle_wait <= 0.0:
		_crackle_wait = _rng.randf_range(2.0, 6.0)
		if not _paused and not _boot_active and float(settings.speaker_crackle) > 0.0:
			play_event("glitch", float(settings.speaker_crackle))

func _update_levels(dt: float) -> void:
	var preview_left := _preview_remaining > 0.0 and _preview_side == 0
	var preview_right := _preview_remaining > 0.0 and _preview_side == 1
	var left := maxf(_left_target, float(preview_left)) if _allowed("thruster_left") else 0.0
	var right := maxf(_right_target, float(preview_right)) if _allowed("thruster_right") else 0.0
	left_level = lerpf(left_level, left, 1.0 - exp(-dt * (55.0 if left > left_level else 22.0)))
	right_level = lerpf(right_level, right, 1.0 - exp(-dt * (55.0 if right > right_level else 22.0)))
	var normalization := 1.0 / sqrt(maxf(1.0, left_level * left_level + right_level * right_level))
	var power := lerpf(0.55, 1.0, maxf(_intensity, float(preview_left or preview_right)))
	for item: Array in [[engine, "thruster_left", left_level], [jets, "thruster_right", right_level]]:
		var player: AudioStreamPlayer = item[0]
		player.volume_db = linear_to_db(maxf(0.0001, float(item[2]) * normalization * power * float(settings["sound_%s_volume" % item[1]]) * 0.8))
		player.pitch_scale = float(settings["sound_%s_pitch" % item[1]]) * (0.85 + power * 0.25 + sin(_clock * 9.0) * 0.012)
	_thruster_drive.drive = float(settings.retro_distortion) * power * 0.5
	_cabinet_drive.drive = clampf(float(settings.retro_distortion) * 0.5 + _shock * 0.45, 0.0, 0.9)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(MIX), 2, _cabinet_drive.drive > 0.001)
	music.volume_db = linear_to_db(maxf(0.0001, _boot_music_mix * _story_music * (0.2 if _paused else 0.5) * float(settings.sound_music_loop_volume))) if _allowed("music_loop") else -80.0
	music.pitch_scale = 1.0 if _flight_music != null else float(settings.sound_music_loop_pitch)
	_speaker_players[0].volume_db = linear_to_db(maxf(0.0001, 0.0 if _boot_active else float(settings.speaker_hiss)))
	_speaker_players[1].volume_db = linear_to_db(maxf(0.0001, 0.0 if _boot_active else float(settings.speaker_hum)))
	for effect: String in STORY_LOOPS:
		var player: AudioStreamPlayer = _story_players[effect]
		player.volume_db = linear_to_db(maxf(0.0001, story_level(effect) * float(settings["sound_%s_volume" % effect]) * 0.55))
		player.pitch_scale = float(settings["sound_%s_pitch" % effect])

func _exit_tree() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			child.stop()
	for i in range(_owned_buses.size() - 1, -1, -1):
		var index := AudioServer.get_bus_index(_owned_buses[i])
		if index >= 0:
			AudioServer.remove_bus(index)
