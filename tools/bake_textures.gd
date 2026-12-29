extends SceneTree
## Рисует все текстуры игры в assets/textures:
##   godot --headless --path . -s tools/bake_textures.gd

const OUT := "res://assets/textures/"
const PN := preload("res://tools/lib/pnoise.gd")

func _init() -> void:
	var t := Time.get_ticks_msec()
	# Можно перечислить нужные: ... -s tools/bake_textures.gd -- rock wood
	var only := OS.get_cmdline_user_args()
	var jobs := {
		"rock": surface.bind("rock", 1024, _rock, 5.0),
		"gravel": surface.bind("gravel", 1024, _gravel, 4.0),
		"forest": forest,
		"wood": surface.bind("wood", 512, _wood, 2.5),
		"rust": surface.bind("rust", 512, _rust, 1.8),
		"bark": surface.bind("bark", 512, _bark, 5.0),
		"concrete": surface.bind("concrete", 512, _concrete, 1.6),
		"fir_branch": fir_branch, "leaves": leaves, "grass": grass,
		"cookie": cookie, "soft_dot": soft_dot, "noise": noise_tile,
	}
	for j: String in jobs:
		if only.is_empty() or j in only:
			jobs[j].call()
	print("Текстуры готовы за %.1f с" % ((Time.get_ticks_msec() - t) / 1000.0))
	quit()

# ------------------------------------------------------------ бесшовные поверхности

## fn(u, v) -> Color: rgb — цвет, a — высота для карты нормалей.
func surface(tex: String, size: int, fn: Callable, bump: float) -> void:
	var rows: Array = []
	rows.resize(size)
	var job := func(y: int) -> void:
		var row := PackedColorArray()
		row.resize(size)
		for x in size:
			row[x] = fn.call(float(x) / size, float(y) / size)
		rows[y] = row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, size))
	var a_rows: Array = []
	var n_rows: Array = []
	a_rows.resize(size)
	n_rows.resize(size)
	var job2 := func(y: int) -> void:
		var ab := PackedByteArray()
		var nb := PackedByteArray()
		ab.resize(size * 3)
		nb.resize(size * 3)
		var up: PackedColorArray = rows[posmod(y - 1, size)]
		var me: PackedColorArray = rows[y]
		var dn: PackedColorArray = rows[(y + 1) % size]
		var k := bump * size / 512.0
		for x in size:
			var c := me[x]
			ab[x * 3] = clampi(int(c.r * 255.0), 0, 255)
			ab[x * 3 + 1] = clampi(int(c.g * 255.0), 0, 255)
			ab[x * 3 + 2] = clampi(int(c.b * 255.0), 0, 255)
			var dx := (me[(x + 1) % size].a - me[posmod(x - 1, size)].a) * k
			var dy := (dn[x].a - up[x].a) * k
			var n := Vector3(-dx, dy, 1.0).normalized()
			nb[x * 3] = int((n.x * 0.5 + 0.5) * 255.0)
			nb[x * 3 + 1] = int((n.y * 0.5 + 0.5) * 255.0)
			nb[x * 3 + 2] = int((n.z * 0.5 + 0.5) * 255.0)
		a_rows[y] = ab
		n_rows[y] = nb
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job2, size))
	save(join(a_rows), size, size, Image.FORMAT_RGB8, tex + "_a", false)
	save(join(n_rows), size, size, Image.FORMAT_RGB8, tex + "_n", true)

