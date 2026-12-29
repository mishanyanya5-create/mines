extends SceneTree
## Собирает мир: scenes/world/surface.tscn, scenes/world/mine.tscn и scenes/world/world.tscn.
## Запускать без --headless (в сцене есть MultiMesh):
##   godot --path . --position 6000,100 -s tools/build_world.gd

const GAUGE := 0.35
const BLADE := 2.6
const GREY := Color(0.42, 0.43, 0.44)
const WOOD := Color(0.72, 0.66, 0.60)

var rails := Rails.new()
var rng := RandomNumberGenerator.new()
var space: PhysicsDirectSpaceState3D
var used_floor: Array[Vector3] = []

func _init() -> void: _run.call_deferred()

func _run() -> void:
	rng.seed = 4242
	var rock: Node3D = (load("res://assets/meshes/mine_rock.scn") as PackedScene).instantiate()
	root.add_child(rock)
	await physics_frame
	await physics_frame
	space = rock.get_world_3d().direct_space_state
	var mine := Node3D.new()
	mine.name = "Mine"
	MeshKit.node(mine, inst("res://assets/meshes/mine_rock.scn"), "Rock")
	tracks(mine)
	supports(mine)
	levers(mine)
	rubble(mine)
	halls(mine)
	MeshKit.save_scene(mine, "res://scenes/world/mine.tscn")
	surface()
	var world := Node3D.new()
	world.name = "World"
	world.set_script(load("res://scripts/world/world.gd"))
	MeshKit.node(world, inst("res://scenes/world/surface.tscn"), "Surface")
	MeshKit.node(world, inst("res://scenes/world/mine.tscn"), "Mine")
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.58, 0.70, 1.0)
	sun.light_energy = 0.16
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_split_1 = 0.22
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.light_volumetric_fog_energy = 1.4
	MeshKit.node(world, sun, "Sun", Vector3(0, 30, 0), Vector3(-38, 148, 0))
	MeshKit.save_scene(world, "res://scenes/world/world.tscn")
	quit()

func inst(path: String) -> Node: return (load(path) as PackedScene).instantiate()

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func floor_at(x: float, z: float, y: float) -> Vector3:
	var hit := ray(Vector3(x, y + 1.3, z), Vector3(x, y - 2.5, z))
	return hit["position"] if hit else Vector3(x, y, z)

# ---------------------------------------------------------------- рельсы

func rail_piece(k: MeshKit, e: int, s0: float, s1: float, ds: float) -> void:
	# Профиль рельса: подошва, шейка и головка упрощены до двух брусков.
	var st := k.st("steel")
	var n := maxi(1, ceili((s1 - s0) / ds))
	for side: float in [-1.0, 1.0]:
		var ring: Array = []
		for i in n + 1:
			var t := rails.sample(e, s0 + (s1 - s0) * i / n)
			var c := []
			for q: Vector2 in [Vector2(-0.045, 0.0), Vector2(-0.030, 0.022), Vector2(-0.028, 0.085), Vector2(-0.020, 0.094), Vector2(0.020, 0.094), Vector2(0.028, 0.085), Vector2(0.030, 0.022), Vector2(0.045, 0.0)]:
				c.append(t * Vector3(side * GAUGE + q.x, q.y + 0.055, 0))
			ring.append(c)
		for i in n:
			for j in 7:
				var a: Vector3 = ring[i][j]
				var b: Vector3 = ring[i][j + 1]
				var c: Vector3 = ring[i + 1][j + 1]
				var d: Vector3 = ring[i + 1][j]
				var nrm := (b - a).cross(d - a).normalized()
				# Головка отполирована колёсами, бока ржавые.
				var col := Color(0.78, 0.78, 0.80) if j in [2, 3, 4] else Color(0.34, 0.24, 0.18)
				var u := (s0 + (s1 - s0) * i / n) * 0.5
				for v: Array in [[a, Vector2(u, j * 0.1)], [c, Vector2(u + ds * 0.5, j * 0.1 + 0.1)], [b, Vector2(u, j * 0.1 + 0.1)], [a, Vector2(u, j * 0.1)], [d, Vector2(u + ds * 0.5, j * 0.1)], [c, Vector2(u + ds * 0.5, j * 0.1 + 0.1)]]:
					st.set_color(col)
					st.set_uv(v[1])
					st.set_normal(nrm)
					st.add_vertex(v[0])

