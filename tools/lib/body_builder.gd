class_name BodyBuilder
extends RefCounted
## Лепит тело из мягких объёмов (поле расстояний), превращает его в сетку и сам
## привязывает вершины к костям. Кости в покое без поворота, перёд — это -Z.

class Prim:
	var bone := 0
	var a := Vector3.ZERO
	var ab := Vector3.ZERO
	var inv := 0.0
	var ra := 0.0
	var rb := 0.0
	var k := 0.05
	var sq := Vector3.ONE
	var sq_min := 1.0
	var color := Color.WHITE
	var carve := false
	var skin := true

var names: Array[String] = []
var parents: PackedInt32Array = []
var joints: PackedVector3Array = []
var prims: Array[Prim] = []
## Добавка к полю: рёбра, складки, кора. Вызывается с точкой, возвращает метры.
var bump := Callable()
var sigma := 0.022
var seam_ao := 0.10


func bone(name: String, parent: String, pos: Vector3) -> void:
	names.append(name)
	parents.append(names.find(parent) if parent != "" else -1)
	joints.append(pos)


## Пара одинаковых костей слева и справа. В именах «_l» — это +X (лево персонажа, смотрящего на -Z, — это -X).
func bone2(name: String, parent: String, pos: Vector3) -> void:
	for s: Array in [["_l", -1.0], ["_r", 1.0]]:
		var par := parent + str(s[0]) if names.has(parent + str(s[0])) else parent
		bone(name + str(s[0]), par, Vector3(pos.x * float(s[1]), pos.y, pos.z))


func flesh(b: String, a: Vector3, c: Vector3, ra: float, rb: float, color: Color, k := 0.05, sq := Vector3.ONE) -> Prim:
	var p := Prim.new()
	p.bone = names.find(b)
	assert(p.bone >= 0, "нет кости " + b)
	p.a = a
	p.ab = c - a
	p.inv = 1.0 / maxf(p.ab.length_squared(), 1e-9)
	p.ra = ra
	p.rb = rb
	p.k = k
	p.sq = sq
	p.sq_min = minf(sq.x, minf(sq.y, sq.z))
	p.color = color
	prims.append(p)
	return p


func flesh2(b: String, a: Vector3, c: Vector3, ra: float, rb: float, color: Color, k := 0.05, sq := Vector3.ONE) -> void:
	for s: Array in [["_l", -1.0], ["_r", 1.0]]:
		var m := Vector3(s[1], 1, 1)
		flesh(b + str(s[0]) if names.has(b + str(s[0])) else b, a * m, c * m, ra, rb, color, k, sq)


func carve(b: String, a: Vector3, c: Vector3, ra: float, rb: float, color: Color, k := 0.02, sq := Vector3.ONE) -> void:
	flesh(b, a, c, ra, rb, color, k, sq).carve = true


## Числа всех объёмов подряд: потоки читают свою копию и не мешают друг другу.
const F := 15

func _flatten() -> PackedFloat32Array:
	var d := PackedFloat32Array()
	for q in prims:
		d.append_array([q.a.x, q.a.y, q.a.z, q.ab.x, q.ab.y, q.ab.z, q.inv, q.ra, q.rb, q.k, q.sq.x, q.sq.y, q.sq.z, q.sq_min, 1.0 if q.carve else 0.0])
	return d


static func _dist(d: PackedFloat32Array, i: int, p: Vector3) -> float:
	var vx := p.x - d[i]
	var vy := p.y - d[i + 1]
	var vz := p.z - d[i + 2]
	var t := clampf((vx * d[i + 3] + vy * d[i + 4] + vz * d[i + 5]) * d[i + 6], 0.0, 1.0)
	vx = (vx - d[i + 3] * t) / d[i + 10]
	vy = (vy - d[i + 4] * t) / d[i + 11]
	vz = (vz - d[i + 5] * t) / d[i + 12]
	return (sqrt(vx * vx + vy * vy + vz * vz) - (d[i + 7] + (d[i + 8] - d[i + 7]) * t)) * d[i + 13]


