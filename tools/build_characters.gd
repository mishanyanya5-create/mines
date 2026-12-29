extends SceneTree
## Персонажи -> scenes/characters/*.tscn.
##   godot --headless --path . -s tools/build_characters.gd -- miner|stalker|lurker

func _init() -> void: _run.call_deferred()

func _run() -> void:
	var only := OS.get_cmdline_user_args()
	for n: String in ["miner", "stalker", "lurker"]:
		if only.is_empty() or n in only:
			print(n)
			call(n)
	quit()

func skin(name: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/character.gdshader")
	m.set_shader_parameter("noise", load("res://assets/textures/noise.png"))
	for k: String in params: m.set_shader_parameter(k, params[k])
	var path := "res://assets/materials/skin_%s.tres" % name
	ResourceSaver.save(m, path)
	return load(path)

func save(root: Node3D, name: String) -> void:
	for n in root.find_children("*", "", true, false): n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print("  ", error_string(ResourceSaver.save(ps, "res://scenes/characters/%s.tscn" % name)))
	root.free()

func mesh(m: ArrayMesh, name: String) -> ArrayMesh:
	return MeshKit.save_mesh(m, name)

# ====================================================================== шахтёр

func miner() -> void:
	var b := BodyBuilder.new()
	var mat := skin("miner", {"scale": 3.0, "bump": 0.007, "contrast": 0.35, "rough": 0.92, "gloss": 0.2, "rim_color": Color.BLACK})
	var coat := Color(0.62, 0.60, 0.58, 1.0)
	var pants := Color(0.10, 0.11, 0.13, 0.0)
	var glove := Color(0.17, 0.11, 0.07, 0.0)
	var boot := Color(0.045, 0.04, 0.038, 0.0)
	var hood := Color(0.07, 0.07, 0.075, 0.0)
	b.bone("hips", "", Vector3(0, 0.96, 0))
	b.bone("spine", "hips", Vector3(0, 1.10, 0.005))
	b.bone("chest", "spine", Vector3(0, 1.27, 0.005))
	b.bone("neck", "chest", Vector3(0, 1.50, 0.005))
	b.bone("head", "neck", Vector3(0, 1.57, -0.005))
	b.bone2("arm", "chest", Vector3(0.190, 1.43, 0.005))
	b.bone2("fore", "arm", Vector3(0.395, 1.225, 0.005))
	b.bone2("hand", "fore", Vector3(0.580, 1.045, -0.005))
	b.bone2("thigh", "hips", Vector3(0.098, 0.92, 0))
	b.bone2("shin", "thigh", Vector3(0.112, 0.50, -0.008))
	b.bone2("foot", "shin", Vector3(0.118, 0.09, 0.015))
	# Куртка.
	b.flesh("chest", Vector3(0, 1.30, 0.0), Vector3(0, 1.40, 0.005), 0.175, 0.165, coat, 0.06, Vector3(1.12, 1, 0.80))
	b.flesh2("chest", Vector3(0.10, 1.42, 0.005), Vector3(0.175, 1.42, 0.005), 0.095, 0.082, coat, 0.06)
	b.flesh("spine", Vector3(0, 1.08, 0), Vector3(0, 1.20, 0), 0.165, 0.165, coat, 0.05, Vector3(1.08, 1, 0.82))
	b.flesh("hips", Vector3(0, 0.86, 0), Vector3(0, 1.00, 0), 0.176, 0.165, coat, 0.025, Vector3(1.10, 0.9, 0.86))
	b.flesh("hips", Vector3(0, 0.985, 0), Vector3(0, 0.987, 0), 0.178, 0.178, boot, 0.012, Vector3(1.06, 0.17, 0.85))
	b.flesh("neck", Vector3(0, 1.47, 0.01), Vector3(0, 1.545, 0.0), 0.088, 0.078, coat, 0.03)
	b.flesh("head", Vector3(0, 1.655, -0.008), Vector3(0, 1.665, 0.0), 0.104, 0.104, hood, 0.03, Vector3(0.88, 1.10, 1.0))
	b.flesh("head", Vector3(0, 1.60, -0.05), Vector3(0, 1.605, -0.06), 0.062, 0.055, hood, 0.04)
	b.flesh2("arm", Vector3(0.190, 1.43, 0.005), Vector3(0.385, 1.235, 0.005), 0.078, 0.062, coat, 0.03)
	b.flesh2("fore", Vector3(0.395, 1.225, 0.005), Vector3(0.560, 1.065, -0.003), 0.063, 0.055, coat, 0.02)
	b.flesh2("fore", Vector3(0.545, 1.08, -0.003), Vector3(0.567, 1.058, -0.003), 0.064, 0.064, glove, 0.01)
	b.flesh2("hand", Vector3(0.585, 1.040, -0.005), Vector3(0.650, 0.975, -0.012), 0.046, 0.038, glove, 0.02, Vector3(1.0, 1.0, 1.15))
	b.flesh2("hand", Vector3(0.600, 1.025, -0.030), Vector3(0.625, 0.985, -0.075), 0.020, 0.016, glove, 0.02)
	b.flesh2("thigh", Vector3(0.095, 0.90, 0), Vector3(0.112, 0.52, -0.005), 0.098, 0.076, pants, 0.03)
	b.flesh2("thigh", Vector3(0.094, 0.91, 0), Vector3(0.102, 0.80, 0), 0.112, 0.112, coat, 0.03)
	b.flesh2("shin", Vector3(0.112, 0.50, -0.008), Vector3(0.118, 0.30, 0.010), 0.076, 0.070, pants, 0.03)
	b.flesh2("shin", Vector3(0.116, 0.34, 0.008), Vector3(0.118, 0.13, 0.015), 0.074, 0.066, boot, 0.01)
	b.flesh2("foot", Vector3(0.119, 0.065, 0.030), Vector3(0.126, 0.052, -0.125), 0.062, 0.055, boot, 0.03, Vector3(0.95, 0.95, 1.0))
	b.flesh2("foot", Vector3(0.119, 0.018, 0.045), Vector3(0.128, 0.018, -0.135), 0.060, 0.058, boot, 0.008, Vector3(1.0, 0.32, 1.0))
	b.bump = func(p: Vector3) -> float:
		if p.y > 1.55: return 0.0
		# Складки ткани.
		return 0.0035 * sin(p.y * 62.0 + sin(p.x * 21.0) * 2.2 + p.z * 14.0) * smoothstep(0.32, 0.5, p.y)
	var root := b.scene("Miner", "res://scripts/entities/miner_rig.gd", mesh(b.build(0.017, mat), "miner_body"))
	# Каска, лампа, очки и респиратор.
	var k := MeshKit.new(70)
	var shell := Color(0.82, 0.60, 0.14)
	k.ball("plain", Vector3(0, 1.705, 0.004), 0.128, shell, 12, 22, Vector3(0.98, 0.80, 1.12))
	k.rod("plain", Vector3(0, 1.690, -0.006), Vector3(0, 1.700, -0.004), 0.150, 0.138, 26, shell)
	k.beam("plain", Vector3(0, 1.80, 0.01), Vector3(0.024, 0.022, 0.20), shell * 0.92, Vector3.ZERO, 0.008)
	k.rod("rubber", Vector3(0, 1.745, -0.125), Vector3(0, 1.748, -0.170), 0.034, 0.038, 16, Color(0.08, 0.08, 0.09))
	k.pipe("rubber", [Vector3(0, 1.77, -0.13), Vector3(0.05, 1.82, 0.0), Vector3(0.03, 1.74, 0.14), Vector3(0.02, 1.52, 0.12)], 0.006, 5, Color(0.05, 0.05, 0.05))
	k.pipe("rubber", [Vector3(-0.098, 1.675, 0.03), Vector3(-0.092, 1.665, -0.06), Vector3(-0.05, 1.660, -0.108), Vector3(0.05, 1.660, -0.108), Vector3(0.092, 1.665, -0.06), Vector3(0.098, 1.675, 0.03)], 0.013, 6, Color(0.05, 0.05, 0.055))
	for s: float in [-1.0, 1.0]:
		k.rod("rubber", Vector3(s * 0.040, 1.660, -0.092), Vector3(s * 0.044, 1.660, -0.124), 0.033, 0.034, 16, Color(0.10, 0.10, 0.11))
		k.rod("glass", Vector3(s * 0.044, 1.660, -0.120), Vector3(s * 0.0442, 1.660, -0.1265), 0.028, 0.026, 16, Color(0.10, 0.17, 0.16, 0.92))
		k.rod("rubber", Vector3(s * 0.045, 1.585, -0.085), Vector3(s * 0.088, 1.570, -0.108), 0.036, 0.038, 16, Color(0.16, 0.17, 0.16))
		k.rod("plain", Vector3(s * 0.088, 1.570, -0.108), Vector3(s * 0.093, 1.568, -0.1105), 0.031, 0.029, 16, Color(0.55, 0.30, 0.28))
	k.ball("rubber", Vector3(0, 1.588, -0.098), 0.042, Color(0.13, 0.135, 0.13), 8, 14, Vector3(1.05, 1.0, 0.9))
	k.rod("rubber", Vector3(0, 1.575, -0.125), Vector3(0, 1.570, -0.146), 0.020, 0.018, 12, Color(0.05, 0.05, 0.05))
	b.attach(root, "head", mesh(k.commit(), "miner_head"), "Helmet")
	var g := MeshKit.new(71)
	g.rod("glow_warm", Vector3(0, 1.748, -0.168), Vector3(0, 1.7485, -0.173), 0.031, 0.029, 16)
	b.attach(root, "head", mesh(g.commit(), "miner_lamp"), "HeadLamp")
	# Рюкзак и светоотражающие полосы.
	var r := MeshKit.new(72)
	r.beam("plain", Vector3(0, 1.30, 0.195), Vector3(0.27, 0.36, 0.14), Color(0.16, 0.17, 0.13), Vector3(-3, 0, 0), 0.03)
	r.beam("plain", Vector3(0, 1.22, 0.275), Vector3(0.20, 0.14, 0.05), Color(0.13, 0.14, 0.11), Vector3(-3, 0, 0), 0.015)
	for s: float in [-1.0, 1.0]:
		r.pipe("rubber", [Vector3(s * 0.105, 1.16, 0.15), Vector3(s * 0.190, 1.18, 0.02), Vector3(s * 0.150, 1.26, -0.130), Vector3(s * 0.112, 1.36, -0.168), Vector3(s * 0.098, 1.46, -0.112), Vector3(s * 0.094, 1.525, 0.01), Vector3(s * 0.10, 1.48, 0.13)], 0.013, 6, Color(0.07, 0.07, 0.06))
	b.attach(root, "chest", mesh(r.commit(), "miner_pack"), "Pack")
	save(root, "miner")

# ====================================================================== существо из шахты

func stalker() -> void:
	var b := BodyBuilder.new()
	b.seam_ao = 0.07
	var mat := skin("stalker", {"scale": 1.7, "bump": 0.010, "contrast": 0.42, "rough": 0.55, "gloss": 0.55, "rim_color": Color(0.004, 0.004, 0.005)})
	var pale := Color(0.50, 0.46, 0.42)
	var bruise := Color(0.27, 0.20, 0.21)
	var dark := Color(0.12, 0.085, 0.085)
	var blood := Color(0.24, 0.035, 0.028)
	b.bone("hips", "", Vector3(0, 1.08, 0.05))
	b.bone("spine", "hips", Vector3(0, 1.28, 0.065))
	b.bone("chest", "spine", Vector3(0, 1.52, 0.045))
	b.bone("neck", "chest", Vector3(0, 1.84, 0.0))
	b.bone("head", "neck", Vector3(0, 2.04, -0.05))
	b.bone("jaw", "head", Vector3(0, 2.045, -0.045))
	b.bone2("arm", "chest", Vector3(0.205, 1.74, 0.02))
	b.bone2("fore", "arm", Vector3(0.590, 1.36, 0.03))
	b.bone2("hand", "fore", Vector3(1.010, 0.94, 0.02))
	b.bone2("claw", "hand", Vector3(1.100, 0.85, 0.01))
	b.bone2("thigh", "hips", Vector3(0.105, 1.04, 0.05))
	b.bone2("shin", "thigh", Vector3(0.130, 0.56, 0.0))
	b.bone2("foot", "shin", Vector3(0.140, 0.09, 0.07))
	b.flesh("hips", Vector3(0, 1.06, 0.05), Vector3(0, 1.13, 0.055), 0.105, 0.085, pale, 0.06, Vector3(1.25, 0.9, 0.85))
	b.flesh2("hips", Vector3(0.085, 1.12, 0.03), Vector3(0.095, 1.09, 0.02), 0.045, 0.035, pale, 0.04)
	b.flesh("spine", Vector3(0, 1.16, 0.065), Vector3(0, 1.36, 0.06), 0.078, 0.090, bruise, 0.07, Vector3(1.05, 1, 0.8))
	b.flesh("chest", Vector3(0, 1.45, 0.04), Vector3(0, 1.66, 0.035), 0.150, 0.158, pale, 0.06, Vector3(1.05, 1, 0.86))
	b.flesh2("chest", Vector3(0.09, 1.74, 0.03), Vector3(0.195, 1.745, 0.02), 0.062, 0.058, pale, 0.06)
	b.flesh2("chest", Vector3(0.085, 1.70, 0.125), Vector3(0.105, 1.56, 0.135), 0.045, 0.028, pale, 0.04)
	for i in 9:
		var y := 1.14 + i * 0.082
		b.flesh("spine" if i < 4 else "chest", Vector3(0, y, 0.135 + 0.035 * sin((y - 1.1) * 3.6)), Vector3(0, y - 0.012, 0.150 + 0.035 * sin((y - 1.1) * 3.6)), 0.020, 0.014, bruise, 0.03)
	b.flesh("neck", Vector3(0, 1.80, 0.03), Vector3(0, 2.02, -0.02), 0.058, 0.046, pale, 0.05)
	b.flesh2("neck", Vector3(0.055, 1.80, -0.01), Vector3(0.030, 2.02, -0.03), 0.016, 0.014, pale, 0.03)
	# Череп вытянут назад, глаз нет — только затянутые кожей впадины.
	b.flesh("head", Vector3(0, 2.125, -0.055), Vector3(0, 2.175, 0.075), 0.100, 0.076, pale, 0.05, Vector3(0.88, 1, 1))
	b.flesh("head", Vector3(0, 2.085, -0.110), Vector3(0, 2.080, -0.155), 0.070, 0.050, pale, 0.04, Vector3(1.0, 0.75, 1))
	b.flesh2("head", Vector3(0.062, 2.085, -0.085), Vector3(0.050, 2.075, -0.135), 0.024, 0.018, pale, 0.03)
	b.flesh("jaw", Vector3(0, 1.985, -0.055), Vector3(0, 1.965, -0.150), 0.048, 0.036, bruise, 0.03, Vector3(1.15, 0.70, 1))
	b.flesh2("jaw", Vector3(0.058, 2.045, -0.045), Vector3(0.036, 1.972, -0.13), 0.018, 0.016, bruise, 0.03)
	for s: float in [-1.0, 1.0]:
		b.carve("head", Vector3(s * 0.042, 2.128, -0.150), Vector3(s * 0.044, 2.126, -0.158), 0.026, 0.024, dark, 0.03)
	b.carve("head", Vector3(0, 2.022, -0.075), Vector3(0, 2.020, -0.220), 0.040, 0.050, blood, 0.02, Vector3(1.25, 0.72, 1))
	b.flesh2("arm", Vector3(0.205, 1.74, 0.02), Vector3(0.580, 1.37, 0.03), 0.052, 0.034, pale, 0.05)
	b.flesh2("arm", Vector3(0.275, 1.66, 0.02), Vector3(0.40, 1.55, 0.025), 0.050, 0.038, pale, 0.04)
	b.flesh2("fore", Vector3(0.590, 1.36, 0.03), Vector3(0.990, 0.96, 0.02), 0.040, 0.026, bruise, 0.04)
	b.flesh2("fore", Vector3(0.650, 1.30, 0.03), Vector3(0.780, 1.17, 0.03), 0.044, 0.032, bruise, 0.04)
	b.flesh2("hand", Vector3(1.010, 0.94, 0.02), Vector3(1.085, 0.865, 0.01), 0.034, 0.040, dark, 0.03, Vector3(1, 1, 1.3))
	for i in 4:
		var z := -0.045 + i * 0.034
		b.flesh2("claw", Vector3(1.09, 0.86, 0.01 + z), Vector3(1.170, 0.760, 0.01 + z * 1.8), 0.0155, 0.013, dark, 0.014)
		b.flesh2("claw", Vector3(1.170, 0.760, 0.01 + z * 1.8), Vector3(1.175, 0.625, 0.0 + z * 2.0), 0.013, 0.0045, dark, 0.010)
	b.flesh2("hand", Vector3(1.03, 0.91, -0.02), Vector3(1.03, 0.83, -0.105), 0.016, 0.006, dark, 0.014)
	b.flesh2("thigh", Vector3(0.105, 1.03, 0.05), Vector3(0.130, 0.58, 0.0), 0.078, 0.042, pale, 0.05)
	b.flesh2("shin", Vector3(0.130, 0.56, 0.0), Vector3(0.140, 0.12, 0.07), 0.046, 0.026, bruise, 0.04)
	b.flesh2("shin", Vector3(0.132, 0.50, 0.03), Vector3(0.136, 0.34, 0.06), 0.044, 0.028, bruise, 0.04)
	b.flesh2("foot", Vector3(0.140, 0.075, 0.085), Vector3(0.150, 0.045, -0.08), 0.034, 0.030, dark, 0.03, Vector3(1.2, 0.9, 1))
	for i in 3:
		b.flesh2("foot", Vector3(0.120 + i * 0.030, 0.035, -0.08), Vector3(0.108 + i * 0.044, 0.016, -0.215), 0.017, 0.006, dark, 0.014)
	b.bump = func(p: Vector3) -> float:
		var d := 0.0
		# Рёбра.
		var in_chest := smoothstep(1.38, 1.44, p.y) * (1.0 - smoothstep(1.66, 1.74, p.y)) * (1.0 - smoothstep(0.17, 0.20, absf(p.x)))
		if in_chest > 0.0:
			d -= 0.0075 * in_chest * sin((p.y + absf(p.x) * 0.55 - p.z * 0.22) * 118.0) * smoothstep(0.012, 0.06, absf(p.x))
		# Жилы и морщины.
		d -= 0.0022 * sin(p.y * 95.0 + sin(p.x * 33.0) * 3.0) * (1.0 - in_chest)
		return d
	var root := b.scene("Stalker", "res://scripts/entities/stalker_rig.gd", mesh(b.build(0.0165, mat), "stalker_body"))
	var tooth := Color(0.72, 0.64, 0.46)
	for part: Array in [["head", -1.0, 2.052, "TeethTop"], ["jaw", 1.0, 1.992, "TeethLow"]]:
		var k := MeshKit.new(80)
		for i in 13:
			var a := lerpf(-1.25, 1.25, i / 12.0)
			var o := Vector3(sin(a) * 0.056, part[2], -0.112 - cos(a) * 0.066)
			var l := k.rng.randf_range(0.020, 0.044) * (1.25 if absi(i - 6) in [2, 3] else 1.0)
			k.rod("bone", o - Vector3(0, l * 0.25 * part[1], 0), o + Vector3(k.rng.randf_range(-0.006, 0.006), l * part[1], k.rng.randf_range(-0.004, 0.008)), 0.0065, 0.0008, 6, k.tint(tooth, 0.2), false)
		b.attach(root, part[0], mesh(k.commit(), "stalker_" + str(part[3]).to_snake_case()), part[3])
	save(root, "stalker")

# ====================================================================== существо из кустов

func lurker() -> void:
	var b := BodyBuilder.new()
	b.seam_ao = 0.08
	var mat := skin("lurker", {"scale": 2.4, "bump": 0.020, "contrast": 0.6, "rough": 0.95, "gloss": 0.12, "rim_color": Color.BLACK})
	var bark := Color(0.085, 0.068, 0.050)
	var moss := Color(0.070, 0.082, 0.036)
	var skull := Color(0.62, 0.55, 0.42)
	var hole := Color(0.02, 0.012, 0.010)
	b.bone("hips", "", Vector3(0, 0.98, 0.08))
	b.bone("spine", "hips", Vector3(0, 1.16, 0.10))
	b.bone("chest", "spine", Vector3(0, 1.38, 0.08))
	b.bone("neck", "chest", Vector3(0, 1.62, 0.0))
	b.bone("head", "neck", Vector3(0, 1.80, -0.08))
	b.bone("jaw", "head", Vector3(0, 1.775, -0.085))
	b.bone2("arm", "chest", Vector3(0.185, 1.55, 0.03))
	b.bone2("fore", "arm", Vector3(0.500, 1.21, 0.04))
	b.bone2("hand", "fore", Vector3(0.830, 0.86, 0.02))
	b.bone2("claw", "hand", Vector3(0.905, 0.78, 0.01))
	b.bone2("thigh", "hips", Vector3(0.100, 0.95, 0.08))
	b.bone2("shin", "thigh", Vector3(0.125, 0.52, 0.0))
	b.bone2("foot", "shin", Vector3(0.135, 0.10, 0.10))
	b.flesh("hips", Vector3(0, 0.96, 0.08), Vector3(0, 1.03, 0.09), 0.110, 0.095, bark, 0.06, Vector3(1.15, 1, 0.9))
	b.flesh("spine", Vector3(0, 1.08, 0.10), Vector3(0, 1.26, 0.10), 0.088, 0.110, bark, 0.07)
	b.flesh("chest", Vector3(0, 1.36, 0.08), Vector3(0, 1.52, 0.05), 0.155, 0.165, moss, 0.07, Vector3(1.05, 1, 0.95))
	b.flesh("chest", Vector3(0, 1.60, 0.11), Vector3(0, 1.50, 0.17), 0.095, 0.080, moss, 0.06)
	b.flesh2("chest", Vector3(0.09, 1.56, 0.05), Vector3(0.18, 1.56, 0.03), 0.075, 0.066, moss, 0.06)
	b.flesh("neck", Vector3(0, 1.58, 0.02), Vector3(0, 1.80, -0.05), 0.085, 0.058, bark, 0.06)
	# Олений череп.
	b.flesh("head", Vector3(0, 1.850, -0.085), Vector3(0, 1.845, -0.150), 0.082, 0.070, skull, 0.03, Vector3(0.92, 0.9, 1))
	b.flesh("head", Vector3(0, 1.828, -0.160), Vector3(0, 1.768, -0.360), 0.056, 0.030, skull, 0.04, Vector3(0.90, 0.85, 1))
	b.flesh2("head", Vector3(0.060, 1.845, -0.120), Vector3(0.050, 1.818, -0.205), 0.026, 0.016, skull, 0.02)
	b.flesh("jaw", Vector3(0, 1.760, -0.110), Vector3(0, 1.722, -0.320), 0.030, 0.018, skull, 0.015, Vector3(1.25, 0.8, 1))
	for s: float in [-1.0, 1.0]:
		b.carve("head", Vector3(s * 0.058, 1.860, -0.168), Vector3(s * 0.090, 1.866, -0.185), 0.027, 0.034, hole, 0.012)
		b.carve("head", Vector3(s * 0.014, 1.800, -0.365), Vector3(s * 0.018, 1.815, -0.320), 0.012, 0.010, hole, 0.008)
	b.flesh2("arm", Vector3(0.185, 1.55, 0.03), Vector3(0.490, 1.22, 0.04), 0.060, 0.036, bark, 0.05)
	b.flesh2("fore", Vector3(0.500, 1.21, 0.04), Vector3(0.815, 0.875, 0.02), 0.044, 0.028, bark, 0.04)
	b.flesh2("hand", Vector3(0.830, 0.86, 0.02), Vector3(0.895, 0.79, 0.01), 0.032, 0.034, bark, 0.03, Vector3(1, 1, 1.25))
	for i in 3:
		var z := -0.036 + i * 0.036
		b.flesh2("claw", Vector3(0.90, 0.785, 0.01 + z), Vector3(0.985, 0.690, 0.01 + z * 1.9), 0.016, 0.012, bark, 0.014)
		b.flesh2("claw", Vector3(0.985, 0.690, 0.01 + z * 1.9), Vector3(0.995, 0.575, z * 2.1), 0.012, 0.003, hole, 0.010)
	b.flesh2("thigh", Vector3(0.100, 0.94, 0.08), Vector3(0.125, 0.54, 0.0), 0.088, 0.046, bark, 0.05)
	b.flesh2("shin", Vector3(0.125, 0.52, 0.0), Vector3(0.135, 0.13, 0.10), 0.046, 0.026, bark, 0.04)
	b.flesh2("foot", Vector3(0.135, 0.085, 0.10), Vector3(0.140, 0.035, -0.06), 0.032, 0.038, hole, 0.03, Vector3(1.1, 0.9, 1))
	var n := FastNoiseLite.new()
	n.frequency = 6.0
	b.bump = func(p: Vector3) -> float:
		if p.y > 1.70 and p.z < -0.05: return 0.0
		# Кора: продольные борозды.
		return -0.009 * absf(sin(p.x * 60.0 + p.z * 60.0 + sin(p.y * 13.0) * 1.6)) + 0.004 * sin(p.y * 40.0 + p.x * 25.0)
	var root := b.scene("Lurker", "res://scripts/entities/lurker_rig.gd", mesh(b.build(0.0165, mat), "lurker_body"))
	# Рога-ветки.
	var k := MeshKit.new(90)
	var horn := Color(0.36, 0.28, 0.20)
	for s: float in [-1.0, 1.0]:
		var base := Vector3(s * 0.045, 1.915, -0.075)
		var pts := [base, base + Vector3(s * 0.11, 0.16, 0.05), base + Vector3(s * 0.25, 0.29, 0.07), base + Vector3(s * 0.30, 0.48, 0.02), base + Vector3(s * 0.25, 0.66, -0.08)]
		for i in 4: k.rod("bark", pts[i], pts[i + 1], 0.021 - i * 0.004, 0.017 - i * 0.004, 7, horn)
		for q: Array in [[1, Vector3(s * 0.03, 0.17, -0.14)], [2, Vector3(s * 0.17, 0.11, -0.05)], [2, Vector3(-s * 0.03, 0.18, 0.13)], [3, Vector3(s * 0.14, 0.13, -0.04)], [3, Vector3(-s * 0.08, 0.16, 0.05)]]:
			var o: Vector3 = pts[q[0]]
			var e: Vector3 = o + q[1]
			k.rod("bark", o, e, 0.011, 0.003, 6, horn)
			k.rod("bark", o.lerp(e, 0.55), o.lerp(e, 0.55) + (q[1] as Vector3).rotated(Vector3.UP, 1.1) * 0.45, 0.006, 0.002, 5, horn)
	for i in 9:
		for s: float in [-1.0, 1.0]:
			k.rod("bone", Vector3(s * (0.038 - i * 0.0022), 1.790 - i * 0.0055, -0.185 - i * 0.017), Vector3(s * (0.037 - i * 0.0022), 1.770 - i * 0.0055, -0.187 - i * 0.017), 0.0055, 0.003, 5, Color(0.72, 0.64, 0.46), false)
	b.attach(root, "head", mesh(k.commit(), "lurker_antlers"), "Antlers")
	var e := MeshKit.new(91)
	for s: float in [-1.0, 1.0]: e.ball("glow_eye", Vector3(s * 0.062, 1.858, -0.168), 0.0105, Color.WHITE, 6, 10)
	b.attach(root, "head", mesh(e.commit(), "lurker_eyes"), "Eyes")
	# Листья и ветки растут прямо из спины.
	for spec: Array in [["chest", Vector3(0, 1.52, 0.17), 0.24, 38], ["spine", Vector3(0, 1.20, 0.17), 0.15, 16], ["neck", Vector3(0, 1.66, 0.06), 0.12, 12]]:
		var f := MeshKit.new(92)
		for i in int(spec[3]):
			var d := Vector3(f.rng.randf_range(-1, 1), f.rng.randf_range(-0.25, 1), f.rng.randf_range(-0.15, 1)).normalized()
			var o: Vector3 = spec[1] + Vector3(d.x * 0.16, d.y * 0.10, d.z * 0.03 - 0.03)
			var tip: Vector3 = o + d * float(spec[2]) * f.rng.randf_range(0.6, 1.25)
			if i % 3 == 0: f.rod("bark", o, tip, 0.007, 0.002, 5, horn)
			var u := d.cross(Vector3(f.rng.randf_range(-1, 1), f.rng.randf_range(-1, 1), f.rng.randf_range(-1, 1))).normalized()
			var sz := f.rng.randf_range(0.10, 0.19)
			f.quad("leaves", tip - u * sz - d * sz, tip + u * sz - d * sz, tip + u * sz + d * sz, tip - u * sz + d * sz, Color(f.rng.randf_range(0.55, 0.95), 0.25, f.rng.randf_range(0.6, 1.0)))
		b.attach(root, spec[0], mesh(f.commit(), "lurker_leaves_" + str(spec[0])), "Leaves" + str(spec[0]).capitalize())
	save(root, "lurker")
