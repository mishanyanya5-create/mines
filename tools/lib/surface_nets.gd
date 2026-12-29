class_name SurfaceNets
## Превращает поле расстояний в сетку. Значения: меньше нуля — воздух, больше — порода (или тело).

const CORNERS: Array[Vector3i] = [
	Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0),
	Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1),
]
const EDGES := [0, 1, 0, 2, 0, 4, 1, 3, 1, 5, 2, 3, 2, 6, 3, 7, 4, 5, 4, 6, 5, 7, 6, 7]

## v — отсчёты сеткой nx*ny*nz (x меняется быстрее всего).
## Рёбра с номерами 1..n-2 принадлежат этому блоку, поэтому соседние блоки стыкуются без щелей.
## outward = true — нормали наружу от тела (персонажи), false — внутрь туннеля.
static func build(v: PackedFloat32Array, nx: int, ny: int, nz: int, origin: Vector3, cell: float, outward := false) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var cx := nx - 1
	var cy := ny - 1
	var cz := nz - 1
	var map := PackedInt32Array()
	map.resize(cx * cy * cz)
	map.fill(-1)
	var nxy := nx * ny
	var off := PackedInt32Array([0, 1, nx, nx + 1, nxy, nxy + 1, nxy + nx, nxy + nx + 1])
	var c := PackedFloat32Array()
	c.resize(8)
	var sgn := 1.0 if outward else -1.0
	for k in cz:
		for j in cy:
			var base := k * nxy + j * nx
			for i in cx:
				var o := base + i
				var neg := 0
				for q in 8:
					var s := v[o + off[q]]
					c[q] = s
					if s < 0.0:
						neg += 1
				if neg == 0 or neg == 8:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for e in range(0, 24, 2):
					var a: int = EDGES[e]
					var b: int = EDGES[e + 1]
					var va := c[a]
					var vb := c[b]
					if (va < 0.0) != (vb < 0.0):
						var t := va / (va - vb)
						sum += Vector3(CORNERS[a]).lerp(Vector3(CORNERS[b]), t)
						n += 1
				var g := Vector3(
					c[1] + c[3] + c[5] + c[7] - c[0] - c[2] - c[4] - c[6],
					c[2] + c[3] + c[6] + c[7] - c[0] - c[1] - c[4] - c[5],
					c[4] + c[5] + c[6] + c[7] - c[0] - c[1] - c[2] - c[3])
				map[(k * cy + j) * cx + i] = verts.size()
				verts.append(origin + (Vector3(i, j, k) + sum / n) * cell)
				normals.append(g.normalized() * sgn)
	var cxy := cx * cy
	var step := [1, cx, cxy]
	var nstep := [1, nx, nxy]
	for k in range(1, nz - 1):
		for j in range(1, ny - 1):
			for i in range(1, nx - 1):
				var s0 := v[k * nxy + j * nx + i] < 0.0
				for axis in 3:
					var s1 := v[k * nxy + j * nx + i + int(nstep[axis])] < 0.0
					if s0 == s1:
						continue
					var home := (k * cy + j) * cx + i
					var u: int = step[(axis + 1) % 3]
					var w: int = step[(axis + 2) % 3]
					var a := map[home - u - w]
					var b := map[home - w]
					var d := map[home]
					var f := map[home - u]
					if a < 0 or b < 0 or d < 0 or f < 0:
						continue
					# Лицевая сторона в Godot — по часовой стрелке.
					if s0 != outward:
						index.append_array([a, b, d, a, d, f])
					else:
						index.append_array([a, d, b, a, f, d])
	return {"v": verts, "n": normals, "i": index}
