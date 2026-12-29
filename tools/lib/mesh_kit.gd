class_name MeshKit
extends RefCounted
## Собирает модель из простых деталей: балок с фасками, труб, досок, пластин.
## Детали с одинаковым материалом сливаются в одну поверхность.

const MATS := "res://assets/materials/"

var rng := RandomNumberGenerator.new()
var _st: Dictionary[String, SurfaceTool] = {}
var _order: Array[String] = []


func _init(seed_value := 1) -> void:
	rng.seed = seed_value


func st(mat: String) -> SurfaceTool:
	if not _st.has(mat):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[mat] = s
		_order.append(mat)
	return _st[mat]


func tint(c: Color, spread := 0.08) -> Color:
	var k := 1.0 + rng.randf_range(-spread, spread)
	return Color(c.r * k, c.g * k, c.b * k, c.a)


## Ящик с фаской. Рисунок текстуры идёт вдоль самой длинной стороны.
func box(mat: String, xf: Transform3D, size: Vector3, color := Color.WHITE, bevel := 0.006, uv := 1.0) -> void:
	var s := st(mat)
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.5)
	var grain := 0
	if size.y > size.x and size.y >= size.z: grain = 1
	elif size.z > size.x and size.z > size.y: grain = 2
	var off := Vector2(rng.randf() * 7.0, rng.randf() * 7.0)
	var vtx := func(sg: Vector3, axis: int) -> void:
		var p := Vector3(sg.x * (h.x - b), sg.y * (h.y - b), sg.z * (h.z - b))
		p[axis] = sg[axis] * h[axis]
		var n := Vector3.ZERO
		n[axis] = sg[axis]
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		var u := p[a1]
		var v := p[a2]
		if a2 == grain:
			u = p[a2]
			v = p[a1]
		s.set_color(color)
		s.set_uv(Vector2(u, v) * uv + off)
		s.set_normal((xf.basis * n).normalized())
		s.add_vertex(xf * p)
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for sg: float in [-1.0, 1.0]:
			var q: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var g := Vector3.ZERO
				g[axis] = sg
				g[a1] = c.x
				g[a2] = c.y
				q.append(g)
			_quad(vtx, [[q[0], axis], [q[1], axis], [q[2], axis], [q[3], axis]], sg < 0.0)
	if b <= 0.0:
		return
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var lo := Vector3.ZERO
				lo[a1] = s1
				lo[a2] = s2
				var hi := lo
				lo[axis] = -1.0
				hi[axis] = 1.0
				_quad(vtx, [[lo, a1], [hi, a1], [hi, a2], [lo, a2]], s1 * s2 > 0.0)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var g := Vector3(sx, sy, sz)
				var tri := [[g, 0], [g, 1], [g, 2]]
				if sx * sy * sz > 0.0: tri.reverse()
				for t: Array in tri: vtx.call(t[0], t[1])


func _quad(vtx: Callable, c: Array, flip: bool) -> void:
	var o := [0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]
	for i: int in o:
		vtx.call(c[i][0], c[i][1])


## Ящик по центру и углам Эйлера в градусах.
func beam(mat: String, pos: Vector3, size: Vector3, color := Color.WHITE, rot := Vector3.ZERO, bevel := 0.006, uv := 1.0) -> void:
	box(mat, Transform3D(Basis.from_euler(rot * PI / 180.0), pos), size, color, bevel, uv)


## Конус или цилиндр между двумя точками.
func rod(mat: String, a: Vector3, b: Vector3, ra: float, rb := -1.0, sides := 8, color := Color.WHITE, caps := true, uv := 1.0) -> void:
	if rb < 0.0: rb = ra
	var s := st(mat)
	var axis := (b - a)
	var l := axis.length()
	if l < 0.0001: return
	axis /= l
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var fwd := axis.cross(side)
	var off := Vector2(rng.randf() * 5.0, rng.randf() * 5.0)
	var slope := (ra - rb) / l
	var v := func(p: Vector3, n: Vector3, t: Vector2) -> void:
		s.set_color(color)
		s.set_uv(t * uv + off)
		s.set_normal(n)
		s.add_vertex(p)
	var perim := TAU * maxf(ra, rb)
	for i in sides:
		var t0 := float(i) / sides
		var t1 := float(i + 1) / sides
		var d0 := side * cos(t0 * TAU) + fwd * sin(t0 * TAU)
		var d1 := side * cos(t1 * TAU) + fwd * sin(t1 * TAU)
		var n0 := (d0 + axis * slope).normalized()
		var n1 := (d1 + axis * slope).normalized()
		var p := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
		var u := [Vector2(0, t0 * perim), Vector2(0, t1 * perim), Vector2(l, t1 * perim), Vector2(l, t0 * perim)]
		for q: int in [0, 2, 1, 0, 3, 2]:
			v.call(p[q], n1 if q == 1 or q == 2 else n0, u[q])
		if caps:
			if ra > 0.001:
				v.call(a, -axis, Vector2.ZERO)
				v.call(p[0], -axis, Vector2(cos(t0 * TAU), sin(t0 * TAU)) * ra)
				v.call(p[1], -axis, Vector2(cos(t1 * TAU), sin(t1 * TAU)) * ra)
			if rb > 0.001:
				v.call(b, axis, Vector2.ZERO)
				v.call(p[2], axis, Vector2(cos(t1 * TAU), sin(t1 * TAU)) * rb)
				v.call(p[3], axis, Vector2(cos(t0 * TAU), sin(t0 * TAU)) * rb)


