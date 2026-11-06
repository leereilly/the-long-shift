class_name ArcadeAudioProfile
extends RefCounted

const PRESETS := ["CLEAN VECTOR", "CLASSIC ARCADE", "BROKEN SPEAKER"]
const RATES := [16000, 24000, 48000]
# Label, default, minimum, maximum, step, settings page.
const PARAMETERS := {
	"audio_master": ["MASTER VOLUME", 0.8, 0.0, 1.0, 0.1, 0],
	"sfx": ["SOUND EFFECTS", 0.7, 0.0, 1.0, 0.1, 0],
	"music": ["MUSIC VOLUME", 0.3, 0.0, 1.0, 0.1, 0],
	"mute": ["MUTE ALL AUDIO", false, 0, 1, 1, 0],
	"thruster_volume": ["THRUSTER VOLUME", 0.65, 0.0, 1.0, 0.1, 0],
	"ui_volume": ["UI VOLUME", 0.65, 0.0, 1.0, 0.1, 0],
	"stereo_separation": ["STEREO SEPARATION", 0.3, 0.0, 1.0, 0.1, 0],
	"left_pan": ["LEFT THRUSTER PAN", -0.35, -1.0, 1.0, 0.1, 0],
	"right_pan": ["RIGHT THRUSTER PAN", 0.35, -1.0, 1.0, 0.1, 0],
	"audio_quality": ["QUALITY / SAMPLE RATE", 1.0, 0.0, 2.0, 1.0, 0],
	"audio_preset": ["CABINET PRESET", 1.0, 0.0, 2.0, 1.0, 1],
	"retro_distortion": ["RETRO SATURATION", 0.25, 0.0, 1.0, 0.1, 1],
	"bitcrusher": ["BITCRUSHER AMOUNT", 0.2, 0.0, 1.0, 0.1, 1],
	"speaker_filter": ["BAND-LIMITED SPEAKER", 0.5, 0.0, 1.0, 0.1, 1],
	"speaker_hiss": ["SPEAKER HISS", 0.015, 0.0, 0.2, 0.01, 1],
	"speaker_hum": ["ELECTRICAL HUM", 0.02, 0.0, 0.2, 0.01, 1],
	"speaker_crackle": ["OCCASIONAL CRACKLE", 0.025, 0.0, 0.3, 0.025, 1],
	"crt_audio_sync": ["SYNCHRONIZED CRT FAULTS", true, 0, 1, 1, 1]
}

# Each patch uses the same PCM generator. Frequencies are Hz; notes are ratios.
const PATCHES := {
	"thruster_left": {"label": "LEFT THRUSTER", "duration": 1.1, "frequency": 56.0, "sine": 0.4, "saw": 0.25, "noise": 0.65, "cutoff": 280.0, "modulation": 0.018, "sputter": 0.25, "loop": true},
	"thruster_right": {"label": "RIGHT THRUSTER", "duration": 1.1, "frequency": 61.0, "sine": 0.4, "saw": 0.25, "noise": 0.65, "cutoff": 310.0, "modulation": 0.02, "sputter": 0.25, "loop": true},
	"impact_small": {"label": "SMALL IMPACT", "duration": 0.12, "frequency": 230.0, "end_frequency": 65.0, "triangle": 0.4, "noise": 0.6, "cutoff": 3500.0, "decay": 3.0},
	"impact_medium": {"label": "MEDIUM COLLISION", "duration": 0.24, "frequency": 170.0, "end_frequency": 35.0, "square": 0.3, "sine": 0.4, "noise": 0.7, "cutoff": 2200.0},
	"impact_heavy": {"label": "HEAVY CRASH", "duration": 0.48, "frequency": 120.0, "end_frequency": 23.0, "saw": 0.35, "sine": 0.5, "noise": 0.85, "cutoff": 1600.0},
	"scrape": {"label": "SCRAPING CONTACT", "duration": 0.16, "frequency": 310.0, "end_frequency": 160.0, "saw": 0.3, "noise": 0.6, "cutoff": 2600.0, "sputter": 0.8},
	"destruction": {"label": "SHIP DESTRUCTION", "duration": 0.72, "frequency": 90.0, "end_frequency": 18.0, "sine": 0.5, "square": 0.2, "noise": 1.0, "cutoff": 1300.0, "decay": 2.5},
	"star": {"label": "STAR PICKUP", "duration": 0.24, "frequency": 660.0, "triangle": 0.65, "square": 0.15, "notes": [1.0, 1.25, 1.5], "pluck": 2.0, "bend": 0.05},
	"level_start": {"label": "LEVEL START", "duration": 0.42, "frequency": 220.0, "triangle": 0.65, "square": 0.2, "notes": [1.0, 1.5, 2.0], "pluck": 2.0},
	"complete": {"label": "LEVEL COMPLETE", "duration": 0.85, "frequency": 440.0, "triangle": 0.6, "square": 0.2, "notes": [1.0, 1.25, 1.5, 2.0], "pluck": 2.0},
	"failed": {"label": "FAILED ATTEMPT", "duration": 0.4, "frequency": 220.0, "triangle": 0.65, "notes": [1.0, 0.75, 0.5], "pluck": 2.0},
	"low_fuel": {"label": "LOW FUEL WARNING", "duration": 0.3, "frequency": 520.0, "square": 0.35, "sine": 0.3, "notes": [1.0, 0.0, 1.0], "pluck": 3.0},
	"fuel": {"label": "FUEL PICKUP", "duration": 0.3, "frequency": 330.0, "triangle": 0.7, "notes": [1.0, 1.5, 2.0], "pluck": 3.0},
	"ui_nav": {"label": "UI NAVIGATION", "duration": 0.035, "frequency": 440.0, "end_frequency": 550.0, "square": 0.3, "triangle": 0.3},
	"ui_select": {"label": "UI SELECTION", "duration": 0.085, "frequency": 660.0, "triangle": 0.6, "notes": [1.0, 1.5]},
	"pause": {"label": "PAUSE", "duration": 0.14, "frequency": 440.0, "triangle": 0.6, "end_frequency": 220.0},
	"resume": {"label": "RESUME", "duration": 0.14, "frequency": 220.0, "triangle": 0.6, "end_frequency": 440.0},
	"power_on": {"label": "CRT POWER-ON", "duration": 0.48, "frequency": 80.0, "end_frequency": 1200.0, "sine": 0.45, "noise": 0.3, "cutoff": 3000.0},
	"power_off": {"label": "CRT POWER-OFF", "duration": 0.32, "frequency": 1100.0, "end_frequency": 40.0, "sine": 0.5, "noise": 0.2, "cutoff": 1600.0},
	"glitch": {"label": "ELECTRICAL GLITCH", "duration": 0.075, "frequency": 120.0, "square": 0.25, "noise": 0.7, "cutoff": 4500.0, "sputter": 0.9},
	"record": {"label": "NEW HIGH SCORE", "duration": 1.0, "frequency": 587.33, "triangle": 0.55, "square": 0.2, "notes": [1.0, 1.25, 1.5, 2.0, 1.5, 2.0], "pluck": 2.0},
	"ignition": {"label": "ENGINE IGNITION", "duration": 0.09, "frequency": 100.0, "end_frequency": 65.0, "sine": 0.4, "noise": 0.6, "cutoff": 700.0},
	"cargo": {"label": "CARGO ATTACHED", "duration": 0.19, "frequency": 220.0, "triangle": 0.6, "notes": [1.0, 1.5]},
	"delivery": {"label": "CARGO DELIVERED", "duration": 0.4, "frequency": 440.0, "triangle": 0.6, "notes": [1.0, 1.25, 1.5], "pluck": 2.0},
	"checkpoint": {"label": "CHECKPOINT", "duration": 0.25, "frequency": 550.0, "triangle": 0.6, "notes": [1.0, 1.5]},
	"near": {"label": "CLOSE PASS", "duration": 0.1, "frequency": 360.0, "end_frequency": 180.0, "triangle": 0.2, "noise": 0.3, "cutoff": 1800.0},
	"music_loop": {"label": "CABINET MUSIC", "duration": 8.0, "frequency": 130.8128, "triangle": 0.4, "sine": 0.2, "notes": [1.0, 1.1892, 1.4983, 1.7818, 1.0, 1.4983, 1.1892, 0.8909], "pluck": 5.0, "loop": true}
}

