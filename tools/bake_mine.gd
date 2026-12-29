extends SceneTree
## Вырубает шахту: сетка породы, столкновения и карта проходов для существа.
##   godot --headless --path . -s tools/bake_mine.gd
## Результат — assets/meshes/mine_rock.res (Mesh по кускам) и assets/meshes/mine_nav.res.

const CELL := 0.4
const N := 16                 # клеток в блоке
const CHUNK := 4              # блоков в одном куске для отрисовки
const RAIL_HW := 2.35
const RAIL_H := 3.35
const WALK_HW := 1.5
const WALK_H := 3.15

class Tube:
	var pts := PackedVector3Array()
	var hw := 0.0
	var h := 0.0
	var rail := false

var tubes: Array[Tube] = []
var rails := Rails.new()
var mutex := Mutex.new()
var results: Dictionary = {}

func _init() -> void:
	var t := Time.get_ticks_msec()
	setup()
	var blocks := find_blocks()
	print("блоков: ", blocks.size())
	var keys: Array = blocks.keys()
	var job := func(i: int) -> void:
		var r := mesh_block(keys[i], blocks[keys[i]])
		if not r.is_empty():
			mutex.lock()
			results[keys[i]] = r
			mutex.unlock()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, keys.size(), -1, true))
	print("порода: %.1f с" % ((Time.get_ticks_msec() - t) / 1000.0))
	save_chunks()
	print("всего: %.1f с" % ((Time.get_ticks_msec() - t) / 1000.0))
	quit()

func setup() -> void:
	for e in rails.edges.size():
		var tb := Tube.new()
		tb.hw = RAIL_HW
		tb.h = RAIL_H
		tb.rail = true
		for i in range(0, rails.edges[e].pts.size(), 2):
			var p := rails.edges[e].pts[i]
			if p.z < -33.0:
				tb.pts.append(p)
		tb.pts.append(rails.edges[e].pts[-1])
		tubes.append(tb)
	for spec: Array in Layout.PASSAGES:
		var curve := Curve3D.new()
		var ctrl: Array[Vector3] = []
		for p: Variant in spec:
			ctrl.append(rails.position(p[0], rails.length(p[0]) * float(p[1])) if p is Array else p)
		for i in ctrl.size():
			var d := (ctrl[mini(i + 1, ctrl.size() - 1)] - ctrl[maxi(i - 1, 0)]) * 0.22
			d.y = 0.0
			curve.add_point(ctrl[i], -d, d)
		var tb := Tube.new()
		tb.hw = WALK_HW
		tb.h = WALK_H
		var l := curve.get_baked_length()
		for i in int(l) + 1:
			tb.pts.append(curve.sample_baked(l * i / int(l), true))
		tubes.append(tb)

## Блоки сетки, рядом с которыми что-то проходит: блок -> [участки туннелей, залы].
func find_blocks() -> Dictionary:
	var size := N * CELL
	var out := {}
	var touch := func(aabb: AABB, kind: int, value: Variant) -> void:
		var lo := (aabb.position / size).floor()
		var hi := (aabb.end / size).floor()
		for z in range(int(lo.z), int(hi.z) + 1):
			for y in range(int(lo.y), int(hi.y) + 1):
				for x in range(int(lo.x), int(hi.x) + 1):
					var k := Vector3i(x, y, z)
					if not out.has(k):
						out[k] = [{}, {}]
					out[k][kind][value] = true
	for ti in tubes.size():
		var tb := tubes[ti]
		for i in tb.pts.size() - 1:
			var box := AABB(tb.pts[i], Vector3.ZERO).expand(tb.pts[i + 1])
			box.position -= Vector3(tb.hw + 1.6, 1.6, tb.hw + 1.6)
			box.size += Vector3(tb.hw * 2 + 3.2, tb.h + 3.2, tb.hw * 2 + 3.2)
			touch.call(box, 0, Vector2i(ti, i))
	for ci in Layout.CHAMBERS.size():
		var c: Dictionary = Layout.CHAMBERS[ci]
		var r: Vector3 = c["r"]
		touch.call(AABB(Vector3(c["pos"]) - Vector3(r.x + 2, 2.6, r.z + 2), Vector3(r.x * 2 + 4, r.y + 5.2, r.z * 2 + 4)), 1, ci)
	# Склон у входа в шахту тоже строим здесь, чтобы устье врезалось в холм без щелей.
	for z in range(-7, -4):
		for y in range(-1, 2):
			for x in range(-2, 2):
				var k := Vector3i(x, y, z)
				if not out.has(k):
					out[k] = [{}, {}]
	return out