func join(rows: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for r: PackedByteArray in rows: out.append_array(r)
	return out

## Сколотые грани: у каждой ячейки своя высота и свой наклон. Возвращает (высота, расстояние до края, случайное).
func _facet(u: float, v: float, px: int, py: int, s: int) -> Vector3:
	var x := u * px
	var y := v * py
	var xi := floori(x)
	var yi := floori(y)
	var f1 := 9.0
	var f2 := 9.0
	var best := 0
	var off := Vector2.ZERO
	for j in range(-1, 2):
		for i in range(-1, 2):
			var h := PN.hash2(posmod(xi + i, px), posmod(yi + j, py), s)
			var d := Vector2(xi + i + (h & 1023) / 1023.0 - x, yi + j + ((h >> 10) & 1023) / 1023.0 - y)
			var l := absf(d.x) * 0.75 + absf(d.y) + (d.x * d.x + d.y * d.y) * 0.5
			if l < f1:
				f2 = f1
				f1 = l
				best = h
				off = d
			elif l < f2:
				f2 = l
	var dir := PN.G[(best >> 4) & 15]
	return Vector3(((best >> 20) & 255) / 255.0 + off.dot(dir) * 0.9, f2 - f1, ((best >> 12) & 255) / 255.0)

func _rock(u: float, v: float) -> Color:
	var wx := PN.fbm(u, v, 4, 4, 4, 5) * 0.09
	var wy := PN.fbm(u, v, 4, 4, 4, 9) * 0.09
	var a := _facet(u + wx, v + wy, 4, 6, 21)
	var b := _facet(u + wx * 0.8, v - wy * 0.8, 9, 14, 22)
	var c3 := _facet(u - wx * 0.6, v + wy * 0.6, 23, 31, 23)
	var ridge := PN.ridged(u + wy, v + wx, 5, 7, 4, 11)
	var fine := PN.fbm(u, v, 40, 40, 4, 41)
	var h := 0.30 * a.x + 0.24 * b.x + 0.12 * c3.x + 0.22 * ridge + 0.10 * fine
	var edge := smoothstep(0.0, 0.10, a.y) * smoothstep(0.0, 0.07, b.y + 0.02)
	h -= (1.0 - edge) * 0.05
	var stain := smoothstep(-0.02, 0.32, PN.fbm(u, v, 3, 3, 4, 77))
	var vein := smoothstep(0.66, 0.84, PN.ridged(u + wy, v + wx, 2, 3, 4, 90))
	var l := clampf(0.20 + h * 0.55 + fine * 0.22 + (b.z - 0.5) * 0.10, 0.05, 1.0)
	var c := Color(0.60, 0.575, 0.54) * l
	c = c.lerp(Color(0.52, 0.36, 0.235) * l * 1.15, stain * 0.5)
	c = c.lerp(Color(0.10, 0.10, 0.115) * (0.7 + fine), vein * 0.6)
	c = c * lerpf(0.68, 1.0, edge)
	c.a = h
	return c

func _gravel(u: float, v: float) -> Color:
	var base := PN.fbm(u, v, 6, 6, 5, 3)
	var fine := PN.fbm(u, v, 48, 48, 3, 4)
	var h := 0.35 + base * 0.35 + fine * 0.12
	var c := Color(0.255, 0.205, 0.155) * (0.85 + base * 0.9 + fine * 0.5)
	for layer: Array in [[46, 0.45, 0.10, 31], [22, 0.34, 0.2, 32], [9, 0.22, 0.38, 33]]:
		var wob := PN.fbm(u, v, int(layer[0]) * 2, int(layer[0]) * 2, 2, 60) * 0.35 / float(layer[0])
		var w := PN.worley(u + wob, v - wob, layer[0], layer[0], layer[3])
		var keep := fposmod(w.z * 7.31, 1.0)
		if keep < layer[1]:
			var rad := 0.28 + 0.26 * w.z
			var dome := 1.0 - w.x / rad
			if dome > 0.0:
				var bump := sqrt(dome) * float(layer[2])
				var tone := 0.55 + 0.75 * fposmod(w.z * 13.7, 1.0)
				var stone := Color(0.40, 0.37, 0.34).lerp(Color(0.38, 0.30, 0.23), fposmod(w.z * 5.1, 1.0)) * tone * (0.72 + 0.4 * minf(dome * 2.0, 1.0) + fine * 0.5)
				var k := smoothstep(0.0, 0.12, dome)
				c = c.lerp(stone, k)
				h = lerpf(h, 0.45 + bump, k)
			elif dome > -0.25:
				c = c * lerpf(0.62, 1.0, clampf(-dome * 4.0, 0.0, 1.0))
	c.a = h
	return c

func forest() -> void:
	# Лесная подстилка: земля, мох и тысячи хвоинок, которые переходят через край текстуры.
	const S := 1024
	seed(21)
	var rows: Array = []
	rows.resize(S)
	var job := func(y: int) -> void:
		var row := PackedColorArray()
		row.resize(S)
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var base := PN.fbm(u, v, 5, 5, 5, 13)
			var fine := PN.fbm(u, v, 60, 60, 2, 14)
			var moss := smoothstep(-0.02, 0.22, PN.fbm(u, v, 4, 4, 4, 19))
			var c := Color(0.19, 0.145, 0.10) * (0.85 + base + fine * 0.6)
			c = c.lerp(Color(0.12, 0.155, 0.065) * (0.9 + base * 1.2 + fine * 1.2), moss * 0.8)
			c.a = 0.3 + base * 0.4 + moss * 0.1 + fine * 0.2
			row[x] = c
		rows[y] = row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, S))
	var px := PackedColorArray()
	for r: PackedColorArray in rows: px.append_array(r)
	for i in 11000:
		var x := randf() * S
		var y := randf() * S
		var ang := randf() * TAU
		var bend := randf_range(-0.012, 0.012)
		var g := randf_range(0.55, 1.35)
		var col := (Color(0.36, 0.245, 0.135) if randf() < 0.72 else Color(0.20, 0.22, 0.10)) * g
		var lift := 0.35 + 0.25 * i / 11000.0
		for k in int(randf_range(18.0, 46.0)):
			var ix := posmod(int(x), S)
			var iy := posmod(int(y), S)
			for o in 2:
				var j := iy * S + (ix + o) % S
				var c := px[j].lerp(col, 0.85 if o == 0 else 0.45)
				c.a = maxf(px[j].a, lift if o == 0 else lift - 0.05)
				px[j] = c
			ang += bend
			x += cos(ang)
			y += sin(ang)
	surface("forest", S, func(u: float, v: float) -> Color: return px[int(v * S + 0.5) % S * S + int(u * S + 0.5) % S], 3.0)

