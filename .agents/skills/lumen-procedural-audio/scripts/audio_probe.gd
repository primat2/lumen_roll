extends SceneTree
## Headless probe for the procedural audio kit.
## Run through godot_run_headless with this project-relative script.


func _init() -> void:
	var audio_script = load("res://scripts/audio_synth.gd")
	if audio_script == null:
		print("AUDIO_PROBE FAILED: could not load res://scripts/audio_synth.gd")
		quit(1)
		return
	var started := Time.get_ticks_msec()
	var built: Dictionary = audio_script.build_all()
	var elapsed := Time.get_ticks_msec() - started
	var music: AudioStreamWAV = built.get("music")
	var sfx: Dictionary = built.get("sfx", {})
	print("AUDIO_PROBE music_samples=%d music_seconds=%.3f music_peak=%.3f music_loop_mode=%d" % [
		music.data.size() / 2,
		float(music.data.size() / 2) / float(music.mix_rate),
		_peak(music),
		music.loop_mode,
	])
	print("AUDIO_PROBE sfx_count=%d build_ms=%d" % [sfx.size(), elapsed])
	var missing: Array[String] = []
	for expected in [
		"jump", "dash", "bonk", "land", "hurt", "pickup", "dewbloom", "quest",
		"level_up", "victory", "deny", "pulse", "telegraph", "slam",
		"boss_roar", "talk", "ui_click", "ui_hover", "save", "gate",
	]:
		if not sfx.has(expected):
			missing.append(expected)
	for key in sfx:
		var stream: AudioStreamWAV = sfx[key]
		print("  %-10s samples=%5d seconds=%.3f peak=%.3f" % [
			str(key), stream.data.size() / 2,
			float(stream.data.size() / 2) / float(stream.mix_rate),
			_peak(stream),
		])
	if missing.is_empty():
		print("AUDIO_PROBE missing_keys=NONE")
	else:
		print("AUDIO_PROBE missing_keys=" + ", ".join(missing))
	quit(0 if missing.is_empty() and music != null else 1)


func _peak(stream: AudioStreamWAV) -> float:
	var data := stream.data
	var peak := 0
	for i in range(0, data.size() - 1, 2):
		peak = maxi(peak, absi(data.decode_s16(i)))
	return float(peak) / 32767.0
