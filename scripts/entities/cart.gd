class_name Cart
extends AnimatableBody3D
## Тележка с камерой, роутером, фонарём и рацией.
##
## На поверхности катится свободно, у начала пути встаёт на рельсы, а под землёй едет только
## по ним. Движение считает тот, кто её толкает; остальные получают готовое положение.

signal flashed

enum Mode { FREE, RAIL }

const BODY := Vector3(0.96, 0.5, 1.66)
const FREE_LIMIT_Z := -21.0
const PAN_LIMIT := 2.95
const TILT_MIN := -0.6
const TILT_MAX := 0.75
## Фонарь крутится вокруг стойки без ограничений, вверх и вниз — в этих пределах.
const LAMP_DOWN := -0.75
const LAMP_UP := 1.05

@onready var lamp_pan: Node3D = $LampPan
@onready var lamp_tilt: Node3D = $LampPan/LampTilt
@onready var lamp: SpotLight3D = $LampPan/LampTilt/Lamp
@onready var lens: MeshInstance3D = $LampPan/LampTilt/LampLens
@onready var pan: Node3D = $CamPan
@onready var tilt: Node3D = $CamPan/CamTilt
@onready var eye: Marker3D = $CamPan/CamTilt/Eye
@onready var flash: SpotLight3D = $CamPan/CamTilt/Flash
@onready var flash_glow: OmniLight3D = $CamPan/CamTilt/FlashGlow
@onready var speaker: Marker3D = $Speaker
@onready var wheels: Node3D = $Wheels

var rails: Rails
var mode := Mode.FREE
var edge := 0
var s := 0.0
var face := 1
var yaw := 0.0
var speed := 0.0
## Куда игра просит повернуть камеру (радианы). Плавный поворот делает сама тележка.
var cam_yaw := 0.0
var cam_pitch := 0.0
var zoom := 1.0
## Куда повёрнут фонарь: 0 — прямо вперёд.
var lamp_yaw := 0.0
var lamp_pitch := -0.03
## Едет под управлением игрока за этим компьютером.
var driven := false
## Почему тележка упёрлась — для подсказки игроку.
var blocked_by_rails := false
## Дальше этого места от начала пути не проехать: на рельсах лежит ель.
var gate := INF

var _target := Transform3D()
var _pitch := 0.0
var _roll_sound: AudioStreamPlayer3D
var _wheel_angle := 0.0
var _joint := 0.0
var _lamp_turned := 0.0
var _flash_t := 10.0
var _flash_power := 12.0
## Пока делается снимок, вспышка не гаснет, даже если игра подтормозила.
var flash_hold := false
var _under := false
var _bump_ms := 0


func _ready() -> void:
	add_to_group("cart")
	_target = global_transform
	_roll_sound = Sfx.loop_on("cart_roll_loop", self, -80.0, 32.0)
	_roll_sound.play()


func underground() -> bool:
	return Layout.underground(global_position)


func in_booth() -> bool:
	return Layout.in_booth(global_position)


func forward() -> Vector3:
	return -global_basis.z


## Место для рук: side = 1 — сзади, -1 — спереди.
func handle(side: int) -> Vector3:
	return global_transform * Vector3(0, 0, side * 1.52)


func set_lamp(on: bool) -> void:
	lamp.visible = on
	lens.material_override = null if on else preload("res://assets/materials/glow_off.tres")


func aim_lamp(p_yaw: float, p_pitch: float) -> void:
	lamp_yaw = wrapf(p_yaw, -PI, PI)
	lamp_pitch = clampf(p_pitch, LAMP_DOWN, LAMP_UP)


# ---------------------------------------------------------------- движение

## Поставить тележку на место без плавности.
func place(state: Array) -> void:
	apply_state(state)
	global_transform = _target


func pack() -> Array:
	return [mode, edge, s, face, _target.origin, yaw, speed]


func apply_state(a: Array) -> void:
	mode = a[0]
	edge = a[1]
	s = a[2]
	face = a[3]
	yaw = a[5]
	speed = a[6]
	if mode == Mode.RAIL:
		_target = rail_transform()
	else:
		_target = _free_transform(a[4], yaw)


func rail_transform() -> Transform3D:
	var t := rails.sample(edge, s)
	if face < 0:
		t.basis = t.basis * Basis(Vector3.UP, PI)
	# Колёса стоят на головке рельса.
	t.origin += t.basis.y * 0.145
	return t