func sleepers(k: MeshKit, e: int, s0: float, s1: float) -> void:
	var s := s0 + 0.3
	while s < s1:
		var t := rails.sample(e, s)
		var skew := Basis(Vector3.UP, k.rng.randf_range(-0.05, 0.05))
		k.box("wood", Transform3D(t.basis * skew, t.origin + Vector3(0, 0.012 + k.rng.randf_range(-0.008, 0.008), 0)), Vector3(1.18 + k.rng.randf_range(-0.06, 0.08), 0.10, 0.17), k.tint(Color(0.42, 0.36, 0.31), 0.22), 0.014)
		s += 0.68

func tracks(mine: Node3D) -> void:
	var parent := Node3D.new()
	MeshKit.node(mine, parent, "Tracks")
	for e in rails.edges.size():
		var s0 := 18.0 if e == 0 else 0.0
		var s1 := rails.length(e)
		for j in rails.junctions:
			if e != j.stem:
				if rails.edges[e].from == j.node: s0 = maxf(s0, BLADE)
				if rails.edges[e].to == j.node: s1 = minf(s1, rails.length(e) - BLADE)
		var k := MeshKit.new(100 + e)
		rail_piece(k, e, s0, s1, 0.5)
		sleepers(k, e, s0, s1)
		for end: float in ([rails.length(e)] if rails.edges[e].to.begins_with("D") else []):
			# Упор в тупике.
			var t := rails.sample(e, end)
			for side: float in [-1.0, 1.0]:
				k.box("wood", t * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(side * 0.35, 0.45, 0.12)), Vector3(0.14, 1.0, 0.14), WOOD, 0.012)
			k.box("wood", t * Transform3D(Basis.IDENTITY, Vector3(0, 0.66, -0.06)), Vector3(1.25, 0.24, 0.16), Color(0.75, 0.45, 0.12), 0.012)
		MeshKit.add_mesh(parent, MeshKit.save_mesh(k.commit(), "track_%d" % e), "Track%d" % e)
	for ji in rails.junctions.size():
		var j := rails.junctions[ji]
		for side: Array in [["L", j.left], ["R", j.right]]:
			var e: int = side[1]
			var from_start := rails.edges[e].from == j.node
			var k := MeshKit.new(150 + ji)
			var a := 0.0 if from_start else rails.length(e) - BLADE
			rail_piece(k, e, a, a + BLADE, 0.4)
			if side[0] == "L": sleepers(k, e, a, a + BLADE)
			MeshKit.add_mesh(parent, MeshKit.save_mesh(k.commit(), "blade_%d%s" % [ji, side[0]]), "Blade%d%s" % [ji, side[0]])

# ---------------------------------------------------------------- крепь, лампы, рычаги

func in_hall(p: Vector3, k := 1.0) -> bool:
	for c: Dictionary in Layout.CHAMBERS:
		var o: Vector3 = p - c["pos"]
		var r: Vector3 = c["r"]
		if absf(o.y) < 4.0 and Vector2(o.x / r.x, o.z / r.z).length() < k: return true
	return false

func other_track(e: int, p: Vector3) -> float:
	var best := 99.0
	for o in rails.edges.size():
		if o == e: continue
		for i in range(0, rails.edges[o].pts.size(), 2):
			best = minf(best, p.distance_to(rails.edges[o].pts[i]))
	return best

func add_lamp(parent: Node3D, pos: Vector3, mode: int, energy := 1.0) -> void:
	var l := inst("res://scenes/props/lamp.tscn")
	l.set("mode", mode)
	MeshKit.node(parent, l, "Lamp%d" % parent.get_child_count(), pos)
	if energy != 1.0:
		parent.get_parent().set_meta("e", energy)

