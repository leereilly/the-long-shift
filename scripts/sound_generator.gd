class_name ArcadeSoundGenerator
extends RefCounted

static func _blep(phase: float, width: float) -> float:
	if phase < width:
		var x := phase / width
		return x + x - x * x - 1.0
	if phase > 1.0 - width:
		var x := (phase - 1.0) / width
		return x * x + x + x + 1.0
	return 0.0

static func _wave(phase: float, frequency: float, rate: int, patch: Dictionary) -> float:
	var width := frequency / rate
	var sine := sin(TAU * phase)
	var value := sine * float(patch.get("sine", 0.0))
	if patch.get("square", 0.0) > 0.0:
		var square := (1.0 if phase < 0.5 else -1.0) + _blep(phase, width) - _blep(fposmod(phase + 0.5, 1.0), width)
		value += square * float(patch.square)
	if patch.get("saw", 0.0) > 0.0:
		value += (2.0 * phase - 1.0 - _blep(phase, width)) * float(patch.saw)
	if patch.get("triangle", 0.0) > 0.0:
		var triangle := sine
		for harmonic in [3, 5, 7]:
			if harmonic * frequency < rate * 0.45:
				var sign_value := -1.0 if harmonic % 4 == 3 else 1.0
				triangle += sign_value * sin(TAU * phase * harmonic) / (harmonic * harmonic)
		value += triangle * 0.81 * float(patch.triangle)
	return value

static func generate(patch: Dictionary, rate: int, seed_value: int) -> AudioStreamWAV:
	var duration := float(patch.get("duration", 0.2))
	var count := maxi(32, roundi(duration * rate))
	var raw := PackedFloat32Array()
	raw.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := rng.randf()
	var filtered := 0.0
	var phase_offset := rng.randf() * TAU
	var coefficient := 1.0 - exp(-TAU * minf(float(patch.get("cutoff", 3000.0)), rate * 0.4) / rate)
	var notes: Array = patch.get("notes", [1.0])
	var base := float(patch.get("frequency", 100.0))
	var ending := float(patch.get("end_frequency", base))
	var loop: bool = patch.get("loop", false)
	for i in range(count):
		var t := float(i) / rate
		var fraction := float(i) / (count - 1)
		var note_position := fraction * notes.size()
		var ratio := float(notes[mini(notes.size() - 1, int(note_position))])
		var frequency := base * pow(ending / base, fraction) * maxf(ratio, 0.001)
		frequency *= 1.0 + float(patch.get("modulation", 0.0)) * sin(TAU * 7.0 * t + phase_offset)
		frequency *= 1.0 + float(patch.get("bend", 0.0)) * exp(-fposmod(note_position, 1.0) * 20.0)
		frequency = clampf(frequency, 10.0, rate * 0.2)
		phase = fposmod(phase + frequency / rate, 1.0)
		filtered += coefficient * (rng.randf_range(-1.0, 1.0) - filtered)
		var sample := _wave(phase, frequency, rate, patch) + filtered * float(patch.get("noise", 0.0))
		var sputter := 1.0 - float(patch.get("sputter", 0.0)) * (
			0.5 + 0.5 * sin(t * TAU * 13.0 + phase_offset) * sin(t * TAU * 31.0))
		var envelope := sputter * exp(-fposmod(note_position, 1.0) * float(patch.get("pluck", 0.0)))
		if notes.size() > 1:
			var note_duration := duration / notes.size()
			var note_time := fposmod(note_position, 1.0) * note_duration
			envelope *= minf(1.0, note_time / 0.002) * minf(1.0, (note_duration - note_time) / 0.003)
		if ratio == 0.0:
			envelope = 0.0
		if not loop:
			envelope *= minf(1.0, t / 0.004) * minf(1.0, (duration - t - 1.0 / rate) / 0.012)
			envelope *= pow(1.0 - fraction, float(patch.get("decay", 1.5)))
		raw[i] = tanh(sample * 1.15) * 0.32 * maxf(0.0, envelope)
	var overlap := mini(roundi(rate * 0.025), count / 4) if loop else 0
	var samples := count - overlap
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	for i in range(samples):
		var sample := raw[i]
		if i < overlap:
			var blend := 0.5 - 0.5 * cos(PI * float(i) / overlap)
			sample = lerpf(raw[samples + i], sample, blend)
		var pcm := clampi(roundi(sample * 32767.0), -32767, 32767)
		bytes.encode_s16(i * 2, pcm)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples
	return stream
