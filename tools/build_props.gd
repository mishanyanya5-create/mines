extends SceneTree
## Постройки и предметы -> scenes/props/*.tscn и сетки в assets/meshes.
##   godot --headless --path . -s tools/build_props.gd            — всё
##   godot --headless --path . -s tools/build_props.gd -- cart    — только тележка

const WOOD := Color(0.86, 0.80, 0.74)
const DARKWOOD := Color(0.50, 0.44, 0.38)
const YELLOW := Color(0.86, 0.60, 0.12)
const GREEN := Color(0.20, 0.30, 0.22)
const GREY := Color(0.42, 0.43, 0.44)
const BLACK := Color(0.055, 0.055, 0.06)
const PAPER := Color(0.80, 0.77, 0.68)
const INK := Color(0.07, 0.07, 0.08)

func _init() -> void:
	# Автозагрузки (Sfx, Net) появляются только после старта дерева сцены.
	_run.call_deferred()

func _run() -> void:
	var all := {
		"booth": booth, "portal": portal, "transformer": transformer, "pole": pole, "delivery": delivery,
		"cart": cart, "lever": lever, "flashlight": flashlight, "hands": hands, "shotgun": shotgun, "shells": shells,
		"trap": trap, "crate": crate, "barrel": barrel, "lamp": lamp,
		"toolkit": toolkit, "cabinet": cabinet, "tower": tower, "saw": saw, "torch": torch, "fallen_tree": fallen_tree,
	}
	var only := OS.get_cmdline_user_args()
	for k: String in all:
		if only.is_empty() or k in only:
			all[k].call()
	quit()

