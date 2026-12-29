extends SceneTree
## Проверка: существа могут дойти до всех залов, будки и трансформатора.
func _init() -> void: _run.call_deferred()

func _run() -> void:
	var bad := 0
	for spec: Array in [["nav_mine", 1], ["nav_surface", 2]]:
		var r := NavigationRegion3D.new()
		r.navigation_mesh = load("res://assets/meshes/%s.res" % spec[0])
		r.navigation_layers = spec[1]
		root.add_child(r)
	for i in 12: await physics_frame
	var map := root.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	var from := Vector3(0, -15, -98)
	for c: Dictionary in Layout.CHAMBERS:
		bad += check(map, from, c["pos"], 1, "шахта: " + str(c["name"]), 2.5)
	bad += check(map, from, Vector3(0, -1.0, -44), 1, "шахта: выход", 3.0)
	var door := Vector3(1.7, 0, 6.5)
	bad += check(map, door, Vector3(1.7, 0, 12), 2, "поверхность: внутрь будки", 1.0)
	bad += check(map, door, Vector3(-2.0, 0, 11), 2, "поверхность: вглубь будки", 1.0)
	bad += check(map, door, Layout.TRANSFORMER + Vector3(-1.9, 0, 0), 2, "поверхность: трансформатор", 1.0)
	bad += check(map, door, Vector3(0, 0, -30), 2, "поверхность: у шахты", 1.5)
	var tower := Transform3D(Basis(Vector3.UP, deg_to_rad(Layout.TOWER_YAW)), Layout.TOWER)
	bad += check(map, door, tower * Vector3(2.0, Layout.TOWER_TOP, 0.6), 2, "поверхность: площадка вышки", 1.0)
	for side: float in [1.0, -1.0]:
		var p := Layout.tree_point(Layout.TREE_CUT) + Layout.tree_side() * side * 1.6
		bad += check(map, door, Vector3(p.x, 0, p.z), 2, "поверхность: пила, %s" % ("восток" if side > 0.0 else "запад"), 1.0)
	for i in Layout.BUSHES.size():
		var b := Layout.BUSHES[i]
		bad += check(map, door, Vector3(b.x, Terrain.height(b.x, b.y), b.y), 2, "куст %d" % i, 2.0, true)
	# Ель лежит или распилена: обойти её можно, а сквозь ствол дороги нет.
	var region := root.get_child(root.get_child_count() - 1) as NavigationRegion3D
	var a := Layout.tree_point(Layout.TREE_CUT) + Layout.tree_side() * 1.6
	var b := Layout.tree_point(Layout.TREE_CUT) - Layout.tree_side() * 1.9
	for kind: String in ["", "_lying", "_cut"]:
		region.navigation_mesh = load("res://assets/meshes/nav_surface%s.res" % kind)
		for i in 20: await physics_frame
		NavigationServer3D.map_force_update(map)
		var p := NavigationServer3D.map_get_path(map, Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), true, 2)
		var l := 0.0
		for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
		var far := p[-1].distance_to(Vector3(b.x, 0, b.z)) if p.size() else 999.0
		var ok := far < 1.2 and (l > 6.0 if kind == "_lying" else l < 4.5)
		bad += int(not ok)
		print("ок  " if ok else "НЕТ ", "вокруг ели%s: путь %.1f м, промах %.2f м, полигонов %d" % [kind, l, far, region.navigation_mesh.get_polygon_count()])
	print("ИТОГ: ", "ок" if bad == 0 else "ошибок %d" % bad)
	quit(1 if bad else 0)

func check(map: RID, a: Vector3, b: Vector3, layers: int, name: String, tol: float, quiet := false) -> int:
	var p := NavigationServer3D.map_get_path(map, a, b, true, layers)
	var d := p[p.size() - 1].distance_to(b) if p.size() else 999.0
	var l := 0.0
	for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
	var ok := d <= tol
	if not ok or not quiet: print("ок  " if ok else "НЕТ ", name, "  путь %.0f м, промах %.2f м" % [l, d])
	return 0 if ok else 1