## Поле расстояний для одного блока. У каждого блока свои копии данных и шума:
## общие объекты заставляли бы потоки ждать друг друга.
class Field extends RefCounted:
	var n1 := FastNoiseLite.new()
	var n2 := FastNoiseLite.new()
	var n3 := FastNoiseLite.new()
	var seg := PackedFloat32Array()      # по 7 чисел: ax ay az ex ey ez 1/len2
	var tub := PackedFloat32Array()      # по 6 чисел: начало, конец, hw, h, rail, запас
	var hall := PackedFloat32Array()     # по 7 чисел: x y z rx ry rz pool
	var rail_u := 9.0
	var floor_y := 0.0

	func _init(owner: Object, info: Array) -> void:
		n1.seed = 7
		n1.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n1.frequency = 0.16
		n1.fractal_octaves = 2
		n2.seed = 19
		n2.noise_type = FastNoiseLite.TYPE_CELLULAR
		n2.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n2.frequency = 0.33
		n2.fractal_type = FastNoiseLite.FRACTAL_NONE
		n3.seed = 40
		n3.frequency = 0.55
		n3.fractal_octaves = 2
		var by_tube := {}
		for s: Vector2i in info[0]:
			if not by_tube.has(s.x):
				by_tube[s.x] = []
			by_tube[s.x].append(s.y)
		for ti: int in by_tube:
			var ids: Array = by_tube[ti]
			ids.sort()
			var tb: Tube = owner.tubes[ti]
			var from := seg.size() / 7
			for i in range(maxi(ids[0] - 1, 0), mini(ids[-1] + 1, tb.pts.size() - 2) + 1):
				var a := tb.pts[i]
				var e := tb.pts[i + 1] - a
				seg.append_array([a.x, a.y, a.z, e.x, e.y, e.z, 1.0 / maxf(e.x * e.x + e.z * e.z, 1e-6)])
			tub.append_array([from, seg.size() / 7, tb.hw, tb.h, 1.0 if tb.rail else 0.0, 0.0])
		for ci: int in info[1]:
			var c: Dictionary = Layout.CHAMBERS[ci]
			var o: Vector3 = c["pos"]
			var r: Vector3 = c["r"]
			hall.append_array([o.x, o.y, o.z, r.x, r.y, r.z, 1.0 if c["name"] == "Затопленный забой" else 0.0])

	static func smin(a: float, b: float, k: float) -> float:
		var h := maxf(k - absf(a - b), 0.0) / k
		return minf(a, b) - h * h * k * 0.25

	## Меньше нуля — внутри шахты. Заодно запоминает rail_u (до рельсов) и floor_y (высоту пола).
	func sdf(p: Vector3) -> float:
		var d := 99.0
		var fw := 0.0
		var fs := 0.0
		var rough := 0.0
		var pool := 0.0
		var px := p.x
		var py := p.y
		var pz := p.z
		rail_u = 9.0
		for g in range(0, tub.size(), 6):
			var best := 1e9
			var by := 0.0
			for i in range(int(tub[g]) * 7, int(tub[g + 1]) * 7, 7):
				var qx := px - seg[i]
				var qz := pz - seg[i + 2]
				var ex := seg[i + 3]
				var ez := seg[i + 5]
				var t := clampf((qx * ex + qz * ez) * seg[i + 6], 0.0, 1.0)
				qx -= ex * t
				qz -= ez * t
				var q := qx * qx + qz * qz
				if q < best:
					best = q
					by = seg[i + 1] + seg[i + 4] * t
			var hw := tub[g + 2]
			var th := tub[g + 3]
			var u := sqrt(best)
			var ry := th * 0.62
			var x := u / hw
			var y := (py - by - th * 0.38) / ry
			x *= x
			y *= y
			var di := (lerpf(sqrt(x + y), sqrt(sqrt(x * x + y * y)), 0.45) - 1.0) * minf(hw, ry)
			var w := exp(-3.0 * clampf(di, -2.0, 4.0))
			fw += w
			fs += w * by
			if tub[g + 4] > 0.5:
				rough += w * 0.36
				rail_u = minf(rail_u, u)
			else:
				rough += w * 0.24
			d = smin(d, di, 0.9)
		for g in range(0, hall.size(), 7):
			var ry := hall[g + 4]
			var ox := (px - hall[g]) / hall[g + 3]
			var oy := (py - hall[g + 1] - ry * 0.3) / (ry * 0.7)
			var oz := (pz - hall[g + 2]) / hall[g + 5]
			var di := (sqrt(ox * ox + oy * oy + oz * oz) - 1.0) * minf(hall[g + 3], ry * 0.8)
			var w := exp(-3.0 * clampf(di, -2.0, 4.0))
			fw += w
			fs += w * hall[g + 1]
			rough += w * 0.62
			if hall[g + 6] > 0.5:
				pool = smoothstep(0.98, 0.75, sqrt(ox * ox + oz * oz))
			d = smin(d, di, 1.1)
		if fw <= 0.0:
			floor_y = py - 99.0
			return 99.0
		floor_y = fs / fw
		rough /= fw
		var wall := smoothstep(-0.1, 1.0, py - floor_y)
		d += n1.get_noise_3d(px, py, pz) * rough * 1.9 * (0.4 + 0.6 * wall)
		if wall > 0.0:
			d += (0.42 - n2.get_noise_3d(px, py, pz) * 0.9) * rough * 0.55 * wall
			d += n3.get_noise_3d(px, py, pz) * 0.16 * wall
		# Пол ровный, у рельсов — идеально ровный, чтобы шпалы не проваливались.
		var free := smoothstep(0.8, 1.9, rail_u)
		if free > 0.0:
			floor_y += n3.get_noise_2d(px * 1.3, pz * 1.3) * 0.10 * free
			floor_y -= pool * smoothstep(2.0, 4.2, rail_u) * 0.85
		var fl := floor_y - py
		var h := maxf(0.35 - absf(d - fl), 0.0) / 0.35
		return maxf(d, fl) + h * h * 0.0875

