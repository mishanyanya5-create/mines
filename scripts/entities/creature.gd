class_name Creature
extends Node3D
## Существо, каким его видят игроки. Решения принимает Brain у хоста, сюда приходит готовое.

var kind := Rules.Mob.MINE
var rig: CreatureRig
var pose := CreatureRig.Pose.CALM
var speed := 0.0
## Есть ли существо сейчас в мире (днём их нет).
var active := false
## Чужое обличье: пока не null, вместо существа все видят этого игрока.
var guise: PlayerInfo = null

var _pos := Vector3.ZERO
var _yaw := 0.0
var _smooth_yaw := 0.0
var _stride := 0.0
var _voice := 3.0
var _breath: AudioStreamPlayer3D
var _under := false
var _rustle := 0.0
var _eyes: Node3D
var _blink := 2.0
var _double: Avatar = null


func _ready() -> void:
	var file := "stalker" if kind == Rules.Mob.MINE else "lurker"
	rig = (load("res://scenes/characters/%s.tscn" % file) as PackedScene).instantiate()
	add_child(rig)
	_breath = Sfx.loop_on("stalker_breath_loop" if kind == Rules.Mob.MINE else "lurker_breath_loop", self, -6.0, 24.0)
	_breath.position.y = 1.4
	_eyes = rig.find_child("Eyes", true, false)
	set_active(false)


func set_active(on: bool) -> void:
	active = on
	visible = on
	set_process(on)
	if on:
		_breath.play()
	else:
		set_guise(null)
		_breath.stop()
		if kind == Rules.Mob.YARD:
			RenderingServer.global_shader_parameter_set("rustle", Vector4(0, -999, 0, 0))


## Надеть или снять чужое обличье: та же модель, цвет одежды, фонарик и имя над головой.
func set_guise(who: PlayerInfo) -> void:
	if _double:
		_double.queue_free()
		_double = null
	guise = null
	rig.visible = who == null
	if who == null:
		return
	guise = PlayerInfo.new()
	guise.id = who.id
	guise.name = who.name
	guise.flashlight = true
	guise.held = PlayerInfo.HAND_LIGHT
	guise.flags = PlayerInfo.LIGHT
	guise.pos = _pos
	guise.yaw = _yaw
	_double = Avatar.new()
	_double.info = guise
	_double.name = "Double"
	get_parent().add_child(_double)
	_breath.volume_db = -80.0


## 0 — целое, 1 — рассыпалось в пыль. Нужно только призракам.
func set_dissolve(k: float) -> void:
	for m in rig.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).set_instance_shader_parameter("dissolve", clampf(k, 0.0, 1.0))
	if _eyes:
		_eyes.visible = k < 0.35


func apply(pos: Vector3, yaw: float, p_pose: int, p_speed: float) -> void:
	_pos = pos
	_yaw = yaw
	pose = p_pose
	speed = p_speed


func snap() -> void:
	global_position = _pos
	_smooth_yaw = _yaw


func head() -> Vector3:
	return global_transform * (rig.joint(&"head") + Vector3(0, 0.08, -0.08))


func chest() -> Vector3:
	return global_transform * rig.joint(&"chest")


## Какая часть тела видна из камеры: 0..1. fov — вертикальный угол в градусах.
func seen_from(cam: Transform3D, fov: float, aspect: float) -> float:
	var inv := cam.affine_inverse()
	var ty := tan(deg_to_rad(fov * 0.5))
	var tx := ty * aspect
	var space := get_world_3d().direct_space_state
	var points: Array[Vector3] = [head(), chest(), global_transform * rig.joint(&"hips"),
		global_transform * rig.joint(&"hand_l"), global_transform * rig.joint(&"hand_r"), global_transform * rig.joint(&"shin_l")]
	var weights := [0.30, 0.28, 0.18, 0.08, 0.08, 0.08]
	var sum := 0.0
	for i in points.size():
		var v := inv * points[i]
		if v.z > -0.2 or absf(v.x) > -v.z * tx or absf(v.y) > -v.z * ty:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.origin, points[i], 1))
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(points[i]) < 0.25:
			sum += weights[i]
	return sum if sum >= 0.15 else 0.0


