extends SceneTree
## Карты проходимости для существ -> assets/meshes/nav_surface.res и nav_mine.res.
## Поверхность считается трижды: ель стоит, лежит на входе (_lying) и уже распилена (_cut).
##   godot --headless --path . -s tools/bake_nav.gd -- mine|surface|surface_lying|surface_cut
func _init() -> void: _run.call_deferred()

func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var yard := AABB(Vector3(-46, -3, -37), Vector3(100, 14, 82))
	for spec: Array in [
		["surface", "res://scenes/world/surface.tscn", yard],
		["surface_lying", "res://scenes/world/surface.tscn", yard],
		["surface_cut", "res://scenes/world/surface.tscn", yard],
		["mine", "res://scenes/world/mine.tscn", AABB(Vector3(-115, -40, -285), Vector3(230, 46, 262))],
	]:
		if not only.is_empty() and not spec[0] in only: continue
		var t := Time.get_ticks_msec()
		var scene: Node3D = (load(spec[1]) as PackedScene).instantiate()
		# Устье шахты вырублено в сетке породы, поэтому для поверхности нужна и она.
		if str(spec[0]).begins_with("surface"):
			scene.add_child((load("res://assets/meshes/mine_rock.scn") as PackedScene).instantiate())
		root.add_child(scene)
		if str(spec[0]).begins_with("surface"):
			# Только теперь: сама ель при появлении в дереве ставит себя целой.
			for part: Array in [["Trunk", "surface"], ["Block", "surface_lying"], ["Rest", "surface_cut"]]:
				for cs in scene.get_node("FallenTree/" + part[0]).get_children():
					(cs as CollisionShape3D).disabled = spec[0] != part[1]
		var nm := NavigationMesh.new()
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		nm.cell_size = 0.25
		nm.cell_height = 0.2
		nm.agent_radius = 0.5
		nm.agent_height = 1.8
		nm.agent_max_climb = 0.4
		nm.agent_max_slope = 48.0
		# Лестница вышки узкая, поэтому на поверхности мелкие участки не выбрасываем сразу.
		nm.region_min_size = 20.0 if spec[0] == "mine" else 3.0
		nm.edge_max_length = 10.0
		nm.edge_max_error = 1.2
		nm.detail_sample_distance = 3.0
		nm.filter_baking_aabb = spec[2]
		var src := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, src, scene)
		NavigationServer3D.bake_from_source_geometry_data(nm, src)
		if spec[0] != "mine":
			await prune(nm, Vector3(1.7, 0, 6.5))
		var path := "res://assets/meshes/nav_%s.res" % spec[0]
		print(path, " ", error_string(ResourceSaver.save(nm, path)), " многоугольников: ", nm.get_polygon_count(), " за ", Time.get_ticks_msec() - t, " мс")
		scene.queue_free()
	quit()


## Оставляет только то, куда можно дойти из точки from: островки на крышах и камнях сбивали бы с пути.
func prune(nm: NavigationMesh, from: Vector3) -> void:
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, nm.cell_size)
	NavigationServer3D.map_set_cell_height(map, nm.cell_height)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, nm)
	for i in 12: await physics_frame
	if NavigationServer3D.map_get_path(map, from, from + Vector3(1, 0, 1), false).is_empty():
		push_error("карта проходов не ожила, островки не проверены")
		return
	var v := nm.get_vertices()
	var keep: Array[PackedInt32Array] = []
	var total := nm.get_polygon_count()
	for i in total:
		var poly := nm.get_polygon(i)
		var c := Vector3.ZERO
		for k in poly: c += v[k]
		c /= poly.size()
		var p := NavigationServer3D.map_get_path(map, from, c, false)
		if p.size() > 0 and p[-1].distance_to(c) < 0.5: keep.append(poly)
	nm.clear_polygons()
	for poly in keep: nm.add_polygon(poly)
	print("островков отброшено: многоугольников ", total - keep.size(), " из ", total)
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
