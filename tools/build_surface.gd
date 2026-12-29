extends SceneTree
## Поверхность: рельеф, лес, кусты, трава -> scenes/world/terrain.tscn
## Постройки (будка, трансформатор, вход) — отдельные сцены, их добавляет tools/build_world.gd.
## Запускать без --headless: иначе Godot не сохранит расстановку деревьев (MultiMesh).

const STEP := 0.8
const X0 := -90                 # в клетках по STEP
const X1 := 100
const Z0 := -95
const Z1 := 90
const PART := 38

var rng := RandomNumberGenerator.new()
var trunks: Array[Vector3] = []   # x, z, радиус

func _init() -> void:
	rng.seed = 77
	var root := Node3D.new()
	root.name = "Terrain"
	terrain(root)
	forest(root)
	MeshKit.save_scene(root, "res://scenes/world/terrain.tscn")
	quit()

func hole(x: int, z: int) -> bool:
	# Здесь склон строит tools/bake_mine.gd вместе с устьем шахты.
	return x >= -15 and x < 15 and z >= -55 and z < -33

func terrain(root: Node3D) -> void:
	var w := X1 - X0 + 1
	var hs := PackedFloat32Array()
	hs.resize(w * (Z1 - Z0 + 1))
	for z in range(Z0, Z1 + 1):
		for x in range(X0, X1 + 1):
			hs[(z - Z0) * w + x - X0] = Terrain.height(x * STEP, z * STEP)
	var at := func(x: int, z: int) -> float:
		return hs[(clampi(z, Z0, Z1) - Z0) * w + clampi(x, X0, X1) - X0]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var faces := PackedVector3Array()
	for pz in range(Z0, Z1, PART):
		for px in range(X0, X1, PART):
			var ex := mini(px + PART, X1)
			var ez := mini(pz + PART, Z1)
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var c := PackedColorArray()
			var idx := PackedInt32Array()
			for z in range(pz, ez + 1):
				for x in range(px, ex + 1):
					var h: float = at.call(x, z)
					var nr := Vector3(at.call(x - 1, z) - at.call(x + 1, z), 2.0 * STEP, at.call(x, z - 1) - at.call(x, z + 1)).normalized()
					v.append(Vector3(x * STEP, h, z * STEP))
					n.append(nr)
					var path := Terrain.path_mask(x * STEP, z * STEP)
					var yard := smoothstep(7.5, 5.0, Vector2(x * STEP - Layout.BOOTH.x, z * STEP - Layout.BOOTH.z).length())
					yard = maxf(yard, smoothstep(5.0, 2.6, Vector2(x * STEP - Layout.TRANSFORMER.x, z * STEP - Layout.TRANSFORMER.z).length()))
					yard = maxf(yard, smoothstep(5.6, 3.8, Vector2(x * STEP - Layout.TOWER.x, z * STEP - Layout.TOWER.z).length()))
					c.append(Color(1.0, 0.0, 1.0, 1.0 - maxf(path, yard)))
			var row := ex - px + 1
			for z in range(pz, ez):
				for x in range(px, ex):
					if hole(x, z): continue
					var i := (z - pz) * row + x - px
					idx.append_array([i, i + 1, i + row, i + 1, i + row + 1, i + row])
			if idx.is_empty(): continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, load("res://assets/materials/ground.tres"))
			var id := "terrain_%d_%d" % [(px - X0) / PART, (pz - Z0) / PART]
			MeshKit.save_mesh(mesh, id)
			MeshKit.add_mesh(root, mesh, id.capitalize().replace(" ", ""))
			for q in idx: faces.append(v[q])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	ResourceSaver.save(shape, "res://assets/meshes/terrain_shape.res", ResourceSaver.FLAG_COMPRESS)
	shape.take_over_path("res://assets/meshes/terrain_shape.res")
	var cs := CollisionShape3D.new()
	cs.shape = shape
	MeshKit.node(root, body, "Ground")
	MeshKit.node(body, cs, "Shape")
	# Невидимая стена по краю котловины, чтобы никто не забрался на склоны.
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	MeshKit.node(root, wall, "Border")
	var ring: Array[Vector2] = []
	for i in 72:
		var a := TAU * i / 72.0
		var d := Vector2(cos(a), sin(a))
		var r := 20.0
		while Terrain.bounds(4.0 + d.x * r, 4.0 + d.y * r) < 3.2 and r < 90.0: r += 0.25
		ring.append(Vector2(4.0, 4.0) + d * r)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var mid := (a + b) * 0.5
		if absf(mid.x) < 5.0 and mid.y < -30.0: continue   # проход в шахту
		var yaw := rad_to_deg(-(b - a).angle())
		MeshKit.add_box_shape(wall, "Wall%d" % i, Vector3(mid.x, 5.0, mid.y), Vector3(a.distance_to(b) + 0.4, 18.0, 0.5), Vector3(0, yaw, 0))