## Поле расстояний по списку объёмов ids: меньше нуля — внутри тела.
func _field(data: PackedFloat32Array, ids: PackedInt32Array, p: Vector3) -> float:
	var d := 9.0
	for i in ids:
		var e := _dist(data, i, p)
		var k := data[i + 9]
		if data[i + 14] > 0.5:
			var h := maxf(k - absf(-e - d), 0.0) / k
			d = maxf(d, -e) + h * h * k * 0.25
		else:
			var h := maxf(k - absf(e - d), 0.0) / k
			d = minf(d, e) - h * h * k * 0.25
	if d < 0.09 and bump.is_valid():
		d += bump.call(p)
	return d


## Объёмы не дальше radius от точки: остальные на поле здесь не влияют.
func _near(data: PackedFloat32Array, p: Vector3, radius: float) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in range(0, data.size(), F):
		if _dist(data, i, p) < radius:
			ids.append(i)
	return ids


func build(cell: float, material: Material) -> ArrayMesh:
	var data := _flatten()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for q in prims:
		if q.carve: continue
		for e: Vector3 in [q.a, q.a + q.ab]:
			var r := Vector3.ONE * (maxf(q.ra, q.rb) * maxf(q.sq.x, maxf(q.sq.y, q.sq.z)) + cell * 3.0)
			lo = lo.min(e - r)
			hi = hi.max(e + r)
	# Сетка делится на кубики по B клеток; считаем только те, через которые проходит поверхность.
	const B := 6
	var bx := ceili((hi.x - lo.x) / cell / B)
	var by := ceili((hi.y - lo.y) / cell / B)
	var bz := ceili((hi.z - lo.z) / cell / B)
	var nx := bx * B
	var ny := by * B
	var nz := bz * B
	var half := B * 0.5 * cell
	var reach := half * 1.75
	var slabs: Array[PackedFloat32Array] = []
	slabs.resize(bz)
	var job := func(kz: int) -> void:
		var d: PackedFloat32Array = data.duplicate()
		var row := PackedFloat32Array()
		row.resize(nx * ny * B)
		for ky in by:
			for kx in bx:
				var c := lo + Vector3(kx * B, ky * B, kz * B) * cell + Vector3.ONE * (half - cell * 0.5)
				var ids := _near(d, c, reach + 0.12)
				var mid := _field(d, ids, c) if not ids.is_empty() else 9.0
				var skip := absf(mid) > reach + 0.03
				for z in B:
					for y in B:
						var w := (z * ny + ky * B + y) * nx + kx * B
						for x in B:
							row[w + x] = mid if skip else _field(d, ids, lo + Vector3(kx * B + x, ky * B + y, kz * B + z) * cell)
		slabs[kz] = row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, bz, -1, true))
	var v := PackedFloat32Array()
	for r in slabs: v.append_array(r)
	var m: Dictionary = SurfaceNets.build(v, nx, ny, nz, lo, cell, true)
	var pos: PackedVector3Array = m["v"]
	var count := pos.size()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bi := PackedInt32Array()
	var bw := PackedFloat32Array()
	nrm.resize(count)
	col.resize(count)
	uv.resize(count)
	uv2.resize(count)
	bi.resize(count * 4)
	bw.resize(count * 4)
	var owner := PackedInt32Array()
	var tint := PackedColorArray()
	for q in prims:
		owner.append(q.bone)
		tint.append(q.color)
	var parts := 24
	var out: Array = []
	out.resize(parts)
	var job2 := func(part: int) -> void:
		var d: PackedFloat32Array = data.duplicate()
		var own: PackedInt32Array = owner.duplicate()
		var tn: PackedColorArray = tint.duplicate()
		var par: PackedInt32Array = parents.duplicate()
		var res := []
		for i in range(count * part / parts, count * (part + 1) / parts): res.append(_vertex(d, own, tn, par, pos[i], cell))
		out[part] = res
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job2, parts, -1, true))
	var i := 0
	for res: Array in out:
		for r: Array in res:
			nrm[i] = r[0]
			col[i] = r[1]
			uv[i] = Vector2(pos[i].x, pos[i].y)
			uv2[i] = Vector2(pos[i].z, r[2])
			for q in 4:
				bi[i * 4 + q] = r[3][q]
				bw[i * 4 + q] = r[4][q]
			i += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_BONES] = bi
	arr[Mesh.ARRAY_WEIGHTS] = bw
	arr[Mesh.ARRAY_INDEX] = m["i"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, material)
	print("  вершин ", count, ", треугольников ", (m["i"] as PackedInt32Array).size() / 3)
	return mesh


