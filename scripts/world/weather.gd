class_name Weather
extends Node3D
## Буря: тучи, дождь, ветер и молнии. Свет неба меняет World, а здесь — сила и звук.

## Сколько туч и дождя при каждом уровне: ясно, тучи, буря.
const CLOUDS: Array[float] = [0.0, 0.72, 1.0]
const RAIN: Array[float] = [0.0, 0.22, 1.0]

var world: World
var level := 0
## Плавные значения 0..1: тучи, дождь, вспышка молнии (в миг удара бывает больше единицы).
var clouds := 0.0
var rain := 0.0
var flash := 0.0

var _drops: GPUParticles3D
var _sound: AudioStreamPlayer
var _next_bolt := 6.0
var _blink := -1.0
## Раскаты, которые ещё не дошли: [через сколько секунд, громкость].
var _rolls: Array[Vector2] = []
var _sent := Vector2(-1, -1)


func _ready() -> void:
	_drops = GPUParticles3D.new()
	_drops.amount = 9000
	_drops.lifetime = 0.95
	_drops.local_coords = false
	_drops.emitting = false
	_drops.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	_drops.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 1.5, 10)
	pm.direction = Vector3(0.16, -1, 0.10)
	pm.spread = 2.5
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 17.0
	pm.gravity = Vector3(0, -6.0, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_drops.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.46)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.72, 0.80, 0.88, 0.26)
	m.roughness = 0.2
	# Капли у самых глаз не должны превращаться в палки.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.7
	m.distance_fade_max_distance = 3.2
	m.disable_receive_shadows = true
	q.material = m
	_drops.draw_pass_1 = q
	add_child(_drops)
	# Под крышей будки дождя нет.
	var roof := GPUParticlesCollisionBox3D.new()
	roof.size = Vector3(Layout.BOOTH_HALF.x * 2.0 + 0.7, 3.4, Layout.BOOTH_HALF.y * 2.0 + 0.7)
	add_child(roof)
	roof.global_position = Layout.BOOTH + Vector3.UP * 1.7


func set_storm(p_level: int, instant := false) -> void:
	level = clampi(p_level, 0, 2)
	if instant and world:
		clouds = CLOUDS[level]
		rain = RAIN[level]
		flash = 0.0
		_blink = -1.0
		_rolls.clear()
		light()


## Удар, после которого что-то ломается: ослепительная вспышка и гром сразу.
func strike() -> void:
	flash = 1.7
	_blink = 0.0
	Sfx.play("thunder_close", 2.0, 0.04)


func _process(delta: float) -> void:
	clouds = move_toward(clouds, CLOUDS[level], delta * 0.14)
	rain = move_toward(rain, RAIN[level], delta * (0.16 if rain < RAIN[level] else 0.10))
	flash = maxf(0.0, flash - delta * (3.2 if flash > 0.5 else 1.6))
	if _blink >= 0.0:
		# Молния бьёт дважды: вторая вспышка сразу за первой.
		_blink += delta
		if _blink > 0.16:
			_blink = -1.0
			flash = maxf(flash, 1.1)
	if level > 0:
		_next_bolt -= delta
		if _next_bolt <= 0.0:
			_next_bolt = randf_range(3.5, 9.0) if level == 2 else randf_range(9.0, 18.0)
			var near := randf()
			flash = maxf(flash, lerpf(0.25, 0.95, near) * (1.0 if level == 2 else 0.5))
			if near > 0.6:
				_blink = 0.0
			_rolls.append(Vector2(lerpf(2.8, 0.5, near), lerpf(-15.0, -3.0, near)))
	for i in range(_rolls.size() - 1, -1, -1):
		_rolls[i].x -= delta
		if _rolls[i].x <= 0.0:
			Sfx.play("thunder", _rolls[i].y - _muffle(), 0.08)
			_rolls.remove_at(i)
	light()
	_fall(delta)


func _muffle() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	if Layout.underground(cam.global_position):
		return clampf(-(cam.global_position.z + 36.0) * 0.8, 4.0, 40.0)
	return 5.0 if Layout.in_booth(cam.global_position) else 0.0


## Небо и солнце. Небо трогаем, только когда оно изменилось: каждая правка пересчитывает его отражения.
func light() -> void:
	if _sent != Vector2(clouds, flash):
		_sent = Vector2(clouds, flash)
		for e: Environment in [world.view_env, world.feed_env]:
			var sky := e.sky.sky_material as ShaderMaterial
			sky.set_shader_parameter("storm", clouds)
			sky.set_shader_parameter("lightning", flash)
		RenderingServer.global_shader_parameter_set("wind", 1.0 + clouds * 2.4)
	world.sun.light_energy = world.sun_energy * lerpf(1.0, 0.26, clouds) + flash * 2.6
	world.sun.light_color = world.sun_color.lerp(Color(0.74, 0.84, 1.0), clampf(clouds * 0.8 + flash, 0.0, 1.0))


func _fall(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var under := cam == null or Layout.underground(cam.global_position)
	_drops.emitting = rain > 0.03 and not under
	_drops.visible = not under
	_drops.amount_ratio = clampf(rain, 0.05, 1.0)
	if cam:
		_drops.global_position = cam.global_position + Vector3(-1.5, 9.0, -1.0)
	if rain > 0.02 and _sound == null and Sfx.has(&"rain_loop"):
		_sound = Sfx.loop_flat(&"rain_loop", self, -60.0)
		_sound.play()
	if _sound == null:
		return
	var want := lerpf(-34.0, -7.0, sqrt(rain)) - _muffle() if rain > 0.02 else -60.0
	_sound.volume_db = move_toward(_sound.volume_db, want, delta * 26.0)
	if rain <= 0.02 and _sound.volume_db <= -59.0:
		_sound.queue_free()
		_sound = null