func root3d(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	return n

func body(parent: Node, name := "Body", layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	MeshKit.node(parent, b, name)
	return b

func use(parent: Node, name: String, action: String, pos: Vector3, size: Vector3, index := 0) -> Interactable:
	var i := Interactable.new()
	i.action = action
	i.index = index
	MeshKit.node(parent, i, name, pos)
	MeshKit.add_box_shape(i, "Shape", Vector3.ZERO, size)
	return i

## Лист волнистого железа.
func corrugated(kit: MeshKit, origin: Vector3, u: Vector3, v: Vector3, width: float, length: float, color: Color) -> void:
	var s := kit.st("metal")
	var up := v.cross(u).normalized()
	if up.y < 0.0: up = -up
	var n := int(width / 0.022)
	for side: float in [1.0, -1.0]:
		for i in n:
			var q := []
			for k: Vector2 in [Vector2(i, 0), Vector2(i + 1, 0), Vector2(i + 1, 1), Vector2(i, 1)]:
				var x := k.x / n * width
				var ph := x / 0.15 * TAU
				var nrm := (up - u * cos(ph) * 0.016 * TAU / 0.15).normalized() * side
				q.append([origin + u * x + v * length * k.y + up * (sin(ph) * 0.016 + side * 0.002), nrm, Vector2(x, length * k.y)])
			var order := [0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]
			for j: int in order:
				s.set_color(color)
				s.set_uv(q[j][2] * 0.5)
				s.set_normal(q[j][1])
				s.add_vertex(q[j][0])

# ====================================================================== будка

func booth() -> void:
	var root := root3d("Booth")
	root.set_script(load("res://scripts/world/booth.gd"))
	var hx := Layout.BOOTH_HALF.x
	var hz := Layout.BOOTH_HALF.y
	var H := Layout.BOOTH_HEIGHT
	var k := MeshKit.new(5)
	# Стены. Окна и проём вырезаны прямо в досках.
	var door := Rect2(hx + Layout.DOOR_X - Layout.DOOR_HALF, -0.1, Layout.DOOR_HALF * 2, Layout.DOOR_HEIGHT + 0.1)
	k.plank_wall("wood", Vector3(-hx, 0, -hz), Vector3.RIGHT, Vector3.FORWARD, hx * 2, H + 0.12, [door, Rect2(1.0, 1.05, 1.2, 0.85)], Color(0.68, 0.67, 0.64))
	k.plank_wall("wood", Vector3(-hx, 0, hz), Vector3.RIGHT, Vector3.BACK, hx * 2, H - 0.16, [Rect2(1.1, 1.32, 1.9, 0.75)], Color(0.68, 0.67, 0.64))
	k.plank_wall("wood", Vector3(-hx, 0, -hz), Vector3.BACK, Vector3.LEFT, hz * 2, H, [Rect2(3.75, 1.05, 1.2, 0.85)], Color(0.68, 0.67, 0.64))
	k.plank_wall("wood", Vector3(hx, 0, -hz), Vector3.BACK, Vector3.RIGHT, hz * 2, H, [Rect2(0.75, 1.05, 1.2, 0.85)], Color(0.68, 0.67, 0.64))
	# Каркас.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.beam("wood", Vector3(sx * hx, H * 0.5, sz * hz), Vector3(0.15, H + 0.1, 0.15), k.tint(WOOD), Vector3.ZERO, 0.01)
	for y: float in [0.12, 2.62]:
		k.beam("wood", Vector3(0, y if y > 1.0 else 0.10, hz - 0.07), Vector3(hx * 2, 0.10, 0.08), k.tint(WOOD))
		for sx: float in [-1.0, 1.0]:
			k.beam("wood", Vector3(sx * (hx - 0.07), y, 0), Vector3(0.08, 0.10, hz * 2), k.tint(WOOD))
	k.beam("wood", Vector3(-1.52, 0.10, -hz + 0.07), Vector3(4.1, 0.10, 0.08), k.tint(WOOD))
	k.beam("wood", Vector3(0, 2.66, -hz + 0.07), Vector3(hx * 2, 0.12, 0.08), k.tint(WOOD))
	for sx: float in [-1.0, 1.0]:
		k.beam("wood", Vector3(Layout.DOOR_X + sx * (Layout.DOOR_HALF + 0.05), 1.2, -hz), Vector3(0.12, 2.4, 0.20), k.tint(WOOD), Vector3.ZERO, 0.01)
	k.beam("wood", Vector3(Layout.DOOR_X, Layout.DOOR_HEIGHT + 0.06, -hz), Vector3(Layout.DOOR_HALF * 2 + 0.34, 0.14, 0.20), k.tint(WOOD), Vector3.ZERO, 0.01)
	# Оконные рамы.
	var win := func(c: Vector3, along: Vector3, w: float, h: float) -> void:
		var a := absf(along.x) > 0.5
		for s: float in [-1.0, 1.0]:
			k.beam("wood", c + Vector3.UP * s * h * 0.5, Vector3(w + 0.12, 0.06, 0.11) if a else Vector3(0.11, 0.06, w + 0.12), k.tint(WOOD))
			k.beam("wood", c + along * s * w * 0.5, Vector3(0.06, h, 0.11) if a else Vector3(0.11, h, 0.06), k.tint(WOOD))
		k.beam("wood", c, Vector3(0.035, h, 0.05) if a else Vector3(0.05, h, 0.035), k.tint(WOOD))
		k.beam("wood", c, Vector3(w, 0.035, 0.05) if a else Vector3(0.05, 0.035, w), k.tint(WOOD))
	win.call(Vector3(-hx + 1.6, 1.475, -hz), Vector3.RIGHT, 1.2, 0.85)
	win.call(Vector3(-hx + 2.05, 1.695, hz), Vector3.RIGHT, 1.9, 0.75)
	win.call(Vector3(-hx, 1.475, -hz + 4.35), Vector3.BACK, 1.2, 0.85)
	win.call(Vector3(hx, 1.475, -hz + 1.35), Vector3.BACK, 1.2, 0.85)
	# Пол и потолок.
	var n := 31
	for i in n:
		var z := -hz + (i + 0.5) * hz * 2.0 / n
		var cut := k.rng.randf_range(-1.6, 1.6)
		for part: Array in [[-hx, cut], [cut, hx]]:
			k.beam("wood", Vector3((part[0] + part[1]) * 0.5, 0.028, z), Vector3(part[1] - part[0] - 0.006, 0.05, hz * 2.0 / n - 0.007), k.tint(Color(0.55, 0.50, 0.45), 0.25), Vector3(0, 0, k.rng.randf_range(-0.05, 0.05)), 0.004)
	k.beam("wood", Vector3(Layout.DOOR_X, 0.02, -hz - 0.28), Vector3(Layout.DOOR_HALF * 2, 0.05, 0.5), k.tint(WOOD), Vector3(6, 0, 0))
	for i in 6:
		var x := -hx + 0.3 + i * (hx * 2 - 0.6) / 5.0
		k.box("wood", Transform3D(Basis(Vector3.RIGHT, 0.042), Vector3(x, 2.80, 0)), Vector3(0.08, 0.13, hz * 2 + 0.8), k.tint(WOOD, 0.15))
	for i in 4:
		corrugated(k, Vector3(-hx - 0.35 + i * 1.97, 3.10 - (i % 2) * 0.012, -hz - 0.45), Vector3.RIGHT, Vector3(0, -0.31, 7.1).normalized(), 2.02, 7.1, k.tint(Color(0.52, 0.50, 0.47), 0.15))
	# Стол.
	var dx := Layout.DESK.x
	var dz := Layout.DESK.z - Layout.BOOTH.z
	for i in 4:
		k.beam("wood", Vector3(dx, 0.765, dz - 0.30 + i * 0.2), Vector3(3.0, 0.04, 0.196), k.tint(Color(0.66, 0.55, 0.44), 0.12), Vector3.ZERO, 0.005)
	for sx: float in [-1.42, 1.42]:
		for sz: float in [-0.33, 0.33]:
			k.beam("wood", Vector3(dx + sx, 0.38, dz + sz), Vector3(0.07, 0.74, 0.07), k.tint(WOOD))
	k.beam("wood", Vector3(dx, 0.69, dz - 0.33), Vector3(2.8, 0.10, 0.03), k.tint(WOOD))
	_computer(k, dx, dz)
	k.beam("plain", Vector3(dx, 2.365, hz - 0.08), Vector3(0.72, 0.27, 0.076), Color(0.045, 0.043, 0.042), Vector3.ZERO, 0.010)
	# Железный шкаф и полка с хламом.
	k.beam("metal", Vector3(-hx + 0.32, 0.98, -hz + 0.42), Vector3(0.52, 1.85, 0.62), Color(0.36, 0.42, 0.40), Vector3.ZERO, 0.012)
	k.beam("metal", Vector3(-hx + 0.585, 0.98, -hz + 0.42), Vector3(0.012, 1.76, 0.55), Color(0.40, 0.46, 0.44), Vector3.ZERO, 0.004)
	for i in 4: k.beam("rubber", Vector3(-hx + 0.593, 1.55 + i * 0.045, -hz + 0.42), Vector3(0.006, 0.012, 0.32), BLACK, Vector3.ZERO, 0.0)
	k.beam("steel", Vector3(-hx + 0.61, 1.0, -hz + 0.62), Vector3(0.03, 0.14, 0.02), GREY)
	k.beam("wood", Vector3(-hx + 0.17, 0.72, -0.8), Vector3(0.26, 0.035, 1.75), k.tint(WOOD))
	for i in 7:
		var c: Color = [Color(0.45, 0.16, 0.12), Color(0.16, 0.26, 0.36), YELLOW, Color(0.5, 0.5, 0.48)][i % 4]
		var z := -1.55 + i * 0.25 + k.rng.randf_range(-0.03, 0.03)
		if i % 3 == 0: k.beam("plain", Vector3(-hx + 0.17, 0.80, z), Vector3(0.15, 0.13, 0.12), k.tint(c), Vector3(0, k.rng.randf_range(-20, 20), 0))
		else: k.rod("metal", Vector3(-hx + 0.17, 0.738, z), Vector3(-hx + 0.17, 0.87, z), 0.043, 0.043, 12, k.tint(c))
	# Доска для фонариков.
	k.beam("wood", Vector3(-hx + 0.06, 1.55, -0.8), Vector3(0.03, 0.16, 1.75), k.tint(WOOD))
	for i in 6: k.rod("steel", Vector3(-hx + 0.07, 1.55, -0.8 + (i - 2.5) * 0.27), Vector3(-hx + 0.15, 1.57, -0.8 + (i - 2.5) * 0.27), 0.007, 0.007, 6, GREY)
	# Щиток, выключатель и провода.
	k.beam("metal", Vector3(0.28, 1.35, -hz + 0.05), Vector3(0.10, 0.14, 0.045), Color(0.75, 0.73, 0.68))
	k.pipe("rubber", [Vector3(0.28, 1.42, -hz + 0.045), Vector3(0.28, 2.58, -hz + 0.045), Vector3(0.0, 2.70, -hz + 0.12), Vector3(0, 2.72, 0)], 0.011, 5, BLACK)
	k.rod("rubber", Vector3(0, 2.74, 0), Vector3(0, 2.46, 0), 0.009, 0.009, 5, BLACK, false)
	k.rod("metal", Vector3(0, 2.50, 0), Vector3(0, 2.37, 0), 0.035, 0.17, 18, Color(0.24, 0.34, 0.28), false)
	k.rod("metal", Vector3(0, 2.371, 0), Vector3(0, 2.50, 0), 0.168, 0.033, 18, Color(0.9, 0.88, 0.8), false)
	# Табло голосования.
	var pz := Layout.VOTE_PANEL.z - Layout.BOOTH.z
	k.beam("metal", Vector3(hx - 0.07, 1.45, pz), Vector3(0.09, 0.62, 0.56), Color(0.55, 0.52, 0.30), Vector3.ZERO, 0.012)
	k.rod("steel", Vector3(hx - 0.11, 1.33, pz), Vector3(hx - 0.145, 1.33, pz), 0.10, 0.095, 24, GREY)
	k.pipe("rubber", [Vector3(hx - 0.06, 1.75, pz), Vector3(hx - 0.06, 2.6, pz)], 0.012, 5, BLACK)
	# Карта и памятка.
	k.beam("wood", Vector3(hx - 0.045, 1.55, 1.95), Vector3(0.02, 1.16, 1.70), k.tint(WOOD), Vector3.ZERO, 0.004)
	k.beam("wood", Vector3(-0.58, 1.58, -hz + 0.045), Vector3(1.10, 0.86, 0.02), k.tint(WOOD), Vector3.ZERO, 0.004)
	# Бумага темнее обычной: в луче фонарика белый лист засвечивает буквы.
	k.beam("plain", Vector3(-0.58, 1.58, -hz + 0.06), Vector3(1.0, 0.76, 0.004), Color(0.27, 0.255, 0.215), Vector3(0, 0, -0.8), 0.0)
	# Доска над местом, где по ночам ставят наборы инструментов.
	k.beam("wood", Vector3(1.70, 0.98, hz - 0.045), Vector3(1.86, 0.24, 0.02), Color(0.16, 0.22, 0.17), Vector3.ZERO, 0.004)
	# Разметка места для тележки.
	for sx: float in [-0.72, 0.72]:
		k.beam("plain", Vector3(Layout.DOOR_X + sx, 0.056, 0.0), Vector3(0.07, 0.004, 3.0), Color(0.72, 0.52, 0.10), Vector3.ZERO, 0.0)
	k.beam("plain", Vector3(Layout.DOOR_X, 0.056, 1.5), Vector3(1.5, 0.004, 0.07), Color(0.72, 0.52, 0.10), Vector3.ZERO, 0.0)
	# Снаружи: антенна, фонарь над входом, бочка.
	k.rod("steel", Vector3(-2.6, 2.8, 1.6), Vector3(-2.6, 5.6, 1.6), 0.028, 0.018, 8, GREY)
	for i in 5: k.rod("steel", Vector3(-2.6 - 0.55 + i * 0.09, 4.4 + i * 0.26, 1.6), Vector3(-2.6 + 0.55 - i * 0.09, 4.4 + i * 0.26, 1.6), 0.009, 0.009, 5, GREY)
	k.pipe("metal", [Vector3(Layout.DOOR_X, 2.62, -hz - 0.03), Vector3(Layout.DOOR_X, 2.72, -hz - 0.32), Vector3(Layout.DOOR_X, 2.64, -hz - 0.40)], 0.018, 6, GREY)
	k.rod("metal", Vector3(Layout.DOOR_X, 2.66, -hz - 0.40), Vector3(Layout.DOOR_X, 2.55, -hz - 0.42), 0.04, 0.15, 16, Color(0.3, 0.33, 0.3), false)
	k.rod("metal", Vector3(Layout.DOOR_X, 2.551, -hz - 0.42), Vector3(Layout.DOOR_X, 2.66, -hz - 0.40), 0.148, 0.038, 16, Color(0.85, 0.85, 0.8), false)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "booth"), "Mesh")
	# Стёкла отдельно: они не должны отбрасывать тень.
	var g := MeshKit.new(6)
	var gc := Color(0.30, 0.34, 0.33, 0.07)
	g.beam("glass", Vector3(-hx + 1.6, 1.475, -hz), Vector3(1.2, 0.85, 0.006), gc, Vector3.ZERO, 0.0)
	g.beam("glass", Vector3(-hx + 2.05, 1.695, hz), Vector3(1.9, 0.75, 0.006), gc, Vector3.ZERO, 0.0)
	g.beam("glass", Vector3(-hx, 1.475, -hz + 4.35), Vector3(0.006, 0.85, 1.2), gc, Vector3.ZERO, 0.0)
	g.beam("glass", Vector3(hx, 1.475, -hz + 1.35), Vector3(0.006, 0.85, 1.2), gc, Vector3.ZERO, 0.0)
	var gm := MeshKit.add_mesh(root, MeshKit.save_mesh(g.commit(), "booth_glass"), "Glass")
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Лампочки меняют материал, когда пропадает свет.
	var bulb := MeshKit.new(7)
	bulb.ball("glow_warm", Vector3.ZERO, 0.045, Color.WHITE, 8, 12, Vector3(1, 1.25, 1))
	var bm := MeshKit.save_mesh(bulb.commit(), "bulb")
	MeshKit.add_mesh(root, bm, "Bulb", Vector3(0, 2.40, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MeshKit.add_mesh(root, bm, "PorchBulb", Vector3(Layout.DOOR_X, 2.57, -hz - 0.42)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.66)
	l.light_energy = 6.0
	l.omni_range = 11.0
	l.omni_attenuation = 1.1
	l.shadow_enabled = true
	l.shadow_bias = 0.04
	l.light_volumetric_fog_energy = 0.6
	MeshKit.node(root, l, "Lamp", Vector3(0, 2.30, 0))
	var pl := SpotLight3D.new()
	pl.light_color = Color(1.0, 0.78, 0.50)
	pl.light_energy = 5.0
	pl.spot_range = 9.0
	pl.spot_angle = 62.0
	pl.spot_attenuation = 0.9
	pl.shadow_enabled = true
	pl.light_volumetric_fog_energy = 2.0
	MeshKit.node(root, pl, "PorchLamp", Vector3(Layout.DOOR_X, 2.52, -hz - 0.42), Vector3(-72, 0, 0))
	# Экран: картинку на него выводит игра.
	var screen := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.415, 0.312)
	screen.mesh = q
	MeshKit.node(root, screen, "Screen", Vector3(dx, 1.055, dz - 0.232), Vector3(0, 180, 0))
	var sl := OmniLight3D.new()
	sl.light_color = Color(0.55, 0.85, 0.80)
	sl.light_energy = 0.35
	sl.omni_range = 2.2
	MeshKit.node(root, sl, "ScreenLight", Vector3(dx, 1.05, dz - 0.6))
	# Надписи.
	MeshKit.label(root, "VoteTitle", "ГОЛОСОВАНИЕ", Vector3(hx - 0.118, 1.69, pz), Vector3(0, -90, 0), 40, INK, 0.0016)
	MeshKit.label(root, "VoteText", "ЗАВЕРШИТЬ НОЧЬ", Vector3(hx - 0.118, 1.52, pz), Vector3(0, -90, 0), 40, Color(0.45, 0.06, 0.04), 0.0017)
	MeshKit.label(root, "VoteCount", "0 / 1", Vector3(hx - 0.118, 1.195, pz), Vector3(0, -90, 0), 40, INK, 0.0014)
	var btn := MeshKit.new(8)
	btn.rod("plain", Vector3.ZERO, Vector3(-0.045, 0, 0), 0.075, 0.068, 24, Color(0.62, 0.05, 0.04))
	MeshKit.add_mesh(root, MeshKit.save_mesh(btn.commit(), "vote_button"), "VoteButton", Vector3(hx - 0.145, 1.33, pz))
	MeshKit.label(root, "Clock", "22:00", Vector3(dx, 2.36, hz - 0.121), Vector3(0, 180, 0), 64, Color(1.0, 0.22, 0.12), 0.0032, false).shaded = false
	MeshKit.label(root, "Rules", "ПАМЯТКА СМЕНЫ\n\n1. Возьмите фонарики со стены.\n2. Один остаётся у компьютера: снимки\n    делаются только отсюда.\n3. Остальные катят тележку к рельсам\n    и дальше в шахту. На развилках —\n    рычаг.\n4. Нашли его — кричите в рацию\n    тележки, пусть снимают. Вспышка\n    его прогонит.\n5. Верните тележку в будку: в ней\n    роутер, без него снимки не продать.\n6. БЕРЕГИТЕ ТОК, СИДИТЕ БЕЗ СВЕТА.\n    Скребутся в дверь — включайте!", Vector3(-1.045, 1.587, -hz + 0.066), Vector3(0, 0, -0.8), 40, INK, 0.00093, false)
	(root.get_node("Rules") as Label3D).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	MeshKit.label(root, "Kits", "НАБОРЫ ИНСТРУМЕНТОВ", Vector3(1.70, 0.98, hz - 0.058), Vector3(0, 180, 0), 48, Color(0.86, 0.70, 0.30), 0.0026)
	MeshKit.label(root, "Sign", "НАБЛЮДАТЕЛЬНЫЙ ПУНКТ", Vector3(-1.5, 2.62, -hz - 0.075), Vector3(0, 180, 0), 56, Color(0.75, 0.72, 0.62), 0.0036)
	_map(root, hx)
	# Столкновения.
	var b := body(root)
	var dl := Layout.DOOR_X - Layout.DOOR_HALF
	var dr := Layout.DOOR_X + Layout.DOOR_HALF
	MeshKit.add_box_shape(b, "NorthLeft", Vector3((-hx + dl) * 0.5, 1.5, -hz), Vector3(hx + dl, 3.0, 0.14))
	MeshKit.add_box_shape(b, "NorthRight", Vector3((hx + dr) * 0.5, 1.5, -hz), Vector3(hx - dr, 3.0, 0.14))
	MeshKit.add_box_shape(b, "Lintel", Vector3(Layout.DOOR_X, 2.7, -hz), Vector3(2.3, 0.6, 0.14))
	MeshKit.add_box_shape(b, "South", Vector3(0, 1.5, hz), Vector3(hx * 2, 3.0, 0.14))
	MeshKit.add_box_shape(b, "West", Vector3(-hx, 1.5, 0), Vector3(0.14, 3.0, hz * 2))
	MeshKit.add_box_shape(b, "East", Vector3(hx, 1.5, 0), Vector3(0.14, 3.0, hz * 2))
	MeshKit.add_box_shape(b, "Roof", Vector3(0, 3.0, 0), Vector3(hx * 2 + 0.6, 0.1, hz * 2 + 0.8))
	MeshKit.add_box_shape(b, "Floor", Vector3(0, -0.2, 0), Vector3(hx * 2, 0.5, hz * 2))
	MeshKit.add_box_shape(b, "Desk", Vector3(dx, 0.4, dz), Vector3(3.0, 0.8, 0.78))
	MeshKit.add_box_shape(b, "Monitor", Vector3(dx, 1.05, dz), Vector3(0.5, 0.5, 0.46))
	MeshKit.add_box_shape(b, "Locker", Vector3(-hx + 0.32, 0.95, -hz + 0.42), Vector3(0.55, 1.9, 0.64))
	# С чем можно взаимодействовать.
	use(root, "UseComputer", "computer", Vector3(dx, 1.0, dz - 0.1), Vector3(1.3, 0.62, 0.62))
	use(root, "UseSwitch", "light_switch", Vector3(0.28, 1.35, -hz + 0.07), Vector3(0.26, 0.3, 0.16))
	use(root, "UseVote", "vote", Vector3(hx - 0.1, 1.45, pz), Vector3(0.24, 0.66, 0.6))
	MeshKit.save_scene(root, "res://scenes/props/booth.tscn")

func _computer(k: MeshKit, dx: float, dz: float) -> void:
	var beige := Color(0.60, 0.57, 0.47)
	k.beam("plain", Vector3(dx, 0.80, dz), Vector3(0.30, 0.03, 0.28), k.tint(beige))
	k.beam("plain", Vector3(dx, 1.05, dz - 0.19), Vector3(0.52, 0.44, 0.07), beige, Vector3.ZERO, 0.016)
	k.beam("plain", Vector3(dx, 1.05, dz - 0.03), Vector3(0.47, 0.40, 0.28), beige * 0.94, Vector3.ZERO, 0.03)
	k.beam("plain", Vector3(dx, 1.05, dz + 0.16), Vector3(0.36, 0.31, 0.14), beige * 0.88, Vector3.ZERO, 0.03)
	k.beam("rubber", Vector3(dx, 1.055, dz - 0.2262), Vector3(0.43, 0.327, 0.006), BLACK, Vector3.ZERO, 0.002)
	k.beam("glow_green", Vector3(dx + 0.21, 0.853, dz - 0.226), Vector3(0.012, 0.007, 0.006), Color.WHITE, Vector3.ZERO, 0.0)
	k.beam("plain", Vector3(dx - 0.05, 0.795, dz - 0.31), Vector3(0.46, 0.022, 0.16), beige * 0.9, Vector3(-3, 1.5, 0), 0.006)
	for r in 5:
		for c in 15:
			k.beam("plain", Vector3(dx - 0.05 - 0.2065 + c * 0.0295, 0.812, dz - 0.365 + r * 0.0275), Vector3(0.024, 0.010, 0.022), k.tint(beige * 1.06, 0.03), Vector3(-3, 1.5, 0), 0.0)
	k.ball("plain", Vector3(dx + 0.33, 0.797, dz - 0.29), 0.034, beige * 0.95, 6, 12, Vector3(0.85, 0.55, 1.4))
	k.pipe("rubber", [Vector3(dx + 0.33, 0.797, dz - 0.25), Vector3(dx + 0.36, 0.79, dz - 0.05), Vector3(dx + 0.30, 0.79, dz + 0.25)], 0.003, 4, BLACK)
	# Системный блок, рация, кружка, бумаги.
	k.beam("plain", Vector3(dx + 1.02, 0.30, dz + 0.03), Vector3(0.20, 0.48, 0.46), beige * 0.92, Vector3.ZERO, 0.01)
	k.beam("rubber", Vector3(dx + 1.02, 0.46, dz - 0.203), Vector3(0.15, 0.035, 0.004), BLACK, Vector3.ZERO, 0.0)
	k.beam("glow_green", Vector3(dx + 1.07, 0.34, dz - 0.203), Vector3(0.012, 0.012, 0.006), Color.WHITE, Vector3.ZERO, 0.0)
	var rx := Layout.COMPUTER_SPEAKER.x
	k.beam("metal", Vector3(rx, 0.90, dz + 0.02), Vector3(0.34, 0.23, 0.20), Color(0.27, 0.30, 0.26), Vector3(0, 14, 0), 0.01)
	var rb := Transform3D(Basis(Vector3.UP, deg_to_rad(14)), Vector3(rx, 0.90, dz + 0.02))
	for i in 9: k.box("rubber", rb * Transform3D(Basis.IDENTITY, Vector3(-0.06, -0.075 + i * 0.019, -0.101)), Vector3(0.17, 0.007, 0.006), BLACK, 0.0)
	for i in 2: k.rod("steel", rb * Vector3(0.105, 0.045 - i * 0.085, -0.10), rb * Vector3(0.105, 0.045 - i * 0.085, -0.122), 0.022, 0.020, 14, GREY)
	k.rod("steel", rb * Vector3(0.14, 0.11, 0.05), rb * Vector3(0.20, 0.55, 0.09), 0.004, 0.003, 5, GREY)
	k.rod("rubber", Vector3(rx + 0.36, 0.785, dz - 0.13), Vector3(rx + 0.36, 0.80, dz - 0.13), 0.05, 0.045, 14, BLACK)
	k.pipe("rubber", [Vector3(rx + 0.36, 0.80, dz - 0.13), Vector3(rx + 0.36, 0.93, dz - 0.12), Vector3(rx + 0.36, 1.0, dz - 0.18)], 0.007, 6, BLACK)
	k.ball("rubber", Vector3(rx + 0.36, 1.0, dz - 0.20), 0.022, BLACK, 6, 10, Vector3(1, 1, 1.5))
	k.rod("plain", Vector3(dx + 0.62, 0.785, dz - 0.05), Vector3(dx + 0.62, 0.88, dz - 0.05), 0.038, 0.041, 14, Color(0.55, 0.14, 0.10))
	k.rod("plain", Vector3(dx + 0.62, 0.881, dz - 0.05), Vector3(dx + 0.62, 0.874, dz - 0.05), 0.036, 0.035, 14, Color(0.10, 0.06, 0.03))
	for i in 5: k.beam("plain", Vector3(dx + 0.98 + k.rng.randf_range(-0.05, 0.05), 0.787 + i * 0.0015, dz - 0.1 + k.rng.randf_range(-0.04, 0.04)), Vector3(0.21, 0.001, 0.297), k.tint(PAPER, 0.06), Vector3(0, k.rng.randf_range(-14, 14), 0), 0.0)

## Бумажная карта шахты. Рисуется по тем же данным, что и сами рельсы.
func _map(root: Node3D, hx: float) -> void:
	var rails := Rails.new()
	var W := 1024
	var Hh := 700
	var img := Image.create(W, Hh, false, Image.FORMAT_RGB8)
	var noise := Image.load_from_file("res://assets/textures/noise.png")
	for y in Hh:
		for x in W:
			var n := noise.get_pixel(x / 2 % 256, y / 2 % 256)
			var e := minf(minf(x, W - x), minf(y, Hh - y)) / 60.0
			var c := Color(0.74, 0.68, 0.53) * (0.82 + n.r * 0.3) * lerpf(0.78, 1.0, clampf(e, 0.0, 1.0))
			if x % 64 == 0 or y % 64 == 0: c = c * 0.93
			img.set_pixel(x, y, c)
	var to := func(p: Vector3) -> Vector2: return Vector2(W * 0.5 + p.x * 4.05, 672.0 + (p.z + 20.0) * 2.42)
	var line := func(a: Vector2, b: Vector2, r: float, c: Color) -> void:
		for i in int(a.distance_to(b)) + 1:
			var p := a.move_toward(b, i)
			for dy in range(-ceili(r), ceili(r) + 1):
				for ddx in range(-ceili(r), ceili(r) + 1):
					if ddx * ddx + dy * dy <= r * r:
						var q := Vector2i(int(p.x) + ddx, int(p.y) + dy)
						if q.x >= 0 and q.y >= 0 and q.x < W and q.y < Hh: img.set_pixelv(q, c)
	var ink := Color(0.13, 0.11, 0.10)
	for pass_spec: Array in Layout.PASSAGES:
		var pts: Array[Vector2] = []
		for p: Variant in pass_spec: pts.append(to.call(rails.position(p[0], rails.length(p[0]) * float(p[1])) if p is Array else p))
		for i in pts.size() - 1:
			var l := pts[i].distance_to(pts[i + 1])
			var t := 0.0
			while t < l:
				line.call(pts[i].move_toward(pts[i + 1], t), pts[i].move_toward(pts[i + 1], minf(t + 7.0, l)), 1.2, ink * 1.8)
				t += 14.0
	for e in rails.edges.size():
		var ed := rails.edges[e]
		for i in range(0, ed.pts.size() - 1): line.call(to.call(ed.pts[i]), to.call(ed.pts[i + 1]), 2.6, ink)
		for i in range(4, ed.pts.size() - 2, 7):
			var a: Vector2 = to.call(ed.pts[i])
			var d: Vector2 = ((to.call(ed.pts[i + 1]) as Vector2) - a).normalized().orthogonal() * 6.0
			line.call(a - d, a + d, 1.0, ink)
	for j in rails.junctions:
		var c: Vector2 = to.call(Layout.NODES[j.node]["pos"])
		for i in 28: line.call(c + Vector2.from_angle(TAU * i / 28.0) * 10.0, c + Vector2.from_angle(TAU * (i + 1) / 28.0) * 10.0, 2.0, Color(0.62, 0.10, 0.07))
	img.save_png("res://assets/textures/map.png")
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.58, 1.08)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/map.png") if ResourceLoader.exists("res://assets/textures/map.png") else null
	m.roughness = 0.95
	mi.material_override = m
	MeshKit.node(root, mi, "Map", Vector3(hx - 0.058, 1.55, 1.95), Vector3(0, -90, 0))
	var put := func(name: String, text: String, p: Vector3, off: Vector2, size: int, col: Color) -> void:
		var c: Vector2 = (to.call(p) as Vector2) + off
		var u := (c.x / W - 0.5) * 1.58
		var v := (0.5 - c.y / Hh) * 1.08
		MeshKit.label(root, name, text, Vector3(hx - 0.062, 1.55 + v, 1.95 + u), Vector3(0, -90, 0), size, col, 0.0011)
	put.call("MapTitle", "ШАХТА № 6", Vector3(-88, 0, -30), Vector2(40, 0), 64, ink)
	put.call("Map1", "СТАРЫЙ ЗАБОЙ", Vector3(-84, 0, -119), Vector2(10, 34), 34, ink)
	put.call("Map2", "СКЛАД", Vector3(84, 0, -117), Vector2(0, 32), 34, ink)
	put.call("Map3", "ЗАТОПЛЕННЫЙ ЗАБОЙ", Vector3(-92, 0, -207), Vector2(20, -28), 34, ink)
	put.call("Map4", "КРИСТАЛЛЫ", Vector3(92, 0, -208), Vector2(-10, -28), 34, ink)
	put.call("Map5", "ГНЕЗДО", Vector3(0, 0, -264), Vector2(80, 8), 40, Color(0.62, 0.10, 0.07))
	put.call("Map6", "ПЕРЕКУР", Vector3(0, 0, -158), Vector2(0, -20), 28, ink)
	put.call("Map7", "ВЫХОД", Vector3(0, 0, -20), Vector2(62, -14), 34, ink)