## Поляна у вышки и дорожка к ней появились позже леса: здесь его просто вырубили,
## а остальные деревья остались на своих местах.
func cleared(x: float, z: float, limit := 0.12) -> bool:
	return Terrain.tower_mask(x, z) > limit or Vector2(x, z).distance_to(Vector2(-18.6, 9.0)) < 1.6 or Vector2(x, z).distance_to(Vector2(-9.2, 10.9)) < 1.6

func free_spot(x: float, z: float, gap: float) -> bool:
	if Terrain.old_flat(x, z) > 0.12: return false
	if absf(x) < 5.5 and z < -26.0 and z > -52.0: return false
	for b in Layout.BUSHES:
		if b.distance_to(Vector2(x, z)) < 2.0: return false
	for t in trunks:
		if Vector2(t.x - x, t.y - z).length() < gap: return false
	return true

func multi(root: Node3D, name: String, mesh_name: String, list: Array[Transform3D], shadows := true, range_end := 0.0) -> void:
	if list.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://assets/meshes/%s.res" % mesh_name)
	mm.instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if not shadows: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if range_end > 0.0:
		mi.visibility_range_end = range_end
		mi.visibility_range_end_margin = 6.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	MeshKit.node(root, mi, name)

func forest(root: Node3D) -> void:
	var plants := Node3D.new()
	MeshKit.node(root, plants, "Plants")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	MeshKit.node(root, body, "Trunks")
	var kinds := {"fir_1": 0.23, "fir_2": 0.30, "fir_3": 0.18, "dead_1": 0.20, "dead_2": 0.15}
	var lists := {}
	var placed := 0
	for attempt in 9000:
		var x := rng.randf_range(-66.0, 74.0)
		var z := rng.randf_range(-70.0, 66.0)
		var b := Terrain.bounds(x, z)
		var inside := b < 1.5
		var gap := 4.6 if inside else 2.9
		if inside and rng.randf() < 0.55: continue
		if b > 27.0 or not free_spot(x, z, gap): continue
		var kind: String
		var q := rng.randf()
		if q < 0.40: kind = "fir_1"
		elif q < 0.66: kind = "fir_2"
		elif q < 0.86: kind = "fir_3"
		elif q < 0.94: kind = "dead_1"
		else: kind = "dead_2"
		var sc := rng.randf_range(0.8, 1.2)
		trunks.append(Vector3(x, z, 0.0))
		placed += 1
		# Группы по квадратам 45 м: далёкие группы видеокарта отбрасывает целиком.
		var key := "%s|%d|%d" % [kind, floori(x / 45.0), floori(z / 45.0)]
		if not lists.has(key):
			var empty: Array[Transform3D] = []
			lists[key] = empty
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf() * TAU, rng.randf_range(-0.04, 0.04))).scaled(Vector3.ONE * sc)
		if cleared(x, z): continue
		lists[key].append(Transform3D(basis, Vector3(x, Terrain.height(x, z) - 0.05, z)))
		if inside or b < 4.0:
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = kinds[kind] * sc
			cyl.height = 4.0
			cs.shape = cyl
			MeshKit.node(body, cs, "T%d" % placed, Vector3(x, Terrain.height(x, z) + 1.8, z))
	for key: String in lists:
		var p := key.split("|")
		multi(plants, "Trees_" + key.replace("|", "_").replace("-", "m"), p[0], lists[key])
	print("деревьев: ", placed)
	# Кусты, где прячется существо, — большие; рядом россыпь мелких.
	var bushes: Array[Transform3D] = []
	for b in Layout.BUSHES:
		for i in 3:
			var o := Vector2.from_angle(rng.randf() * TAU) * (0.0 if i == 0 else rng.randf_range(0.7, 1.2))
			var p := b + o
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * (1.25 if i == 0 else rng.randf_range(0.75, 1.0))), Vector3(p.x, Terrain.height(p.x, p.y) - 0.05, p.y)))
	for attempt in 260:
		var x := rng.randf_range(-55.0, 62.0)
		var z := rng.randf_range(-50.0, 54.0)
		if Terrain.bounds(x, z) > 12.0 or not free_spot(x, z, 1.2): continue
		var small := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.35, 0.7)), Vector3(x, Terrain.height(x, z) - 0.05, z))
		if not cleared(x, z): bushes.append(small)
	multi(plants, "Bushes", "bush", bushes)
	# Трава — кусками, чтобы дальняя не рисовалась.
	var tufts := {}
	for attempt in 15000:
		var x := rng.randf_range(-48.0, 56.0)
		var z := rng.randf_range(-42.0, 50.0)
		if Terrain.bounds(x, z) > 3.0: continue
		var bare := smoothstep(6.6, 4.8, Vector2(x, z - 12.0).length())
		for path: Array in Layout.PATHS: bare = maxf(bare, Terrain._along(path, Vector2(x, z)))
		if rng.randf() < bare * 1.25 or absf(x) < 1.1 and z < -19.0: continue
		if absf(x) < 4.4 and z > 8.0 and z < 16.0: continue
		var key := Vector2i(floori(x / 13.0), floori(z / 13.0))
		if not tufts.has(key):
			var empty: Array[Transform3D] = []
			tufts[key] = empty
		var tuft := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.5, 1.25), 1) * rng.randf_range(0.6, 1.25)), Vector3(x, Terrain.height(x, z) - 0.03, z))
		if not cleared(x, z, 0.72): tufts[key].append(tuft)
	for key: Vector2i in tufts:
		multi_at(plants, "Grass_%d_%d" % [key.x + 10, key.y + 10], "grass", tufts[key], Vector3(key.x * 13.0 + 6.5, 0, key.y * 13.0 + 6.5))
	for k in 3:
		var rocks: Array[Transform3D] = []
		for attempt in 70:
			var x := rng.randf_range(-60.0, 66.0)
			var z := rng.randf_range(-56.0, 58.0)
			var b := Terrain.bounds(x, z)
			if b > 14.0 or not free_spot(x, z, 1.4): continue
			var sc := rng.randf_range(0.15, 0.55) if b < 0.0 else rng.randf_range(0.5, 1.7)
			var stone := Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.5, rng.randf() * TAU, rng.randf() * 0.5)).scaled(Vector3(1, rng.randf_range(0.6, 1.0), 1) * sc), Vector3(x, Terrain.height(x, z) + sc * 0.12, z))
			if cleared(x, z): continue
			rocks.append(stone)
			if sc > 0.4 and b < 4.0:
				var cs := CollisionShape3D.new()
				var sp := SphereShape3D.new()
				sp.radius = sc * 0.85
				cs.shape = sp
				MeshKit.node(body, cs, "Rock%d_%d" % [k, rocks.size()], Vector3(x, Terrain.height(x, z) + sc * 0.05, z))
		multi(plants, "Rocks%d" % (k + 1), "rock_%d" % (k + 1), rocks)

## Кусок травы со своим центром: иначе видимость по расстоянию считалась бы от начала координат.
func multi_at(root: Node3D, name: String, mesh_name: String, list: Array[Transform3D], center: Vector3) -> void:
	for i in list.size(): list[i].origin -= center
	multi(root, name, mesh_name, list, false, 34.0)
	(root.get_child(root.get_child_count() - 1) as Node3D).position = center