func supports(mine: Node3D) -> void:
	var parent := Node3D.new()
	MeshKit.node(mine, parent, "Supports")
	var lamps := Node3D.new()
	MeshKit.node(mine, lamps, "Lamps")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	MeshKit.node(parent, body, "Body")
	var count := 0
	for e in rails.edges.size():
		var k := MeshKit.new(200 + e)
		var s := 23.5 if e == 0 else 5.0
		var prev := Vector3.ZERO
		var any := false
		var nth := 0
		while s < rails.length(e) - 3.0:
			var t := rails.sample(e, s)
			s += rng.randf_range(5.6, 7.4)
			if in_hall(t.origin, 1.05) or other_track(e, t.origin) < 4.4:
				prev = Vector3.ZERO
				continue
			nth += 1
			any = true
			count += 1
			var flat := Transform3D(Basis.looking_at(Vector3(-t.basis.z.x, 0, -t.basis.z.z).normalized(), Vector3.UP), t.origin)
			var up := ray(t.origin + Vector3.UP * 1.2, t.origin + Vector3.UP * 6.0)
			var top := clampf((up["position"].y - t.origin.y if up else 3.1) - 0.14, 2.35, 2.95)
			var broken := rng.randf() < 0.13
			for side: float in [-1.0, 1.0]:
				var hit := ray(t.origin + Vector3.UP * 1.1, flat * Vector3(side * 4.0, 1.1, 0))
				var x := clampf((t.origin.distance_to(Vector3(hit["position"].x, t.origin.y, hit["position"].z)) if hit else 2.2) - 0.06, 1.32, 1.95) * side
				var lean := rng.randf_range(-0.05, 0.05)
				var a := flat * Vector3(x, -0.15, lean)
				var b := flat * Vector3(x * 0.95, top, 0)
				k.rod("bark", a, b, rng.randf_range(0.10, 0.13), rng.randf_range(0.085, 0.105), 9, k.tint(Color(0.80, 0.72, 0.62), 0.15))
				if rng.randf() < 0.7:
					k.rod("wood", flat * Vector3(x * 0.955, top - 0.62, 0), flat * Vector3(x * 0.955 - side * 0.55, top - 0.02, 0), 0.045, 0.045, 6, k.tint(WOOD))
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = 0.12
				cy.height = 2.6
				cs.shape = cy
				MeshKit.node(body, cs, "Post%d%s" % [count, "L" if side < 0 else "R"], flat * Vector3(x, 1.2, 0))
			var tilt := rng.randf_range(-0.03, 0.03) if not broken else rng.randf_range(0.12, 0.2) * (1 if rng.randf() < 0.5 else -1)
			k.rod("bark", flat * Vector3(-2.15, top + 0.09 - tilt, 0), flat * Vector3(2.15, top + 0.09 + tilt, 0), 0.12, 0.115, 9, k.tint(Color(0.80, 0.72, 0.62), 0.15))
			for i in rng.randi_range(2, 6):
				k.box("wood", flat * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), Vector3(rng.randf_range(-1.6, 1.6), top + 0.22, rng.randf_range(-0.3, 0.3))), Vector3(0.2, 0.035, rng.randf_range(1.0, 1.9)), k.tint(WOOD, 0.2), 0.004)
			var hook := flat * Vector3(-1.25, top - 0.02, 0)
			if e in [0, 1, 2] and prev != Vector3.ZERO:
				k.wire("rubber", prev, hook, 0.10, 0.012, Color(0.06, 0.06, 0.06), 6)
			prev = hook
			if e == 0 and nth % 3 == 1:
				add_lamp(lamps, flat * Vector3(-0.9, top - 0.2, 0), [0, 0, 1, 0][nth / 3 % 4])
			elif e in [1, 2] and nth == 3:
				add_lamp(lamps, flat * Vector3(-0.9, top - 0.2, 0), 1 if e == 1 else 2)
		if any:
			MeshKit.add_mesh(parent, MeshKit.save_mesh(k.commit(), "supports_%d" % e), "Supports%d" % e)
	print("крепей: ", count)

func junction_dir(j: Rails.Junction) -> Vector3:
	return rails.direction(j.left, 0.0) if rails.edges[j.left].from == j.node else -rails.direction(j.left, rails.length(j.left))

func levers(mine: Node3D) -> void:
	var parent := Node3D.new()
	MeshKit.node(mine, parent, "Levers")
	for i in rails.junctions.size():
		var j := rails.junctions[i]
		var p: Vector3 = Layout.NODES[j.node]["pos"]
		var d := junction_dir(j)
		d.y = 0.0
		d = d.normalized()
		var right := d.cross(Vector3.UP)
		var at := p - d * 1.3 + right * 1.75
		var l := inst("res://scenes/props/lever.tscn")
		l.set("junction", i)
		MeshKit.node(parent, l, "Lever%d" % i)
		l.transform = Transform3D(Basis.looking_at(d, Vector3.UP), floor_at(at.x, at.z, p.y))
		used_floor.append(at)

# ---------------------------------------------------------------- камни и залы

func multi(parent: Node3D, name: String, mesh: String, list: Array[Transform3D], range_end := 0.0) -> void:
	if list.is_empty(): return
	var center := Vector3.ZERO
	for t in list: center += t.origin
	center /= list.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://assets/meshes/%s.res" % mesh)
	mm.instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - center))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if range_end > 0.0: mi.visibility_range_end = range_end
	MeshKit.node(parent, mi, name, center)