func _wood(u: float, v: float) -> Color:
	# Волокна идут вдоль u.
	var warp := PN.fbm(u, v, 2, 6, 4, 3) * 0.055
	var w := PN.worley(u, v, 2, 3, 71)
	var knot := smoothstep(0.24, 0.0, w.x) if w.z > 0.55 else 0.0
	var vv := v + warp * 0.35 + knot * 0.03
	var grain := PN.fbm(u, vv, 2, 48, 3, 8)
	var rings := 0.5 + 0.5 * sin((vv * 14.0 + PN.fbm(u, v, 2, 5, 3, 12) * 0.7) * TAU)
	var pore := smoothstep(0.18, 0.42, PN.fbm(u, vv, 5, 120, 2, 14))
	var l := 0.72 + grain * 0.75 + rings * 0.14 - pore * 0.32
	var c := Color(0.375, 0.300, 0.225) * l
	c = c.lerp(Color(0.36, 0.34, 0.31) * l, smoothstep(-0.15, 0.35, PN.fbm(u, v, 2, 3, 4, 33)) * 0.65)
	c = c.lerp(Color(0.10, 0.065, 0.04), knot * 0.8)
	c.a = 0.5 + grain * 0.5 - pore * 0.35 + rings * 0.08 - knot * 0.1
	return c

func _rust(u: float, v: float) -> Color:
	# Светлый металл: цвет краски задаёт материал, здесь только грязь и ржавчина.
	var n := PN.fbm(u, v, 4, 4, 6, 5)
	var fine := PN.fbm(u, v, 40, 40, 3, 6)
	var drip := PN.fbm(u, v, 14, 2, 4, 7)
	var r := smoothstep(0.02, 0.42, n + drip * 0.35 + fine * 0.16) * 0.85
	var c := Color(0.64, 0.64, 0.625) * (0.92 + fine * 0.35 + n * 0.25)
	var rust := Color(0.40, 0.235, 0.135).lerp(Color(0.26, 0.165, 0.11), clampf(0.5 + fine * 2.0, 0.0, 1.0)) * (0.9 + fine)
	c = c.lerp(rust, r)
	c.a = 0.5 - r * 0.12 + fine * 0.25 * (0.3 + r)
	return c

func _bark(along: float, around: float) -> Color:
	# Трещины и складки коры идут вдоль ствола, а ствол лежит вдоль along.
	var u := around
	var v := along
	var warp := PN.fbm(u, v, 4, 3, 4, 2) * 0.09
	var r := PN.ridged(u + warp, v, 9, 3, 4, 4)
	var plate := PN.worley(u + warp, v, 8, 5, 6)
	var crack := smoothstep(0.02, 0.24, plate.y - plate.x)
	var h := r * 0.6 + crack * 0.35
	var l := 0.35 + h * 0.8
	var c := Color(0.235, 0.190, 0.150) * l
	c = c.lerp(Color(0.18, 0.205, 0.125) * l, smoothstep(0.05, 0.3, PN.fbm(u, v, 3, 3, 4, 8)) * 0.5)
	c.a = h
	return c

