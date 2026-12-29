extends Node3D
## Громкость голоса на выходе игры: тихий, обычный и громкий микрофон по всем трём путям.
##   godot --headless --audio-driver Dummy --path . res://tests/voice_level.tscn

const HEAD := Vector3(0, 0, -1)
var _ph := 0.0
var failed := 0


## Похоже на речь: гармоники голоса и слоги четыре раза в секунду.
func frame(rms: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in Voice.FRAME:
		_ph += 1.0 / Voice.RATE
		var v := 0.0
		for h in range(1, 16):
			v += sin(TAU * 140.0 * h * _ph + h * h) / (1.0 + absf(h - 4.0) * 0.5)
		out.append(v * (0.55 + 0.45 * sin(TAU * 4.0 * _ph)) * rms * 0.71)
	return out


func db(x: float) -> float:
	return linear_to_db(maxf(x, 0.00001))


func measure(path: String, rms: float, dist: float) -> float:
	Voice.reset()
	await get_tree().create_timer(0.1).timeout
	var cap: AudioEffectCapture = AudioServer.get_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var t0 := Time.get_ticks_msec()
	var sent := 0
	var sum := 0.0
	var n := 0
	var peak := 0.0
	while Time.get_ticks_msec() - t0 < 2600:
		while sent * 40 < Time.get_ticks_msec() - t0:
			Voice._on_packet(7, Voice.encode(frame(rms), false))
			sent += 1
		Voice.route(7, path == "flat", path == "direct", HEAD * dist, path == "radio", HEAD * dist)
		var got := cap.get_buffer(cap.get_frames_available())
		if Time.get_ticks_msec() - t0 > 1400:
			for f in got:
				sum += maxf(f.x * f.x, f.y * f.y)
				peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
				n += 1
		await get_tree().process_frame
	var level := db(sqrt(sum / maxi(n, 1)))
	print("%-7s %4.0f м  микрофон %5.1f дБ -> слышно %5.1f дБ, пик %.2f" % [path, dist, db(rms), level, peak])
	return level


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed += 1


func _ready() -> void:
	Settings.test_mode = true
	Settings.voice_volume = 1.0
	Settings.master_volume = 0.9
	Settings.apply()
	Sfx.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.add_bus_effect(0, AudioEffectCapture.new())
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	for path: String in ["flat", "direct", "radio"]:
		var quiet := await measure(path, 0.012, 1.0)
		var normal := await measure(path, 0.04, 1.0)
		var loud := await measure(path, 0.25, 1.0)
		check(quiet > -24.0 and normal > -21.0, "%s: тихий и обычный микрофон хорошо слышно" % path)
		check(loud - quiet < 9.0, "%s: громкость людей с разными микрофонами близка" % path)
	var far := await measure("direct", 0.04, 10.0)
	var edge := await measure("direct", 0.04, 21.0)
	var out := await measure("direct", 0.04, 23.0)
	check(far > -32.0 and edge < far - 10.0 and out < -60.0, "с расстоянием голос тише, дальше 22 м его нет")
	print("ИТОГ: %d FAIL" % failed)
	get_tree().quit(failed)
