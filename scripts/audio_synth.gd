extends RefCounted
## A tiny, fully procedural soundtrack and sound-effect kit.
## No downloaded audio files: every chime, bonk, and bar of music is built here
## from sine waves. Change a note in MELODY to make the island sound different.

const SAMPLE_RATE := 22050
const STEP := 0.31
const MELODY := [
	293.66, 369.99, 440.00, 493.88, 440.00, 369.99, 329.63, 0.0,
	293.66, 329.63, 369.99, 440.00, 493.88, 587.33, 440.00, 369.99,
	329.63, 369.99, 440.00, 493.88, 587.33, 493.88, 440.00, 369.99,
	329.63, 293.66, 329.63, 369.99, 440.00, 369.99, 329.63, 0.0,
]
const BASS := [146.83, 110.00, 123.47, 110.00]


static func build_all() -> Dictionary:
	return {
		"music": build_music(),
		"sfx": build_sfx(),
	}


static func build_music() -> AudioStreamWAV:
	var total_steps := MELODY.size()
	var total_samples := int(round(total_steps * STEP * SAMPLE_RATE))
	var mix := PackedFloat32Array()
	mix.resize(total_samples)
	mix.fill(0.0)

	# Bell-like plucked melody.
	for step in total_steps:
		var freq: float = MELODY[step]
		if freq <= 0.0:
			continue
		var start := int(round(float(step) * STEP * SAMPLE_RATE))
		var length := int(round(0.84 * SAMPLE_RATE))
		var phase := 0.0
		for j in length:
			var idx := start + j
			if idx >= total_samples:
				break
			var t := float(j) / float(SAMPLE_RATE)
			var attack := minf(1.0, t / 0.012)
			var envelope := attack * exp(-t * 3.6)
			phase += TAU * freq / float(SAMPLE_RATE)
			var value := sin(phase) * 0.72 + sin(phase * 2.0) * 0.2 + sin(phase * 3.0) * 0.08
			mix[idx] += value * envelope * 0.17

	# Warm, simple bass pulse every eight steps.
	for beat in BASS.size():
		var freq: float = BASS[beat]
		var start := int(round(float(beat * 8) * STEP * SAMPLE_RATE))
		var length := int(round(2.0 * SAMPLE_RATE))
		var phase := 0.0
		for j in length:
			var idx := start + j
			if idx >= total_samples:
				break
			var t := float(j) / float(SAMPLE_RATE)
			var envelope := minf(1.0, t / 0.035) * exp(-t * 1.65)
			phase += TAU * freq / float(SAMPLE_RATE)
			var value := sin(phase) * 0.85 + sin(phase * 2.0) * 0.15
			mix[idx] += value * envelope * 0.115

	# A very quiet shimmering pad on the tonic and fifth.
	for pad_freq in [146.83, 220.0, 293.66]:
		var phase := 0.0
		for j in total_samples:
			var t := float(j) / float(SAMPLE_RATE)
			var fade := minf(1.0, minf(t / 1.2, float(total_samples - j) / float(SAMPLE_RATE) / 1.2))
			phase += TAU * pad_freq / float(SAMPLE_RATE)
			var value := sin(phase) + 0.22 * sin(phase * 0.5 + 0.8)
			mix[j] += value * 0.022 * fade * (0.82 + sin(t * 0.55) * 0.18)

	return _to_wav(mix, true)