func _vertex(data: PackedFloat32Array, own: PackedInt32Array, tn: PackedColorArray, par: PackedInt32Array, p: Vector3, cell: float) -> Array:
	var ids := _near(data, p, seam_ao + 0.12)
	var e := cell * 0.6
	var n := Vector3(
		_field(data, ids, p + Vector3(e, 0, 0)) - _field(data, ids, p - Vector3(e, 0, 0)),
		_field(data, ids, p + Vector3(0, e, 0)) - _field(data, ids, p - Vector3(0, e, 0)),
		_field(data, ids, p + Vector3(0, 0, e)) - _field(data, ids, p - Vector3(0, 0, e))).normalized()
	var ao := 0.0
	for q: float in [0.25, 0.6, 1.0]:
		var h := q * seam_ao
		ao += clampf(_field(data, ids, p + n * h) / h, 0.0, 1.0)
	ao = pow(ao / 3.0, 1.1)
	var best := 9.0
	var main := 0
	var color := Color(0, 0, 0, 0)
	var total := 0.0
	var ds := PackedFloat32Array()
	for i in ids:
		var cut := data[i + 14] > 0.5
		var raw := _dist(data, i, p)
		var d := absf(raw) if cut else maxf(raw, 0.0)
		ds.append(d)
		var q := i / F
		if not cut and d < best:
			best = d
			main = own[q]
		var w := exp(-d / 0.010) * (2.5 if cut else 1.0)
		color += tn[q] * w
		total += w
	color = color / total if total > 1e-9 else Color.GRAY
	var wb := {}
	for j in ids.size():
		if data[ids[j] + 14] > 0.5: continue
		# Чужие части тела рядом (например, другая нога) не должны тянуть кожу за собой.
		var bn := own[ids[j] / F]
		if bn != main and par[bn] != main and par[main] != bn: continue
		wb[bn] = maxf(wb.get(bn, 0.0), exp(-(ds[j] - best) / sigma))
	var keys := wb.keys()
	keys.sort_custom(func(x: int, y: int) -> bool: return wb[x] > wb[y])
	var bi := [0, 0, 0, 0]
	var bw := [0.0, 0.0, 0.0, 0.0]
	var sum := 0.0
	for j in mini(4, keys.size()):
		bi[j] = keys[j]
		bw[j] = wb[keys[j]]
		sum += bw[j]
	for j in 4: bw[j] /= maxf(sum, 1e-6)
	return [n, color, ao, bi, bw]


func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	for i in names.size():
		sk.add_bone(names[i])
		if parents[i] >= 0: sk.set_bone_parent(i, parents[i])
		var off := joints[i] - (joints[parents[i]] if parents[i] >= 0 else Vector3.ZERO)
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, off))
		sk.set_bone_pose_position(i, off)
	return sk


func skin() -> Skin:
	var s := Skin.new()
	for i in names.size():
		s.add_named_bind(names[i], Transform3D(Basis.IDENTITY, -joints[i]))
	return s


## Готовая сцена: узел со скриптом, скелет и кожа.
func scene(name: String, script: String, mesh: ArrayMesh) -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.set_script(load(script))
	var sk := skeleton()
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.skin = skin()
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	return root


## Жёсткая деталь на кости (каска, зубы, рюкзак). Координаты — как в позе покоя.
func attach(root: Node3D, bone_name: String, mesh: Mesh, name: String) -> MeshInstance3D:
	var sk: Skeleton3D = root.get_node("Skeleton")
	var at := BoneAttachment3D.new()
	at.name = name + "Bone"
	at.bone_name = bone_name
	sk.add_child(at)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.position = -joints[names.find(bone_name)]
	at.add_child(mi)
	return mi