func rubble(mine: Node3D) -> void:
	var parent := Node3D.new()
	MeshKit.node(mine, parent, "Rubble")
	for e in rails.edges.size():
		var lists: Array = [[], [], []]
		for q in 3:
			var typed: Array[Transform3D] = []
			lists[q] = typed
		var s := 20.0 if e == 0 else 1.0
		while s < rails.length(e):
			s += rng.randf_range(0.25, 0.9)
			if s > rails.length(e) - 0.5: break
			var t := rails.sample(e, s)
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var x := side * rng.randf_range(1.25, 2.3)
			var p := t * Vector3(x, 0, 0)
			if other_track(e, p) < 1.2: continue
			var hit := ray(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.5)
			if not hit: continue
			var sc := rng.randf_range(0.05, 0.15) if absf(x) < 1.7 else rng.randf_range(0.08, 0.27)
			lists[rng.randi() % 3].append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(1, rng.randf_range(0.6, 1.0), 1) * sc), hit["position"]))
		for q in 3: multi(parent, "Stones%d_%d" % [e, q], "rock_%d" % (q + 1), lists[q], 45.0)

func prop(parent: Node3D, scene: String, pos: Vector3, yaw := 0.0, rot := Vector3.ZERO) -> Node3D:
	var n: Node3D = inst("res://scenes/props/%s.tscn" % scene)
	MeshKit.node(parent, n, "%s%d" % [scene.capitalize(), parent.get_child_count()], pos, Vector3(rot.x, yaw, rot.z))
	return n