static func build_sfx() -> Dictionary:
	var sfx := {}
	sfx["jump"] = _to_wav(_sweep(0.18, 390.0, 760.0, 0.34, "sine", 0.0, 1, 0.01, 1.7))
	sfx["dash"] = _to_wav(_mix_arrays([
		_sweep(0.21, 600.0, 135.0, 0.32, "triangle", 0.0, 2, 0.008, 1.4),
		_sweep(0.17, 200.0, 120.0, 0.17, "sine", 0.8, 3, 0.005, 1.9),
	]))
	sfx["bonk"] = _to_wav(_mix_arrays([
		_sweep(0.16, 230.0, 105.0, 0.5, "triangle", 0.0, 4, 0.004, 1.5),
		_sweep(0.09, 120.0, 70.0, 0.28, "sine", 0.42, 5, 0.002, 2.4),
	]))
	sfx["land"] = _to_wav(_sweep(0.095, 155.0, 70.0, 0.28, "sine", 0.12, 6, 0.004, 2.2))
	sfx["hurt"] = _to_wav(_mix_arrays([
		_sweep(0.36, 340.0, 105.0, 0.42, "triangle", 0.0, 7, 0.004, 1.1),
		_sweep(0.2, 180.0, 70.0, 0.2, "sine", 0.32, 8, 0.003, 1.8),
	]))
	sfx["pickup"] = _to_wav(_sequence([880.0, 1318.51], 0.065, 0.17, 0.25, "sine", 2.8))
	sfx["dewbloom"] = _to_wav(_mix_arrays([
		_sequence([659.25, 880.0, 1108.73], 0.075, 0.28, 0.24, "sine", 3.2),
		_sweep(0.36, 60.0, 90.0, 0.01, "sine", 0.0, 9, 0.02, 0.5),
	]))
	sfx["quest"] = _to_wav(_sequence([587.33, 739.99, 880.0, 1174.66, 1318.51], 0.095, 0.42, 0.22, "triangle", 3.2))
	sfx["level_up"] = _to_wav(_mix_arrays([
		_sequence([523.25, 659.25, 783.99, 1046.5, 1318.51, 1567.98], 0.085, 0.45, 0.24, "triangle", 3.0),
		_sweep(0.75, 70.0, 125.0, 0.04, "sine", 0.15, 10, 0.1, 0.8),
	]))
	sfx["victory"] = _to_wav(_mix_arrays([
		_sequence([587.33, 739.99, 880.0, 1174.66, 1318.51, 1567.98, 1760.0], 0.105, 0.8, 0.24, "triangle", 2.6),
		_sequence([293.66, 369.99, 440.0, 587.33, 659.25, 783.99, 880.0], 0.105, 0.8, 0.09, "sine", 2.8, 0.05),
	]))
	sfx["deny"] = _to_wav(_mix_arrays([
		_sweep(0.12, 185.0, 175.0, 0.24, "triangle", 0.0, 11, 0.006, 1.4),
		_sweep(0.12, 155.0, 145.0, 0.22, "triangle", 0.0, 12, 0.006, 1.4, 0.095),
	]))
	sfx["pulse"] = _to_wav(_mix_arrays([
		_sweep(0.5, 105.0, 740.0, 0.38, "sine", 0.0, 13, 0.012, 1.0),
		_sweep(0.42, 96.0, 260.0, 0.42, "triangle", 0.0, 14, 0.01, 1.0),
		_sweep(0.55, 100.0, 100.0, 0.18, "sine", 0.42, 15, 0.03, 1.5),
	]))
	sfx["telegraph"] = _to_wav(_sweep(0.5, 190.0, 360.0, 0.22, "triangle", 0.06, 16, 0.04, 0.8))
	sfx["slam"] = _to_wav(_mix_arrays([
		_sweep(0.5, 92.0, 32.0, 0.58, "triangle", 0.0, 17, 0.004, 1.4),
		_sweep(0.44, 90.0, 60.0, 0.26, "sine", 0.8, 18, 0.004, 1.8),
	]))
	sfx["boss_roar"] = _to_wav(_mix_arrays([
		_sweep(0.95, 145.0, 62.0, 0.38, "triangle", 0.1, 19, 0.02, 1.15, 0.0, 8.0),
		_sweep(0.93, 73.0, 36.0, 0.28, "sine", 0.09, 20, 0.03, 1.2, 0.0, 4.0),
	]))
	sfx["talk"] = _to_wav(_sequence([540.0, 615.0], 0.045, 0.095, 0.17, "sine", 2.7))
	sfx["ui_click"] = _to_wav(_sequence([760.0, 1010.0], 0.035, 0.11, 0.18, "sine", 3.0))
	sfx["ui_hover"] = _to_wav(_sweep(0.055, 830.0, 910.0, 0.09, "sine", 0.0, 21, 0.004, 2.4))
	sfx["save"] = _to_wav(_sequence([784.0, 987.77, 1174.66], 0.06, 0.26, 0.19, "sine", 3.0))
	sfx["gate"] = _to_wav(_mix_arrays([
		_sweep(0.75, 95.0, 360.0, 0.28, "sine", 0.05, 22, 0.05, 0.7, 0.0, 5.0),
		_sequence([392.0, 493.88, 587.33, 783.99, 987.77], 0.11, 0.65, 0.17, "triangle", 2.8),
	]))
	return sfx