# ====================================================================== вход в шахту

func portal() -> void:
	var root := root3d("Portal")
	var k := MeshKit.new(12)
	for i in 4:
		var z := -i * 1.25
		for s: float in [-1.0, 1.0]:
			k.beam("wood", Vector3(s * 1.98, 1.5, z), Vector3(0.24, 3.15, 0.24), k.tint(DARKWOOD * 1.1), Vector3(0, k.rng.randf_range(-3, 3), -s * 2.5), 0.02)
			k.beam("wood", Vector3(s * 1.62, 2.76, z), Vector3(0.13, 0.95, 0.13), k.tint(DARKWOOD), Vector3(0, 0, s * 45), 0.012)
		k.beam("wood", Vector3(0, 3.12, z), Vector3(4.7, 0.27, 0.27), k.tint(DARKWOOD * 1.1), Vector3(0, 0, k.rng.randf_range(-0.8, 0.8)), 0.02)
	for s: float in [-1.0, 1.0]:
		for i in 13:
			k.beam("wood", Vector3(s * 2.13, 0.14 + i * 0.235, -1.9), Vector3(0.05, 0.225, 4.0), k.tint(DARKWOOD, 0.25), Vector3(k.rng.randf_range(-0.5, 0.5), 0, 0))
		# Подпорная стенка по бокам от входа.
		for i in 12:
			var l := 1.7 - i * 0.05 + k.rng.randf_range(-0.12, 0.12)
			k.beam("wood", Vector3(s * (2.05 + l * 0.5), 0.13 + i * 0.235, 0.02 - i * 0.012), Vector3(l, 0.225, 0.06), k.tint(DARKWOOD, 0.25), Vector3(0, 0, k.rng.randf_range(-0.6, 0.6)))
		k.beam("wood", Vector3(s * 3.45, 1.2, 0.09), Vector3(0.18, 2.6, 0.16), k.tint(DARKWOOD), Vector3(0, 0, s * 1.5), 0.015)
	for i in 15:
		k.beam("wood", Vector3(-2.3 + i * 0.33, 3.29, -1.9), Vector3(0.31, 0.05, 4.1), k.tint(DARKWOOD, 0.25), Vector3(0, 0, k.rng.randf_range(-1, 1)))
	k.beam("wood", Vector3(0, 3.52, 0.10), Vector3(2.7, 0.52, 0.05), k.tint(Color(0.62, 0.56, 0.48)), Vector3(0, 0, -1.2), 0.008)
	k.beam("metal", Vector3(-2.75, 1.55, 0.09), Vector3(0.78, 0.56, 0.02), YELLOW, Vector3(0, 0, 3), 0.004)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "portal"), "Mesh")
	MeshKit.label(root, "Sign", "ШАХТА  № 6", Vector3(0, 3.52, 0.128), Vector3(0, 0, -1.2), 88, Color(0.10, 0.09, 0.08), 0.0042)
	MeshKit.label(root, "Warning", "СТОЙ!\nПРОХОД\nЗАПРЕЩЁН", Vector3(-2.75, 1.55, 0.102), Vector3(0, 0, 3), 44, INK, 0.0028)
	var b := body(root)
	for s: float in [-1.0, 1.0]:
		MeshKit.add_box_shape(b, "Side%d" % int(s), Vector3(s * 2.08, 1.6, -1.9), Vector3(0.26, 3.2, 4.1))
		MeshKit.add_box_shape(b, "Front%d" % int(s), Vector3(s * 2.85, 1.4, 0.0), Vector3(1.6, 2.8, 0.2))
	MeshKit.add_box_shape(b, "Top", Vector3(0, 3.3, -1.9), Vector3(4.6, 0.3, 4.1))
	MeshKit.save_scene(root, "res://scenes/props/portal.tscn")

# ====================================================================== трансформатор

