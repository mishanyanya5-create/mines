extends SceneTree
## Синтезирует все звуки игры в assets/sounds:
##   godot --headless --path . -s tools/make_sounds.gd            — все
##   godot --headless --path . -s tools/make_sounds.gd -- shot    — только с таким началом имени

const DIR := "res://assets/sounds/"
const S := preload("res://tools/lib/synth.gd")

## Имя функции и сколько вариантов сделать.
const LIST := {
	"step_gravel": 5, "step_wood": 4, "step_leaves": 5, "step_water": 4, "claw_step": 4, "bush_step": 4, "jump": 2,
	"rustle": 3, "drip": 4, "stones": 3, "creak": 3, "branch": 2, "owl": 1,
	"cart_roll_loop": 1, "cart_bump": 2, "rail_clack": 3, "lever": 2, "button": 1, "switch": 1, "click": 1, "key": 3, "ui": 1,
	"equip": 2, "pickup": 2, "flash": 1, "shot": 2, "gun_open": 1, "gun_close": 1, "gun_empty": 1, "trap_set": 1, "trap_snap": 1,
	"hum_loop": 1, "spark": 3, "repair": 1, "power_down": 1, "power_up": 1, "error": 1, "cash": 1, "order": 1,
	"heartbeat": 1, "breath": 2, "hit": 2, "pain": 3, "death": 2, "night_start": 1, "day_start": 1, "results": 1,
	"stalker_breath_loop": 1, "stalker_scream": 2, "stalker_attack": 2, "stalker_scared": 2, "stalker_pain": 1, "stalker_call": 3,
	"lurker_breath_loop": 1, "lurker_scream": 2, "lurker_attack": 2, "lurker_scared": 1, "lurker_pain": 1, "lurker_call": 2,
	"wind_loop": 1, "day_loop": 1, "mine_loop": 1,
	"scare": 1, "scratch": 3, "squeak": 3, "vanish": 2, "turn": 1, "static": 1,
	"rain_loop": 1, "thunder": 3, "thunder_close": 1, "tree_fall": 1, "tree_crack": 1, "antenna_snap": 1, "blast": 2,
	"wire_step": 3, "wire_done": 2, "wire_cut": 1, "weld_loop": 1, "check_warn": 1, "check_ok": 1,
	"saw_loop": 1, "saw_jam": 2, "saw_tug": 2,
}