## Толкнуть тележку. throttle: 1 — вперёд, -1 — назад; look_yaw — куда смотрит толкающий.
func push(throttle: float, look_yaw: float, fast: bool, delta: float) -> void:
	driven = true
	blocked_by_rails = false
	var top := Rules.CART_SPEED_RUN if fast else Rules.CART_SPEED
	if mode == Mode.RAIL:
		# В гору тяжелее, под гору легче.
		var grade := rails.direction(edge, s).y * face * signf(throttle)
		top *= clampf(1.0 - grade * 0.55, 0.65, 1.2)
	speed = move_toward(speed, throttle * top, (3.2 if absf(throttle) > 0.01 else 6.0) * delta)
	if mode == Mode.RAIL:
		_push_rail(delta)
	else:
		_push_free(look_yaw, delta)
	global_transform = _target


func release() -> void:
	driven = false
	speed = 0.0


func _push_rail(delta: float) -> void:
	if absf(speed) < 0.001:
		return
	var r := rails.advance(edge, s, face, speed * face * delta)
	if gate < INF and edge == 0 and s <= gate and (int(r["e"]) != 0 or float(r["s"]) > gate):
		r = {"e": 0, "s": gate, "face": face, "stop": true, "out": false}
	edge = r["e"]
	s = r["s"]
	face = r["face"]
	if r["out"]:
		# Съехали с рельсов на поверхность.
		mode = Mode.FREE
		var dir := rails.direction(0, 0.0) * face
		yaw = atan2(-dir.x, -dir.z)
		_target = _free_transform(rails.position(0, 0.0) - rails.direction(0, 0.0) * 0.25, yaw)
		return
	if r["stop"]:
		if absf(speed) > 0.8:
			_bump()
		speed = 0.0
	_target = rail_transform()


func _push_free(look_yaw: float, delta: float) -> void:
	var pos := _target.origin
	var diff := wrapf(look_yaw - yaw, -PI, PI)
	var turn := clampf(diff, -1.7 * delta, 1.7 * delta) * (0.45 + 0.55 * minf(absf(speed) / Rules.CART_SPEED, 1.0))
	if not _overlaps(pos, yaw + turn):
		yaw = wrapf(yaw + turn, -PI, PI)
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	var step := dir * speed * delta
	# У начала пути тележку чуть подтягивает к рельсам.
	var start := Layout.RAIL_START
	var near_start := absf(pos.x - start.x) < 1.5 and pos.z < start.z + 4.0
	var north := absf(wrapf(yaw, -PI, PI)) < 0.7
	var south := absf(wrapf(yaw - PI, -PI, PI)) < 0.7
	if near_start and step.z < -0.0001 and (north or south):
		step.x += (start.x - pos.x) * minf(3.0 * delta, 1.0)
		yaw = lerp_angle(yaw, 0.0 if north else PI, minf(3.5 * delta, 1.0))
		if pos.z < start.z + 0.35 and absf(pos.x - start.x) < 0.5:
			mode = Mode.RAIL
			edge = 0
			s = maxf(0.0, start.z - pos.z)
			face = 1 if north else -1
			_target = rail_transform()
			Sfx.play_at("cart_bump", global_position, -2.0, 30.0)
			return
	if step.length() > 0.0:
		var moved := _slide(pos, step)
		if moved.length() < step.length() * 0.25 and absf(speed) > 0.8:
			_bump()
		if moved.length() < step.length() * 0.9:
			speed = move_toward(speed, 0.0, 12.0 * delta)
		pos += moved
	if pos.z < FREE_LIMIT_Z:
		pos.z = FREE_LIMIT_Z
		blocked_by_rails = true
		speed = 0.0
	_target = _free_transform(pos, yaw)


func _bump() -> void:
	if Time.get_ticks_msec() - _bump_ms > 600:
		_bump_ms = Time.get_ticks_msec()
		Sfx.play_at("cart_bump", global_position, 0.0, 30.0)


## Ставит на землю с учётом наклона.
func _free_transform(pos: Vector3, y: float) -> Transform3D:
	var b := Basis(Vector3.UP, y)
	var front := _ground(pos + b * Vector3(0, 0, -0.55), pos.y)
	var back := _ground(pos + b * Vector3(0, 0, 0.55), pos.y)
	var tilt_x := atan2(front - back, 1.1)
	return Transform3D(b * Basis(Vector3.RIGHT, tilt_x), Vector3(pos.x, (front + back) * 0.5 + 0.005, pos.z))