func mesh_block(key: Vector3i, info: Array) -> Dictionary:
	var f := Field.new(self, info)
	var origin := Vector3(key) * N * CELL
	# Сначала грубая сетка: точный расчёт нужен только рядом со стенами.
	var c := N / 2 + 2
	var coarse := PackedFloat32Array()
	coarse.resize(c * c * c)
	var close := false
	for z in c:
		for y in c:
			for x in c:
				var d := _solid(f, origin + Vector3(x, y, z) * CELL * 2.0)
				coarse[(z * c + y) * c + x] = d
				if absf(d) < 1.6: close = true
	if not close:
		return {}
	var m := N + 2
	var v := PackedFloat32Array()
	v.resize(m * m * m)
	var i := 0
	var neg := 0
	for z in m:
		for y in m:
			for x in m:
				var d: float
				if (x | y | z) & 1 == 0:
					d = coarse[((z >> 1) * c + (y >> 1)) * c + (x >> 1)]
				else:
					var o := ((z >> 1) * c + (y >> 1)) * c + (x >> 1)
					var far := coarse[o + (x & 1) + (y & 1) * c + (z & 1) * c * c]
					var here := coarse[o]
					if (here > 1.5 and far > 1.5) or (here < -1.5 and far < -1.5):
						d = here
					else:
						d = _solid(f, origin + Vector3(x, y, z) * CELL)
				v[i] = d
				if d < 0.0: neg += 1
				i += 1
	if neg == 0 or neg == v.size():
		return {}
	var r := SurfaceNets.build(v, m, m, m, origin, CELL)
	if r["i"].is_empty():
		return {}
	var col := PackedColorArray()
	for q in r["v"].size():
		var p: Vector3 = r["v"][q]
		var n: Vector3 = r["n"][q]
		var near := -f.sdf(p + n * 0.7) / 0.7
		var far := -f.sdf(p + n * 1.7) / 1.7
		var up := p.y - f.floor_y
		var inside := f.sdf(p)
		var outside := 1.0 if p.y > -1.5 and inside > 0.12 and absf(Terrain.height(p.x, p.z) - p.y) < 0.35 else 0.0
		var ao := clampf(minf(near * 0.75 + 0.3, far * 0.6 + 0.45), 0.12, 1.0)
		var wet := smoothstep(0.0, 0.45, f.n1.get_noise_3dv(p * 0.45 + Vector3(80, 0, 0)))
		if p.z < -190.0 and p.x < -84.0:
			wet = maxf(wet, 0.85)
		var ground := maxf(outside, smoothstep(0.7, 0.2, up))
		col.append(Color(lerpf(ao, 1.0, outside), wet * (1.0 - outside), ground, outside * (1.0 - Terrain.path_mask(p.x, p.z))))
	r["c"] = col
	return r