var _jobs: Array = []


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(DIR)
	for n: String in LIST:
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return n.begins_with(o)):
			continue
		for i in int(LIST[n]):
			_jobs.append([n, i, LIST[n]])
	# Долгие звуки — первыми, чтобы потоки освобождались равномерно.
	_jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0].ends_with("_loop") and not b[0].ends_with("_loop"))
	var t := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(_work, _jobs.size(), 12, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	print("Звуков: %d за %.1f с" % [_jobs.size(), (Time.get_ticks_msec() - t) / 1000.0])
	quit()


func _work(i: int) -> void:
	var j: Array = _jobs[i]
	var a: PackedFloat32Array = call("s_" + str(j[0]), 1000 + hash(j[0]) % 90000 + int(j[1]) * 77)
	var file: String = j[0] if int(j[2]) == 1 else "%s_%d" % [j[0], int(j[1]) + 1]
	S.save(a, DIR + file + ".wav")


func rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


## Россыпь коротких шорохов: гравий, листья, камешки.
func grains(s: int, sec: float, count: int, f0: float, f1: float, len0: float, len1: float, front := 1.6) -> PackedFloat32Array:
	var r := rng(s)
	var out := S.silence(sec)
	for i in count:
		var l := r.randf_range(len0, len1)
		var g := S.bandpass(S.noise(l * 4.0, s + i * 13), r.randf_range(f0, f1), r.randf_range(f0, f1), 1.6)
		out = S.add(out, S.decay(g, 0.0008, l), r.randf_range(0.25, 1.0), pow(r.randf(), front) * (sec - l * 4.0))
	return out


func thump(sec: float, f0: float, f1: float, fall: float) -> PackedFloat32Array:
	return S.decay(S.tone(sec, f0, f1, 0.5), 0.002, fall)


# ---------------------------------------------------------------- шаги и мелочи

func s_step_gravel(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := grains(s, 0.24, 26, 900, 4200, 0.003, 0.012)
	a = S.add(a, thump(0.12, 115, 60, 0.028), 0.55)
	a = S.add(a, grains(s + 5, 0.16, 12, 1500, 5000, 0.002, 0.007), 0.5, r.randf_range(0.05, 0.09))
	return S.normalize(S.lowpass(a, 6200), 0.7)


func s_step_wood(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var f := r.randf_range(0.9, 1.12)
	var a := S.modal(0.35, [[92 * f, 1.0, 0.05], [171 * f, 0.7, 0.045], [287 * f, 0.4, 0.03], [523 * f, 0.18, 0.02], [910 * f, 0.08, 0.012]])
	a = S.add(a, S.decay(S.bandpass(S.noise(0.05, s), 1400, 700, 0.8), 0.0005, 0.008), 1.2)
	return S.normalize(S.lowpass(a, 3500), 0.7)


func s_step_leaves(s: int) -> PackedFloat32Array:
	var a := grains(s, 0.34, 34, 1800, 6500, 0.004, 0.018, 1.2)
	a = S.add(a, thump(0.1, 85, 50, 0.03), 0.35)
	return S.normalize(S.lowpass(a, 7000), 0.55)


func s_step_water(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.decay(S.bandpass(S.noise(0.5, s), 2400, 500, 0.7), 0.012, 0.09)
	for i in 9:
		var f := r.randf_range(350, 1100)
		a = S.add(a, S.decay(S.tone(0.07, f, f * 1.7), 0.004, 0.016), r.randf_range(0.1, 0.3), r.randf_range(0.03, 0.36))
	return S.normalize(a, 0.65)


func s_claw_step(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := thump(0.16, 150, 62, 0.035)
	for i in 4:
		var at := r.randf_range(0.0, 0.035)
		a = S.add(a, S.modal(0.09, [[r.randf_range(1900, 3300), 0.4, 0.010], [r.randf_range(4200, 6100), 0.22, 0.006]]), 0.5, at)
		a = S.add(a, S.decay(S.bandpass(S.noise(0.10, s + i), 3800, 1900, 1.4), 0.004, 0.022), 0.6, at + 0.01)
	return S.normalize(a, 0.8)


func s_bush_step(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(s_step_leaves(s), S.add(thump(0.16, 95, 42, 0.045), grains(s + 3, 0.2, 5, 700, 2400, 0.004, 0.012), 0.8), 0.9), 0.75)


func s_jump(s: int) -> PackedFloat32Array:
	return S.normalize(S.decay(S.bandpass(S.noise(0.28, s), 500, 1500, 0.8), 0.05, 0.05), 0.4)


func s_rustle(s: int) -> PackedFloat32Array:
	var a := grains(s, 0.9, 90, 1600, 6500, 0.006, 0.030, 1.0)
	return S.normalize(S.shape(S.lowpass(a, 7500), [[0, 0.1], [0.12, 1], [0.35, 0.5], [0.5, 0.9], [0.9, 0]]), 0.6)


func s_drip(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var f := r.randf_range(900, 1700)
	var a := S.decay(S.tone(0.09, f, f * 1.55, 0.6), 0.001, 0.018)
	a = S.add(a, S.decay(S.tone(0.06, f * 1.9, f * 2.5), 0.001, 0.010), 0.35, 0.012)
	return S.normalize(S.hall(a, 1.5, 2.4, 1.6, 0.25), 0.5)


func s_stones(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(1.0)
	var at := 0.0
	for i in 7:
		var f := r.randf_range(500, 1700)
		a = S.add(a, S.modal(0.12, [[f, 0.7, 0.014], [f * 1.83, 0.4, 0.010], [f * 2.9, 0.2, 0.006]]), r.randf_range(0.3, 1.0) * pow(0.86, i), at)
		at += r.randf_range(0.04, 0.24)
	return S.normalize(S.hall(a, 1.1, 1.9, 1.3), 0.55)


func s_creak(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var base := r.randf_range(58, 96)
	var g := S.glottis(1.7, [[0, base], [0.6, base * r.randf_range(1.3, 1.9)], [1.1, base * 0.8], [1.7, base * 0.5]], 0.35, 0.4, s, 0.12)
	var a := S.throat(g, [[430, 520, 9, 1.0], [980, 830, 11, 0.7], [1900, 2200, 10, 0.4]])
	return S.normalize(S.hall(S.shape(a, [[0, 0], [0.3, 1], [0.9, 0.6], [1.2, 0.9], [1.7, 0]]), 0.9, 1.8, 1.2), 0.5)


func s_branch(s: int) -> PackedFloat32Array:
	var a := S.silence(0.1)
	for i in 4:
		a = S.add(a, S.decay(S.bandpass(S.noise(0.05, s + i), 2600, 900, 1.0), 0.0004, 0.006), 1.0 - i * 0.2, i * 0.021)
	return S.normalize(S.hall(a, 0.5, 0.9, 0.7), 0.6)


func s_owl(s: int) -> PackedFloat32Array:
	var a := S.silence(2.4)
	for p: Array in [[0.0, 0.28, 0.6], [0.55, 0.16, 0.5], [0.78, 0.7, 1.0]]:
		var l: float = p[1]
		var h := S.shape(S.tone(l + 0.1, 392, 352), [[0, 0], [0.06, 1], [l, 0.7], [l + 0.1, 0]])
		a = S.add(a, h, p[2], p[0])
		a = S.add(a, S.multiply(S.bandpass(S.noise(l + 0.1, s), 780, 700, 6.0), h), 0.8 * p[2], p[0])
	return S.normalize(S.hall(a, 1.4, 2.2, 1.2, 0.5), 0.4)


# ---------------------------------------------------------------- тележка и железо

func s_cart_roll_loop(s: int) -> PackedFloat32Array:
	var sec := 4.6
	var a := S.lowpass(S.noise(sec, s), 210)
	a = S.add(a, S.bandpass(S.noise(sec, s + 1), 420, 420, 2.2), 0.35)
	a = S.add(a, S.bandpass(S.noise(sec, s + 2), 1650, 1650, 9.0), 0.22)
	var r := rng(s)
	for i in 46:
		var f := r.randf_range(700, 2600)
		a = S.add(a, S.modal(0.06, [[f, 0.5, 0.008], [f * 1.7, 0.3, 0.006]]), r.randf_range(0.05, 0.22), r.randf_range(0, sec - 0.1))
	var wave := S.tone(sec, 3.1, 3.1)
	for i in a.size():
		a[i] *= 0.8 + 0.2 * wave[i]
	a.resize(int(sec * S.SR))
	return S.normalize(S.looped(a, 0.6), 0.75)


func metal(s: int, f: float, ring: float, sec: float) -> PackedFloat32Array:
	var r := rng(s)
	var modes := []
	for m: float in [1.0, 1.52, 2.31, 2.97, 4.18, 5.43, 6.9]:
		modes.append([f * m * r.randf_range(0.97, 1.03), r.randf_range(0.4, 1.0) / sqrt(m), ring / sqrt(m)])
	var a := S.modal(sec, modes)
	return S.add(a, S.decay(S.highpass(S.noise(0.03, s), 1500), 0.0003, 0.004), 1.4)


func s_cart_bump(s: int) -> PackedFloat32Array:
	var a := metal(s, 178, 0.16, 0.9)
	a = S.add(a, thump(0.3, 105, 44, 0.07), 2.2)
	for i in 3:
		a = S.add(a, metal(s + 9 + i, 640 + 130 * i, 0.05, 0.25), 0.25, 0.05 + 0.055 * i)
	return S.normalize(S.lowpass(a, 5200), 0.85)


func s_rail_clack(s: int) -> PackedFloat32Array:
	var a := S.add(metal(s, 330, 0.07, 0.5), thump(0.12, 120, 70, 0.03), 1.0)
	return S.normalize(S.lowpass(S.add(a, S.add(metal(s + 2, 352, 0.06, 0.4), thump(0.1, 130, 74, 0.03), 0.8), 0.8, 0.115), 3800), 0.6)


func s_lever(s: int) -> PackedFloat32Array:
	var a := S.shape(S.bandpass(S.noise(0.34, s), 900, 1700, 5.0), [[0, 0], [0.1, 0.5], [0.3, 0.8], [0.34, 0]])
	a = S.add(a, metal(s, 235, 0.22, 1.1), 0.9, 0.30)
	a = S.add(a, thump(0.25, 130, 50, 0.05), 1.6, 0.30)
	a = S.add(a, metal(s + 4, 880, 0.10, 0.5), 0.35, 0.37)
	return S.normalize(S.hall(S.lowpass(a, 6000), 0.4, 1.2, 0.8), 0.8)


func s_button(s: int) -> PackedFloat32Array:
	var a := S.modal(0.1, [[310, 0.9, 0.012], [1240, 0.5, 0.006], [2900, 0.3, 0.003]])
	return S.normalize(S.add(a, S.modal(0.08, [[420, 0.6, 0.009], [1720, 0.4, 0.004]]), 0.7, 0.085), 0.6)


func s_switch(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(S.modal(0.09, [[720, 0.8, 0.007], [2300, 0.6, 0.004], [4100, 0.4, 0.002]]), S.decay(S.highpass(S.noise(0.02, s), 2500), 0.0002, 0.002), 0.8, 0.004), 0.6)


func s_click(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(S.modal(0.05, [[1900, 0.8, 0.004], [4600, 0.5, 0.002]]), S.modal(0.05, [[1500, 0.7, 0.004], [3900, 0.4, 0.002]]), 0.7, 0.032), 0.45)


func s_key(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.9, 1.15)
	return S.normalize(S.add(S.modal(0.06, [[640 * f, 0.7, 0.007], [2100 * f, 0.5, 0.003]]), S.decay(S.highpass(S.noise(0.02, s), 3000), 0.0002, 0.003), 0.7), 0.45)


func s_ui(s: int) -> PackedFloat32Array:
	return S.normalize(S.modal(0.09, [[520, 0.8, 0.012], [1310, 0.35, 0.007], [3300, 0.18, 0.003]]), 0.4)


func s_equip(s: int) -> PackedFloat32Array:
	var a := S.shape(S.bandpass(S.noise(0.26, s), 900, 2600, 0.8), [[0, 0], [0.05, 1], [0.12, 0.3], [0.17, 0.7], [0.26, 0]])
	return S.normalize(S.add(a, metal(s, 1500, 0.02, 0.1), 0.25, 0.14), 0.5)


func s_pickup(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(S.shape(S.bandpass(S.noise(0.22, s), 1400, 700, 0.7), [[0, 0], [0.03, 1], [0.22, 0]]), thump(0.1, 180, 90, 0.02), 0.6, 0.02), 0.55)


func s_flash(s: int) -> PackedFloat32Array:
	var a := S.decay(S.highpass(S.noise(0.16, s), 900), 0.0004, 0.020)
	a = S.add(a, thump(0.10, 260, 90, 0.018), 0.9)
	# Вспышка заряжается заново — тонкий нарастающий писк.
	var whine := S.shape(S.tone(1.7, 2100, 7800, 0.6), [[0, 0], [0.2, 0.05], [1.4, 0.035], [1.7, 0]])
	return S.normalize(S.add(a, whine, 1.0, 0.12), 0.85)


func s_shot(s: int) -> PackedFloat32Array:
	var a := S.decay(S.noise(0.5, s), 0.0002, 0.030)
	a = S.add(a, S.decay(S.sweep_low(S.noise(1.1, s + 1), 7000, 160), 0.0005, 0.15), 1.5)
	a = S.add(a, thump(0.7, 120, 30, 0.13), 2.4)
	a = S.drive(S.normalize(a, 1.0), 3.2)
	return S.normalize(S.hall(a, 0.75, 2.6, 2.0, 0.55), 0.98)


func s_gun_open(s: int) -> PackedFloat32Array:
	var a := metal(s, 980, 0.03, 0.2)
	a = S.add(a, S.shape(S.bandpass(S.noise(0.2, s), 1300, 2600, 3.0), [[0, 0], [0.1, 0.6], [0.2, 0]]), 1.0, 0.09)
	a = S.add(a, metal(s + 1, 430, 0.05, 0.3), 0.9, 0.28)
	for i in 2:
		a = S.add(a, S.modal(0.2, [[2300 + 260 * i, 0.5, 0.03], [3900 + 200 * i, 0.3, 0.02]]), 0.5, 0.62 + 0.17 * i)
	return S.normalize(a, 0.7)


func s_gun_close(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(S.add(metal(s, 520, 0.06, 0.4), thump(0.12, 190, 80, 0.02), 1.2), metal(s + 3, 1250, 0.02, 0.15), 0.6, 0.045), 0.75)


func s_gun_empty(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(metal(s, 1700, 0.012, 0.1), metal(s + 1, 1100, 0.01, 0.1), 0.6, 0.03), 0.5)


func s_trap_set(s: int) -> PackedFloat32Array:
	var a := S.silence(0.9)
	for i in 5:
		a = S.add(a, metal(s + i, 1200 + 90 * i, 0.012, 0.08), 0.5, i * 0.085)
	return S.normalize(S.add(a, metal(s + 8, 540, 0.10, 0.5), 1.0, 0.47), 0.65)


func s_trap_snap(s: int) -> PackedFloat32Array:
	var a := S.add(metal(s, 610, 0.32, 1.4), metal(s + 1, 925, 0.24, 1.0), 0.8)
	a = S.add(a, S.decay(S.noise(0.08, s), 0.0002, 0.008), 2.0)
	a = S.add(a, thump(0.2, 210, 60, 0.04), 1.6)
	return S.normalize(S.hall(S.drive(S.normalize(a), 2.2), 0.45, 1.5, 1.0), 0.95)


# ---------------------------------------------------------------- электричество и компьютер

func s_hum_loop(s: int) -> PackedFloat32Array:
	var a := S.silence(2.0)
	for h: Array in [[50, 0.5], [100, 1.0], [150, 0.25], [200, 0.5], [300, 0.3], [400, 0.18], [600, 0.12], [900, 0.05]]:
		var t := S.tone(2.0, h[0], h[0])
		a = S.add(a, t, h[1])
	a = S.add(a, S.bandpass(S.noise(2.0, s), 1200, 1200, 1.2), 0.07)
	return S.normalize(S.fade(a, 0.004, 0.004), 0.5)


func s_spark(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(0.5)
	var at := 0.0
	while at < 0.38:
		a = S.add(a, S.decay(S.highpass(S.noise(0.02, s + int(at * 9999)), 1800), 0.0001, r.randf_range(0.001, 0.005)), r.randf_range(0.2, 1.0), at)
		at += r.randf_range(0.004, 0.05)
	return S.normalize(a, 0.7)


func s_repair(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(6.0)
	# Трещотка гаечного ключа, стук и искры.
	for burst in 5:
		var at := 0.15 + burst * 1.15
		for i in 9:
			a = S.add(a, metal(s + burst * 20 + i, 1500 + burst * 60, 0.008, 0.05), 0.5, at + i * 0.052)
		a = S.add(a, metal(s + burst, 420 + r.randf_range(-40, 60), 0.09, 0.4), 0.7, at + 0.66)
		a = S.add(a, s_spark(s + burst * 7), 0.35, at + 0.72)
	return S.normalize(a, 0.65)


func s_power_down(s: int) -> PackedFloat32Array:
	var a := S.silence(2.6)
	for h: Array in [[100, 1.0], [200, 0.6], [300, 0.4], [500, 0.2]]:
		a = S.add(a, S.shape(S.tone(2.2, h[0], h[0] * 0.18, 0.7), [[0, 0.8], [1.2, 0.35], [2.2, 0]]), h[1])
	a = S.add(a, s_spark(s), 1.5)
	a = S.add(a, S.add(metal(s, 210, 0.12, 0.6), thump(0.4, 90, 36, 0.10), 2.0), 1.6, 0.02)
	return S.normalize(S.hall(a, 0.4, 1.4, 0.8), 0.9)


func s_power_up(s: int) -> PackedFloat32Array:
	var a := S.add(metal(s, 240, 0.12, 0.6), thump(0.3, 100, 45, 0.07), 1.6)
	for h: Array in [[100, 1.0], [200, 0.6], [300, 0.35], [600, 0.15]]:
		a = S.add(a, S.shape(S.tone(1.6, h[0] * 0.25, h[0], 0.5), [[0, 0], [0.5, 0.6], [1.0, 0.5], [1.6, 0]]), h[1] * 0.7, 0.1)
	return S.normalize(S.add(a, s_spark(s), 0.6, 0.05), 0.8)


func s_error(s: int) -> PackedFloat32Array:
	var a := S.silence(0.42)
	for i in 2:
		var b := S.drive(S.add(S.tone(0.15, 172, 172), S.tone(0.15, 259, 259), 0.6), 3.0)
		a = S.add(a, S.shape(b, [[0, 0], [0.006, 1], [0.13, 0.9], [0.15, 0]]), 1.0, i * 0.19)
	return S.normalize(S.lowpass(a, 1800), 0.4)


func s_cash(s: int) -> PackedFloat32Array:
	var a := S.silence(1.5)
	for i in 6:
		a = S.add(a, metal(s + i, 900 + 40 * i, 0.01, 0.06), 0.35, i * 0.032)
	a = S.add(a, metal(s + 9, 300, 0.05, 0.3), 0.8, 0.22)
	for b: Array in [[0.30, 2093.0], [0.39, 2637.0]]:
		a = S.add(a, S.modal(1.1, [[b[1], 0.8, 0.26], [b[1] * 2.76, 0.3, 0.12], [b[1] * 5.4, 0.12, 0.05]]), 0.8, b[0])
	return S.normalize(a, 0.6)


func s_order(s: int) -> PackedFloat32Array:
	var a := S.silence(0.7)
	for b: Array in [[0.0, 740.0], [0.13, 988.0], [0.26, 1245.0]]:
		a = S.add(a, S.shape(S.lowpass(S.drive(S.tone(0.16, b[1], b[1]), 1.6), 3200), [[0, 0], [0.008, 1], [0.10, 0.7], [0.16, 0]]), 0.8, b[0])
	return S.normalize(a, 0.35)


# ---------------------------------------------------------------- человек

func s_heartbeat(s: int) -> PackedFloat32Array:
	var a := S.decay(S.tone(0.22, 64, 40), 0.012, 0.050)
	a = S.add(a, S.decay(S.tone(0.2, 55, 36), 0.012, 0.045), 0.75, 0.19)
	return S.normalize(S.add(a, S.lowpass(S.decay(S.noise(0.2, s), 0.01, 0.03), 130), 0.8), 0.95)


func s_breath(s: int) -> PackedFloat32Array:
	var a := S.silence(2.7)
	for i in 3:
		var inn := S.shape(S.throat(S.noise(0.36, s + i), [[1100, 1500, 2.0, 1.0], [2500, 2900, 2.5, 0.5]]), [[0, 0], [0.15, 0.8], [0.36, 0]])
		var out := S.shape(S.throat(S.noise(0.45, s + 9 + i), [[720, 560, 1.8, 1.0], [1700, 1400, 2.2, 0.5]]), [[0, 0], [0.08, 1], [0.45, 0]])
		a = S.add(a, inn, 0.8 - i * 0.12, i * 0.9)
		a = S.add(a, out, 1.0 - i * 0.15, i * 0.9 + 0.40)
	return S.normalize(S.lowpass(a, 3000), 0.55)


func s_hit(s: int) -> PackedFloat32Array:
	var a := thump(0.25, 150, 48, 0.055)
	a = S.add(a, S.decay(S.sweep_low(S.noise(0.2, s), 3600, 400), 0.0006, 0.026), 1.2)
	a = S.add(a, grains(s, 0.16, 7, 700, 2500, 0.004, 0.012), 0.7, 0.01)
	return S.normalize(S.drive(S.normalize(a), 2.0), 0.9)


func voice(s: int, pitch: Array, sec: float, jitter: float, rough: float, breathy: float, formants: Array, env: Array) -> PackedFloat32Array:
	var g := S.glottis(sec, pitch, jitter, rough, s)
	var n := S.multiply(S.noise(sec, s + 1), S.fade(g, 0.0, 0.0))
	g = S.add(g, n, breathy)
	return S.shape(S.throat(g, formants), env)


func s_pain(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(118, 165)
	var a := voice(s, [[0, f], [0.08, f * 1.5], [0.42, f * 0.8]], 0.42, 0.06, 0.25, 0.7,
		[[680, 520, 5, 1.0], [1180, 940, 6, 0.7], [2500, 2300, 7, 0.25]], [[0, 0], [0.03, 1], [0.2, 0.7], [0.42, 0]])
	return S.normalize(S.lowpass(S.drive(S.normalize(a), 1.8), 2600), 0.75)


func s_death(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(150, 190)
	var a := voice(s, [[0, f], [0.15, f * 1.7], [0.7, f * 1.1], [1.5, f * 0.45]], 1.5, 0.10, 0.45, 1.0,
		[[760, 430, 4.5, 1.0], [1250, 860, 5.5, 0.7], [2600, 2200, 7, 0.3]], [[0, 0], [0.05, 1], [0.6, 0.8], [1.1, 0.35], [1.5, 0]])
	return S.normalize(S.hall(S.lowpass(S.drive(S.normalize(a), 2.4), 2900), 0.4, 1.6, 0.9), 0.85)


# ---------------------------------------------------------------- переходы

func s_night_start(s: int) -> PackedFloat32Array:
	var a := S.shape(S.add(S.tone(4.2, 41, 33), S.tone(4.2, 61.5, 50), 0.5), [[0, 0], [0.05, 1], [1.2, 0.5], [4.2, 0]])
	var bell := S.modal(4.2, [[146.8, 0.5, 1.5], [220.6, 0.3, 1.2], [349.9, 0.22, 0.9], [523.0, 0.12, 0.7], [811.0, 0.06, 0.4]])
	a = S.add(a, bell, 0.6)
	a = S.add(a, S.shape(S.bandpass(S.noise(4.2, s), 260, 120, 1.0), [[0, 0], [0.8, 0.5], [4.2, 0]]), 0.6)
	return S.normalize(S.hall(a, 0.8, 3.0, 1.2, 0.5), 0.85)


func s_day_start(s: int) -> PackedFloat32Array:
	var a := S.silence(3.4)
	for b: Array in [[0.0, 293.7], [0.22, 440.0], [0.44, 587.3]]:
		a = S.add(a, S.modal(2.8, [[b[1], 0.7, 0.9], [b[1] * 2.0, 0.2, 0.5], [b[1] * 3.01, 0.08, 0.3]]), 0.5, b[0])
	return S.normalize(S.hall(a, 0.8, 2.2, 1.0, 0.4), 0.5)


func s_results(s: int) -> PackedFloat32Array:
	var a := S.modal(3.5, [[110.0, 0.8, 1.1], [164.8, 0.5, 1.0], [261.6, 0.3, 0.8], [392.0, 0.14, 0.5]])
	return S.normalize(S.hall(a, 0.8, 2.6, 1.0, 0.5), 0.6)


# ---------------------------------------------------------------- существа

## Хриплый голос: сорванные связки, дыхание и биение 30–70 Гц.
func beast(s: int, sec: float, pitch: Array, formants: Array, env: Array, rough: float, breathy: float, ring0: float, ring1: float, dist: float) -> PackedFloat32Array:
	var a := voice(s, pitch, sec, 0.13, rough, breathy, formants, env)
	var ring := S.tone(sec, ring0, ring1)
	for i in a.size():
		a[i] *= 0.62 + 0.38 * ring[i]
	return S.drive(S.normalize(a), dist)


func s_stalker_scream(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.93, 1.08)
	var env := [[0, 0], [0.05, 0.8], [0.25, 1], [1.0, 0.85], [1.55, 0]]
	var a := beast(s, 1.55, [[0, 300 * f], [0.18, 820 * f], [0.7, 940 * f], [1.55, 330 * f]],
		[[1100, 1500, 3.5, 1.0], [2300, 2800, 4.5, 0.8], [3700, 3300, 5, 0.5], [620, 540, 3, 0.4]], env, 0.55, 1.5, 47, 71, 4.0)
	a = S.add(a, beast(s + 5, 1.55, [[0, 74 * f], [0.3, 118 * f], [1.55, 58 * f]], [[260, 330, 2.5, 1.0], [700, 560, 3.5, 0.7]], env, 0.7, 0.9, 23, 31, 3.0), 0.75)
	a = S.add(a, S.shape(S.bandpass(S.noise(1.55, s + 8), 3000, 5200, 1.6), env), 0.35)
	return S.normalize(S.hall(a, 0.6, 2.2, 1.3, 0.4), 0.95)


func s_stalker_attack(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.9, 1.15)
	var a := beast(s, 0.62, [[0, 190 * f], [0.12, 430 * f], [0.62, 130 * f]],
		[[720, 1100, 3, 1.0], [1700, 2200, 4, 0.7], [3000, 2500, 5, 0.4]], [[0, 0], [0.03, 1], [0.3, 0.8], [0.62, 0]], 0.6, 1.4, 58, 40, 4.0)
	return S.normalize(S.add(a, S.shape(S.bandpass(S.noise(0.3, s), 700, 2400, 1.0), [[0, 0], [0.12, 0.8], [0.3, 0]]), 0.5, 0.18), 0.9)


func s_stalker_scared(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.95, 1.1)
	var a := S.silence(1.9)
	for i in 3:
		var l: float = [0.75, 0.42, 0.5][i]
		var b := beast(s + i * 3, l, [[0, 1250 * f], [0.12, 1720 * f], [l, 620 * f]],
			[[1500, 1900, 3, 1.0], [2900, 3400, 4, 0.8], [4300, 3900, 5, 0.4]], [[0, 0], [0.02, 1], [l * 0.6, 0.7], [l, 0]], 0.4, 1.2, 83, 61, 3.6)
		a = S.add(a, b, 1.0 - 0.22 * i, [0.0, 0.70, 1.12][i])
	return S.normalize(S.hall(a, 0.6, 2.0, 1.2, 0.35), 0.92)


func s_stalker_pain(s: int) -> PackedFloat32Array:
	var env := [[0, 0], [0.04, 1], [0.5, 0.8], [1.2, 0]]
	var a := beast(s, 1.2, [[0, 520], [0.1, 760], [0.6, 400], [1.2, 150]],
		[[900, 600, 3, 1.0], [2000, 1500, 4, 0.7], [3300, 2700, 5, 0.4]], env, 0.7, 1.6, 41, 24, 4.2)
	return S.normalize(S.hall(a, 0.5, 1.8, 1.0), 0.9)


## Далёкий зов: гортанные щелчки и протяжный стон.
func s_stalker_call(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(2.6)
	var at := 0.0
	for i in r.randi_range(7, 13):
		a = S.add(a, S.modal(0.09, [[r.randf_range(820, 1250), 0.8, 0.010], [r.randf_range(1900, 2700), 0.5, 0.006]]), 0.55, at)
		at += lerpf(0.045, 0.16, float(i) / 13.0)
	var f := r.randf_range(62, 88)
	var moan := beast(s + 3, 1.5, [[0, f], [0.6, f * r.randf_range(1.3, 1.9)], [1.5, f * 0.75]],
		[[380, 520, 4, 1.0], [880, 700, 5, 0.6], [2100, 1800, 6, 0.2]], [[0, 0], [0.4, 0.8], [1.0, 0.7], [1.5, 0]], 0.6, 1.0, 17, 25, 2.4)
	a = S.add(a, moan, 0.7, at * 0.7)
	return S.normalize(S.hall(S.lowpass(a, 3800), 1.6, 3.2, 2.0, 0.45), 0.75)


func s_stalker_breath_loop(s: int) -> PackedFloat32Array:
	var a := S.silence(5.4)
	for i in 3:
		var at := i * 1.8
		var inn := S.shape(S.throat(S.add(S.noise(0.75, s + i), S.glottis(0.75, [[0, 92], [0.75, 130]], 0.3, 0.7, s + i), 0.5), [[850, 1400, 3, 1.0], [2300, 2900, 4, 0.7]]), [[0, 0], [0.4, 0.7], [0.75, 0]])
		var out := S.shape(S.throat(S.add(S.noise(0.95, s + 7 + i), S.glottis(0.95, [[0, 66], [0.95, 41]], 0.35, 0.8, s + 9 + i), 1.4), [[520, 340, 3, 1.0], [1300, 900, 4, 0.6], [2600, 2100, 5, 0.25]]), [[0, 0], [0.15, 1], [0.95, 0]])
		a = S.add(a, inn, 0.6, at)
		a = S.add(a, out, 1.0, at + 0.80)
	return S.normalize(S.drive(S.normalize(a), 1.6), 0.7)


func s_lurker_scream(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.92, 1.1)
	# Рёв оленя, растянутый и сорванный.
	var env := [[0, 0], [0.12, 0.9], [0.9, 1], [1.5, 0.6], [1.9, 0]]
	var a := beast(s, 1.9, [[0, 120 * f], [0.3, 330 * f], [1.0, 420 * f], [1.9, 140 * f]],
		[[520, 820, 4, 1.0], [1250, 1600, 5, 0.8], [2700, 2400, 6, 0.4]], env, 0.45, 1.1, 34, 52, 3.4)
	a = S.add(a, beast(s + 2, 1.9, [[0, 58 * f], [0.9, 82 * f], [1.9, 44 * f]], [[190, 240, 2.5, 1.0], [480, 420, 3, 0.6]], env, 0.7, 0.8, 19, 27, 2.8), 0.8)
	return S.normalize(S.hall(a, 0.5, 2.0, 1.2, 0.5), 0.93)


func s_lurker_attack(s: int) -> PackedFloat32Array:
	var a := beast(s, 0.7, [[0, 95], [0.15, 210], [0.7, 70]], [[420, 640, 3, 1.0], [1100, 900, 4, 0.7], [2300, 1900, 5, 0.3]], [[0, 0], [0.04, 1], [0.35, 0.8], [0.7, 0]], 0.7, 1.3, 38, 29, 4.0)
	return S.normalize(S.add(a, S.normalize(s_branch(s), 0.7), 0.5, 0.14), 0.9)


func s_lurker_scared(s: int) -> PackedFloat32Array:
	return S.normalize(S.hall(beast(s, 1.0, [[0, 480], [0.15, 690], [1.0, 210]], [[700, 950, 3.5, 1.0], [1800, 1500, 4.5, 0.7], [3000, 2600, 5, 0.3]], [[0, 0], [0.04, 1], [0.5, 0.7], [1.0, 0]], 0.5, 1.3, 44, 36, 3.4), 0.5, 1.6, 0.9), 0.88)


func s_lurker_pain(s: int) -> PackedFloat32Array:
	return S.normalize(S.hall(beast(s, 1.3, [[0, 260], [0.12, 410], [1.3, 75]], [[560, 420, 3.5, 1.0], [1400, 1000, 4.5, 0.7], [2600, 2100, 5, 0.3]], [[0, 0], [0.04, 1], [0.6, 0.8], [1.3, 0]], 0.75, 1.5, 33, 20, 4.0), 0.5, 1.6, 0.9), 0.9)


func s_lurker_call(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.9, 1.15)
	var a := beast(s, 2.2, [[0, 88 * f], [0.7, 205 * f], [1.3, 180 * f], [2.2, 72 * f]], [[430, 640, 5, 1.0], [1050, 1250, 6, 0.6], [2400, 2200, 7, 0.2]], [[0, 0], [0.5, 0.8], [1.3, 0.7], [2.2, 0]], 0.4, 0.9, 13, 21, 2.0)
	return S.normalize(S.hall(S.lowpass(a, 2600), 1.3, 2.8, 1.8, 0.55), 0.6)


func s_lurker_breath_loop(s: int) -> PackedFloat32Array:
	var a := S.silence(6.0)
	for i in 2:
		var at := i * 3.0
		a = S.add(a, S.shape(S.throat(S.noise(1.2, s + i), [[420, 700, 2.5, 1.0], [1500, 1900, 4, 0.4]]), [[0, 0], [0.7, 0.8], [1.2, 0]]), 0.6, at)
		a = S.add(a, S.shape(S.throat(S.add(S.noise(1.5, s + 5 + i), S.glottis(1.5, [[0, 48], [1.5, 34]], 0.3, 0.8, s + i), 1.2), [[300, 220, 2.5, 1.0], [820, 640, 4, 0.5]]), [[0, 0], [0.2, 1], [1.5, 0]]), 1.0, at + 1.35)
	return S.normalize(S.drive(S.normalize(a), 1.4), 0.65)


# ---------------------------------------------------------------- скример

## Удар, визг и расстроенный «оркестр» разом: звучит прямо в ушах, без положения в мире.
func s_scare(s: int) -> PackedFloat32Array:
	var env := [[0, 0], [0.012, 1], [0.7, 0.95], [1.25, 0.5], [2.1, 0]]
	var a := beast(s, 2.1, [[0, 520], [0.10, 1150], [0.6, 1320], [2.1, 420]],
		[[1200, 1700, 3.5, 1.0], [2500, 3100, 4.5, 0.9], [3900, 3500, 5, 0.5]], env, 0.5, 1.6, 53, 79, 4.5)
	a = S.add(a, beast(s + 3, 2.1, [[0, 90], [0.2, 150], [2.1, 55]], [[240, 320, 2.5, 1.0], [680, 540, 3.5, 0.7]], env, 0.7, 0.9, 23, 31, 3.4), 0.9)
	# Скрипки вразнобой: соседние ноты трутся друг о друга.
	for i in 7:
		var f := 880.0 * pow(2.0, (i * 1.07) / 12.0)
		a = S.add(a, S.shape(S.drive(S.tone(1.5, f, f * 1.035), 2.2), [[0, 0], [0.008, 1], [0.5, 0.6], [1.5, 0]]), 0.10)
	a = S.add(a, thump(0.9, 95, 26, 0.24), 2.2)
	a = S.add(a, S.decay(S.highpass(S.noise(0.5, s + 7), 1800), 0.0004, 0.06), 0.7)
	return S.normalize(S.hall(S.drive(S.normalize(a), 1.8), 0.4, 1.9, 1.0, 0.4), 0.98)


## Когти по доскам: несколько рывков один за другим.
func s_scratch(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(1.3)
	var at := 0.02
	for i in 3 + s % 2:
		var l := r.randf_range(0.16, 0.30)
		for claw in 3:
			var f := r.randf_range(1500, 2600)
			var g := S.shape(S.bandpass(S.noise(l, s + i * 7 + claw), f, f * 0.62, 5.0), [[0, 0], [0.02, 1], [l * 0.7, 0.75], [l, 0]])
			a = S.add(a, g, 0.55, at + claw * 0.011)
		# Доска отвечает глухим стуком и треском.
		a = S.add(a, S.modal(0.25, [[118, 0.9, 0.04], [236, 0.5, 0.03], [410, 0.25, 0.02]]), 0.5, at)
		a = S.add(a, grains(s + i * 31, l, 14, 1800, 5200, 0.002, 0.006), 0.45, at)
		at += l + r.randf_range(0.03, 0.14)
	return S.normalize(S.hall(a, 0.25, 0.8, 0.6), 0.85)


## Призрак исчезает: вздох, который втягивается сам в себя.
func s_vanish(s: int) -> PackedFloat32Array:
	var a := S.shape(S.bandpass(S.noise(0.75, s), 3400, 420, 1.3), [[0, 0], [0.42, 0.55], [0.55, 1], [0.60, 0.1], [0.75, 0]])
	a = S.add(a, S.shape(S.throat(S.noise(0.7, s + 3), [[620, 380, 3, 1.0], [1700, 900, 4, 0.6]]), [[0, 0], [0.45, 0.8], [0.58, 0.2], [0.7, 0]]), 0.9)
	a = S.add(a, thump(0.5, 62, 30, 0.12), 0.8, 0.55)
	return S.normalize(S.hall(a, 1.4, 2.6, 1.6, 0.55), 0.7)


## Обличье спадает: хруст, треск ткани и влажный рывок.
func s_turn(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(1.1)
	for i in 11:
		var at := 0.03 + i * 0.055 + r.randf_range(0.0, 0.03)
		a = S.add(a, S.modal(0.12, [[r.randf_range(700, 1500), 0.8, 0.010], [r.randf_range(1900, 3200), 0.5, 0.006], [r.randf_range(180, 320), 0.7, 0.018]]), r.randf_range(0.5, 1.0), at)
	a = S.add(a, S.shape(grains(s + 2, 0.7, 260, 900, 4200, 0.003, 0.012, 1.0), [[0, 0.2], [0.35, 1], [0.7, 0]]), 0.6, 0.1)
	a = S.add(a, S.shape(S.bandpass(S.noise(0.6, s + 4), 320, 1400, 1.4), [[0, 0], [0.4, 1], [0.6, 0]]), 0.8, 0.2)
	a = S.add(a, thump(0.6, 110, 32, 0.16), 1.6, 0.62)
	return S.normalize(S.hall(a, 0.5, 1.8, 1.1), 0.9)


## Шипение рации, которой мешают.
func s_static(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var sec := 1.5
	var a := S.highpass(S.lowpass(S.noise(sec, s), 4200), 700)
	var env := [[0, 0], [0.01, 1]]
	var at := 0.05
	while at < sec - 0.1:
		env.append([at, r.randf_range(0.25, 1.0)])
		at += r.randf_range(0.02, 0.09)
	env.append([sec, 0])
	a = S.shape(a, env)
	a = S.add(a, S.shape(S.drive(S.tone(sec, 1180, 640), 2.0), [[0, 0], [0.05, 0.35], [0.3, 0.05], [0.8, 0.25], [1.0, 0], [sec, 0]]), 0.35)
	return S.normalize(S.drive(S.normalize(a), 1.8), 0.6)


## Сухой скрип поворотной скобы.
func s_squeak(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var f := r.randf_range(620, 980)
	var l := r.randf_range(0.14, 0.22)
	var g := S.glottis(l, [[0, f * 0.4], [l * 0.6, f * 0.62], [l, f * 0.45]], 0.25, 0.3, s, 0.08)
	var a := S.throat(g, [[f * 2.0, f * 2.4, 9, 1.0], [f * 4.1, f * 3.8, 10, 0.6]])
	return S.normalize(S.shape(a, [[0, 0], [l * 0.25, 1], [l * 0.7, 0.6], [l, 0]]), 0.45)


# ---------------------------------------------------------------- буря и ремонт

func s_rain_loop(s: int) -> PackedFloat32Array:
	var sec := 9.0
	var r := rng(s)
	var a := S.multiply(S.highpass(S.lowpass(S.noise(sec, s), 7200), 900), waves(sec, s, 0.75))
	a = S.add(a, S.multiply(S.bandpass(S.noise(sec, s + 1), 420, 420, 0.7), waves(sec, s + 2, 0.5)), 0.55)
	a = S.normalize(a, 0.5)
	# Крупные капли рядом.
	for i in 520:
		var f := r.randf_range(900, 4200)
		a = S.add(a, S.modal(0.03, [[f, 0.6, 0.004], [f * 0.52, 0.4, 0.006]]), r.randf_range(0.03, 0.20), r.randf_range(0, sec - 0.05))
	a.resize(int(sec * S.SR))
	return S.normalize(S.looped(a, 1.5), 0.6)


## Далёкий раскат: несколько ударов, каждый глуше предыдущего.
func s_thunder(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var sec := 5.2
	var a := S.silence(sec)
	var at := 0.0
	for i in r.randi_range(4, 7):
		var l := r.randf_range(1.2, 2.4)
		var b := S.shape(S.sweep_low(S.noise(l, s + i * 11), r.randf_range(420, 900) / (1.0 + i * 0.35), 60), [[0, 0], [r.randf_range(0.03, 0.18), 1], [l * 0.4, 0.45], [l, 0]])
		a = S.add(a, S.normalize(b), r.randf_range(0.5, 1.0) / (1.0 + i * 0.25), at)
		at += r.randf_range(0.18, 0.62)
	a = S.add(a, S.shape(S.lowpass(S.noise(sec, s + 90), 70), [[0, 0], [0.4, 1], [2.2, 0.6], [sec, 0]]), 5.0)
	a.resize(int(sec * S.SR))
	return S.normalize(S.fade(S.hall(a, 0.5, 3.0, 0.6, 0.6), 0.0, 1.2), 0.85)


## Молния ударила рядом: сухой треск, разрыв и долгий гул.
func s_thunder_close(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(5.6)
	for i in 34:
		var at := pow(r.randf(), 1.6) * 0.42
		a = S.add(a, S.decay(S.highpass(S.noise(0.05, s + i * 3), r.randf_range(900, 3200)), 0.0001, r.randf_range(0.003, 0.014)), r.randf_range(0.4, 1.0), at)
	a = S.add(a, S.decay(S.sweep_low(S.noise(1.9, s + 200), 5200, 130), 0.002, 0.34), 1.7, 0.02)
	a = S.add(a, thump(1.3, 88, 24, 0.34), 2.6, 0.03)
	a = S.drive(S.normalize(a), 2.2)
	a = S.add(a, S.shape(S.lowpass(S.noise(5.2, s + 300), 110), [[0, 0], [0.3, 1], [1.4, 0.75], [2.4, 0.9], [5.2, 0]]), 4.6, 0.2)
	return S.normalize(S.fade(S.hall(a, 0.5, 3.2, 0.8, 0.55), 0.0, 1.4), 0.98)


## Дерево скрипит, лопается, шумит ветками и бьёт о землю.
func s_tree_fall(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(4.0)
	var at := 0.0
	for i in 26:
		at += r.randf_range(0.02, 0.10)
		var f := r.randf_range(240, 620)
		a = S.add(a, S.modal(0.2, [[f, 0.9, 0.018], [f * 2.3, 0.6, 0.009], [f * 4.1, 0.4, 0.004]]), r.randf_range(0.3, 1.0), at)
	a = S.add(a, S.shape(S.throat(S.glottis(1.4, [[0, 42], [0.9, 78], [1.4, 46]], 0.5, 0.4, s), [[310, 520, 5, 1.0], [900, 1300, 6, 0.6]]), [[0, 0], [0.4, 1], [1.4, 0]]), 1.3, 0.1)
	a = S.add(a, S.shape(grains(s + 5, 1.5, 700, 1200, 6500, 0.003, 0.014, 0.6), [[0, 0], [1.1, 1], [1.5, 0.5]]), 0.9, 0.35)
	a = S.add(a, thump(1.0, 74, 24, 0.26), 4.2, 1.68)
	a = S.add(a, S.decay(S.lowpass(S.noise(0.9, s + 8), 900), 0.002, 0.16), 2.4, 1.68)
	a = S.add(a, S.shape(grains(s + 6, 1.3, 420, 900, 5000, 0.004, 0.018, 1.8), [[0, 1], [1.3, 0]]), 1.0, 1.72)
	return S.normalize(S.hall(S.drive(S.normalize(a), 1.5), 0.4, 2.2, 1.0, 0.45), 0.97)


## Последние волокна лопаются, обрубок встаёт, крона скатывается.
func s_tree_crack(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var a := S.silence(3.4)
	for i in 14:
		var f := r.randf_range(300, 900)
		a = S.add(a, S.modal(0.2, [[f, 1.0, 0.016], [f * 2.4, 0.7, 0.007], [f * 5.0, 0.5, 0.003]]), r.randf_range(0.5, 1.0), pow(r.randf(), 1.4) * 0.45)
	a = S.add(a, thump(0.6, 120, 40, 0.12), 2.2, 0.10)
	a = S.add(a, S.shape(S.throat(S.glottis(1.2, [[0, 60], [1.2, 34]], 0.5, 0.4, s), [[260, 420, 5, 1.0], [760, 1000, 6, 0.6]]), [[0, 0], [0.2, 1], [1.2, 0]]), 1.1, 0.3)
	a = S.add(a, S.shape(grains(s + 5, 2.1, 760, 900, 5800, 0.003, 0.016, 1.0), [[0, 0.2], [0.8, 1], [2.1, 0]]), 1.0, 0.55)
	a = S.add(a, thump(0.8, 82, 28, 0.18), 2.4, 1.35)
	a = S.add(a, thump(0.8, 66, 26, 0.2), 1.8, 2.15)
	return S.normalize(S.hall(S.drive(S.normalize(a), 1.5), 0.4, 2.0, 0.9, 0.45), 0.95)


## Болты срывает, антенна бьётся о мачту.
func s_antenna_snap(s: int) -> PackedFloat32Array:
	var a := S.add(metal(s, 410, 0.55, 2.4), metal(s + 1, 1240, 0.35, 1.6), 0.5)
	for i in 6:
		a = S.add(a, metal(s + 10 + i, 520 + i * 47, 0.30, 1.2), 0.8 / (1.0 + i * 0.3), 0.32 + i * 0.27 - i * i * 0.012)
	a = S.add(a, S.shape(S.throat(S.glottis(0.6, [[0, 240], [0.6, 420]], 0.2, 0.3, s, 0.1), [[1100, 1900, 8, 1.0]]), [[0, 0], [0.3, 1], [0.6, 0]]), 0.6, 0.05)
	return S.normalize(S.hall(a, 0.5, 2.4, 1.2), 0.9)


## Хлопок с искрами: промах при сварке.
func s_blast(s: int) -> PackedFloat32Array:
	var a := S.decay(S.sweep_low(S.noise(0.8, s), 6000, 200), 0.0004, 0.09)
	a = S.add(a, thump(0.6, 130, 34, 0.12), 2.2)
	a = S.add(a, metal(s, 360, 0.25, 1.2), 0.7, 0.01)
	a = S.add(a, s_spark(s + 3), 0.9, 0.05)
	return S.normalize(S.hall(S.drive(S.normalize(a), 2.0), 0.4, 1.8, 1.0), 0.95)


func s_wire_step(s: int) -> PackedFloat32Array:
	var f := rng(s).randf_range(0.92, 1.1)
	return S.normalize(S.modal(0.04, [[2400 * f, 0.7, 0.003], [5200 * f, 0.4, 0.0015]]), 0.35)


func s_wire_done(s: int) -> PackedFloat32Array:
	var f := 1.0 + (s % 3) * 0.06
	var a := S.decay(S.highpass(S.noise(0.08, s), 2200), 0.0002, 0.010)
	a = S.add(a, S.modal(0.45, [[1180 * f, 0.6, 0.10], [2360 * f, 0.3, 0.06], [3540 * f, 0.15, 0.03]]), 0.8, 0.01)
	return S.normalize(a, 0.55)


func s_wire_cut(s: int) -> PackedFloat32Array:
	return S.normalize(S.add(S.modal(0.08, [[900, 0.8, 0.008], [2700, 0.6, 0.004]]), S.decay(S.highpass(S.noise(0.05, s), 2600), 0.0001, 0.006), 0.8), 0.45)


## Дуга: жужжание сети с рваным шипением.
func s_weld_loop(s: int) -> PackedFloat32Array:
	var r := rng(s)
	var sec := 2.4
	var a := S.drive(S.add(S.tone(sec, 100, 100), S.tone(sec, 200, 200), 0.8), 4.0)
	var hiss := S.highpass(S.noise(sec, s), 2200)
	var env := [[0, 0.7]]
	var at := 0.0
	while at < sec - 0.05:
		at += r.randf_range(0.008, 0.045)
		env.append([at, r.randf_range(0.15, 1.0)])
	hiss = S.shape(hiss, env)
	a = S.add(S.shape(a, env), hiss, 1.3)
	return S.normalize(S.looped(a, 0.3), 0.6)


## Предупреждение о проверке: гулкий «бом».
func s_check_warn(s: int) -> PackedFloat32Array:
	var a := S.modal(1.1, [[196, 1.0, 0.30], [392, 0.55, 0.20], [589, 0.35, 0.14], [1046, 0.2, 0.07]])
	a = S.add(a, S.decay(S.highpass(S.noise(0.05, s), 1500), 0.0002, 0.006), 0.4)
	return S.normalize(S.hall(a, 0.4, 1.4, 0.6), 0.7)


func s_check_ok(s: int) -> PackedFloat32Array:
	var a := S.modal(0.5, [[784, 0.8, 0.09], [1568, 0.4, 0.05]])
	a = S.add(a, S.modal(0.7, [[1175, 0.9, 0.14], [2350, 0.4, 0.07]]), 0.9, 0.085)
	return S.normalize(a, 0.55)


## Пила ходит по сырому дереву.
func s_saw_loop(s: int) -> PackedFloat32Array:
	var sec := 1.6
	var a := S.bandpass(S.noise(sec, s), 2300, 2300, 1.4)
	a = S.add(a, S.bandpass(S.noise(sec, s + 1), 760, 760, 2.4), 1.1)
	# Зубья: частые мелкие толчки.
	var teeth := S.tone(sec, 47.5, 47.5)
	for i in a.size():
		a[i] *= 0.45 + 0.55 * absf(teeth[i])
	a = S.add(a, S.bandpass(S.noise(sec, s + 2), 5200, 5200, 2.0), 0.35)
	return S.normalize(S.looped(a, 0.3), 0.65)


## Полотно закусило: лязг и дрожащий звон.
func s_saw_jam(s: int) -> PackedFloat32Array:
	var a := metal(s, 290, 0.32, 1.3)
	a = S.add(a, S.shape(S.throat(S.glottis(0.35, [[0, 190], [0.35, 120]], 0.3, 0.5, s, 0.1), [[1500, 900, 6, 1.0], [2900, 2100, 7, 0.6]]), [[0, 1], [0.35, 0]]), 1.1)
	var wob := S.tone(1.0, 13, 9)
	var ring := S.shape(S.tone(1.0, 610, 585), [[0, 0.8], [1.0, 0]])
	for i in ring.size():
		ring[i] *= 0.5 + 0.5 * wob[i]
	return S.normalize(S.add(a, ring, 0.6, 0.05), 0.8)


func s_saw_tug(s: int) -> PackedFloat32Array:
	var a := S.shape(S.bandpass(S.noise(0.22, s), 900, 1900, 2.0), [[0, 0], [0.05, 1], [0.22, 0]])
	return S.normalize(S.add(a, metal(s, 330, 0.12, 0.5), 0.8, 0.08), 0.65)


# ---------------------------------------------------------------- фон

## Медленно меняющаяся громкость для ветра и гула.
func waves(sec: float, s: int, low: float) -> PackedFloat32Array:
	var r := rng(s)
	var out := S.silence(sec)
	var p := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
	for i in out.size():
		var t := float(i) / S.SR
		var v := 0.5 + 0.22 * sin(t * 0.61 + p[0]) + 0.18 * sin(t * 1.07 + p[1]) + 0.10 * sin(t * 2.3 + p[2])
		out[i] = lerpf(low, 1.0, clampf(v, 0.0, 1.0))
	return out


func s_wind_loop(s: int) -> PackedFloat32Array:
	var sec := 17.0
	var a := S.multiply(S.bandpass(S.noise(sec, s), 240, 240, 0.6), waves(sec, s, 0.25))
	a = S.add(a, S.multiply(S.bandpass(S.noise(sec, s + 1), 620, 620, 3.0), waves(sec, s + 1, 0.0)), 0.55)
	a = S.add(a, S.multiply(S.bandpass(S.noise(sec, s + 2), 2600, 2600, 0.7), waves(sec, s + 1, 0.0)), 0.13)
	return S.normalize(S.looped(a, 3.0), 0.6)


func s_day_loop(s: int) -> PackedFloat32Array:
	var sec := 17.0
	var r := rng(s)
	var a := S.multiply(S.bandpass(S.noise(sec, s), 420, 420, 0.5), waves(sec, s, 0.3))
	a = S.normalize(a, 0.25)
	for bird in 13:
		var at := r.randf_range(0.2, sec - 4.0)
		var f := r.randf_range(2300, 4600)
		var amp := r.randf_range(0.05, 0.22)
		for i in r.randi_range(2, 7):
			var l := r.randf_range(0.05, 0.13)
			a = S.add(a, S.shape(S.tone(l, f * r.randf_range(0.85, 1.2), f * r.randf_range(0.8, 1.3)), [[0, 0], [l * 0.3, 1], [l, 0]]), amp, at)
			at += l + r.randf_range(0.03, 0.12)
	a.resize(int(sec * S.SR))
	return S.normalize(S.looped(a, 3.0), 0.5)


func s_mine_loop(s: int) -> PackedFloat32Array:
	var sec := 19.0
	var a := S.multiply(S.lowpass(S.noise(sec, s), 95), waves(sec, s, 0.4))
	a = S.normalize(a, 1.0)
	for h: Array in [[36.7, 0.5], [37.3, 0.45], [55.2, 0.25], [73.9, 0.16], [110.6, 0.08]]:
		a = S.add(a, S.multiply(S.tone(sec, h[0], h[0]), waves(sec, s + int(h[0]), 0.1)), h[1])
	# Далёкий свист воздуха в стволе.
	a = S.add(a, S.multiply(S.bandpass(S.noise(sec, s + 3), 470, 470, 14.0), waves(sec, s + 4, 0.0)), 0.8)
	return S.normalize(S.hall(S.looped(a, 3.0), 0.2, 1.5, 0.0), 0.6)
