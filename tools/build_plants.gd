extends SceneTree
## Ели, сухие деревья, кусты, трава и камни -> assets/meshes/*.res

const FOL := "res://assets/materials/"

func _init() -> void:
	fir("fir_1", 11.0, 1)
	fir("fir_2", 14.5, 2)
	fir("fir_3", 8.0, 3)
	dead("dead_1", 7.5, 4)
	dead("dead_2", 5.5, 9)
	bush("bush", 6)
	grass("grass", 7)
	for i in 3: rock("rock_%d" % (i + 1), 10 + i)
	fallen()
	print("растения готовы")
	quit()

## Полоса-ветка: рисунок идёт от основания (u = 0) к кончику (u = 1).
func card(kit: MeshKit, mat: String, base: Vector3, dir: Vector3, side: Vector3, length: float, width: float, droop: float, shade: Vector2, sway: Vector2, bright: float, up: Vector3, parts := 3, down := Vector3.DOWN) -> void:
	var s := kit.st(mat)
	var pts: Array[Vector3] = []
	for i in parts + 1:
		var t := float(i) / parts
		pts.append(base + dir * length * t + down * droop * t * t)
	var n := (up + dir * 0.35).normalized()
	for i in parts:
		var t0 := float(i) / parts
		var t1 := float(i + 1) / parts
		var q := [
			[pts[i] - side * width * 0.5, Vector2(t0, 0), t0], [pts[i + 1] - side * width * 0.5, Vector2(t1, 0), t1],
			[pts[i + 1] + side * width * 0.5, Vector2(t1, 1), t1], [pts[i] + side * width * 0.5, Vector2(t0, 1), t0]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			var t: float = q[k][2]
			s.set_color(Color(lerpf(shade.x, shade.y, t), lerpf(sway.x, sway.y, t), bright))
			s.set_uv(q[k][1])
			s.set_normal(n)
			s.add_vertex(q[k][0])

func fir(name: String, h: float, sd: int) -> void:
	var kit := MeshKit.new(sd)
	var r := kit.rng
	kit.rod("bark", Vector3(0, -0.4, 0), Vector3(0, h * 0.5, 0), h * 0.017 + 0.05, h * 0.010 + 0.02, 9, Color(0.9, 0.9, 0.9), false)
	kit.rod("bark", Vector3(0, h * 0.5, 0), Vector3(0, h, 0), h * 0.010 + 0.02, 0.012, 6, Color(0.9, 0.9, 0.9), false)
	# Нижние сухие сучья.
	for i in 14:
		var y := r.randf_range(0.6, h * 0.24)
		var a := r.randf() * TAU
		var d := Vector3(cos(a), r.randf_range(-0.25, 0.15), sin(a))
		kit.rod("bark", Vector3(0, y, 0), Vector3(0, y, 0) + d * r.randf_range(0.3, 1.1), 0.022, 0.006, 4, Color(0.7, 0.7, 0.7), false)
	var y := h * 0.13
	while y < h * 0.985:
		var t := y / h
		var length := (pow(1.0 - t, 0.82) * h * 0.235 + 0.22) * r.randf_range(0.88, 1.1)
		var count := 7 if t < 0.6 else 5
		var phase := r.randf() * TAU
		for i in count:
			var a := phase + TAU * i / count + r.randf_range(-0.22, 0.22)
			var lift := lerpf(-0.12, 0.42, t) + r.randf_range(-0.08, 0.08)
			var dir := Vector3(cos(a), lift, sin(a)).normalized()
			var side := dir.cross(Vector3.UP).normalized()
			var l := length * r.randf_range(0.8, 1.12)
			var roll := side.rotated(dir, r.randf_range(-0.35, 0.35))
			card(kit, "fir", Vector3(0, y + r.randf_range(-0.12, 0.12), 0), dir, roll, l, l * 0.52, l * lerpf(0.26, 0.05, t), Vector2(0.05, 0.95), Vector2(0.02, 0.35 + t), r.randf_range(0.7, 1.0), Vector3.UP)
		y += lerpf(0.42, 0.24, t) * h / 11.0
	card(kit, "fir", Vector3(0, h * 0.93, 0), Vector3.UP, Vector3.RIGHT, h * 0.09, 0.3, 0.0, Vector2(0.6, 1.0), Vector2(1.0, 1.3), 1.0, Vector3.UP, 1)
	MeshKit.save_mesh(kit.commit(), name)

## Ель, которую валит буря, — две половины по месту распила. Ось ствола — Y от корней к макушке,
## «верх», когда дерево лежит, — Z.
func fallen() -> void:
	const L := Layout.TREE_LENGTH
	const CUT := Layout.TREE_CUT
	const R := Layout.TREE_RADIUS
	var bark := Color(0.92, 0.90, 0.88)
	var low := MeshKit.new(21)
	var r := low.rng
	low.rod("bark", Vector3(0, -0.15, 0), Vector3(0, 1.1, 0), 0.52, 0.43, 14, bark, false)
	low.rod("bark", Vector3(0, 1.1, 0), Vector3(0, CUT, 0), 0.43, R, 14, bark, false)
	_cut_face(low, Vector3(0, CUT, 0), Vector3.UP, R)
	# Вывороченные корни с землёй.
	for i in 34:
		var a := TAU * i / 34.0 + r.randf_range(-0.15, 0.15)
		var out := Vector3(cos(a), 0, sin(a))
		var l := r.randf_range(0.7, 1.45) * (0.75 if sin(a) < -0.3 else 1.0)
		var p0 := out * 0.30 + Vector3.UP * r.randf_range(-0.10, 0.45)
		var p1 := out * (0.35 + l * 0.5) + Vector3.UP * r.randf_range(-0.35, 0.10)
		var p2 := out * (0.35 + l) + Vector3.UP * r.randf_range(-0.75, 0.05) + Vector3(r.randf_range(-0.2, 0.2), 0, r.randf_range(-0.2, 0.2))
		var w := r.randf_range(0.035, 0.105)
		low.rod("bark", p0, p1, w, w * 0.62, 6, low.tint(Color(0.62, 0.52, 0.44)), false)
		low.rod("bark", p1, p2, w * 0.62, 0.008, 5, low.tint(Color(0.62, 0.52, 0.44)), false)
	for i in 40:
		var a := r.randf() * TAU
		var d := r.randf_range(0.1, 0.95)
		low.ball("plain", Vector3(cos(a) * d, r.randf_range(-0.40, 0.02), sin(a) * d), r.randf_range(0.10, 0.27), low.tint(Color(0.115, 0.078, 0.050), 0.3), 5, 8, Vector3(1.0, 0.62, 1.0))
	for i in 11:
		var a := r.randf() * TAU
		var y := r.randf_range(1.6, CUT - 0.4)
		var d := Vector3(cos(a), r.randf_range(0.1, 0.5), sin(a)).normalized()
		low.rod("bark", d * 0.25 + Vector3.UP * y, d * r.randf_range(0.55, 1.1) + Vector3.UP * y, 0.028, 0.008, 5, Color(0.7, 0.68, 0.66), false)
	MeshKit.save_mesh(low.commit(), "log_low")
	var top := MeshKit.new(22)
	r = top.rng
	top.rod("bark", Vector3(0, CUT, 0), Vector3(0, 9.0, 0), R, 0.21, 14, bark, false)
	top.rod("bark", Vector3(0, 9.0, 0), Vector3(0, L, 0), 0.21, 0.06, 9, bark, false)
	_cut_face(top, Vector3(0, CUT, 0), Vector3.DOWN, R)
	var y := CUT + 1.0
	while y < L - 0.1:
		var t := (y - CUT) / (L - CUT)
		var phase := r.randf() * TAU
		for i in 10:
			var a := phase + TAU * i / 10.0 + r.randf_range(-0.25, 0.25)
			var up := sin(a)
			# Снизу ветки подмяты стволом, сверху и по бокам торчат во всю длину.
			var l := lerpf(1.35, 2.95, smoothstep(0.0, 0.45, t)) * r.randf_range(0.78, 1.12) * (0.62 if up < -0.35 else 1.0)
			var dir := Vector3(cos(a), r.randf_range(0.10, 0.48), up).normalized()
			var side := dir.cross(Vector3(0, 0, 1)).normalized()
			if side.length() < 0.5: side = Vector3.RIGHT
			var roll := side.rotated(dir, r.randf_range(-0.5, 0.5))
			card(top, "fir", Vector3(0, y + r.randf_range(-0.12, 0.12), 0), dir, roll, l, l * 0.55, l * 0.20, Vector2(0.10, 0.95), Vector2(0.02, 0.30), r.randf_range(0.65, 1.0), Vector3(0, 0, 1), 3, Vector3(0, 0, -1))
			if i % 3 == 0: top.rod("bark", Vector3(0, y, 0), Vector3(0, y, 0) + dir * l * 0.7, 0.024, 0.006, 4, Color(0.7, 0.68, 0.66), false)
		y += 0.25
	MeshKit.save_mesh(top.commit(), "log_top")

## Свежий срез с годовыми кольцами.
func _cut_face(kit: MeshKit, at: Vector3, n: Vector3, radius: float) -> void:
	for i in 9:
		var q := 1.0 - i / 9.0
		var c := Color(0.86, 0.66, 0.42) if i % 2 == 0 else Color(0.70, 0.49, 0.28)
		kit.rod("plain", at + n * (i * 0.0016 - 0.004), at + n * (i * 0.0016), radius * q * 0.985, radius * q * 0.985, 20, c)

func dead(name: String, h: float, sd: int) -> void:
	var kit := MeshKit.new(sd)
	var c := Color(0.75, 0.74, 0.72)
	var grow := func(self_fn: Callable, a: Vector3, dir: Vector3, l: float, rad: float, depth: int) -> void:
		var parts := 3 if depth < 2 else 2
		var p := a
		var d := dir
		for i in parts:
			var r0 := rad * (1.0 - 0.22 * i)
			d = (d + Vector3(kit.rng.randf_range(-0.3, 0.3), kit.rng.randf_range(-0.05, 0.22), kit.rng.randf_range(-0.3, 0.3)) * (0.5 + depth * 0.25)).normalized()
			var q := p + d * l / parts
			kit.rod("bark", p, q, r0, r0 * 0.78, maxi(4, 8 - depth * 2), c, false)
			p = q
			if depth < 4 and i > 0 or depth in [1, 2]:
				for k in (2 if depth < 3 else 1):
					var side := Vector3(kit.rng.randf_range(-1, 1), kit.rng.randf_range(-0.1, 0.6), kit.rng.randf_range(-1, 1)).normalized()
					self_fn.call(self_fn, p, (d * 0.45 + side).normalized(), l * kit.rng.randf_range(0.38, 0.6), r0 * 0.55, depth + 1)
	grow.call(grow, Vector3(0, -0.3, 0), Vector3.UP, h, h * 0.028, 0)
	MeshKit.save_mesh(kit.commit(), name)

func bush(name: String, sd: int) -> void:
	var kit := MeshKit.new(sd)
	var r := kit.rng
	for ring: Array in [[7, 0.55, 1.75, 0.08], [7, 0.25, 1.9, 0.0], [5, 0.85, 1.35, 0.0], [4, 0.1, 1.7, 0.25]]:
		var phase := r.randf() * TAU
		for i in ring[0]:
			var a: float = phase + TAU * i / ring[0] + r.randf_range(-0.25, 0.25)
			var out := Vector3(cos(a), 0, sin(a))
			var dir := (Vector3.UP + out * float(ring[1]) * r.randf_range(0.8, 1.3)).normalized()
			var side := dir.cross(out.rotated(Vector3.UP, r.randf_range(0.4, 1.2))).normalized()
			var size: float = ring[2] * r.randf_range(0.85, 1.15)
			var base := out * r.randf_range(0.05, 0.4) + Vector3(0, float(ring[3]) - 0.06, 0)
			_leaf_card(kit, base, dir, side, size, r.randf_range(0.7, 1.05), (out + Vector3.UP).normalized())
	for i in 9:
		var a := r.randf() * TAU
		var d := Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6)
		kit.rod("bark", Vector3(0, -0.1, 0), d * r.randf_range(0.7, 1.3), 0.022, 0.006, 4, Color(0.7, 0.7, 0.7), false)
	MeshKit.save_mesh(kit.commit(), name)