func transformer() -> void:
	var root := root3d("Transformer")
	root.set_script(load("res://scripts/world/transformer.gd"))
	var k := MeshKit.new(14)
	k.beam("concrete", Vector3(0, 0.08, 0), Vector3(3.3, 0.24, 2.7), Color(0.9, 0.9, 0.88), Vector3.ZERO, 0.03)
	k.beam("metal", Vector3(0.25, 1.05, 0), Vector3(1.35, 1.65, 1.0), GREEN * 1.5, Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		for i in 13:
			k.beam("metal", Vector3(-0.33 + i * 0.096, 1.0, s * 0.66), Vector3(0.018, 1.25, 0.30), k.tint(GREEN * 1.4), Vector3.ZERO, 0.0)
		k.rod("metal", Vector3(-0.42, 1.68, s * 0.68), Vector3(0.92, 1.68, s * 0.68), 0.045, 0.045, 10, GREEN * 1.3)
		k.rod("metal", Vector3(-0.42, 0.34, s * 0.68), Vector3(0.92, 0.34, s * 0.68), 0.045, 0.045, 10, GREEN * 1.3)
	k.rod("metal", Vector3(-0.2, 2.22, -0.28), Vector3(0.7, 2.22, -0.28), 0.17, 0.17, 18, GREEN * 1.4)
	k.beam("metal", Vector3(0.25, 1.99, -0.28), Vector3(0.10, 0.2, 0.12), GREEN)
	for i in 3:
		var base := Vector3(-0.12 + i * 0.37, 1.88, 0.18)
		for q in 6:
			k.rod("plain", base + Vector3.UP * q * 0.065, base + Vector3.UP * (q * 0.065 + 0.045), 0.075 - q * 0.006, 0.040, 14, Color(0.42, 0.20, 0.13))
		k.rod("steel", base, base + Vector3.UP * 0.50, 0.014, 0.014, 6, GREY)
	# Щит управления смотрит на тропинку (-X).
	k.beam("metal", Vector3(-0.72, 1.12, 0), Vector3(0.45, 1.75, 0.82), Color(0.50, 0.52, 0.50), Vector3.ZERO, 0.015)
	k.beam("metal", Vector3(-0.955, 1.12, 0), Vector3(0.02, 1.62, 0.70), Color(0.56, 0.58, 0.55), Vector3.ZERO, 0.006)
	k.beam("rubber", Vector3(-0.968, 1.62, 0), Vector3(0.012, 0.30, 0.52), BLACK, Vector3.ZERO, 0.0)
	for i in 3:
		k.rod("plain", Vector3(-0.970, 1.62, -0.17 + i * 0.17), Vector3(-0.984, 1.62, -0.17 + i * 0.17), 0.062, 0.062, 18, Color(0.85, 0.83, 0.74))
		k.beam("rubber", Vector3(-0.986, 1.635, -0.17 + i * 0.17), Vector3(0.004, 0.055, 0.005), BLACK, Vector3(25.0 - i * 24.0, 0, 0), 0.0)
	k.beam("metal", Vector3(-0.97, 0.78, 0.0), Vector3(0.008, 0.30, 0.30), YELLOW, Vector3(45, 0, 0), 0.0)
	# Ограда.
	for p: Vector2 in [Vector2(1.9, -1.6), Vector2(1.9, 1.6), Vector2(0.0, -1.6), Vector2(0.0, 1.6), Vector2(-1.7, -1.6), Vector2(-1.7, 1.6)]:
		k.rod("metal", Vector3(p.x, -0.1, p.y), Vector3(p.x, 1.75, p.y), 0.035, 0.035, 8, Color(0.45, 0.45, 0.44))
	for y: float in [0.35, 0.8, 1.25, 1.65]:
		k.wire("steel", Vector3(-1.7, y, -1.6), Vector3(1.9, y, -1.6), 0.03, 0.006, GREY, 6)
		k.wire("steel", Vector3(-1.7, y, 1.6), Vector3(1.9, y, 1.6), 0.03, 0.006, GREY, 6)
		k.wire("steel", Vector3(1.9, y, -1.6), Vector3(1.9, y, 1.6), 0.03, 0.006, GREY, 6)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "transformer"), "Mesh")
	var br := MeshKit.new(15)
	br.beam("plain", Vector3(-0.03, 0.10, 0), Vector3(0.035, 0.22, 0.05), Color(0.60, 0.07, 0.05), Vector3.ZERO, 0.006)
	br.rod("steel", Vector3(0, 0, -0.06), Vector3(0, 0, 0.06), 0.022, 0.022, 10, GREY)
	MeshKit.add_mesh(root, MeshKit.save_mesh(br.commit(), "breaker"), "Breaker", Vector3(-0.985, 1.22, 0))
	var led := MeshKit.new(16)
	led.ball("glow_green", Vector3.ZERO, 0.028, Color.WHITE, 6, 12)
	MeshKit.add_mesh(root, MeshKit.save_mesh(led.commit(), "led_ball"), "Status", Vector3(-0.97, 1.84, 0.0))
	MeshKit.label(root, "Danger", "⚡\nНЕ ВЛЕЗАЙ\nУБЬЁТ", Vector3(-0.978, 0.79, 0), Vector3(0, -90, 0), 34, INK, 0.0022)
	var l := OmniLight3D.new()
	l.light_color = Color(0.25, 1.0, 0.4)
	l.light_energy = 0.7
	l.omni_range = 4.5
	MeshKit.node(root, l, "StatusLight", Vector3(-1.15, 1.85, 0))
	var sp := GPUParticles3D.new()
	sp.amount = 26
	sp.lifetime = 0.7
	sp.explosiveness = 0.85
	sp.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(-1, 0.6, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.5
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.4
	sp.process_material = pm
	pm.particle_flag_align_y = true
	var ramp := GradientTexture1D.new()
	ramp.gradient = Fx.spark_ramp()
	pm.color_ramp = ramp
	sp.draw_pass_1 = Fx.spark_mesh(0.060)
	MeshKit.node(root, sp, "Sparks", Vector3(-0.95, 1.6, 0.1))
	var b := body(root)
	MeshKit.add_box_shape(b, "Tank", Vector3(0.1, 1.1, 0), Vector3(2.1, 2.2, 1.7))
	MeshKit.add_box_shape(b, "Pad", Vector3(0, 0.08, 0), Vector3(3.3, 0.24, 2.7))
	MeshKit.add_box_shape(b, "FenceN", Vector3(0.1, 0.9, -1.6), Vector3(3.6, 1.8, 0.08))
	MeshKit.add_box_shape(b, "FenceS", Vector3(0.1, 0.9, 1.6), Vector3(3.6, 1.8, 0.08))
	MeshKit.add_box_shape(b, "FenceE", Vector3(1.9, 0.9, 0), Vector3(0.08, 1.8, 3.2))
	use(root, "UseTransformer", "transformer", Vector3(-0.95, 1.2, 0), Vector3(0.5, 1.7, 0.95))
	MeshKit.save_scene(root, "res://scenes/props/transformer.tscn")

func pole() -> void:
	var root := root3d("Pole")
	var k := MeshKit.new(17)
	k.rod("bark", Vector3(0, -0.3, 0), Vector3(0, 6.6, 0), 0.13, 0.09, 10, Color(0.8, 0.76, 0.70))
	k.beam("wood", Vector3(0, 6.1, 0), Vector3(1.3, 0.11, 0.10), DARKWOOD)
	for x: float in [-0.55, 0.55]:
		k.rod("plain", Vector3(x, 6.15, 0), Vector3(x, 6.32, 0), 0.045, 0.03, 10, Color(0.42, 0.20, 0.13))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "pole"), "Mesh")
	var b := body(root)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.15
	cy.height = 6.0
	cs.shape = cy
	MeshKit.node(b, cs, "Shape", Vector3(0, 3, 0))
	MeshKit.save_scene(root, "res://scenes/props/pole.tscn")

func delivery() -> void:
	var root := root3d("Delivery")
	var k := MeshKit.new(18)
	for i in 3: k.beam("wood", Vector3(0, 0.07, -0.6 + i * 0.6), Vector3(1.9, 0.10, 0.10), k.tint(DARKWOOD))
	for i in 9: k.beam("wood", Vector3(-0.86 + i * 0.215, 0.14, 0), Vector3(0.18, 0.03, 1.4), k.tint(WOOD, 0.2))
	k.beam("wood", Vector3(-1.05, 0.85, -0.75), Vector3(0.09, 1.8, 0.09), k.tint(DARKWOOD))
	k.beam("wood", Vector3(-1.05, 1.55, -0.69), Vector3(1.05, 0.34, 0.03), k.tint(WOOD), Vector3(0, 0, 2))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "delivery"), "Mesh")
	MeshKit.label(root, "Sign", "ДОСТАВКА", Vector3(-1.05, 1.55, -0.672), Vector3(0, 0, 2), 60, INK, 0.0036)
	var b := body(root)
	MeshKit.add_box_shape(b, "Pallet", Vector3(0, 0.08, 0), Vector3(1.9, 0.15, 1.4))
	MeshKit.save_scene(root, "res://scenes/props/delivery.tscn")

# ====================================================================== тележка