static func defaults() -> Dictionary:
	var values: Dictionary = {}
	for key: String in PARAMETERS:
		values[key] = PARAMETERS[key][1]
	for effect: String in PATCHES:
		for field: String in ["enabled", "volume", "pitch", "length"]:
			values["sound_%s_%s" % [effect, field]] = true if field == "enabled" else 1.0
	return values

static func effect_specs(effect: String) -> Dictionary:
	return {
		"sound_%s_enabled" % effect: ["ENABLED", true, 0, 1, 1],
		"sound_%s_volume" % effect: ["VOLUME", 1.0, 0.0, 1.0, 0.1],
		"sound_%s_pitch" % effect: ["PITCH", 1.0, 0.5, 1.5, 0.1],
		"sound_%s_length" % effect: ["LOOP LENGTH" if PATCHES[effect].get("loop", false) else "DURATION", 1.0, 0.5, 1.5, 0.1]
	}

static func specs(key: String) -> Array:
	if PARAMETERS.has(key):
		return PARAMETERS[key]
	for effect: String in PATCHES:
		var fields := effect_specs(effect)
		if fields.has(key):
			return fields[key]
	return []

static func valid(key: String, value: Variant) -> bool:
	var spec := specs(key)
	if spec.is_empty():
		return false
	if spec[1] is bool:
		return value is bool
	if not (value is float or value is int) or not is_finite(float(value)):
		return false
	if float(value) < float(spec[2]) or float(value) > float(spec[3]):
		return false
	return key not in ["audio_quality", "audio_preset"] or float(value) == floorf(float(value))

static func cycle(key: String, value: Variant) -> Variant:
	var spec := specs(key)
	if spec[1] is bool:
		return not value
	var next := snappedf(float(value) + float(spec[4]), 0.001)
	return float(spec[2]) if next > float(spec[3]) + 0.0001 else next

static func use_preset(values: Dictionary, preset: int) -> void:
	values.audio_preset = float(preset)
	var character: Array = [
		[0.0, 0.0, 0.1, 0.0, 0.0, 0.0],
		[0.25, 0.2, 0.5, 0.015, 0.02, 0.025],
		[0.65, 0.65, 0.85, 0.06, 0.045, 0.12]][preset]
	values.retro_distortion = character[0]
	values.bitcrusher = character[1]
	values.speaker_filter = character[2]
	values.speaker_hiss = character[3]
	values.speaker_hum = character[4]
	values.speaker_crackle = character[5]