## Разовые события: крик, удар, боль, хватка капкана.
func event(what: StringName) -> void:
	var at := global_position + Vector3.UP * 1.5
	var who := "stalker" if kind == Rules.Mob.MINE else "lurker"
	match what:
		&"spot":
			Sfx.play_at(who + "_scream", at, 7.0, 90.0)
			rig.open_jaw(1.0)
		&"burst":
			Sfx.play_at(who + "_scream", at, 9.0, 90.0)
			rig.open_jaw(1.0)
		&"turn":
			# Обличье спадает.
			Sfx.play_at("turn", at, 7.0, 90.0)
			Sfx.play_at(who + "_scream", at, 7.0, 90.0)
			rig.open_jaw(1.0)
			rig.swipe()
			for i in 5:
				Fx.dust(get_parent(), global_position + Vector3(randf_range(-0.3, 0.3), 0.4 + i * 0.32, randf_range(-0.3, 0.3)), Vector3(randf_range(-1, 1), 0.4, randf_range(-1, 1)).normalized())
		&"scratch":
			Sfx.play_at("scratch", at + Vector3(randf_range(-0.8, 0.4), randf_range(-0.6, 0.4), 0.9), 1.0, 26.0, 0.12)
			rig.swipe()
		&"attack":
			rig.swipe()
			Sfx.play_at(who + "_attack", at, 3.0, 45.0)
			rig.open_jaw(0.8)
		&"scared":
			Sfx.play_at(who + "_scared", at, 7.0, 90.0)
			rig.open_jaw(1.0)
		&"stun":
			Sfx.play_at(who + "_pain", at, 5.0, 70.0)
			rig.open_jaw(0.9)
		&"call":
			Sfx.play_at(who + "_call", at, 3.0, 75.0)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-12.0 * delta)
	if global_position.distance_to(_pos) > 6.0:
		snap()
	else:
		global_position = global_position.lerp(_pos, k)
	_smooth_yaw = lerp_angle(_smooth_yaw, _yaw, 1.0 - exp(-9.0 * delta))
	rotation.y = _smooth_yaw
	if guise:
		# Ходит, оглядывается и дышит неслышно, как обычный человек.
		guise.pos = _pos
		guise.yaw = _yaw
		guise.pitch = sin(Time.get_ticks_msec() * 0.0011) * 0.08 - 0.05
		guise.flags = PlayerInfo.LIGHT | (PlayerInfo.RUN if speed > 3.6 else 0)
		return
	rig.animate(delta, speed, pose)
	_steps(delta)
	var hot := pose == CreatureRig.Pose.HUNT or pose == CreatureRig.Pose.ATTACK
	_breath.volume_db = lerpf(_breath.volume_db, 2.0 if hot else (-22.0 if pose == CreatureRig.Pose.HIDE else -7.0), delta * 3.0)
	_breath.pitch_scale = lerpf(_breath.pitch_scale, 1.35 if hot else 0.95, delta * 2.0)
	if kind == Rules.Mob.YARD:
		_shake_bushes(delta)
		if _eyes:
			_blink -= delta
			if _blink < 0.0:
				_blink = randf_range(1.5, 7.0)
			_eyes.visible = _blink > 0.14
	var under := Layout.underground(global_position)
	if under != _under:
		_under = under
		World.set_light_layer(self, under)


func _steps(delta: float) -> void:
	if speed < 0.2:
		return
	_stride += speed * delta
	var hot := speed > 3.5
	if _stride > (0.85 if hot else 0.75):
		_stride = 0.0
		var db := 1.0 if hot else -9.0
		Sfx.play_at("claw_step" if kind == Rules.Mob.MINE else "bush_step", global_position, db, 42.0 if hot else 20.0, 0.12)


## Куст, в котором сидит или через который бежит существо, шевелится.
func _shake_bushes(delta: float) -> void:
	var want := 0.0
	if pose == CreatureRig.Pose.HIDE:
		want = 0.55 if fmod(Time.get_ticks_msec() / 1000.0, 5.3) < 0.55 else 0.05
	elif speed > 0.4:
		want = 1.0
	if want > 0.5 and _rustle < 0.3:
		Sfx.play_at("rustle", global_position + Vector3.UP, -2.0, 30.0, 0.15)
	_rustle = lerpf(_rustle, want, 1.0 - exp(-7.0 * delta))
	RenderingServer.global_shader_parameter_set("rustle", Vector4(global_position.x, global_position.y + 0.8, global_position.z, _rustle))