func _concrete(u: float, v: float) -> Color:
	var n := PN.fbm(u, v, 4, 4, 6, 15)
	var fine := PN.fbm(u, v, 60, 60, 2, 16)
	var w := PN.worley(u, v, 26, 26, 17)
	var pit := smoothstep(0.16, 0.06, w.x) if w.z > 0.7 else 0.0
	var c := Color(0.47, 0.455, 0.43) * (0.85 + n * 0.8 + fine * 0.25) * (1.0 - pit * 0.55)
	c.a = 0.5 + n * 0.25 + fine * 0.2 - pit * 0.5
	return c

# ------------------------------------------------------------ растения (с прозрачностью)

var _img: Image

func dab(x: float, y: float, r: float, col: Color) -> void:
	for j in range(floori(y - r - 1), ceili(y + r + 1) + 1):
		for i in range(floori(x - r - 1), ceili(x + r + 1) + 1):
			if i < 0 or j < 0 or i >= _img.get_width() or j >= _img.get_height():
				continue
			var a := clampf(r + 0.5 - Vector2(i + 0.5 - x, j + 0.5 - y).length(), 0.0, 1.0)
			if a <= 0.0:
				continue
			var o := _img.get_pixel(i, j)
			var oa := maxf(o.a, a)
			var m := o.lerp(col, a) if o.a > 0.0 else col
			_img.set_pixel(i, j, Color(m.r, m.g, m.b, oa))

func stroke(a: Vector2, b: Vector2, ra: float, rb: float, ca: Color, cb: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 0.8))
	for i in n + 1:
		var t := float(i) / n
		dab(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t), lerpf(ra, rb, t), ca.lerp(cb, t))

func fir_branch() -> void:
	seed(11)
	_img = Image.create(512, 256, false, Image.FORMAT_RGBA8)
	var twig := func(a: Vector2, dir: Vector2, length: float) -> void:
		var end := a + dir * length
		var side := dir.orthogonal()
		var count := int(length / 2.6)
		for i in count:
			var t := float(i) / count
			var p := a.lerp(end, t)
			for s: float in [-1.0, 1.0]:
				var nd := (dir * randf_range(0.5, 0.9) + side * s).normalized()
				var l := randf_range(9.0, 15.0) * (1.0 - t * 0.45)
				var g := randf_range(0.7, 1.25)
				stroke(p, p + nd * l, 1.0, 0.5, Color(0.055, 0.10, 0.045) * g, Color(0.12, 0.20, 0.085) * g)
		stroke(a, end, 1.6, 0.7, Color(0.13, 0.09, 0.055), Color(0.10, 0.10, 0.05))
	for i in 23:
		var t := i / 23.0
		var base := Vector2(16.0 + t * 440.0, 128.0 + sin(t * 3.0) * 5.0)
		for s: float in [-1.0, 1.0]:
			var ang := deg_to_rad(randf_range(42.0, 58.0)) * s
			twig.call(base, Vector2.from_angle(ang), (108.0 * (1.0 - t * 0.78)) * randf_range(0.82, 1.05))
	twig.call(Vector2(2, 128), Vector2(1, 0.01).normalized(), 496.0)
	stroke(Vector2(0, 128), Vector2(480, 131), 4.0, 1.0, Color(0.14, 0.10, 0.065), Color(0.10, 0.09, 0.05))
	bleed()
	save_image(_img, "fir_branch", false)

func leaves() -> void:
	seed(5)
	_img = Image.create(512, 512, false, Image.FORMAT_RGBA8)
	for i in 9:
		var a := Vector2(256, 500)
		var ang := deg_to_rad(randf_range(-155.0, -25.0))
		stroke(a, a + Vector2.from_angle(ang) * randf_range(220.0, 420.0), 3.0, 1.0, Color(0.13, 0.095, 0.06), Color(0.12, 0.10, 0.06))
	for i in 150:
		var ang := deg_to_rad(randf_range(-170.0, -10.0))
		var c := Vector2(256, 470) + Vector2.from_angle(ang) * randf_range(60.0, 430.0) * Vector2(0.62, 1.0)
		if c.x < 30 or c.x > 482 or c.y < 30: continue
		var d := Vector2.from_angle(ang + randf_range(-0.9, 0.9))
		var l := randf_range(20.0, 34.0)
		var g := randf_range(0.55, 1.2)
		var col := Color(0.10, 0.155, 0.06).lerp(Color(0.20, 0.18, 0.07), randf() * 0.5) * g
		for k in 22:
			var t := k / 21.0
			dab(c.x + d.x * l * (t - 0.5) * 1.6, c.y + d.y * l * (t - 0.5) * 1.6, sin(t * PI) ** 0.8 * l * 0.36 + 0.3, col * (0.9 + 0.2 * t))
		stroke(c - d * l * 0.75, c + d * l * 0.7, 0.8, 0.5, col * 1.5, col * 1.4)
	bleed()
	save_image(_img, "leaves", false)