func cart() -> void:
	var root := AnimatableBody3D.new()
	root.name = "Cart"
	root.sync_to_physics = false
	root.collision_layer = 4
	root.collision_mask = 0
	root.set_script(load("res://scripts/entities/cart.gd"))
	var k := MeshKit.new(20)
	# Рама и колёса. Перёд тележки — это -Z.
	for s: float in [-1.0, 1.0]:
		k.beam("steel", Vector3(s * 0.40, 0.30, 0), Vector3(0.07, 0.10, 1.55), GREY, Vector3.ZERO, 0.008)
		k.beam("steel", Vector3(0, 0.30, s * 0.74), Vector3(0.86, 0.10, 0.07), GREY, Vector3.ZERO, 0.008)
		k.beam("rubber", Vector3(0, 0.33, s * 0.82), Vector3(0.30, 0.14, 0.07), BLACK, Vector3.ZERO, 0.02)
	for i in 7: k.beam("wood", Vector3(0, 0.375, -0.66 + i * 0.22), Vector3(0.90, 0.045, 0.21), k.tint(WOOD, 0.18))
	for s: float in [-1.0, 1.0]:
		for i in 2: k.beam("wood", Vector3(s * 0.455, 0.47 + i * 0.145, 0), Vector3(0.028, 0.135, 1.52), k.tint(DARKWOOD * 1.25, 0.15))
		for z: float in [-0.72, 0.0, 0.72]: k.beam("metal", Vector3(s * 0.475, 0.50, z), Vector3(0.018, 0.34, 0.06), Color(0.32, 0.30, 0.28), Vector3.ZERO, 0.003)
		k.beam("wood", Vector3(0, 0.47, s * 0.75), Vector3(0.90, 0.135, 0.028), k.tint(DARKWOOD * 1.25))
	# Ручки спереди и сзади: толкать можно с любой стороны. Тени они не дают, иначе передняя
	# резала бы луч фонаря пополам.
	var hk := MeshKit.new(25)
	for s: float in [-1.0, 1.0]:
		hk.pipe("steel", [Vector3(-0.36, 0.34, s * 0.76), Vector3(-0.36, 0.72, s * 0.94), Vector3(-0.36, 1.0, s * 1.04), Vector3(0.36, 1.0, s * 1.04), Vector3(0.36, 0.72, s * 0.94), Vector3(0.36, 0.34, s * 0.76)], 0.017, 8, GREY)
		hk.rod("rubber", Vector3(-0.27, 1.0, s * 1.04), Vector3(0.27, 1.0, s * 1.04), 0.024, 0.024, 10, BLACK)
	var handles := MeshKit.add_mesh(root, MeshKit.save_mesh(hk.commit(), "cart_handles"), "Handles")
	handles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Мачта камеры, аккумулятор, роутер, рация, кабели.
	k.beam("metal", Vector3(0, 0.42, 0.05), Vector3(0.22, 0.05, 0.22), Color(0.35, 0.35, 0.35))
	k.rod("steel", Vector3(0, 0.42, 0.05), Vector3(0, 1.28, 0.05), 0.030, 0.026, 12, GREY)
	for a in 3:
		var d := Vector3(cos(a * TAU / 3.0 + 0.5), 0, sin(a * TAU / 3.0 + 0.5))
		k.rod("steel", Vector3(0, 0.80, 0.05), Vector3(0, 0.42, 0.05) + d * 0.24, 0.010, 0.010, 6, GREY)
	k.beam("plain", Vector3(-0.24, 0.51, 0.44), Vector3(0.34, 0.22, 0.24), Color(0.11, 0.12, 0.13), Vector3(0, 4, 0), 0.012)
	k.rod("steel", Vector3(-0.33, 0.62, 0.42), Vector3(-0.33, 0.65, 0.42), 0.016, 0.016, 8, Color(0.6, 0.12, 0.1))
	k.rod("steel", Vector3(-0.15, 0.62, 0.42), Vector3(-0.15, 0.65, 0.42), 0.016, 0.016, 8, BLACK)
	k.beam("plain", Vector3(0.24, 0.435, 0.40), Vector3(0.30, 0.055, 0.22), Color(0.12, 0.12, 0.14), Vector3(0, -6, 0), 0.012)
	for i in 3:
		k.rod("rubber", Vector3(0.13 + i * 0.105, 0.45, 0.50), Vector3(0.11 + i * 0.125, 0.70, 0.56), 0.009, 0.007, 6, BLACK)
	for i in 4: k.beam("glow_green", Vector3(0.15 + i * 0.05, 0.445, 0.2885 + i * 0.005), Vector3(0.010, 0.006, 0.004), Color.WHITE, Vector3(0, -6, 0), 0.0)
	k.beam("metal", Vector3(-0.25, 0.52, -0.28), Vector3(0.26, 0.25, 0.20), Color(0.27, 0.30, 0.26), Vector3.ZERO, 0.01)
	for i in 8: k.beam("rubber", Vector3(-0.382, 0.44 + i * 0.022, -0.28), Vector3(0.006, 0.008, 0.14), BLACK, Vector3.ZERO, 0.0)
	for i in 8: k.beam("rubber", Vector3(-0.25, 0.44 + i * 0.022, -0.382), Vector3(0.18, 0.008, 0.006), BLACK, Vector3.ZERO, 0.0)
	k.rod("steel", Vector3(-0.17, 0.64, -0.24), Vector3(-0.13, 1.12, -0.20), 0.004, 0.003, 5, GREY)
	k.pipe("rubber", [Vector3(-0.15, 0.65, 0.42), Vector3(-0.02, 0.60, 0.30), Vector3(0.02, 0.44, 0.12)], 0.010, 5, BLACK)
	k.pipe("rubber", [Vector3(-0.33, 0.65, 0.42), Vector3(-0.30, 0.68, 0.10), Vector3(-0.25, 0.60, -0.18)], 0.008, 5, Color(0.35, 0.06, 0.05))
	k.pipe("rubber", [Vector3(0.24, 0.45, 0.29), Vector3(0.10, 0.42, 0.20), Vector3(0.035, 0.60, 0.07), Vector3(0.035, 1.20, 0.07)], 0.008, 5, BLACK)
	# Стойка фонаря. Сам он — отдельные узлы: крутится вокруг стойки и наклоняется в скобе.
	k.pipe("steel", [Vector3(0.24, 0.42, -0.62), Vector3(0.24, 0.80, -0.62)], 0.017, 10, GREY)
	k.beam("metal", Vector3(0.24, 0.42, -0.62), Vector3(0.10, 0.035, 0.10), Color(0.35, 0.35, 0.35))
	k.rod("metal", Vector3(0.24, 0.77, -0.62), Vector3(0.24, 0.812, -0.62), 0.036, 0.030, 14, Color(0.2, 0.2, 0.21))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "cart"), "Mesh")
	var w := MeshKit.new(21)
	w.rod("steel", Vector3(-0.045, 0, 0), Vector3(0.0, 0, 0), 0.155, 0.150, 24, GREY * 0.8)
	w.rod("steel", Vector3(0.0, 0, 0), Vector3(0.018, 0, 0), 0.178, 0.178, 24, GREY * 0.7)
	for i in 5:
		var a := TAU * i / 5.0
		w.ball("steel", Vector3(-0.046, cos(a) * 0.09, sin(a) * 0.09), 0.020, GREY * 0.5, 4, 8)
	w.rod("steel", Vector3(-0.075, 0, 0), Vector3(-0.04, 0, 0), 0.035, 0.040, 12, GREY * 0.6)
	var wm := MeshKit.save_mesh(w.commit(), "cart_wheel")
	var wheels := root3d("Wheels")
	root.add_child(wheels)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.48, 0.48]:
			MeshKit.add_mesh(wheels, wm, "W%s%s" % ["L" if s < 0 else "R", "F" if z < 0 else "B"], Vector3(s * 0.35, 0.16, z), Vector3(0, 0 if s < 0 else 180, 0))
	var lamp_pan := root3d("LampPan")
	lamp_pan.position = Vector3(0.24, 0.815, -0.62)
	root.add_child(lamp_pan)
	var yk := MeshKit.new(26)
	yk.rod("metal", Vector3.ZERO, Vector3(0, 0.018, 0), 0.034, 0.034, 14, Color(0.2, 0.2, 0.21))
	yk.beam("metal", Vector3(0, 0.024, 0), Vector3(0.226, 0.012, 0.045), Color(0.2, 0.2, 0.21), Vector3.ZERO, 0.003)
	for s: float in [-1.0, 1.0]:
		yk.beam("metal", Vector3(s * 0.108, 0.088, 0), Vector3(0.010, 0.138, 0.040), Color(0.2, 0.2, 0.21), Vector3.ZERO, 0.003)
		yk.rod("rubber", Vector3(s * 0.112, 0.135, 0), Vector3(s * 0.140, 0.135, 0), 0.022, 0.020, 10, BLACK)
	MeshKit.add_mesh(lamp_pan, MeshKit.save_mesh(yk.commit(), "lamp_yoke"), "Yoke")
	var lamp_tilt := root3d("LampTilt")
	lamp_tilt.position = Vector3(0, 0.135, 0)
	lamp_pan.add_child(lamp_tilt)
	var hs := MeshKit.new(27)
	hs.rod("metal", Vector3(0, 0, 0.085), Vector3(0, 0, -0.085), 0.058, 0.090, 20, YELLOW)
	hs.rod("metal", Vector3(0, 0, 0.115), Vector3(0, 0, 0.083), 0.030, 0.056, 20, YELLOW * 0.85)
	hs.rod("rubber", Vector3(0, 0, -0.080), Vector3(0, 0, -0.104), 0.097, 0.095, 20, BLACK, false)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		hs.rod("steel", Vector3(cos(a) * 0.086, sin(a) * 0.086, -0.10), Vector3(cos(a + PI) * 0.03, sin(a + PI) * 0.03, -0.108), 0.0035, 0.0035, 5, GREY)
	# Рукоятка, за которую его поворачивают.
	hs.pipe("steel", [Vector3(0, 0.0, 0.11), Vector3(0, -0.012, 0.16), Vector3(0, -0.055, 0.215)], 0.010, 8, GREY)
	hs.rod("rubber", Vector3(0, -0.030, 0.185), Vector3(0, -0.088, 0.250), 0.017, 0.015, 10, BLACK)
	MeshKit.add_mesh(lamp_tilt, MeshKit.save_mesh(hs.commit(), "lamp_body"), "Body")
	var lens := MeshKit.new(22)
	lens.rod("glow_warm", Vector3.ZERO, Vector3(0, 0, -0.012), 0.086, 0.070, 18)
	MeshKit.add_mesh(lamp_tilt, MeshKit.save_mesh(lens.commit(), "lamp_lens"), "LampLens", Vector3(0, 0, -0.084))
	var sl := SpotLight3D.new()
	sl.light_color = Color(1.0, 0.90, 0.72)
	sl.light_energy = 14.0
	sl.spot_range = 26.0
	sl.spot_angle = 40.0
	sl.spot_attenuation = 1.1
	sl.shadow_enabled = true
	sl.light_projector = load("res://assets/textures/cookie.png")
	sl.light_volumetric_fog_energy = 1.6
	MeshKit.node(lamp_tilt, sl, "Lamp", Vector3(0, 0, -0.15))
	# Поворотная камера.
	var pan := root3d("CamPan")
	pan.position = Vector3(0, 1.32, 0.05)
	root.add_child(pan)
	var pk := MeshKit.new(23)
	pk.rod("metal", Vector3(0, -0.05, 0), Vector3(0, 0.0, 0), 0.055, 0.05, 16, Color(0.2, 0.2, 0.21))
	for s: float in [-1.0, 1.0]: pk.beam("metal", Vector3(s * 0.105, 0.07, 0), Vector3(0.016, 0.16, 0.06), Color(0.2, 0.2, 0.21))
	pk.beam("metal", Vector3(0, 0.0, 0), Vector3(0.22, 0.018, 0.07), Color(0.2, 0.2, 0.21))
	MeshKit.add_mesh(pan, MeshKit.save_mesh(pk.commit(), "cam_mount"), "Mount")
	var tilt := root3d("CamTilt")
	tilt.position = Vector3(0, 0.12, 0)
	pan.add_child(tilt)
	var c := MeshKit.new(24)
	c.beam("plain", Vector3(0, 0, 0.03), Vector3(0.17, 0.15, 0.30), Color(0.16, 0.165, 0.17), Vector3.ZERO, 0.012)
	c.beam("metal", Vector3(0, 0.086, 0.0), Vector3(0.20, 0.012, 0.40), Color(0.35, 0.35, 0.33), Vector3.ZERO, 0.004)
	c.rod("rubber", Vector3(0, 0, -0.12), Vector3(0, 0, -0.21), 0.052, 0.058, 20, BLACK)
	c.rod("rubber", Vector3(0, 0, -0.215), Vector3(0, 0, -0.18), 0.050, 0.030, 20, BLACK, false)
	c.ball("glass", Vector3(0, 0, -0.185), 0.040, Color(0.10, 0.16, 0.24, 0.9), 8, 16, Vector3(1, 1, 0.4))
	c.beam("metal", Vector3(0, 0.155, -0.02), Vector3(0.21, 0.12, 0.07), Color(0.18, 0.18, 0.18), Vector3.ZERO, 0.008)
	c.beam("glass", Vector3(0, 0.155, -0.058), Vector3(0.185, 0.095, 0.006), Color(0.85, 0.9, 0.95, 0.7), Vector3.ZERO, 0.0)
	c.beam("glow_red", Vector3(0.062, 0.050, -0.122), Vector3(0.012, 0.012, 0.006), Color.WHITE, Vector3.ZERO, 0.0)
	MeshKit.add_mesh(tilt, MeshKit.save_mesh(c.commit(), "cam_body"), "Body")
	MeshKit.node(tilt, Marker3D.new(), "Eye", Vector3(0, 0, -0.24))
	var fl := SpotLight3D.new()
	fl.light_color = Color(0.92, 0.96, 1.0)
	fl.light_energy = 0.0
	fl.spot_range = 42.0
	fl.spot_angle = 58.0
	fl.spot_attenuation = 0.7
	fl.shadow_enabled = true
	fl.visible = false
	MeshKit.node(tilt, fl, "Flash", Vector3(0, 0.155, -0.10))
	var fo := OmniLight3D.new()
	fo.light_color = Color(0.92, 0.96, 1.0)
	fo.light_energy = 0.0
	fo.omni_range = 14.0
	fo.visible = false
	MeshKit.node(tilt, fo, "FlashGlow", Vector3(0, 0.25, -0.3))
	MeshKit.node(root, Marker3D.new(), "Speaker", Vector3(-0.25, 0.70, -0.30))
	MeshKit.add_box_shape(root, "ShapeBase", Vector3(0, 0.38, 0), Vector3(0.95, 0.70, 1.62))
	MeshKit.add_box_shape(root, "ShapeMast", Vector3(0, 1.05, 0.05), Vector3(0.24, 0.9, 0.3))
	use(root, "UseBack", "cart_grab", Vector3(0, 0.80, 0.98), Vector3(0.95, 0.75, 0.34), 1)
	use(root, "UseFront", "cart_grab", Vector3(0, 0.80, -1.00), Vector3(0.95, 0.75, 0.26), -1)
	use(root, "UseLamp", "cart_lamp", Vector3(0.25, 0.90, -0.60), Vector3(0.40, 0.48, 0.46))
	MeshKit.save_scene(root, "res://scenes/props/cart.tscn")

# ====================================================================== стрелка

func lever() -> void:
	var root := root3d("Lever")
	root.set_script(load("res://scripts/world/lever.gd"))
	var k := MeshKit.new(30)
	k.beam("wood", Vector3(0, 0.05, 0), Vector3(0.62, 0.12, 0.34), k.tint(DARKWOOD), Vector3.ZERO, 0.012)
	k.beam("metal", Vector3(0, 0.22, 0), Vector3(0.26, 0.26, 0.22), Color(0.40, 0.12, 0.08), Vector3.ZERO, 0.015)
	k.rod("steel", Vector3(0, 0.27, -0.15), Vector3(0, 0.27, 0.15), 0.035, 0.035, 12, GREY)
	k.rod("steel", Vector3(0.0, 0.2, -0.20), Vector3(0.0, 1.30, -0.20), 0.028, 0.028, 10, GREY)
	for x: float in [-0.28, 0.28]: k.beam("steel", Vector3(x, 1.58, -0.20), Vector3(0.05, 0.10, 0.022), GREY, Vector3.ZERO, 0.002)
	k.beam("metal", Vector3(0, 1.86, -0.20), Vector3(1.02, 0.50, 0.05), Color(0.16, 0.17, 0.17), Vector3.ZERO, 0.008)
	k.beam("metal", Vector3(0, 2.14, -0.20), Vector3(1.06, 0.05, 0.12), Color(0.24, 0.24, 0.24), Vector3.ZERO, 0.008)
	k.beam("metal", Vector3(0, 1.42, -0.20), Vector3(0.80, 0.26, 0.035), Color(0.14, 0.34, 0.20), Vector3.ZERO, 0.008)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "lever_stand"), "Mesh")
	var a := MeshKit.new(31)
	a.rod("steel", Vector3.ZERO, Vector3(0, 0.82, 0), 0.020, 0.016, 10, GREY)
	a.rod("rubber", Vector3(0, 0.80, 0), Vector3(0, 0.98, 0), 0.026, 0.024, 12, Color(0.55, 0.08, 0.05))
	a.ball("steel", Vector3.ZERO, 0.045, GREY, 6, 12)
	MeshKit.add_mesh(root, MeshKit.save_mesh(a.commit(), "lever_arm"), "Arm", Vector3(0, 0.27, 0))
	for s: Array in [["Left", 1.97], ["Right", 1.76]]:
		var l := MeshKit.label(root, "Text" + str(s[0]), "—", Vector3(0, s[1], -0.170), Vector3.ZERO, 44, Color(0.3, 0.3, 0.3), 0.0026)
		l.shaded = false
		l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	MeshKit.label(root, "Number", "СТРЕЛКА", Vector3(0, 1.42, -0.179), Vector3.ZERO, 48, Color(0.85, 0.95, 0.85), 0.0026)
	MeshKit.label(root, "Exit", "ВЫХОД", Vector3(0, 1.42, -0.224), Vector3(0, 180, 0), 48, Color(0.85, 0.95, 0.85), 0.0030)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.45, 1.0, 0.55)
	lt.light_energy = 0.55
	lt.omni_range = 3.4
	MeshKit.node(root, lt, "Light", Vector3(0, 1.85, 0.35))
	var b := body(root)
	MeshKit.add_box_shape(b, "Shape", Vector3(0, 1.0, -0.08), Vector3(0.34, 2.0, 0.42))
	use(root, "UseLever", "lever", Vector3(0, 0.95, 0.05), Vector3(0.95, 1.6, 0.6))
	MeshKit.save_scene(root, "res://scenes/props/lever.tscn")