func _ground(p: Vector3, y: float) -> float:
	if not is_inside_tree():
		return y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.9, p.z), Vector3(p.x, y - 2.0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"].y if hit else y


func _query(pos: Vector3, y: float) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = BODY
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, y), pos + Vector3.UP * 0.8)
	q.collision_mask = 1 | 32
	q.margin = 0.01
	return q


func _overlaps(pos: Vector3, y: float) -> bool:
	return not get_world_3d().direct_space_state.intersect_shape(_query(pos, y), 1).is_empty()


func _slide(pos: Vector3, step: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := _query(pos, yaw)
	q.motion = step
	var k := space.cast_motion(q)[0]
	var done := step * k
	if k < 1.0:
		# Скользим вдоль стены: пробуем остаток пути по каждой оси отдельно.
		for axis: Vector3 in [Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
			var rest := axis * (1.0 - k)
			if rest.length() < 0.0005:
				continue
			q.transform.origin = pos + Vector3.UP * 0.8 + done
			q.motion = rest
			done += rest * space.cast_motion(q)[0]
	return done


# ---------------------------------------------------------------- вид и звук

## dist — расстояние до того, кого снимают: вблизи вспышка слабее, чтобы не засветить снимок.
func fire_flash(dist: float) -> void:
	_flash_t = 0.0
	_flash_power = clampf(3.6 * pow(maxf(dist, 0.5), 0.7), 5.0, 42.0)
	Sfx.play_at("flash", eye.global_position, 4.0, 55.0, 0.02)
	flashed.emit()


## Сколько метров до ближайшей преграды перед камерой.
func distance_ahead() -> float:
	var from := eye.global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - eye.global_basis.z * 25.0, 1))
	return from.distance_to(hit["position"]) if hit else 14.0


## Насколько сейчас ярка вспышка, 0..1.
func flash_level() -> float:
	if _flash_t < 0.10:
		return 1.0
	return maxf(0.0, 1.0 - (_flash_t - 0.10) / 0.35)


func _process(delta: float) -> void:
	if not driven:
		var k := 1.0 - exp(-14.0 * delta)
		if global_position.distance_to(_target.origin) > 6.0:
			k = 1.0
		global_transform = Transform3D(
			Basis(global_basis.get_rotation_quaternion().slerp(_target.basis.get_rotation_quaternion(), k)),
			global_position.lerp(_target.origin, k))
	pan.rotation.y = lerp_angle(pan.rotation.y, cam_yaw, 1.0 - exp(-12.0 * delta))
	tilt.rotation.x = lerp_angle(tilt.rotation.x, cam_pitch, 1.0 - exp(-12.0 * delta))
	_turn_lamp(delta)
	if speed != 0.0:
		_wheel_angle = wrapf(_wheel_angle - speed * delta / 0.155, -PI, PI)
		for w: Node3D in wheels.get_children():
			w.rotation.x = _wheel_angle * (1.0 if w.position.x < 0.0 else -1.0)
		if mode == Mode.RAIL:
			_joint += absf(speed) * delta
			if _joint > 5.2:
				_joint = 0.0
				Sfx.play_at("rail_clack", global_position, -7.0, 30.0, 0.05)
	var v := absf(speed)
	_roll_sound.volume_db = lerpf(_roll_sound.volume_db, lerpf(-26.0, -5.0, clampf(v / 2.7, 0.0, 1.0)) if v > 0.05 else -80.0, minf(delta * 9.0, 1.0))
	_roll_sound.pitch_scale = clampf(0.72 + v * 0.14, 0.5, 1.4)
	_flash_t = minf(_flash_t + delta, 0.09) if flash_hold else _flash_t + delta
	var f := flash_level()
	flash.visible = f > 0.0
	flash_glow.visible = f > 0.0
	flash.light_energy = _flash_power * f
	flash_glow.light_energy = _flash_power * 0.12 * f
	var under := underground()
	if under != _under:
		_under = under
		World.set_light_layer(self, under)


func _turn_lamp(delta: float) -> void:
	var k := 1.0 - exp(-14.0 * delta)
	var before := lamp_pan.rotation.y
	lamp_pan.rotation.y = lerp_angle(before, lamp_yaw, k)
	lamp_tilt.rotation.x = lerpf(lamp_tilt.rotation.x, lamp_pitch, k)
	_lamp_turned += absf(angle_difference(before, lamp_pan.rotation.y))
	if _lamp_turned > 0.55:
		_lamp_turned = 0.0
		Sfx.play_at("squeak", lamp_pan.global_position, -13.0, 14.0, 0.12)
