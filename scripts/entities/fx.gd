class_name Fx
## Короткие эффекты: вспышка выстрела, пыль от дроби, искры.

static var _dust_mat: StandardMaterial3D = null
static var _spark_mat: StandardMaterial3D = null


static func muzzle(parent: Node, pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.74, 0.4)
	l.light_energy = 14.0
	l.omni_range = 18.0
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	tw.tween_callback(l.queue_free)


## Сноп искр из точки в сторону dir.
## Одна искра: тонкий яркий росчерк вдоль полёта. Её же берут генераторы сцен.
static func spark_mesh(length: float) -> BoxMesh:
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.albedo_color = Color(4.2, 2.7, 1.15)
		_spark_mat.vertex_color_use_as_albedo = true
	var b := BoxMesh.new()
	b.size = Vector3(0.0045, length, 0.0045)
	b.material = _spark_mat
	return b


## Остывая, искра краснеет и гаснет.
static func spark_ramp() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1), Color(1.0, 0.62, 0.32), Color(0.30, 0.05, 0.01)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	return g


static func sparks(parent: Node, pos: Vector3, dir: Vector3, amount := 24) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = 0.8
	p.direction = dir
	p.spread = 55.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.6
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	p.particle_flag_align_y = true
	p.color_ramp = spark_ramp()
	p.mesh = spark_mesh(0.055)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.80, 0.50)
	l.light_energy = 1.2 + amount * 0.05
	l.omni_range = 4.0 + amount * 0.08
	p.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.28)


static func dust(parent: Node, pos: Vector3, normal: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _dust_mat == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.albedo_texture = load("res://assets/textures/soft_dot.png")
		_dust_mat.albedo_color = Color(0.55, 0.50, 0.44, 0.35)
		_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_dust_mat.vertex_color_use_as_albedo = true
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 7
	p.lifetime = 0.9
	p.direction = normal
	p.spread = 35.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.4
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.gravity = Vector3(0, -0.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.28)
	q.material = _dust_mat
	p.mesh = q
	parent.add_child(p)
	p.global_position = pos + normal * 0.03
	p.emitting = true
	p.finished.connect(p.queue_free)
