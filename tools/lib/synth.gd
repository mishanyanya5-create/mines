class_name Synth
## Кирпичики для синтеза звуков. Все функции работают с массивами отсчётов и не имеют
## общего состояния, поэтому звуки можно считать в разных потоках.

const SR := 32000


static func silence(sec: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(sec * SR))
	return a


static func noise(sec: float, random_seed: int) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = random_seed
	var a := silence(sec)
	for i in a.size():
		a[i] = r.randf() * 2.0 - 1.0
	return a


## Синус со скольжением частоты от f0 до f1.
static func tone(sec: float, f0: float, f1: float, bend := 1.0) -> PackedFloat32Array:
	var a := silence(sec)
	var n := a.size()
	var ph := 0.0
	for i in n:
		ph += TAU * lerpf(f0, f1, pow(float(i) / n, bend)) / SR
		a[i] = sin(ph)
	return a


## Затухающие призвуки: удар по металлу, дереву или камню. modes: [частота, громкость, время].
static func modal(sec: float, modes: Array) -> PackedFloat32Array:
	var a := silence(sec)
	var n := a.size()
	for m: Array in modes:
		var w: float = TAU * m[0] / SR
		var k := exp(-1.0 / (float(m[2]) * SR))
		var amp: float = m[1]
		var c := 2.0 * cos(w)
		var y1 := 0.0
		var y2 := -sin(w)
		for i in n:
			var y := c * y1 - y2
			y2 = y1
			y1 = y
			a[i] += y * amp
			amp *= k
			if amp < 0.00005:
				break
	return a


# ---------------------------------------------------------------- фильтры

static func lowpass(a: PackedFloat32Array, f: float, q := 0.707) -> PackedFloat32Array:
	return _biquad(a, f, f, q, 0)


static func highpass(a: PackedFloat32Array, f: float, q := 0.707) -> PackedFloat32Array:
	return _biquad(a, f, f, q, 1)


static func bandpass(a: PackedFloat32Array, f0: float, f1: float, q := 1.0) -> PackedFloat32Array:
	return _biquad(a, f0, f1, q, 2)


## Частота среза плавно идёт от f0 к f1. Коэффициенты пересчитываются каждые 32 отсчёта.
static func sweep_low(a: PackedFloat32Array, f0: float, f1: float, q := 0.707) -> PackedFloat32Array:
	return _biquad(a, f0, f1, q, 0)


static func _biquad(a: PackedFloat32Array, f0: float, f1: float, q: float, kind: int) -> PackedFloat32Array:
	var n := a.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	for i in n:
		if i & 31 == 0 and (i == 0 or f0 != f1):
			var f := clampf(f0 * pow(f1 / f0, float(i) / n), 10.0, SR * 0.45)
			var w := TAU * f / SR
			var al := sin(w) / (2.0 * q)
			var c := cos(w)
			var d := 1.0 / (1.0 + al)
			if kind == 0:
				b0 = (1.0 - c) * 0.5 * d
				b1 = (1.0 - c) * d
				b2 = b0
			elif kind == 1:
				b0 = (1.0 + c) * 0.5 * d
				b1 = -(1.0 + c) * d
				b2 = b0
			else:
				b0 = al * d
				b1 = 0.0
				b2 = -al * d
			a1 = -2.0 * c * d
			a2 = (1.0 - al) * d
		var x := a[i]
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		out[i] = y
	return out


# ---------------------------------------------------------------- огибающие и сведение

## Быстрый подъём и экспоненциальный спад.
static func decay(a: PackedFloat32Array, attack: float, fall: float) -> PackedFloat32Array:
	var out := a.duplicate()
	var at := maxf(attack * SR, 1.0)
	var k := exp(-1.0 / (fall * SR))
	var e := 1.0
	for i in out.size():
		if i < at:
			out[i] *= i / at
		else:
			out[i] *= e
			e *= k
	return out


## Огибающая по точкам [время в секундах, громкость].
static func shape(a: PackedFloat32Array, points: Array) -> PackedFloat32Array:
	var out := a.duplicate()
	var p := 0
	for i in out.size():
		var t := float(i) / SR
		while p < points.size() - 2 and t > points[p + 1][0]:
			p += 1
		var k := clampf((t - points[p][0]) / maxf(points[p + 1][0] - points[p][0], 0.0001), 0.0, 1.0)
		out[i] *= lerpf(points[p][1], points[p + 1][1], k)
	return out


## Прибавляет b к a с задержкой at секунд. Возвращает a (удлиняя, если нужно).
static func add(a: PackedFloat32Array, b: PackedFloat32Array, gain := 1.0, at := 0.0) -> PackedFloat32Array:
	var o := int(at * SR)
	if a.size() < o + b.size():
		a.resize(o + b.size())
	for i in b.size():
		a[o + i] += b[i] * gain
	return a