func solid(parent: Node3D, pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	MeshKit.node(parent, b, "Solid%d" % parent.get_child_count(), pos, Vector3(0, yaw, 0))
	MeshKit.add_box_shape(b, "Shape", Vector3(0, size.y * 0.5, 0), size)

func hall(name: String) -> Dictionary:
	for c: Dictionary in Layout.CHAMBERS:
		if c["name"] == name: return c
	return {}

## Случайное место у стены зала, подальше от рельсов.
func spot(c: Dictionary, r0 := 0.55, r1 := 0.85, clear := 1.9) -> Vector3:
	for attempt in 60:
		var a := rng.randf() * TAU
		var r := rng.randf_range(r0, r1)
		var p: Vector3 = c["pos"] + Vector3(cos(a) * c["r"].x * r, 0, sin(a) * c["r"].z * r)
		if float(rails.nearest(p)["dist"]) < clear: continue
		var bad := false
		for u in used_floor:
			if u.distance_to(p) < 1.3: bad = true
		if bad: continue
		var f := floor_at(p.x, p.z, p.y)
		if absf(f.y - p.y) > 0.6 and c["name"] != "Затопленный забой": continue
		used_floor.append(p)
		return f
	return Vector3.INF

func ceiling(p: Vector3) -> Vector3:
	var hit := ray(p + Vector3.UP * 1.0, p + Vector3.UP * 12.0)
	return hit["position"] if hit else p + Vector3.UP * 3.0

func halls(mine: Node3D) -> void:
	var p := Node3D.new()
	MeshKit.node(mine, p, "Halls")
	var lamps := mine.get_node("Lamps") as Node3D
	for spec: Array in [["J1", 0], ["J2", 1], ["J3", 0], ["J4", 2], ["J5", 1], ["J6", 2], ["Перекур", 0], ["Склад", 0], ["Старый забой", 1]]:
		var c := hall(spec[0])
		var at: Vector3 = c["pos"] + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
		add_lamp(lamps, ceiling(at) + Vector3.DOWN * 0.22, spec[1])
	bones_mesh()
	tub_mesh()
	# Старый забой: брошенные вагонетки, инструмент, куча породы.
	var c := hall("Старый забой")
	for i in 3:
		var at := spot(c)
		if at == Vector3.INF: continue
		var yaw := rng.randf() * 360.0
		MeshKit.add_mesh(p, load("res://assets/meshes/tub.res"), "Tub%d" % i, at + Vector3(0, 0.0 if i else 0.45, 0), Vector3(0 if i else 78, yaw, 0))
		solid(p, at, Vector3(0.95, 1.0, 1.4), yaw)
	for i in 4:
		var at := spot(c, 0.6, 0.9)
		if at != Vector3.INF: MeshKit.add_mesh(p, load("res://assets/meshes/pick.res"), "Pick%d" % i, at + Vector3(0, 0.05, 0), Vector3(90, rng.randf() * 360.0, 0))
	heap(p, c)
	# Склад: ящики и бочки.
	c = hall("Склад")
	for i in 9:
		var at := spot(c, 0.5, 0.86)
		if at == Vector3.INF: continue
		var yaw := rng.randf() * 360.0
		if i % 3 == 2:
			prop(p, "barrel", at, yaw)
		else:
			for lvl in rng.randi_range(1, 3):
				MeshKit.add_mesh(p, load("res://assets/meshes/crate.res"), "Box%d_%d" % [i, lvl], at + Vector3(rng.randf_range(-0.05, 0.05), lvl * 0.515, rng.randf_range(-0.05, 0.05)), Vector3(0, yaw + rng.randf_range(-12, 12), 0))
			solid(p, at, Vector3(0.78, 1.2, 0.56), yaw)
	# Затопленный забой.
	c = hall("Затопленный забой")
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(26, 24)
	water.mesh = pm
	water.material_override = load("res://assets/materials/water.tres")
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MeshKit.node(p, water, "Water", c["pos"] + Vector3(0, -0.24, 0))
	for i in 3:
		var at := spot(c, 0.4, 0.8)
		if at != Vector3.INF: MeshKit.add_mesh(p, load("res://assets/meshes/barrel.res"), "Floating%d" % i, Vector3(at.x, c["pos"].y - 0.38, at.z), Vector3(84, rng.randf() * 360.0, 0))
	# Кристаллы светятся сами.
	c = hall("Кристаллы")
	for i in 15:
		var at := spot(c, 0.62, 0.93, 1.7)
		if at == Vector3.INF: continue
		var k := MeshKit.new(300 + i)
		for q in rng.randi_range(4, 9):
			var d := Vector3(rng.randf_range(-0.7, 0.7), 1.0, rng.randf_range(-0.7, 0.7)).normalized()
			var l := rng.randf_range(0.25, 1.15)
			var r := l * rng.randf_range(0.10, 0.16)
			var b := Vector3(rng.randf_range(-0.25, 0.25), -0.08, rng.randf_range(-0.25, 0.25))
			k.rod("crystal", b, b + d * l * 0.8, r, r * 0.92, 6, Color.WHITE, false)
			k.rod("crystal", b + d * l * 0.8, b + d * l, r * 0.92, 0.0, 6, Color.WHITE, false)
		MeshKit.add_mesh(p, MeshKit.save_mesh(k.commit(), "crystals_%d" % i), "Crystals%d" % i, at)
		if i % 4 == 0:
			var l := OmniLight3D.new()
			l.light_color = Color(0.25, 0.85, 0.95)
			l.light_energy = 0.9
			l.omni_range = 6.5
			MeshKit.node(p, l, "CrystalLight%d" % i, at + Vector3.UP * 1.1)
	# Гнездо: кости и тёмные нити.
	c = hall("Гнездо")
	for i in 13:
		var at := spot(c, 0.25, 0.88, 1.6)
		if at != Vector3.INF: MeshKit.add_mesh(p, load("res://assets/meshes/bones_%d.res" % (i % 3 + 1)), "Bones%d" % i, at, Vector3(0, rng.randf() * 360.0, 0))
	var web := MeshKit.new(330)
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.2, 0.95)
		var g: Vector3 = c["pos"] + Vector3(cos(a) * c["r"].x * r, 0, sin(a) * c["r"].z * r)
		var top := ceiling(g)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.9, -0.1), rng.randf_range(-1, 1)).normalized()
		var hit := ray(top + Vector3.DOWN * 0.2, top + dir * 9.0)
		var end: Vector3 = hit["position"] if hit else top + dir * 2.0
		if float(rails.nearest(end)["dist"]) < 1.7: continue
		web.wire("rubber", top, end, rng.randf_range(0.1, 0.7), rng.randf_range(0.008, 0.035), Color(0.085, 0.045, 0.045), 8)
	MeshKit.add_mesh(p, MeshKit.save_mesh(web.commit(), "nest_web"), "Web")
	for spec: Array in [["Старый забой", 2], ["J4", 1], ["J6", 1], ["Затопленный забой", 1]]:
		for i in spec[1]:
			var at := spot(hall(spec[0]), 0.6, 0.9)
			if at != Vector3.INF: MeshKit.add_mesh(p, load("res://assets/meshes/bones_%d.res" % (i % 3 + 1)), "OldBones%d" % p.get_child_count(), at, Vector3(0, rng.randf() * 360.0, 0))
	# Перекур: стол, лавки, кружки.
	c = hall("Перекур")
	var o := floor_at(c["pos"].x + 1.6, c["pos"].z + 1.0, c["pos"].y)
	var k := MeshKit.new(340)
	for i in 4: k.beam("wood", Vector3(0, 0.74, -0.3 + i * 0.2), Vector3(1.5, 0.04, 0.19), k.tint(WOOD))
	for sx: float in [-0.65, 0.65]:
		for sz: float in [-0.28, 0.28]: k.beam("wood", Vector3(sx, 0.36, sz), Vector3(0.08, 0.72, 0.08), k.tint(WOOD))
	for sz: float in [-0.75, 0.75]:
		k.beam("wood", Vector3(0, 0.43, sz), Vector3(1.4, 0.05, 0.26), k.tint(WOOD))
		for sx: float in [-0.55, 0.55]: k.beam("wood", Vector3(sx, 0.2, sz), Vector3(0.07, 0.42, 0.22), k.tint(WOOD))
	for i in 3: k.rod("metal", Vector3(-0.4 + i * 0.35, 0.76, 0.1 - i * 0.08), Vector3(-0.4 + i * 0.35, 0.85, 0.1 - i * 0.08), 0.036, 0.038, 12, Color(0.55, 0.52, 0.45))
	MeshKit.add_mesh(p, MeshKit.save_mesh(k.commit(), "table"), "Table", o, Vector3(0, 28, 0))
	solid(p, o, Vector3(1.5, 0.8, 1.7), 28)
	stalactites(p)

