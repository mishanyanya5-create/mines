class_name PlayerHands
extends Node3D
## Предмет в руках от первого лица.

const POSE := {
	PlayerInfo.HAND_LIGHT: [Vector3(0.21, -0.18, -0.43), Vector3(4, 5, 0)],
	PlayerInfo.HAND_GUN: [Vector3(0.15, -0.17, -0.30), Vector3(1.5, 2.0, 0)],
	PlayerInfo.HAND_TRAP: [Vector3(0.0, -0.27, -0.55), Vector3(34, 0, 0)],
	PlayerInfo.HAND_TOOLS: [Vector3(0.27, -0.60, -0.55), Vector3(4, 8, -4)],
}

const WRIST := Vector3(0.054, -0.048, 0.062)

var player: LocalPlayer
var sway := Vector2.ZERO
var bob := Vector2.ZERO

var _items: Dictionary[int, Node3D] = {}
var _shown := 0
var _raise := 0.0
var _recoil := 0.0
var _reload := 0.0
var _muzzle: OmniLight3D
## Отсвет на руки: без него предмет в темноте выглядит чёрным пятном.
var _fill: OmniLight3D
var _ghost: Node3D
var _layer := 0
## Где правая и левая рука держат предмет: по одному Transform3D в осях предмета, null — рука свободна.
var _grips := {
	PlayerInfo.HAND_LIGHT: [Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.030)), null],
	PlayerInfo.HAND_GUN: [
		Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0.0, -0.020, 0.135)),
		Transform3D(Basis(Vector3.BACK, 0.90), Vector3(0, -0.006, -0.20))],
	PlayerInfo.HAND_TRAP: [
		Transform3D(bar_grip(1.0, -0.5), Vector3(0.36, 0.032, 0)),
		Transform3D(bar_grip(-1.0, -0.5), Vector3(-0.36, 0.032, 0))],
	PlayerInfo.HAND_TOOLS: [Transform3D(Basis(Vector3.BACK, -1.35), Vector3(0, 0.270, 0.0)), null],
}
## Горелка в руке у того, кто приваривает антенну.
var _torch: Node3D
var _fists: Array[MeshInstance3D] = []
var _arms: Array[MeshInstance3D] = []


func _ready() -> void:
	for spec: Array in [[PlayerInfo.HAND_LIGHT, "flashlight"], [PlayerInfo.HAND_GUN, "shotgun"], [PlayerInfo.HAND_TRAP, "trap"], [PlayerInfo.HAND_TOOLS, "toolkit"], [-1, "torch"]]:
		var n: Node3D = (load("res://scenes/props/%s.tscn" % spec[1]) as PackedScene).instantiate()
		n.visible = false
		add_child(n)
		if spec[0] < 0:
			_torch = n
		else:
			_items[spec[0]] = n
		for m in n.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		for spec: Array in [["glove", _fists], ["forearm", _arms]]:
			var m := MeshInstance3D.new()
			m.mesh = load("res://assets/meshes/%s.res" % spec[0])
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = false
			add_child(m)
			(spec[1] as Array).append(m)
	_items[PlayerInfo.HAND_TRAP].scale = Vector3.ONE * 0.62
	_muzzle = OmniLight3D.new()
	_muzzle.light_color = Color(1.0, 0.75, 0.4)
	_muzzle.omni_range = 16.0
	_muzzle.light_energy = 0.0
	_muzzle.position = Vector3(0.12, -0.10, -1.1)
	add_child(_muzzle)
	_fill = OmniLight3D.new()
	_fill.light_color = Color(1.0, 0.95, 0.86)
	_fill.omni_range = 2.2
	_fill.light_cull_mask = World.LAYER_HANDS | World.LAYER_HANDS_MINE
	_fill.light_volumetric_fog_energy = 0.0
	_fill.position = Vector3(-0.25, 0.30, 0.10)
	add_child(_fill)
	_ghost = (load("res://scenes/props/trap.tscn") as PackedScene).instantiate()
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.95, 0.70, 0.25, 0.30)
	for m in _ghost.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).material_override = mat
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func recoil() -> void:
	_recoil = 1.0
	_muzzle.light_energy = 12.0


func reload() -> void:
	_reload = Rules.RELOAD_SECONDS


## Ровное место под капкан перед игроком.
func trap_spot() -> Dictionary:
	var from := player.camera.global_position
	var dir := player.look_dir()
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 3.0, 1))
	if hit.is_empty():
		var p := from + dir * 2.2
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 2.6, 1))
	if hit.is_empty() or hit["normal"].y < 0.75:
		return {}
	return {"pos": hit["position"], "normal": hit["normal"]}