static func drive(a: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := a.duplicate()
	for i in out.size():
		out[i] = tanh(out[i] * k)
	return out


static func multiply(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var out := a.duplicate()
	for i in mini(out.size(), b.size()):
		out[i] *= b[i]
	return out


## Простой зал: четыре гребёнки и два всечастотных звена.
static func hall(a: PackedFloat32Array, wet: float, time: float, tail := 1.0, dark := 0.35) -> PackedFloat32Array:
	var src := a.duplicate()
	src.resize(a.size() + int(tail * SR))
	var n := src.size()
	var sum := PackedFloat32Array()
	sum.resize(n)
	for d: int in [1423, 1601, 1867, 2053]:
		var buf := PackedFloat32Array()
		buf.resize(d)
		var g := pow(0.001, float(d) / SR / time)
		var lp := 0.0
		var j := 0
		for i in n:
			var y := buf[j]
			lp += (y - lp) * (1.0 - dark)
			buf[j] = src[i] + lp * g
			sum[i] += y * 0.25
			j += 1
			if j == d:
				j = 0
	for d: int in [347, 113]:
		var buf := PackedFloat32Array()
		buf.resize(d)
		var j := 0
		for i in n:
			var y := buf[j]
			var x := sum[i]
			var v := x + y * 0.6
			buf[j] = v
			sum[i] = y - v * 0.6
			j += 1
			if j == d:
				j = 0
	for i in n:
		src[i] = src[i] + sum[i] * wet
	return src


static func normalize(a: PackedFloat32Array, peak := 0.9) -> PackedFloat32Array:
	var m := 0.0001
	for v in a:
		m = maxf(m, absf(v))
	var k := peak / m
	var out := a.duplicate()
	for i in out.size():
		out[i] *= k
	return out


static func fade(a: PackedFloat32Array, head: float, tail: float) -> PackedFloat32Array:
	var out := a.duplicate()
	var h := int(head * SR)
	var t := int(tail * SR)
	var n := out.size()
	for i in mini(h, n):
		out[i] *= float(i) / h
	for i in mini(t, n):
		out[n - 1 - i] *= float(i) / t
	return out


## Делает звук бесшовным: конец вплетается в начало.
static func looped(a: PackedFloat32Array, cross: float) -> PackedFloat32Array:
	var c := int(cross * SR)
	var n := a.size() - c
	var out := a.slice(0, n)
	for i in c:
		var k := float(i) / c
		out[i] = a[i] * sqrt(k) + a[n + i] * sqrt(1.0 - k)
	return out


# ---------------------------------------------------------------- голос

## Голосовые связки: импульсы с дрожанием. pitch — точки [время, частота].
## rough — срыв голоса: чередование сильных и слабых импульсов.
static func glottis(sec: float, pitch: Array, jitter: float, rough: float, random_seed: int, soft := 0.35) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = random_seed
	var a := silence(sec)
	var ph := 0.0
	var wob := 1.0
	var amp := 1.0
	var odd := false
	var p := 0
	for i in a.size():
		var t := float(i) / SR
		while p < pitch.size() - 2 and t > pitch[p + 1][0]:
			p += 1
		var k := clampf((t - pitch[p][0]) / maxf(pitch[p + 1][0] - pitch[p][0], 0.0001), 0.0, 1.0)
		ph += lerpf(pitch[p][1], pitch[p + 1][1], k) * wob / SR
		if ph >= 1.0:
			ph -= 1.0
			odd = not odd
			wob = 1.0 + (r.randf() * 2.0 - 1.0) * jitter
			amp = (1.0 - rough if odd else 1.0) * (1.0 - r.randf() * jitter)
		# Форма импульса: плавное раскрытие и резкое смыкание.
		var v := ph / soft
		a[i] = ((3.0 * v * v - 2.0 * v * v * v) if ph < soft else maxf(0.0, 1.0 - (ph - soft) / 0.12)) * amp - 0.28
	return a


## Пропускает звук через «горло»: форманты [частота в начале, в конце, добротность, громкость].
static func throat(a: PackedFloat32Array, formants: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(a.size())
	for f: Array in formants:
		out = add(out, bandpass(a, f[0], f[1], f[2]), f[3])
	return out


# ---------------------------------------------------------------- запись

static func save(a: PackedFloat32Array, path: String) -> void:
	var bytes := PackedByteArray()
	bytes.resize(a.size() * 2)
	for i in a.size():
		bytes.encode_s16(i * 2, int(clampf(a[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = bytes
	w.save_to_wav(path)
