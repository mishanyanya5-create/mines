class_name Avatar
extends Node3D
## Другой игрок, каким его видим мы: модель, шаги, фонарик, имя над головой.

var info: PlayerInfo
var rig: MinerRig
var label: Label3D

var _pos := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _vel := Vector3.ZERO
var _stride := 0.0
var _under := false
var _dead := false
var _body: StaticBody3D


func _ready() -> void:
	rig = (load("res://scenes/characters/miner.tscn") as PackedScene).instantiate()
	add_child(rig)
	rig.set_tint(info.id - 1)
	label = Label3D.new()
	label.text = info.name
	label.font = load("res://assets/fonts/mono.tres")
	label.font_size = 40
	label.pixel_size = 0.0022
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.08
	label.no_depth_test = false
	add_child(label)
	_body = StaticBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	add_child(_body)
	_pos = info.pos
	global_position = _pos


func head_position() -> Vector3:
	return global_position + Vector3.UP * (1.05 if info.has(PlayerInfo.CROUCH) else 1.62)


func snap() -> void:
	_pos = info.pos
	global_position = _pos
	_vel = Vector3.ZERO


## Руки тех, кто пилит ель или возится с антенной, лежат прямо на ручке пилы и на штанге.
func _reach_work() -> void:
	rig.work.clear()
	rig.torch.visible = false
	var game := Game.current
	if game == null or not info.has(PlayerInfo.BUSY):
		return
	var g := {}
	var s := game.sawing.side(info.id)
	var r := game.antenna.role(info.id)
	if s != 0:
		g = game.sawing.grip(s)
	elif r != &"":
		g = game.antenna.grip(r)
	if g.is_empty():
		return
	var inside := global_transform.affine_inverse()
	rig.work = [inside * (g["left"] as Vector3), inside * (g["right"] as Vector3)]
	if g.has("torch"):
		rig.torch.visible = true
		rig.torch_at = inside * (g["torch"] as Transform3D)


func set_dead(on: bool) -> void:
	_dead = on
	label.visible = not on


func _process(delta: float) -> void:
	if _dead:
		rig.fall(delta)
		return
	var k := 1.0 - exp(-13.0 * delta)
	var before := global_position
	if before.distance_to(info.pos) > 5.0:
		snap()
		before = global_position
	else:
		global_position = before.lerp(info.pos, k)
	_yaw = lerp_angle(_yaw, info.yaw, k)
	_pitch = lerpf(_pitch, info.pitch, k)
	rotation.y = _yaw
	var v := (global_position - before) / maxf(delta, 0.0001)
	_vel = _vel.lerp(v, 1.0 - exp(-10.0 * delta))
	var local := Basis(Vector3.UP, -_yaw) * _vel
	var flat := Vector2(local.x, -local.z)
	if flat.length() < 0.12:
		flat = Vector2.ZERO
	_reach_work()
	rig.animate(delta, flat, _pitch, info.flags, info.held)
	info.speed = flat.length()
	if not info.has(PlayerInfo.AIR):
		_stride += flat.length() * delta
		if _stride > (2.1 if info.has(PlayerInfo.RUN) else 1.55):
			_stride = 0.0
			Footsteps.play(global_position, 0.0 if info.has(PlayerInfo.RUN) else (-14.0 if info.has(PlayerInfo.CROUCH) else -6.0))
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(global_position)
		label.modulate.a = clampf(1.0 - (d - 6.0) / 6.0, 0.0, 1.0) * 0.85
		label.outline_modulate.a = label.modulate.a
		rig.light_shadow(d < 14.0 and Settings.quality >= Settings.Quality.MEDIUM)
	var under := Layout.underground(global_position)
	if under != _under:
		_under = under
		World.set_light_layer(self, under)