func _process(delta: float) -> void:
	if player == null or player.game == null:
		return
	var want := player.held if player.pushing == 0 else 0
	if want != _shown:
		_raise = move_toward(_raise, 0.0, delta * 6.0)
		if _raise <= 0.0:
			_shown = want
	else:
		_raise = move_toward(_raise, 1.0, delta * 4.0)
	_recoil = move_toward(_recoil, 0.0, delta * 3.5)
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 140.0)
	_reload = maxf(0.0, _reload - delta)
	_fill.light_energy = lerpf(_fill.light_energy, 1.1 if player.light_on else 0.08, 1.0 - exp(-8.0 * delta))
	for k: int in _items:
		var n := _items[k]
		n.visible = k == _shown
		if not n.visible:
			continue
		var pose: Array = POSE[k]
		var p: Vector3 = pose[0]
		var r: Vector3 = pose[1]
		var ease_in := 1.0 - pow(1.0 - _raise, 3.0)
		p.y -= (1.0 - ease_in) * 0.35
		p += Vector3(clampf(sway.x, -0.2, 0.2) * 0.12 + bob.x * 0.008, clampf(-sway.y, -0.2, 0.2) * 0.12 - bob.y * 0.012, 0)
		r += Vector3(clampf(-sway.y, -0.3, 0.3) * 14.0, clampf(sway.x, -0.3, 0.3) * 18.0, 0)
		if k == PlayerInfo.HAND_GUN:
			var kick := _recoil * _recoil
			p.z += kick * 0.13
			r.x += kick * 15.0
			if _reload > 0.0:
				# Переламываем ружьё: ствол вниз и обратно.
				var t := sin(clampf(1.0 - _reload / Rules.RELOAD_SECONDS, 0.0, 1.0) * PI)
				r += Vector3(-32.0 * t, 14.0 * t, 10.0 * t)
				p.y -= 0.08 * t
		n.position = p
		n.rotation_degrees = r
	_place_hands()
	var spot := trap_spot() if _shown == PlayerInfo.HAND_TRAP and player.can_act() else {}
	_ghost.visible = not spot.is_empty()
	if _ghost.visible:
		_ghost.global_transform = Transform3D(Basis(Vector3.UP, player.yaw), spot["pos"] + Vector3.UP * 0.01)
	var layer := World.LAYER_HANDS_MINE if Layout.underground(player.global_position) else World.LAYER_HANDS
	if layer != _layer:
		_layer = layer
		for m in find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).layers = layer


## Хват за поперечную перекладину (вдоль X). side: 1 — правая рука, -1 — левая;
## from_top — с какой стороны ложится ладонь: 0 — сзади, больше — сверху, меньше — снизу (радианы).
static func bar_grip(side: float, from_top: float) -> Basis:
	var s := sin(from_top)
	var c := cos(from_top)
	return Basis(Vector3(0, s, c) * side, Vector3(0, -c, s), Vector3(side, 0, 0))


## Хват за антенну или пилу, если игрок сейчас ими занят.
func _work_grip() -> Dictionary:
	match player.task:
		&"saw":
			var s := player.game.sawing.side(player.info.id)
			return player.game.sawing.grip(s) if s != 0 else {}
		&"antenna":
			var r := player.game.antenna.role(player.info.id)
			return player.game.antenna.grip(r) if r != &"" else {}
	return {}


## Ставит кулаки на предмет или на ручку тележки, а предплечья тянет к локтям за краем экрана.
func _place_hands() -> void:
	var inside := global_transform.affine_inverse()
	var work := _work_grip()
	_torch.visible = work.has("torch")
	if _torch.visible:
		_torch.transform = inside * (work["torch"] as Transform3D)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var fist := _fists[i]
		var arm := _arms[i]
		var elbow := Vector3(0.40 * side, -0.55, 0.08)
		var at := Transform3D.IDENTITY
		var on := false
		if player.pushing != 0:
			var c := player.game.cart
			var face := c.global_basis.orthonormalized() * Basis(Vector3.UP, 0.0 if player.pushing > 0 else PI)
			var bar := c.global_transform * Vector3(0, 1.0, 1.04 * player.pushing)
			at = inside * Transform3D(face * bar_grip(side, 0.7), bar + face.x * 0.19 * side)
			elbow = inside * (bar + face * Vector3(0.32 * side, 0.04, 0.50))
			on = true
		elif not work.is_empty():
			var face: Basis = work["face"]
			var p: Vector3 = work["right" if i == 0 else "left"]
			if i == 0 and work.has("torch"):
				at = _torch.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.030))
			else:
				at = inside * Transform3D(face * bar_grip(side, work["top"]), p)
			elbow = inside * (p + face * Vector3(0.26 * side, -0.30, 0.42))
			on = true
		elif _shown != 0 and _grips[_shown][i] != null:
			var n := _items[_shown]
			var g: Transform3D = _grips[_shown][i]
			at = Transform3D(n.basis.orthonormalized() * g.basis, n.transform * g.origin)
			on = true
			if _shown == PlayerInfo.HAND_TOOLS:
				elbow = at.origin + Vector3(0.10, 0.10, 0.46)
		fist.visible = on
		arm.visible = on
		if not on:
			continue
		at.basis = at.basis * Basis.from_scale(Vector3(side, 1, 1))
		fist.transform = at
		var wrist := at * WRIST
		arm.transform = Transform3D(Basis.looking_at(wrist - elbow, Vector3.UP), wrist)