func grass() -> void:
	seed(3)
	_img = Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for i in 46:
		var x := randf_range(40.0, 216.0)
		var lean := (x - 128.0) * 0.45 + randf_range(-34.0, 34.0)
		var hgt := randf_range(90.0, 235.0)
		var g := randf_range(0.6, 1.2)
		var c0 := Color(0.055, 0.075, 0.03) * g
		var c1 := Color(0.17, 0.20, 0.08).lerp(Color(0.33, 0.27, 0.13), randf()) * g
		var prev := Vector2(x, 256)
		for k in range(1, 13):
			var t := k / 12.0
			var p := Vector2(x + lean * t * t, 256.0 - hgt * t)
			stroke(prev, p, 2.7 * (1.0 - (t - 0.08)), 2.7 * (1.0 - t) + 0.3, c0.lerp(c1, t), c0.lerp(c1, t))
			prev = p
	bleed()
	save_image(_img, "grass", false)

## Прозрачные места закрашиваем похожим цветом, иначе вдали по краям листьев видна тёмная кайма.
func bleed() -> void:
	var avg := Color(0, 0, 0)
	var n := 0
	for y in range(0, _img.get_height(), 2):
		for x in range(0, _img.get_width(), 2):
			var c := _img.get_pixel(x, y)
			if c.a > 0.5:
				avg += c
				n += 1
	avg /= maxf(n, 1)
	for y in _img.get_height():
		for x in _img.get_width():
			var c := _img.get_pixel(x, y)
			if c.a <= 0.0:
				_img.set_pixel(x, y, Color(avg.r, avg.g, avg.b, 0.0))

# ------------------------------------------------------------ служебные

func cookie() -> void:
	# Пятно фонарика: яркий центр, кольца от отражателя и грязь на стекле.
	_img = Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var p := Vector2(x - 127.5, y - 127.5) / 127.5
			var r := p.length()
			var l := smoothstep(1.0, 0.80, r) * (0.42 + 0.72 * exp(-r * r * 7.0))
			l *= 1.0 + 0.10 * sin(r * 34.0) * smoothstep(0.1, 0.5, r)
			l *= 0.92 + 0.28 * PN.fbm(x / 256.0, y / 256.0, 4, 4, 4, 2)
			_img.set_pixel(x, y, Color(l, l * 0.985, l * 0.95).clamp())
	save_image(_img, "cookie", false)

func soft_dot() -> void:
	_img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			_img.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.0, r) ** 1.5))
	save_image(_img, "soft_dot", false)

func noise_tile() -> void:
	# r — крупный шум, g — мелкий, b — ячейки. Используют шейдеры существ, неба и интерфейса.
	var rows: Array = []
	rows.resize(256)
	var job := func(y: int) -> void:
		var b := PackedByteArray()
		b.resize(256 * 3)
		for x in 256:
			var u := x / 256.0
			var v := y / 256.0
			b[x * 3] = clampi(int((0.5 + PN.fbm(u, v, 4, 4, 5, 1) * 0.95) * 255.0), 0, 255)
			b[x * 3 + 1] = clampi(int((0.5 + PN.fbm(u, v, 24, 24, 3, 2) * 1.1) * 255.0), 0, 255)
			var w := PN.worley(u, v, 14, 14, 3)
			b[x * 3 + 2] = clampi(int((w.y - w.x) * 255.0), 0, 255)
		rows[y] = b
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, 256))
	save(join(rows), 256, 256, Image.FORMAT_RGB8, "noise", false)

func save(data: PackedByteArray, w: int, h: int, fmt: Image.Format, tex: String, normal: bool) -> void:
	save_image(Image.create_from_data(w, h, false, fmt, data), tex, normal)

func save_image(img: Image, tex: String, normal: bool) -> void:
	var path := OUT + tex + ".png"
	img.save_png(path)
	var f := FileAccess.open(path + ".import", FileAccess.WRITE)
	f.store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[deps]\n\nsource_file=\"%s\"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\ncompress/normal_map=%d\nmipmaps/generate=true\ndetect_3d/compress_to=0\n" % [path, 1 if normal else 2])