func _solid(f: Field, p: Vector3) -> float:
	var d := f.sdf(p)
	if p.y > -1.5:
		# Устье: туннель открывается в склон холма.
		d = minf(d, Terrain.height(p.x, p.z) - p.y)
	return d

func save_chunks() -> void:
	var groups := {}
	for k: Vector3i in results:
		var g := Vector3i(floori(k.x / float(CHUNK)), floori(k.y / float(CHUNK)), floori(k.z / float(CHUNK)))
		if not groups.has(g):
			groups[g] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		var dst: Dictionary = groups[g]
		var src: Dictionary = results[k]
		var base: int = dst["v"].size()
		dst["v"].append_array(src["v"])
		dst["n"].append_array(src["n"])
		dst["c"].append_array(src["c"])
		var idx: PackedInt32Array = src["i"]
		for q in idx.size():
			idx[q] += base
		dst["i"].append_array(idx)
	var root := Node3D.new()
	root.name = "Rock"
	var tris := 0
	var faces := PackedVector3Array()
	var body := StaticBody3D.new()
	body.name = "RockBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var keys := groups.keys()
	keys.sort()
	for g: Vector3i in keys:
		var d: Dictionary = groups[g]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = d["v"]
		arr[Mesh.ARRAY_NORMAL] = d["n"]
		arr[Mesh.ARRAY_COLOR] = d["c"]
		arr[Mesh.ARRAY_INDEX] = d["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "Rock_%d_%d_%d" % [g.x, g.y, g.z]
		mi.mesh = mesh
		mi.material_override = load("res://assets/materials/ground.tres")
		root.add_child(mi)
		var f := PackedVector3Array()
		for q: int in d["i"]:
			f.append(d["v"][q])
		faces.append_array(f)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(f)
		var cs := CollisionShape3D.new()
		cs.name = "Shape_%d_%d_%d" % [g.x, g.y, g.z]
		cs.shape = shape
		body.add_child(cs)
		tris += d["i"].size() / 3
	root.add_child(body)
	for n in root.get_children():
		n.owner = root
		for m in n.get_children(): m.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print("кусков: %d, треугольников: %d, %s" % [groups.size(), tris, error_string(ResourceSaver.save(ps, "res://assets/meshes/mine_rock.scn", ResourceSaver.FLAG_COMPRESS))])
	var fa := FileAccess.open("user://mine_faces.bin", FileAccess.WRITE)
	fa.store_var(faces)
	root.free()