func heap(p: Node3D, c: Dictionary) -> void:
	var at: Vector3 = c["pos"] + Vector3(-c["r"].x * 0.62, 0, -c["r"].z * 0.45)
	at = floor_at(at.x, at.z, at.y)
	var list: Array[Transform3D] = []
	for i in 130:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.9
		list.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(0.10, 0.26)), at + Vector3(cos(a) * r, maxf(0.0, 0.95 * (1.0 - r / 1.9)) + rng.randf_range(-0.05, 0.05), sin(a) * r)))
	multi(p, "Heap", "rock_1", list)
	solid(p, at, Vector3(1.9, 0.7, 1.9))

func stalactites(p: Node3D) -> void:
	for ci in Layout.CHAMBERS.size():
		var c: Dictionary = Layout.CHAMBERS[ci]
		if c["name"] in ["Склад"]: continue
		var k := MeshKit.new(400 + ci)
		var n := 0
		for i in 26:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.2, 0.92)
			var g: Vector3 = c["pos"] + Vector3(cos(a) * c["r"].x * r, 0, sin(a) * c["r"].z * r)
			var top := ceiling(g)
			if top.y - g.y < 2.7: continue
			var l := minf(rng.randf_range(0.25, 1.3), top.y - g.y - 2.4)
			if l < 0.2: continue
			n += 1
			var rad := l * rng.randf_range(0.10, 0.17) + 0.02
			var mid := top + Vector3(rng.randf_range(-0.05, 0.05), -l * 0.45, rng.randf_range(-0.05, 0.05))
			k.rod("rockprop", top + Vector3.UP * 0.12, mid, rad * 1.3, rad * 0.6, 7, k.tint(Color(0.62, 0.57, 0.52), 0.15), false)
			k.rod("rockprop", mid, top + Vector3.DOWN * l, rad * 0.6, 0.006, 7, k.tint(Color(0.62, 0.57, 0.52), 0.15), false)
		if n: MeshKit.add_mesh(p, MeshKit.save_mesh(k.commit(), "stalactites_%d" % ci), "Stalactites%d" % ci)