## Труба или провод по ломаной линии.
func pipe(mat: String, pts: Array, r: float, sides := 6, color := Color.WHITE) -> void:
	for i in pts.size() - 1:
		rod(mat, pts[i], pts[i + 1], r, r, sides, color, false)
		if i > 0:
			ball(mat, pts[i], r, color, 4, sides)


## Провисающий провод.
func wire(mat: String, a: Vector3, b: Vector3, sag: float, r := 0.012, color := Color.WHITE, parts := 10) -> void:
	var pts := []
	for i in parts + 1:
		var t := float(i) / parts
		pts.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	for i in parts:
		rod(mat, pts[i], pts[i + 1], r, r, 4, color, false)


func ball(mat: String, c: Vector3, r: float, color := Color.WHITE, rings := 6, sides := 10, squash := Vector3.ONE) -> void:
	var s := st(mat)
	for j in rings:
		for i in sides:
			var q := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			for k: int in [0, 2, 1, 0, 3, 2]:
				var th: float = PI * q[k].y / rings
				var ph: float = TAU * q[k].x / sides
				var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				s.set_color(color)
				s.set_uv(Vector2(q[k].x / sides, q[k].y / rings) * r * 6.0)
				s.set_normal((n / squash).normalized())
				s.add_vertex(c + n * r * squash)


## Четырёхугольник: углы по часовой стрелке, если смотреть на лицевую сторону.
func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE, uv := Rect2(0, 0, 1, 1), normal := Vector3.ZERO) -> void:
	var s := st(mat)
	var n := (c - a).cross(b - a).normalized() if normal == Vector3.ZERO else normal
	var p := [a, b, c, d]
	var t := [uv.position, uv.position + Vector2(uv.size.x, 0), uv.end, uv.position + Vector2(0, uv.size.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		s.set_color(color)
		s.set_uv(t[i])
		s.set_normal(n)
		s.add_vertex(p[i])


## Стена из вертикальных досок. origin — левый нижний угол, along — вдоль стены, out — наружу.
## holes — проёмы: Rect2(от начала стены, от пола, ширина, высота).
func plank_wall(mat: String, origin: Vector3, along: Vector3, out: Vector3, length: float, height: float, holes: Array[Rect2], color: Color, plank := 0.19, thick := 0.045) -> void:
	var n := roundi(length / plank)
	var w := length / n
	var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	for i in n:
		var x := (i + 0.5) * w
		var spans: Array[Vector2] = [Vector2(0.0, height + rng.randf_range(-0.02, 0.02))]
		for hole in holes:
			if x > hole.position.x and x < hole.end.x:
				var next: Array[Vector2] = []
				for sp in spans:
					if hole.position.y > sp.x: next.append(Vector2(sp.x, minf(sp.y, hole.position.y)))
					if hole.end.y < sp.y: next.append(Vector2(maxf(sp.x, hole.end.y), sp.y))
				spans = next
		var c := tint(color, 0.22)
		var shift := out * rng.randf_range(-0.006, 0.010)
		for sp in spans:
			if sp.y - sp.x < 0.03: continue
			var p := origin + along * x + Vector3.UP * (sp.x + sp.y) * 0.5 + shift
			var tilt := Basis(out, rng.randf_range(-0.008, 0.008))
			box(mat, Transform3D(tilt * basis, p), Vector3(w - 0.006, sp.y - sp.x, thick), c, 0.004)


func commit(mats := {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for m in _order:
		var s := _st[m]
		s.index()
		s.generate_tangents()
		s.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, load(MATS + m + ".tres"))
	return mesh


# ---------------------------------------------------------------- сохранение

## Сохраняет сетку отдельным файлом, чтобы сцены на неё ссылались, а не хранили внутри себя.
static func save_mesh(mesh: Mesh, name: String) -> Mesh:
	var path := "res://assets/meshes/%s.res" % name
	var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error("%s: %s" % [path, error_string(err)])
	mesh.take_over_path(path)
	return mesh


static func save_scene(root: Node, path: String) -> void:
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, path)
	print("%-44s %s" % [path, error_string(err)])
	root.free()


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		if c.owner == null or c.owner != root:
			c.owner = root
		if c.scene_file_path == "":
			_own(c, root)


static func node(parent: Node, n: Node, name: String, pos := Vector3.ZERO, rot := Vector3.ZERO) -> Node:
	n.name = name
	if n is Node3D:
		n.position = pos
		n.rotation_degrees = rot
	parent.add_child(n)
	return n


static func add_mesh(parent: Node, mesh: Mesh, name: String, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	node(parent, mi, name, pos, rot)
	return mi


static func add_box_shape(body: CollisionObject3D, name: String, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	node(body, cs, name, pos, rot)


static func label(parent: Node, name: String, text: String, pos: Vector3, rot: Vector3, size: int, color: Color, px := 0.004, title := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/%s.tres" % ("title" if title else "mono"))
	l.font_size = size
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	node(parent, l, name, pos, rot)
	return l