# ====================================================================== предметы

func item_root(name: String) -> Node3D:
	return root3d(name)

func flashlight() -> void:
	var root := item_root("Flashlight")
	var k := MeshKit.new(40)
	# Луч смотрит в -Z.
	k.rod("metal", Vector3(0, 0, 0.10), Vector3(0, 0, -0.05), 0.018, 0.018, 14, Color(0.13, 0.14, 0.15))
	k.rod("rubber", Vector3(0, 0, 0.115), Vector3(0, 0, 0.10), 0.016, 0.019, 14, BLACK)
	k.rod("metal", Vector3(0, 0, -0.05), Vector3(0, 0, -0.085), 0.019, 0.032, 16, Color(0.75, 0.55, 0.12))
	k.rod("metal", Vector3(0, 0, -0.085), Vector3(0, 0, -0.112), 0.033, 0.034, 16, Color(0.75, 0.55, 0.12))
	for i in 6: k.rod("rubber", Vector3(0, 0, 0.075 - i * 0.017), Vector3(0, 0, 0.069 - i * 0.017), 0.0195, 0.0195, 14, BLACK, false)
	k.beam("rubber", Vector3(0, 0.020, 0.0), Vector3(0.010, 0.006, 0.022), Color(0.5, 0.08, 0.05), Vector3.ZERO, 0.002)
	k.rod("glass", Vector3(0, 0, -0.106), Vector3(0, 0, -0.111), 0.029, 0.029, 16, Color(0.9, 0.95, 1.0, 0.55))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "flashlight"), "Mesh")
	MeshKit.save_scene(root, "res://scenes/props/flashlight.tscn")

## Правая рука в перчатке, левая — её отражение. Кулак обхватывает предмет вдоль оси Z,
## ладонь справа, запястье сзади снизу. Предплечье идёт от запястья вдоль +Z.
func hands() -> void:
	var k := MeshKit.new(60)
	var glove := Color(0.25, 0.185, 0.125)
	k.ball("rubber", Vector3(0.036, -0.014, 0.004), 0.043, glove, 10, 14, Vector3(0.52, 0.84, 1.05))
	for i in 4:
		var z := -0.034 + i * 0.0225
		var r := 0.0310 - absf(i - 1.4) * 0.0008
		var pts := []
		for j in 8:
			var a := deg_to_rad(-22.0 - j * 33.0)
			pts.append(Vector3(cos(a) * r, sin(a) * r, z + sin(j * 0.4) * 0.002))
		k.pipe("rubber", pts, 0.0106 if i != 3 else 0.0094, 9, k.tint(glove, 0.10))
		k.ball("rubber", pts[7], 0.0106 if i != 3 else 0.0094, glove, 6, 9)
		k.ball("rubber", pts[0] + Vector3(0.006, 0.006, 0), 0.0125, k.tint(glove, 0.08), 6, 10)
	k.pipe("rubber", [Vector3(0.036, 0.004, 0.036), Vector3(0.027, 0.026, 0.020), Vector3(0.012, 0.0335, 0.000), Vector3(0.001, 0.0335, -0.020)], 0.0125, 9, k.tint(glove, 0.05))
	k.ball("rubber", Vector3(0.001, 0.0335, -0.020), 0.0125, glove, 6, 9)
	k.rod("rubber", Vector3(0.036, -0.018, 0.022), Vector3(0.054, -0.048, 0.062), 0.031, 0.030, 14, glove, false)
	MeshKit.save_mesh(k.commit(), "glove")
	var f := MeshKit.new(61)
	var cloth := Color(0.20, 0.225, 0.24)
	f.rod("rubber", Vector3(0, 0, -0.020), Vector3(0, 0, 0.030), 0.034, 0.038, 16, glove * 0.75)
	f.rod("plain", Vector3(0, 0, 0.022), Vector3(0, 0, 0.055), 0.044, 0.046, 16, cloth * 0.8)
	f.rod("plain", Vector3(0, 0, 0.055), Vector3(0, 0, 0.46), 0.043, 0.060, 16, cloth)
	for i in 5: f.rod("plain", Vector3(0, 0, 0.10 + i * 0.055), Vector3(0, 0.004, 0.112 + i * 0.055), 0.0475 + i * 0.0022, 0.0465 + i * 0.0022, 16, f.tint(cloth * 0.93, 0.05), false)
	MeshKit.save_mesh(f.commit(), "forearm")

func shotgun() -> void:
	var root := item_root("Shotgun")
	var k := MeshKit.new(41)
	var gun := Color(0.27, 0.275, 0.29)
	var wal := Color(0.58, 0.36, 0.22)
	for s: float in [-1.0, 1.0]:
		k.rod("steel", Vector3(s * 0.0135, 0.018, -0.02), Vector3(s * 0.0125, 0.018, -0.70), 0.0145, 0.0125, 16, gun)
		k.rod("rubber", Vector3(s * 0.0125, 0.018, -0.701), Vector3(s * 0.0125, 0.018, -0.69), 0.0095, 0.0090, 12, Color(0.01, 0.01, 0.01))
		k.rod("steel", Vector3(s * 0.016, 0.030, 0.035), Vector3(s * 0.018, 0.058, 0.052), 0.006, 0.004, 8, gun * 1.3)
		k.rod("steel", Vector3(0.0, -0.028, 0.045 + s * 0.012), Vector3(0.0, -0.052, 0.040 + s * 0.012), 0.003, 0.002, 6, gun * 1.2)
	k.beam("steel", Vector3(0, 0.032, -0.36), Vector3(0.008, 0.006, 0.66), gun, Vector3.ZERO, 0.001)
	k.beam("steel", Vector3(0, 0.004, 0.02), Vector3(0.052, 0.058, 0.13), gun * 1.4, Vector3.ZERO, 0.008)
	k.pipe("steel", [Vector3(0, -0.026, 0.0), Vector3(0, -0.062, 0.015), Vector3(0, -0.066, 0.055), Vector3(0, -0.028, 0.085)], 0.003, 6, gun)
	k.beam("wood", Vector3(0, -0.012, -0.17), Vector3(0.046, 0.036, 0.24), wal, Vector3(1.5, 0, 0), 0.012, 2.0)
	# Приклад сужается к шейке.
	var prev := Vector3(0, -0.008, 0.08)
	for seg: Array in [[Vector3(0, -0.028, 0.16), 0.019, 0.022], [Vector3(0, -0.052, 0.24), 0.022, 0.030], [Vector3(0, -0.070, 0.33), 0.030, 0.042], [Vector3(0, -0.082, 0.42), 0.042, 0.052]]:
		var a := prev
		var b2: Vector3 = seg[0]
		k.rod("wood", a, b2, seg[1], seg[2], 14, wal, true, 2.0)
		prev = b2
	k.rod("rubber", prev, prev + Vector3(0, -0.003, 0.018), 0.053, 0.050, 14, BLACK)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "shotgun"), "Mesh")
	MeshKit.node(root, Marker3D.new(), "Muzzle", Vector3(0, 0.018, -0.72))
	MeshKit.save_scene(root, "res://scenes/props/shotgun.tscn")

func shells() -> void:
	var root := item_root("Shells")
	var k := MeshKit.new(42)
	k.beam("plain", Vector3(0, 0.045, 0), Vector3(0.13, 0.09, 0.09), Color(0.50, 0.12, 0.08), Vector3.ZERO, 0.003)
	k.beam("plain", Vector3(0, 0.045, 0), Vector3(0.132, 0.035, 0.092), PAPER, Vector3.ZERO, 0.0)
	for i in 2:
		k.rod("plain", Vector3(-0.03 + i * 0.05, 0.02, 0.075), Vector3(0.03 + i * 0.05, 0.02, 0.085), 0.0105, 0.0105, 12, Color(0.62, 0.08, 0.05))
		k.rod("steel", Vector3(-0.045 + i * 0.05, 0.02, 0.0725), Vector3(-0.03 + i * 0.05, 0.02, 0.075), 0.0115, 0.0108, 12, Color(0.85, 0.62, 0.22))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "shells"), "Mesh")
	MeshKit.save_scene(root, "res://scenes/props/shells.tscn")

func trap() -> void:
	var root := item_root("Trap")
	var k := MeshKit.new(43)
	var c := Color(0.30, 0.27, 0.25)
	k.rod("steel", Vector3(0, 0.008, 0), Vector3(0, 0.020, 0), 0.085, 0.080, 20, c)
	k.beam("steel", Vector3(0, 0.010, 0), Vector3(0.62, 0.014, 0.045), c, Vector3.ZERO, 0.003)
	k.beam("steel", Vector3(0, 0.010, 0), Vector3(0.04, 0.012, 0.46), c, Vector3.ZERO, 0.003)
	for s: float in [-1.0, 1.0]:
		k.pipe("steel", [Vector3(s * 0.23, 0.02, 0), Vector3(s * 0.38, 0.045, 0.02), Vector3(s * 0.42, 0.030, 0), Vector3(s * 0.38, 0.018, -0.02), Vector3(s * 0.23, 0.02, 0)], 0.010, 6, c * 1.2)
	var pts := []
	for i in 9: pts.append(Vector3(0.42 + i * 0.05, 0.012, 0.05 * sin(i * 1.3)))
	k.pipe("steel", pts, 0.006, 5, c * 1.1)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "trap_base"), "Mesh")
	var j := MeshKit.new(44)
	var arc := []
	for i in 13:
		var a := PI * i / 12.0
		arc.append(Vector3(cos(a) * 0.235, 0, -sin(a) * 0.215))
	j.pipe("steel", arc, 0.009, 6, c * 1.15)
	for i in range(1, 12):
		var a := PI * i / 12.0
		var p := Vector3(cos(a) * 0.235, 0, -sin(a) * 0.215)
		j.rod("steel", p, p + Vector3(0, 0.045, 0), 0.010, 0.001, 5, c * 1.5)
	var jm := MeshKit.save_mesh(j.commit(), "trap_jaw")
	MeshKit.add_mesh(root, jm, "JawA", Vector3(0, 0.022, 0))
	MeshKit.add_mesh(root, jm, "JawB", Vector3(0, 0.022, 0), Vector3(0, 180, 0))
	MeshKit.save_scene(root, "res://scenes/props/trap.tscn")

func crate() -> void:
	var root := item_root("Crate")
	var k := MeshKit.new(45)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.beam("wood", Vector3(0, 0.07 + i * 0.122, s * 0.25), Vector3(0.74, 0.115, 0.022), k.tint(WOOD, 0.15))
			k.beam("wood", Vector3(s * 0.36, 0.07 + i * 0.122, 0), Vector3(0.022, 0.115, 0.48), k.tint(WOOD, 0.15))
			k.beam("wood", Vector3(0, 0.505 if s > 0 else 0.012, -0.19 + i * 0.127), Vector3(0.76, 0.022, 0.12), k.tint(WOOD, 0.15))
		for x: float in [-0.34, 0.34]: k.beam("wood", Vector3(x, 0.26, s * 0.272), Vector3(0.07, 0.50, 0.02), k.tint(DARKWOOD * 1.2))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "crate"), "Mesh")
	MeshKit.label(root, "Text", "ЗАКАЗ", Vector3(0, 0.27, 0.262), Vector3.ZERO, 64, Color(0.12, 0.10, 0.08), 0.0030)
	MeshKit.save_scene(root, "res://scenes/props/crate.tscn")

func barrel() -> void:
	var root := item_root("Barrel")
	var k := MeshKit.new(46)
	var c := Color(0.30, 0.36, 0.42)
	k.rod("metal", Vector3(0, 0, 0), Vector3(0, 0.88, 0), 0.285, 0.285, 22, c)
	for y: float in [0.02, 0.30, 0.59, 0.865]: k.rod("metal", Vector3(0, y - 0.012, 0), Vector3(0, y + 0.012, 0), 0.297, 0.297, 22, c * 0.9)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "barrel"), "Mesh")
	var b := body(root)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.3
	cy.height = 0.88
	cs.shape = cy
	MeshKit.node(b, cs, "Shape", Vector3(0, 0.44, 0))
	MeshKit.save_scene(root, "res://scenes/props/barrel.tscn")