func bones_mesh() -> void:
	for v in 3:
		var k := MeshKit.new(310 + v)
		var r := k.rng
		var c := Color(0.95, 0.88, 0.74)
		for i in 11 + v * 4:
			var a := r.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.05, 0.55) + Vector3.UP * r.randf_range(0.02, 0.14)
			var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.12, 0.25), r.randf_range(-1, 1)).normalized() * r.randf_range(0.12, 0.24)
			var rad := r.randf_range(0.012, 0.020)
			k.rod("bone", o - d, o + d, rad, rad * 0.85, 7, k.tint(c, 0.12), false)
			for s: float in [-1.0, 1.0]:
				k.ball("bone", o + d * s + d.cross(Vector3.UP).normalized() * 0.012, rad * 1.5, k.tint(c, 0.1), 5, 7)
				k.ball("bone", o + d * s - d.cross(Vector3.UP).normalized() * 0.012, rad * 1.45, k.tint(c, 0.1), 5, 7)
		if v != 1:
			var h := Vector3(0.12, 0.13, -0.05)
			k.ball("bone", h, 0.105, c, 9, 14, Vector3(0.82, 0.95, 1.15))
			k.ball("bone", h + Vector3(0, -0.055, -0.085), 0.058, c, 7, 10, Vector3(0.95, 0.9, 0.9))
			for s: float in [-1.0, 1.0]: k.ball("rubber", h + Vector3(s * 0.036, -0.005, -0.103), 0.024, Color(0.02, 0.015, 0.01), 6, 8, Vector3(1, 1, 0.6))
			k.rod("rubber", h + Vector3(0, -0.05, -0.136), h + Vector3(0, -0.028, -0.132), 0.010, 0.003, 5, Color(0.02, 0.015, 0.01))
			for i in 6: k.beam("bone", h + Vector3(-0.026 + i * 0.0105, -0.098, -0.122), Vector3(0.009, 0.018, 0.008), c, Vector3.ZERO, 0.002)
		if v > 0:
			# Рёбра торчат дугами.
			for i in 6:
				var z := -0.3 + i * 0.085
				for s: float in [-1.0, 1.0]:
					var pts := []
					for q in 8:
						var t := q / 7.0
						pts.append(Vector3(s * sin(t * 2.5) * 0.17 - 0.1, 0.03 + sin(t * PI * 0.62) * 0.30, z))
					k.pipe("bone", pts, 0.0095, 5, k.tint(c, 0.1))
			k.pipe("bone", [Vector3(-0.1, 0.035, -0.36), Vector3(-0.1, 0.04, 0.2), Vector3(-0.08, 0.03, 0.34)], 0.021, 7, c)
		MeshKit.save_mesh(k.commit(), "bones_%d" % (v + 1))

func tub_mesh() -> void:
	var k := MeshKit.new(320)
	var c := Color(0.36, 0.27, 0.22)
	for s: float in [-1.0, 1.0]:
		k.beam("metal", Vector3(s * 0.40, 0.70, 0), Vector3(0.03, 0.62, 1.30), c, Vector3(0, 0, -s * 9), 0.004)
		k.beam("metal", Vector3(0, 0.70, s * 0.63), Vector3(0.82, 0.62, 0.03), c, Vector3(s * 5, 0, 0), 0.004)
		k.beam("steel", Vector3(s * 0.45, 1.01, 0), Vector3(0.05, 0.05, 1.36), c * 1.2)
		k.beam("steel", Vector3(0, 1.01, s * 0.66), Vector3(0.94, 0.05, 0.05), c * 1.2)
		for z: float in [-0.4, 0.4]:
			k.rod("steel", Vector3(s * 0.32, 0.16, z), Vector3(s * 0.38, 0.16, z), 0.16, 0.16, 18, GREY * 0.7)
	k.beam("metal", Vector3(0, 0.40, 0), Vector3(0.74, 0.04, 1.24), c)
	k.beam("steel", Vector3(0, 0.30, 0), Vector3(0.5, 0.12, 1.4), c)
	MeshKit.save_mesh(k.commit(), "tub")
	var p := MeshKit.new(321)
	p.rod("wood", Vector3(0, -0.45, 0), Vector3(0, 0.42, 0), 0.020, 0.017, 8, WOOD)
	p.pipe("steel", [Vector3(-0.26, 0.33, 0), Vector3(-0.13, 0.40, 0), Vector3(0, 0.42, 0), Vector3(0.13, 0.40, 0), Vector3(0.26, 0.33, 0)], 0.016, 7, GREY)
	p.rod("steel", Vector3(-0.26, 0.33, 0), Vector3(-0.35, 0.26, 0), 0.016, 0.002, 7, GREY)
	p.rod("steel", Vector3(0.26, 0.33, 0), Vector3(0.35, 0.26, 0), 0.016, 0.002, 7, GREY)
	MeshKit.save_mesh(p.commit(), "pick")

# ---------------------------------------------------------------- поверхность

