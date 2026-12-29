extends SceneTree
## Проверка звуков: длина, громкость, постоянная составляющая, шов у петель; картинка со спектрами.
##   godot --headless --path . -s tests/sound_sheet.gd -- out=C:/a.png
func _init() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	var files := Array(DirAccess.get_files_at("res://assets/sounds")).filter(func(f: String) -> bool: return f.ends_with(".wav"))
	var cols := 8
	var cw := 150
	var ch := 78
	var sheet := Image.create(cols * cw, ceili(files.size() / float(cols)) * ch, false, Image.FORMAT_RGB8)
	var bad := 0
	for n in files.size():
		var f: String = files[n]
		var w := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://assets/sounds/" + f))
		var d := w.data
		var len := d.size() / 2
		var peak := 0.0
		var sum := 0.0
		var dc := 0.0
		var pcm := PackedFloat32Array()
		pcm.resize(len)
		for i in len:
			var v := d.decode_s16(i * 2) / 32768.0
			pcm[i] = v
			peak = maxf(peak, absf(v))
			sum += v * v
			dc += v
		var rms := sqrt(sum / len)
		dc /= len
		var step := 0.0
		for i in range(1, len, 7): step = maxf(step, absf(pcm[i] - pcm[i - 1]))
		var seam := absf(pcm[0] - pcm[len - 1])
		var head := absf(pcm[0])
		var tail := absf(pcm[len - 1])
		var ok := peak > 0.2 and peak < 1.0 and rms > 0.008 and absf(dc) < 0.02
		if f.contains("_loop"): ok = ok and seam <= maxf(step * 1.5, 0.05)
		else: ok = ok and head < 0.3 and tail < 0.05
		if not ok:
			bad += 1
			print("ПРОВЕРИТЬ %s: %.2f с, пик %.2f, среднее %.3f, смещение %.3f, шов %.3f, начало %.2f, конец %.3f" % [f, len / float(w.mix_rate), peak, rms, dc, seam, head, tail])
		# Спектр: 40 полос от 40 Гц до 12 кГц.
		for x in cw - 6:
			var at := int(float(x) / (cw - 6) * maxi(len - 1024, 1))
			for y in 40:
				var fr := 40.0 * pow(300.0, y / 39.0)
				var c := 0.0
				var s := 0.0
				var win := clampi(int(w.mix_rate / fr * 4.0), 64, 1024)
				var stp := maxi(1, win / 90)
				for k in range(0, win, stp):
					if at + k >= len: break
					var ph := TAU * fr * k / w.mix_rate
					c += pcm[at + k] * cos(ph)
					s += pcm[at + k] * sin(ph)
				var e := clampf((20.0 * log(sqrt(c * c + s * s) * stp / win * 2.0 + 0.00001) / log(10.0) + 62.0) / 55.0, 0.0, 1.0)
				var px := Vector2i((n % cols) * cw + x, (n / cols) * ch + 62 - y)
				sheet.set_pixelv(px, Color(e, e * e * 0.8, (1.0 - e) * e * 1.6))
			var a := 0.0
			for k in range(0, 256, 8):
				if at + k < len: a = maxf(a, absf(pcm[at + k]))
			for y in int(a * 10): sheet.set_pixel((n % cols) * cw + x, (n / cols) * ch + 74 - y, Color(0.5, 0.7, 0.5))
	if out != "": sheet.save_png(out)
	print("Звуков: %d, подозрительных: %d" % [files.size(), bad])
	quit()