## Шахтная лампа в сетке.
func lamp() -> void:
	var root := root3d("MineLamp")
	root.set_script(load("res://scripts/world/mine_lamp.gd"))
	var k := MeshKit.new(47)
	k.rod("metal", Vector3(0, 0.0, 0), Vector3(0, -0.07, 0), 0.05, 0.062, 14, Color(0.30, 0.31, 0.30))
	k.rod("steel", Vector3(0, 0.22, 0), Vector3(0, 0, 0), 0.006, 0.006, 5, GREY, false)
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.058
		k.pipe("steel", [d + Vector3(0, -0.07, 0), d + Vector3(0, -0.17, 0), Vector3(0, -0.215, 0)], 0.004, 4, GREY)
	k.rod("steel", Vector3(0, -0.125, 0), Vector3(0, -0.131, 0), 0.062, 0.062, 14, GREY, false)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "mine_lamp"), "Mesh")
	MeshKit.add_mesh(root, load("res://assets/meshes/bulb.res"), "Bulb", Vector3(0, -0.125, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.66, 0.34)
	l.light_energy = 1.5
	l.omni_range = 9.0
	l.omni_attenuation = 1.2
	l.light_volumetric_fog_energy = 1.2
	MeshKit.node(root, l, "Light", Vector3(0, -0.28, 0))
	MeshKit.save_scene(root, "res://scenes/props/lamp.tscn")

# ====================================================================== то, что ломает буря

## Ящик с инструментами. Начало координат — на дне, ручка вдоль Z.
func toolkit() -> void:
	var root := item_root("Toolkit")
	var k := MeshKit.new(71)
	var red := Color(0.55, 0.10, 0.07)
	k.beam("metal", Vector3(0, 0.080, 0), Vector3(0.20, 0.15, 0.44), red, Vector3.ZERO, 0.012)
	k.beam("metal", Vector3(0, 0.160, 0), Vector3(0.212, 0.016, 0.452), red * 0.6, Vector3.ZERO, 0.005)
	for s: float in [-1.0, 1.0]:
		k.beam("metal", Vector3(s * 0.052, 0.186, 0), Vector3(0.112, 0.020, 0.44), red, Vector3(0, 0, -s * 22), 0.008)
		k.beam("steel", Vector3(s * 0.106, 0.150, 0.10), Vector3(0.012, 0.050, 0.030), GREY, Vector3.ZERO, 0.003)
		k.beam("steel", Vector3(s * 0.106, 0.150, -0.10), Vector3(0.012, 0.050, 0.030), GREY, Vector3.ZERO, 0.003)
		k.rod("steel", Vector3(0, 0.200, s * 0.135), Vector3(0, 0.270, s * 0.105), 0.007, 0.007, 8, GREY)
	k.rod("steel", Vector3(0, 0.270, -0.105), Vector3(0, 0.270, 0.105), 0.007, 0.007, 8, GREY)
	k.rod("rubber", Vector3(0, 0.270, -0.075), Vector3(0, 0.270, 0.075), 0.015, 0.015, 12, BLACK)
	k.beam("plain", Vector3(0.1015, 0.080, 0), Vector3(0.002, 0.050, 0.20), YELLOW, Vector3.ZERO, 0.0)
	k.beam("plain", Vector3(-0.1015, 0.080, 0), Vector3(0.002, 0.050, 0.20), YELLOW, Vector3.ZERO, 0.0)
	# Торчащие гаечный ключ и рулетка сбоку.
	k.beam("steel", Vector3(0.04, 0.205, 0.05), Vector3(0.018, 0.010, 0.24), GREY * 1.2, Vector3(6, 14, 0), 0.003)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "toolkit"), "Mesh")
	MeshKit.label(root, "Text", "ИНСТРУМЕНТ", Vector3(0.1032, 0.080, 0), Vector3(0, 90, 0), 26, INK, 0.0010)
	MeshKit.save_scene(root, "res://scenes/props/toolkit.tscn")


## Электрощиток на стойках. Смотрит в +Z, дверца на петлях слева.
func cabinet() -> void:
	var root := root3d("Cabinet")
	root.set_script(load("res://scripts/world/cabinet.gd"))
	var k := MeshKit.new(72)
	var paint := Color(0.36, 0.40, 0.40)
	for s: float in [-1.0, 1.0]:
		k.rod("metal", Vector3(s * 0.27, -0.25, 0.02), Vector3(s * 0.27, 1.76, 0.02), 0.026, 0.026, 8, GREY)
		k.beam("metal", Vector3(s * 0.345, 1.28, 0.13), Vector3(0.018, 0.94, 0.20), paint, Vector3.ZERO, 0.004)
	k.beam("metal", Vector3(0, 1.28, 0.035), Vector3(0.70, 0.94, 0.018), paint, Vector3.ZERO, 0.004)
	k.beam("metal", Vector3(0, 0.815, 0.13), Vector3(0.70, 0.018, 0.20), paint, Vector3.ZERO, 0.004)
	k.beam("metal", Vector3(0, 1.755, 0.14), Vector3(0.76, 0.022, 0.27), paint * 0.8, Vector3(5, 0, 0), 0.006)
	# Плата с обгоревшими проводами.
	k.beam("plain", Vector3(0, 1.28, 0.050), Vector3(0.62, 0.84, 0.012), Color(0.045, 0.12, 0.075), Vector3.ZERO, 0.002)
	var wire := [Color(0.75, 0.12, 0.08), Color(0.85, 0.62, 0.08), Color(0.10, 0.32, 0.75), Color(0.12, 0.55, 0.20), Color(0.75, 0.75, 0.72), Color(0.55, 0.12, 0.60), Color(0.80, 0.36, 0.06)]
	for i in 14:
		var x := -0.27 + i * 0.0415
		var c: Color = wire[i % wire.size()]
		k.beam("steel", Vector3(x, 1.64, 0.064), Vector3(0.018, 0.026, 0.016), GREY, Vector3.ZERO, 0.002)
		k.beam("steel", Vector3(x, 0.92, 0.064), Vector3(0.018, 0.026, 0.016), GREY, Vector3.ZERO, 0.002)
		var x2 := x + k.rng.randf_range(-0.12, 0.12)
		if i % 3 == 0:
			k.pipe("plain", [Vector3(x, 1.62, 0.075), Vector3(x, 1.50, 0.10), Vector3(x2, 1.40, 0.15), Vector3(x2 + 0.02, 1.36, 0.19)], 0.006, 5, c)
			k.pipe("plain", [Vector3(x, 0.94, 0.075), Vector3(x, 1.06, 0.09), Vector3(x2 * 0.8, 1.16, 0.12)], 0.006, 5, c * 0.35)
		else:
			k.pipe("plain", [Vector3(x, 1.62, 0.075), Vector3(x, 1.52, 0.085), Vector3(clampf(x2, -0.28, 0.28), 1.28, 0.10), Vector3(x, 1.04, 0.085), Vector3(x, 0.94, 0.075)], 0.006, 5, c)
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "cabinet"), "Mesh")
	var d := MeshKit.new(73)
	d.beam("metal", Vector3(0.35, 0, 0.010), Vector3(0.70, 0.94, 0.018), paint * 1.08, Vector3.ZERO, 0.004)
	d.beam("metal", Vector3(0.35, 0, 0.022), Vector3(0.58, 0.80, 0.008), paint * 0.95, Vector3.ZERO, 0.003)
	d.beam("steel", Vector3(0.635, 0, 0.034), Vector3(0.022, 0.13, 0.022), GREY, Vector3.ZERO, 0.004)
	d.beam("plain", Vector3(0.35, 0.17, 0.0275), Vector3(0.20, 0.20, 0.003), YELLOW, Vector3(0, 0, 45), 0.0)
	var door := MeshKit.add_mesh(root, MeshKit.save_mesh(d.commit(), "cabinet_door"), "Door", Vector3(-0.35, 1.28, 0.232))
	MeshKit.label(door, "Mark", "⚡", Vector3(0.35, 0.17, 0.0302), Vector3.ZERO, 40, INK, 0.0028)
	MeshKit.label(door, "Number", "Щ-1", Vector3(0.35, -0.16, 0.0272), Vector3.ZERO, 44, INK, 0.0030)
	MeshKit.add_mesh(root, load("res://assets/meshes/led_ball.res"), "Status", Vector3(0.24, 1.80, 0.14))
	var l := OmniLight3D.new()
	l.light_energy = 0.5
	l.omni_range = 2.6
	l.light_volumetric_fog_energy = 0.0
	MeshKit.node(root, l, "StatusLight", Vector3(0.2, 1.86, 0.42))
	var b := body(root)
	MeshKit.add_box_shape(b, "Box", Vector3(0, 0.95, 0.13), Vector3(0.74, 1.9, 0.24))
	use(root, "UsePanel", "panel", Vector3(0, 1.28, 0.26), Vector3(0.80, 1.00, 0.24))
	MeshKit.save_scene(root, "res://scenes/props/cabinet.tscn")


## Перила от a до b: стойки, поручень и невидимая стенка, чтобы никто не упал.
func _railing(k: MeshKit, b: StaticBody3D, name: String, p: Vector3, q: Vector3) -> void:
	var steel := Color(0.50, 0.50, 0.48)
	var up := Vector3.UP
	var n := maxi(1, roundi(p.distance_to(q) / 1.1))
	for i in n + 1:
		var at := p.lerp(q, float(i) / n)
		k.rod("metal", at, at + up * 1.06, 0.020, 0.020, 6, steel)
	k.rod("metal", p + up * 1.06, q + up * 1.06, 0.024, 0.024, 8, steel)
	k.rod("metal", p + up * 0.56, q + up * 0.56, 0.015, 0.015, 6, steel)
	k.rod("metal", p + up * 0.06, q + up * 0.06, 0.018, 0.018, 6, steel)
	var d := q - p
	var flat := Vector2(d.x, d.z).length()
	# Стенка — вертикальная плита вдоль перил; на лестнице она наклонена вместе с ней.
	var rot := Vector3(rad_to_deg(-atan2(d.y, flat)), rad_to_deg(atan2(d.x, d.z)), 0)
	MeshKit.add_box_shape(b, name, (p + q) * 0.5 + up * 0.62, Vector3(0.06, 1.24, d.length() + 0.04), rot)


