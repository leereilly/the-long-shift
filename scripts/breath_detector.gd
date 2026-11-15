class_name BreathDetector
extends RefCounted

var config: BreathConfig
var ready := false
var strength := 0.0
var elapsed := 0.0
var ambient_sum := 0.0
var ambient_samples := 0
var baseline := 0.0
var sustained := 0.0

func _init(settings: BreathConfig = null) -> void:
	config = settings if settings != null else BreathConfig.new()

func feed(features: Dictionary, dt: float) -> void:
	var rms := maxf(0.0, float(features.rms))
	if not ready:
		elapsed += dt
		ambient_sum += rms
		ambient_samples += 1
		if elapsed >= config.calibration_seconds:
			baseline = ambient_sum / ambient_samples
			ready = true
		return
	var threshold := maxf(config.noise_floor, baseline * config.ambient_multiplier + config.noise_margin)
	var wind := rms > threshold and float(features.tonality) < config.tonality_limit \
		and float(features.low_ratio) >= config.low_frequency_ratio
	sustained = sustained + dt if wind else maxf(0, sustained - dt * 3)
	var target := 0.0
	if wind and sustained >= config.sustain_seconds:
		target = clampf((rms - threshold) * config.sensitivity / maxf(0.03, threshold), 0, 1)
	strength = lerpf(strength, target, 1.0 - exp(-dt / config.smoothing_seconds))
	if not wind and rms <= threshold:
		baseline = lerpf(baseline, rms, 1.0 - exp(-dt * 0.08))

static func features(samples: PackedFloat32Array, sample_rate: float) -> Dictionary:
	var stride := maxi(1, ceili(sample_rate / 12000))
	var data := PackedFloat32Array()
	var mean := 0.0
	for index in range(0, samples.size(), stride):
		data.append(samples[index])
		mean += samples[index]
	if data.size() < 128:
		return {"rms": 0.0, "tonality": 1.0, "low_ratio": 0.0}
	mean /= data.size()
	var energy := 0.0
	var low_energy := 0.0
	var low := 0.0
	var rate := sample_rate / stride
	var alpha := 1.0 - exp(-TAU * 600 / rate)
	for index in range(data.size()):
		data[index] -= mean
		energy += data[index] * data[index]
		low += alpha * (data[index] - low)
		low_energy += low * low
	var tonal := 0.0
	for lag in range(maxi(1, floori(rate / 400)), mini(data.size() / 2, ceili(rate / 80)), 4):
		var correlation := 0.0
		var first := 0.0
		var second := 0.0
		for index in range(data.size() - lag):
			correlation += data[index] * data[index + lag]
			first += data[index] * data[index]
			second += data[index + lag] * data[index + lag]
		tonal = maxf(tonal, correlation / maxf(0.000000001, sqrt(first * second)))
	return {"rms": sqrt(energy / data.size()), "tonality": tonal,
		"low_ratio": low_energy / maxf(0.000000001, energy)}