func surface() -> void:
	var root := Node3D.new()
	root.name = "Surface"
	MeshKit.node(root, inst("res://scenes/world/terrain.tscn"), "Terrain")
	MeshKit.node(root, inst("res://scenes/props/booth.tscn"), "Booth", Layout.BOOTH)
	MeshKit.node(root, inst("res://scenes/props/portal.tscn"), "Portal", Vector3(0, 0, -34.9))
	MeshKit.node(root, inst("res://scenes/props/transformer.tscn"), "Transformer", Layout.TRANSFORMER)
	MeshKit.node(root, inst("res://scenes/props/delivery.tscn"), "Delivery", Layout.DELIVERY)
	var k := MeshKit.new(500)
	rail_piece(k, 0, 0.0, 18.0, 0.6)
	sleepers(k, 0, 0.0, 18.0)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "track_surface"), "Track")
	# Столбы и провода от трансформатора к будке.
	var w := MeshKit.new(501)
	var tops: Array[Vector3] = [Layout.TRANSFORMER + Vector3(0.25, 2.35, 0.18)]
	var spots := [Vector2(29.5, 14.5), Vector2(19.0, 9.6), Vector2(9.8, 3.6)]
	for i in 3:
		var p: Vector2 = spots[i]
		var y := Terrain.height(p.x, p.y)
		MeshKit.node(root, inst("res://scenes/props/pole.tscn"), "Pole%d" % i, Vector3(p.x, y, p.y), Vector3(0, 66, 0))
		tops.append(Vector3(p.x, y + 6.33, p.y))
	tops.append(Layout.BOOTH + Vector3(3.4, 3.1, -3.0))
	for i in tops.size() - 1:
		for o: float in [-0.5, 0.5]:
			var off := Vector3(o * 0.4, 0, o)
			w.wire("rubber", tops[i] + off * (0.35 if i == 0 else 1.0), tops[i + 1] + off * (0.15 if i == tops.size() - 2 else 1.0), 0.55, 0.013, Color(0.03, 0.03, 0.03), 12)
	var wires := MeshKit.add_mesh(root, MeshKit.save_mesh(w.commit(), "wires"), "Wires")
	wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for spec: Array in [["barrel", 4.35, 14.2, 0.0], ["barrel", 4.5, 15.0, 30.0], ["barrel", -4.4, 9.6, 80.0]]:
		prop(root, spec[0], Vector3(spec[1], 0, spec[2]), spec[3])
	for spec: Array in [[-5.0, 13.4, 12.0, 0.0], [-5.1, 13.3, 0.0, 0.52], [-5.0, 14.4, -8.0, 0.0]]:
		MeshKit.add_mesh(root, load("res://assets/meshes/crate.res"), "OldCrate%d" % root.get_child_count(), Vector3(spec[0], spec[3], spec[1]), Vector3(0, spec[2], 0))
	solid(root, Vector3(-5.0, 0, 13.9), Vector3(0.8, 1.0, 1.6))
	var tub := MeshKit.add_mesh(root, load("res://assets/meshes/tub.res"), "OldTub", Vector3(5.3, Terrain.height(5.3, -30.4) + 0.02, -30.4), Vector3(0, -24, 0))
	solid(root, tub.position, Vector3(0.95, 1.0, 1.4), -24)
	# То, что ломает буря: щитки у трансформатора, вышка с антенной, ель у входа.
	for i in 6:
		var at := Layout.panel_transform(i)
		MeshKit.node(root, inst("res://scenes/props/cabinet.tscn"), "Cabinet%d" % i, at.origin, Vector3(0, rad_to_deg(at.basis.get_euler().y), 0))
	MeshKit.node(root, inst("res://scenes/props/tower.tscn"), "Tower", Layout.TOWER, Vector3(0, Layout.TOWER_YAW, 0))
	MeshKit.node(root, inst("res://scenes/props/fallen_tree.tscn"), "FallenTree")
	# Кабель антенны идёт к будке по столбам вдоль тропинки.
	var a := MeshKit.new(502)
	var line: Array[Vector3] = [Layout.BOOTH + Vector3(-3.4, 3.1, -3.0)]
	for q: Vector2 in [Vector2(-9.2, 10.9), Vector2(-18.6, 9.0)]:
		var y := Terrain.height(q.x, q.y)
		MeshKit.node(root, inst("res://scenes/props/pole.tscn"), "CablePole%d" % line.size(), Vector3(q.x, y, q.y), Vector3(0, 82, 0))
		line.append(Vector3(q.x, y + 6.33, q.y))
	line.append(Layout.TOWER + Vector3(1.55, 6.6, 1.55))
	for i in line.size() - 1:
		a.wire("rubber", line[i], line[i + 1], 0.5, 0.013, Color(0.03, 0.03, 0.03), 12)
	var cable := MeshKit.add_mesh(root, MeshKit.save_mesh(a.commit(), "antenna_cable"), "AntennaCable")
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := inst("res://scenes/props/lamp.tscn")
	MeshKit.node(root, lamp, "PortalLamp", Vector3(1.2, 2.86, -34.75))
	MeshKit.save_scene(root, "res://scenes/world/surface.tscn")