func tower() -> void:
	const T := Layout.TOWER_TOP
	const IN := 1.5
	const OUT := 3.1
	const MID := 2.3
	const RISE := T / 3.0
	var root := root3d("Tower")
	root.set_script(load("res://scripts/world/tower.gd"))
	var k := MeshKit.new(74)
	var b := body(root)
	# Перила держат игрока, но в карту проходов не попадают: с ними марш для неё слишком узок.
	var rb := body(root, "Rails")
	rb.collision_layer = 4
	var steel := Color(0.44, 0.45, 0.44)
	var rust := Color(0.42, 0.30, 0.22)
	# Опоры и раскосы.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.beam("concrete", Vector3(sx * IN, 0.02, sz * IN), Vector3(0.55, 0.36, 0.55), Color(0.85, 0.85, 0.83), Vector3.ZERO, 0.03)
			k.rod("metal", Vector3(sx * IN, 0.1, sz * IN), Vector3(sx * IN, T - 0.05, sz * IN), 0.065, 0.065, 8, k.tint(rust))
			MeshKit.add_box_shape(b, "Leg%d%d" % [int(sx), int(sz)], Vector3(sx * IN, T * 0.5, sz * IN), Vector3(0.14, T, 0.14))
	for lvl in 3:
		var y0 := RISE * lvl + 0.15
		var y1 := RISE * (lvl + 1) - 0.12
		for s: float in [-1.0, 1.0]:
			k.rod("metal", Vector3(-IN, y0, s * IN), Vector3(IN, y1, s * IN), 0.022, 0.022, 6, k.tint(rust))
			k.rod("metal", Vector3(s * IN, y0, IN), Vector3(s * IN, y1, -IN), 0.022, 0.022, 6, k.tint(rust))
			k.rod("metal", Vector3(-IN, y1 + 0.06, s * IN), Vector3(IN, y1 + 0.06, s * IN), 0.035, 0.035, 6, steel)
			k.rod("metal", Vector3(s * IN, y1 + 0.06, IN), Vector3(s * IN, y1 + 0.06, -IN), 0.035, 0.035, 6, steel)
	# Три лестничных марша по сторонам, между ними площадки на углах.
	var flights := [
		[Vector3(-IN, 0, MID), Vector3(IN, RISE, MID), Vector3(0, 0, 1)],
		[Vector3(MID, RISE, IN), Vector3(MID, RISE * 2, -IN), Vector3(1, 0, 0)],
		[Vector3(IN, RISE * 2, -MID), Vector3(-IN, T, -MID), Vector3(0, 0, -1)],
	]
	for i in 3:
		var p: Vector3 = flights[i][0]
		var q: Vector3 = flights[i][1]
		var out: Vector3 = flights[i][2]
		var d := q - p
		var along := Vector3(d.x, 0, d.z).normalized()
		for s: float in [-1.0, 1.0]:
			k.beam("metal", (p + q) * 0.5 + out * s * 0.78 + Vector3.DOWN * 0.10, Vector3(0.05, 0.17, d.length() + 0.1), k.tint(rust), Vector3(rad_to_deg(-atan2(d.y, Vector2(d.x, d.z).length())), rad_to_deg(atan2(d.x, d.z)), 0), 0.004)
			_railing(k, rb, "Rail%d%d" % [i, int(s)], p + out * s * 0.80, q + out * s * 0.80)
		var yaw := rad_to_deg(atan2(along.x, along.z))
		for n in 12:
			var at := p.lerp(q, (n + 0.5) / 12.0)
			k.beam("metal", at + Vector3.DOWN * 0.005, Vector3(1.54, 0.030, 0.27), k.tint(steel), Vector3(0, yaw, 0), 0.004)
			k.beam("metal", at + along * -0.125 + Vector3.UP * 0.006, Vector3(1.54, 0.020, 0.030), YELLOW * 0.75, Vector3(0, yaw, 0), 0.002)
		# Сам подъём — гладкая наклонная плита под ступенями.
		var pitch := rad_to_deg(-atan2(d.y, Vector2(d.x, d.z).length()))
		var normal := (Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)) * Vector3.UP)
		MeshKit.add_box_shape(b, "Ramp%d" % i, (p + q) * 0.5 - normal * 0.06, Vector3(1.6, 0.12, d.length() + 0.12), Vector3(pitch, yaw, 0))
	for c: Array in [["LandA", Vector3(MID, RISE, MID)], ["LandB", Vector3(MID, RISE * 2, -MID)], ["LandC", Vector3(-MID, T, -MID)]]:
		var at: Vector3 = c[1]
		for n in 7: k.beam("metal", at + Vector3(0, -0.02, -0.69 + n * 0.23), Vector3(1.6, 0.035, 0.21), k.tint(steel), Vector3.ZERO, 0.004)
		k.beam("metal", at + Vector3(0, -0.09, 0), Vector3(1.6, 0.10, 0.08), k.tint(rust))
		MeshKit.add_box_shape(b, c[0], at + Vector3(0, -0.06, 0), Vector3(1.6, 0.12, 1.6))
	# Верхняя площадка.
	for n in 20: k.beam("metal", Vector3(0, T - 0.02, -IN + 0.115 + n * 0.23), Vector3(OUT * 2.0, 0.035, 0.21), k.tint(steel), Vector3.ZERO, 0.004)
	for s: float in [-1.0, 0.0, 1.0]: k.beam("metal", Vector3(s * 2.6, T - 0.10, 0.8), Vector3(0.10, 0.12, 4.6), k.tint(rust))
	MeshKit.add_box_shape(b, "Deck", Vector3(0, T - 0.06, 0.8), Vector3(OUT * 2.0, 0.12, 4.6))
	_railing(k, rb, "A1", Vector3(OUT, RISE, IN), Vector3(OUT, RISE, OUT))
	_railing(k, rb, "A2", Vector3(IN, RISE, OUT), Vector3(OUT, RISE, OUT))
	_railing(k, rb, "B1", Vector3(OUT, RISE * 2, -OUT), Vector3(OUT, RISE * 2, -IN))
	_railing(k, rb, "B2", Vector3(IN, RISE * 2, -OUT), Vector3(OUT, RISE * 2, -OUT))
	_railing(k, rb, "C1", Vector3(-OUT, T, -OUT), Vector3(-OUT, T, -IN))
	_railing(k, rb, "C2", Vector3(-OUT, T, -OUT), Vector3(-IN, T, -OUT))
	_railing(k, rb, "D1", Vector3(-OUT, T, -IN), Vector3(-OUT, T, OUT))
	_railing(k, rb, "D2", Vector3(-OUT, T, OUT), Vector3(OUT, T, OUT))
	_railing(k, rb, "D3", Vector3(OUT, T, OUT), Vector3(OUT, T, -IN))
	_railing(k, rb, "D4", Vector3(OUT, T, -IN), Vector3(-IN, T, -IN))
	# Мачта над площадкой.
	var top := T + 7.0
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var o := Vector3(cos(a), 0, sin(a))
		k.rod("metal", Vector3(0, T, 0) + o * 0.20, Vector3(0, top, 0) + o * 0.09, 0.020, 0.014, 6, Color(0.60, 0.16, 0.12) if i % 2 == 0 else Color(0.62, 0.62, 0.60))
		for n in 14:
			var t0 := float(n) / 14.0
			var t1 := float(n + 1) / 14.0
			var o2 := Vector3(cos(a + PI / 2.0), 0, sin(a + PI / 2.0))
			k.rod("metal", Vector3(0, lerpf(T, top, t0), 0) + o * lerpf(0.20, 0.09, t0), Vector3(0, lerpf(T, top, t1), 0) + o2 * lerpf(0.20, 0.09, t1), 0.009, 0.009, 4, steel)
	k.beam("metal", Vector3(0.36, T + 0.55, -0.30), Vector3(0.36, 0.60, 0.22), Color(0.50, 0.52, 0.50), Vector3.ZERO, 0.010)
	k.wire("rubber", Vector3(0.36, T + 0.85, -0.30), Vector3(0.10, T + 1.40, 0.02), 0.12, 0.012, BLACK, 8)
	MeshKit.add_box_shape(b, "Mast", Vector3(0, T + 1.5, 0), Vector3(0.36, 3.0, 0.36))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "tower"), "Mesh")
	MeshKit.add_mesh(root, load("res://assets/meshes/led_ball.res"), "Beacon", Vector3(0, top + 0.08, 0)).scale = Vector3.ONE * 3.4
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.16, 0.08)
	glow.light_energy = 2.2
	glow.omni_range = 9.0
	MeshKit.node(root, glow, "BeaconLight", Vector3(0, top + 0.2, 0))
	# Антенна: штанга вдоль Z с поперечинами. Новая стоит на креплении, старая висит на кабеле.
	var y := MeshKit.new(75)
	y.rod("metal", Vector3(0, 0, -0.75), Vector3(0, 0, 1.75), 0.019, 0.019, 10, Color(0.72, 0.73, 0.72))
	for i in 8:
		var z := -0.62 + i * 0.32
		var h := lerpf(0.50, 0.30, i / 7.0)
		y.rod("metal", Vector3(0, -h, z), Vector3(0, h, z), 0.008, 0.008, 6, Color(0.78, 0.79, 0.78))
		y.beam("plain", Vector3(0, 0, z), Vector3(0.05, 0.05, 0.05), Color(0.10, 0.10, 0.11), Vector3.ZERO, 0.006)
	y.beam("metal", Vector3(0, 0, 0), Vector3(0.08, 0.14, 0.12), Color(0.35, 0.36, 0.36), Vector3.ZERO, 0.008)
	y.beam("metal", Vector3(-0.13, 0, 0), Vector3(0.24, 0.05, 0.07), Color(0.35, 0.36, 0.36), Vector3.ZERO, 0.006)
	var ant := MeshKit.save_mesh(y.commit(), "antenna")
	var m := Layout.antenna_mount()
	MeshKit.add_mesh(root, ant, "Antenna", m.origin, m.basis.get_euler() * 180.0 / PI)
	MeshKit.add_mesh(root, ant, "Broken", m.origin + Vector3(0.24, -0.62, 0.10), m.basis.get_euler() * 180.0 / PI + Vector3(63, 14, 38))
	# Искры сварки.
	var sp := GPUParticles3D.new()
	sp.amount = 70
	sp.lifetime = 0.75
	sp.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.4, 0.5, 0)
	pm.spread = 75.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.35
	sp.process_material = pm
	pm.particle_flag_align_y = true
	var ramp := GradientTexture1D.new()
	ramp.gradient = Fx.spark_ramp()
	pm.color_ramp = ramp
	sp.draw_pass_1 = Fx.spark_mesh(0.045)
	MeshKit.node(root, sp, "Sparks", m.origin)
	var arc := OmniLight3D.new()
	arc.light_color = Color(0.72, 0.86, 1.0)
	arc.light_energy = 0.0
	arc.omni_range = 11.0
	arc.visible = false
	MeshKit.node(root, arc, "Arc", m.origin + m.basis.x * 0.12)
	use(root, "UseHold", "hold", Layout.tower_spot(&"hold") + Vector3(0, 1.45, 0) - m.basis.x * 0.62, Vector3(0.9, 1.0, 0.9))
	use(root, "UseWeld", "weld", Layout.tower_spot(&"weld") + Vector3(0, 1.30, 0) - m.basis.x * 0.62, Vector3(0.9, 1.2, 0.8))
	MeshKit.save_scene(root, "res://scenes/props/tower.tscn")


## Двуручная пила: полотно вдоль X, зубьями вниз, ручки поперёк на концах.
func saw() -> void:
	var root := root3d("Saw")
	var k := MeshKit.new(76)
	k.beam("steel", Vector3(0, 0.075, 0), Vector3(1.72, 0.110, 0.006), Color(0.62, 0.63, 0.64), Vector3.ZERO, 0.001)
	var n := 58
	for i in n:
		var x := -0.85 + 1.70 * i / n
		for s: float in [1.0, -1.0]:
			k.quad("steel", Vector3(x, 0.022, s * 0.003), Vector3(x + 0.0145, -0.012, s * 0.004), Vector3(x + 0.0147, -0.012, s * 0.004), Vector3(x + 0.0290, 0.022, s * 0.003), Color(0.70, 0.71, 0.72))
	for s: float in [-1.0, 1.0]:
		k.beam("steel", Vector3(s * 0.90, 0.075, 0), Vector3(0.09, 0.045, 0.014), GREY, Vector3.ZERO, 0.003)
		k.rod("wood", Vector3(s * 0.95, 0.075, -0.19), Vector3(s * 0.95, 0.075, 0.19), 0.019, 0.019, 12, Color(0.86, 0.62, 0.36))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "saw"), "Mesh")
	MeshKit.save_scene(root, "res://scenes/props/saw.tscn")


## Сварочная горелка: рукоять вдоль Z, жало смотрит в -Z.
func torch() -> void:
	var root := item_root("Torch")
	var k := MeshKit.new(77)
	k.rod("rubber", Vector3(0, 0, 0.09), Vector3(0, 0, -0.06), 0.016, 0.016, 12, BLACK)
	k.rod("metal", Vector3(0, 0, -0.06), Vector3(0, -0.005, -0.20), 0.011, 0.008, 10, Color(0.70, 0.45, 0.20))
	k.rod("steel", Vector3(0, -0.005, -0.20), Vector3(0, -0.030, -0.26), 0.007, 0.004, 8, GREY)
	k.pipe("rubber", [Vector3(0, 0, 0.09), Vector3(0.02, -0.06, 0.16), Vector3(0.05, -0.22, 0.20), Vector3(0.08, -0.50, 0.22)], 0.008, 6, Color(0.45, 0.07, 0.05))
	MeshKit.add_mesh(root, MeshKit.save_mesh(k.commit(), "torch"), "Mesh")
	MeshKit.save_scene(root, "res://scenes/props/torch.tscn")


## Поваленная ель. Сетки делает tools/build_plants.gd: ось ствола — Y, верх лежачего — Z.
func fallen_tree() -> void:
	var root := root3d("FallenTree")
	root.set_script(load("res://scripts/world/fallen_tree.gd"))
	var lying := Layout.tree_lying()
	for spec: Array in [["Low", "log_low"], ["Top", "log_top"]]:
		var mi := MeshKit.add_mesh(root, load("res://assets/meshes/%s.res" % spec[1]), spec[0])
		mi.transform = lying
	# Пока буря её не повалила, на этом месте стоит обычная ель.
	var ground := Vector3(Layout.TREE_ROOT.x, Terrain.height(Layout.TREE_ROOT.x, Layout.TREE_ROOT.z), Layout.TREE_ROOT.z)
	var stand := MeshKit.add_mesh(root, load("res://assets/meshes/fir_2.res"), "Stand", ground + Vector3.DOWN * 0.05)
	stand.scale = Vector3.ONE * 1.08
	var trunk := body(root, "Trunk")
	MeshKit.add_box_shape(trunk, "Shape", ground + Vector3.UP * 1.8, Vector3(0.55, 4.0, 0.55))
	MeshKit.node(root, MeshInstance3D.new(), "Notch")
	var s := inst_prop("saw")
	MeshKit.node(root, s, "Saw")
	var b := body(root, "Block")
	var basis := Basis(lying.basis.x, Vector3.UP, -lying.basis.y).orthonormalized()
	var put := func(name: String, from: float, to: float, size: Vector2, lift: float) -> void:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(size.x, size.y, to - from)
		cs.shape = bx
		cs.disabled = true
		b.add_child(cs)
		cs.name = name
		var at := Layout.tree_point((from + to) * 0.5)
		cs.transform = Transform3D(basis, Vector3(at.x, lift, at.z))
	put.call("Root", -0.7, 0.4, Vector2(2.4, 2.6), 0.9)
	put.call("Trunk", 0.4, 6.4, Vector2(0.72, 1.30), 0.55)
	put.call("Crown", 6.2, 10.2, Vector2(3.0, 2.6), 1.2)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(4.6, 3.6, 1.5)
	cs.shape = bx
	cs.disabled = true
	b.add_child(cs)
	cs.name = "Gate"
	cs.position = Vector3(0, 1.8, -34.6)
	# Где обрубок и крона остаются после распила.
	var rest := body(root, "Rest")
	MeshKit.add_box_shape(rest, "Stump", ground + Vector3.UP * 1.4, Vector3(1.7, 2.8, 1.7))
	var far := Layout.tree_point(3.7) - Layout.tree_side() * 3.3
	MeshKit.add_box_shape(rest, "Crown", Vector3(far.x, 0.6, far.z), Vector3(2.0, 2.0, 7.0), Vector3(0, rad_to_deg(basis.get_euler().y), 0))
	for i in rest.get_child_count(): (rest.get_child(i) as CollisionShape3D).disabled = true
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var u := use(root, "UseEast" if i == 0 else "UseWest", "saw", Layout.tree_point(Layout.TREE_CUT) + Layout.tree_side() * side * 0.55 + Vector3(0, 0.15, 0), Vector3(1.0, 1.0, 1.0), i)
		(u.get_child(0) as CollisionShape3D).disabled = true
	MeshKit.save_scene(root, "res://scenes/props/fallen_tree.tscn")


func inst_prop(name: String) -> Node3D:
	return (load("res://scenes/props/%s.tscn" % name) as PackedScene).instantiate()