## Карточка с листьями: на текстуре основание куста снизу.
func _leaf_card(kit: MeshKit, base: Vector3, dir: Vector3, side: Vector3, size: float, bright: float, n: Vector3) -> void:
	var s := kit.st("leaves")
	var q := [
		[base - side * size * 0.5, Vector2(0, 1), 0.0], [base - side * size * 0.5 + dir * size, Vector2(0, 0), 1.0],
		[base + side * size * 0.5 + dir * size, Vector2(1, 0), 1.0], [base + side * size * 0.5, Vector2(1, 1), 0.0]]
	for k: int in [0, 1, 2, 0, 2, 3]:
		var t: float = q[k][2]
		s.set_color(Color(lerpf(0.12, 1.0, t), t, bright))
		s.set_uv(q[k][1])
		s.set_normal(n)
		s.add_vertex(q[k][0])

func grass(name: String, sd: int) -> void:
	var kit := MeshKit.new(sd)
	var s := kit.st("grass")
	for i in 3:
		var a := PI * i / 3.0
		var side := Vector3(cos(a), 0, sin(a))
		var lean := side.cross(Vector3.UP) * kit.rng.randf_range(-0.12, 0.12)
		var q := [
			[-side * 0.42, Vector2(0, 1), 0.0], [-side * 0.46 + Vector3.UP * 0.62 + lean, Vector2(0, 0), 1.0],
			[side * 0.46 + Vector3.UP * 0.62 + lean, Vector2(1, 0), 1.0], [side * 0.42, Vector2(1, 1), 0.0]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			var t: float = q[k][2]
			s.set_color(Color(lerpf(0.25, 1.0, t), t, 0.8))
			s.set_uv(q[k][1])
			s.set_normal(Vector3.UP)
			s.add_vertex(q[k][0])
	MeshKit.save_mesh(kit.commit(), name)

func rock(name: String, sd: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	n.frequency = 0.55
	var n2 := FastNoiseLite.new()
	n2.seed = sd + 5
	n2.frequency = 0.8
	var c := 0.12
	var m := 26
	var v := PackedFloat32Array()
	var o := Vector3.ONE * -m * c * 0.5
	var planes: Array[Plane] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in 11:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1)).normalized()
		planes.append(Plane(d, rng.randf_range(0.62, 1.0)))
	for z in m:
		for y in m:
			for x in m:
				var p := o + Vector3(x, y, z) * c
				var d := p.length() - 1.15
				for pl in planes: d = maxf(d, pl.distance_to(p))
				d += n2.get_noise_3dv(p) * 0.12
				v.append(d)
	var r := SurfaceNets.build(v, m, m, m, o, c, true)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = r["v"]
	arr[Mesh.ARRAY_NORMAL] = r["n"]
	arr[Mesh.ARRAY_INDEX] = r["i"]
	var col := PackedColorArray()
	for q in r["v"].size():
		col.append(Color(clampf(0.75 + r["v"][q].y * 0.4, 0.35, 1.0), 0.0, 0.05, 0.0))
	arr[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, load("res://assets/materials/ground.tres"))
	MeshKit.save_mesh(mesh, name)