static func _sweep(duration: float, f0: float, f1: float, volume: float, wave: String = "sine", noise: float = 0.0, seed_value: int = 1, attack: float = 0.01, decay_power: float = 1.5, start_delay: float = 0.0, vibrato_hz: float = 0.0) -> PackedFloat32Array:
	var length := int(round(duration * SAMPLE_RATE))
	var delay_samples := int(round(start_delay * SAMPLE_RATE))
	var result := PackedFloat32Array()
	result.resize(length + delay_samples)
	result.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 9187 + 13
	var phase := 0.0
	var attack_samples := maxf(1.0, attack * SAMPLE_RATE)
	for i in length:
		var t := float(i) / float(maxi(length - 1, 1))
		var freq := lerpf(f0, f1, t)
		if vibrato_hz > 0.0:
			freq += sin(float(i) / SAMPLE_RATE * TAU * vibrato_hz) * freq * 0.035
		phase += TAU * freq / float(SAMPLE_RATE)
		var val := 0.0
		match wave:
			"triangle":
				val = (2.0 / PI) * asin(sin(phase))
			"square":
				val = clampf(sin(phase) * 5.0, -1.0, 1.0)
			"saw":
				val = 2.0 * fposmod(phase / TAU, 1.0) - 1.0
			_:
				val = sin(phase)
		if noise > 0.0:
			val = val * (1.0 - noise) + rng.randf_range(-1.0, 1.0) * noise
		var env := minf(1.0, float(i) / attack_samples) * pow(1.0 - t, decay_power)
		result[delay_samples + i] = val * env * volume
	return result


static func _sequence(freqs: Array, spacing: float, note_length: float, volume: float, wave: String = "sine", decay_power: float = 2.5, start_delay: float = 0.0) -> PackedFloat32Array:
	var total := int(round((start_delay + spacing * float(maxi(freqs.size() - 1, 0)) + note_length) * SAMPLE_RATE))
	var mix := PackedFloat32Array()
	mix.resize(total)
	mix.fill(0.0)
	for n in freqs.size():
		var f: float = freqs[n]
		var note := _sweep(note_length, f, f, volume, wave, 0.0, 40 + int(f), 0.007, decay_power)
		var offset := int(round((start_delay + spacing * float(n)) * SAMPLE_RATE))
		for j in note.size():
			if offset + j < total:
				mix[offset + j] += note[j]
	return mix


static func _mix_arrays(parts: Array) -> PackedFloat32Array:
	var total := 0
	for part in parts:
		total = maxi(total, (part as PackedFloat32Array).size())
	var result := PackedFloat32Array()
	result.resize(total)
	result.fill(0.0)
	for part in parts:
		var samples: PackedFloat32Array = part
		for i in samples.size():
			result[i] += samples[i]
	return result


static func _to_wav(samples: PackedFloat32Array, looped: bool = false) -> AudioStreamWAV:
	var peak := 0.0001
	for value in samples:
		peak = maxf(peak, absf(value))
	var gain := 0.88 / peak if peak > 0.88 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var sample := clampf(samples[i] * gain, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(round(sample * 32767.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream
