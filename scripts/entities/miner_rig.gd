class_name MinerRig
extends Rig
## Поза шахтёра: ходьба, присед, вещи в руках, толкание тележки, смерть.

const TINTS: Array[Color] = [
	Color(0.62, 0.36, 0.12), Color(0.16, 0.30, 0.46), Color(0.42, 0.13, 0.11),
	Color(0.22, 0.34, 0.18), Color(0.46, 0.42, 0.34), Color(0.30, 0.20, 0.38),
]
const DOWN := Vector3(0, -1, 0)

var _phase := 0.0
var _t := 0.0
var _crouch := 0.0
var _push := 0.0
var _walk := 0.0
var _hold := 0.0
var _look_up := 0.0
var _dir := Vector2(0, 1)
var _dead := 0.0
var _items: Dictionary[int, Node3D] = {}
var _light: SpotLight3D
var _shown := -1
## Куда тянутся руки при ремонте: левая и правая ладонь в осях модели. Пусто — просто вперёд.
var work: Array[Vector3] = []
## Горелка сварщика в осях модели.
var torch_at := Transform3D()
var torch: Node3D
var _busy := 0.0


func _ready() -> void:
	super()
	for spec: Array in [[PlayerInfo.HAND_LIGHT, "flashlight"], [PlayerInfo.HAND_GUN, "shotgun"], [PlayerInfo.HAND_TRAP, "trap"], [PlayerInfo.HAND_TOOLS, "toolkit"]]:
		var n: Node3D = (load("res://scenes/props/%s.tscn" % spec[1]) as PackedScene).instantiate()
		n.visible = false
		add_child(n)
		_items[spec[0]] = n
	torch = (load("res://scenes/props/torch.tscn") as PackedScene).instantiate()
	torch.visible = false
	add_child(torch)
	_light = SpotLight3D.new()
	_light.light_color = Color(1.0, 0.95, 0.84)
	_light.light_energy = 13.0
	_light.spot_attenuation = 0.8
	_light.spot_range = 26.0
	_light.spot_angle = 33.0
	_light.light_projector = load("res://assets/textures/cookie.png")
	_light.light_volumetric_fog_energy = 0.6
	_light.visible = false
	add_child(_light)


func set_tint(i: int) -> void:
	skin_mesh.set_instance_shader_parameter("tint", TINTS[posmod(i, TINTS.size())])


## Тени от фонариков дорогие, поэтому их включают только ближайшим.
func light_shadow(on: bool) -> void:
	_light.shadow_enabled = on


## vel — скорость в осях модели: x — вправо, y — вперёд (м/с).
func animate(delta: float, vel: Vector2, pitch: float, flags: int, held: int) -> void:
	_t += delta
	var speed := vel.length()
	var crouch := flags & PlayerInfo.CROUCH != 0
	var push := flags & PlayerInfo.PUSH != 0
	var desk := flags & PlayerInfo.DESK != 0
	var busy := flags & PlayerInfo.BUSY != 0
	var k := 1.0 - exp(-9.0 * delta)
	_dead = move_toward(_dead, 0.0, delta * 9.0)
	_crouch = lerpf(_crouch, 1.0 if crouch else 0.0, k)
	_push = lerpf(_push, 1.0 if push else 0.0, k)
	_busy = lerpf(_busy, 1.0 if busy else 0.0, k)
	_walk = lerpf(_walk, clampf(speed / 1.6, 0.0, 1.0), k)
	_hold = lerpf(_hold, 1.0 if held != 0 or desk else 0.0, k)
	_look_up = lerpf(_look_up, pitch, 1.0 - exp(-14.0 * delta))
	if speed > 0.15:
		_dir = _dir.lerp(vel / speed, k)
	var stride := clampf(0.42 + speed * 0.17, 0.5, 1.15)
	_phase = fposmod(_phase + speed * delta / (stride / 0.6), 1.0)
	var run := clampf((speed - 3.4) / 1.6, 0.0, 1.0)

	var bob := absf(sin(_phase * TAU)) * 0.035 * _walk
	begin(Vector3(sin(_phase * TAU) * 0.012 * _walk, -0.40 * _crouch - 0.05 * _push - 0.03 * _walk + bob, 0.05 * _crouch))
	var breath := sin(_t * 1.7) * 0.012
	var lean := -0.06 * _walk - 0.16 * run - 0.42 * _crouch - 0.34 * _push - (0.18 if desk else 0.0) - 0.10 * _busy
	var twist := sin(_phase * TAU) * 0.10 * _walk
	bend(&"hips", lean * 0.25, -twist * 0.6)
	bend(&"spine", lean * 0.45 + breath, twist)
	bend(&"chest", lean * 0.45 + _look_up * 0.18 + breath, twist * 0.6)
	bend(&"neck", -lean * 0.65 + _look_up * 0.32)
	bend(&"head", -lean * 0.45 + _look_up * 0.45, -twist)
	solve()

	for side: Array in [[&"_l", -1.0, 0.0], [&"_r", 1.0, 0.5]]:
		var n: StringName = side[0]
		var x: float = side[1]
		# Нога.
		var foot := rest_joint("foot" + n)
		var f := footfall(_phase + float(side[2]), stride, lerpf(0.10, 0.24, run)) * _walk
		var off := Vector3(_dir.x, 0, -_dir.y) * -f.z + Vector3(0, f.y, 0)
		var toe := -clampf(f.z, 0.0, 1.0) * 0.5 if f.y > 0.01 else 0.0
		reach("thigh" + n, "shin" + n, "foot" + n, foot + off + Vector3(x * 0.03 * _crouch, 0, 0.10 * _crouch * x), Vector3(x * 0.12, 0, -1), Quaternion(Vector3.RIGHT, toe - 0.25 * _crouch * maxf(x, 0.0)))
		# Рука: свободный мах, тележка или предмет.
		var swing := sin((_phase + float(side[2])) * TAU) * (0.20 + 0.16 * run) * _walk
		var chest := joint(&"chest")
		var free := chest + Vector3(x * (0.30 + 0.02 * run), -0.46 + 0.20 * run + absf(swing) * 0.12, -0.04 - 0.16 * run + swing)
		var pole := Vector3(x * 0.55, -0.1, 1.0)
		var want := free.lerp(Vector3(x * 0.24, 1.02, -0.47), _push)
		if _hold > 0.01 and not push:
			want = want.lerp(_grip(held, x, desk), _hold)
		if _busy > 0.01:
			var at := work[0 if x < 0.0 else 1] if work.size() == 2 else chest + Vector3(x * 0.15, 0.06 + sin(_t * 3.1 + x) * 0.03, -0.43)
			want = want.lerp(at, _busy)
		var wrist := Quaternion(Vector3.FORWARD, x * 0.75)
		reach("arm" + n, "fore" + n, "hand" + n, want, pole, wrist)
	commit()
	_place_item(held if not push else 0, flags & PlayerInfo.LIGHT != 0)
	if torch.visible:
		torch.transform = torch_at
	skel.transform = Transform3D(Basis(Vector3.RIGHT, 1.45 * _dead), Vector3(0, 0.14 * _dead, 0))


func _grip(held: int, x: float, desk: bool) -> Vector3:
	var c := joint(&"chest")
	var up := sin(_look_up)
	match held:
		PlayerInfo.HAND_LIGHT:
			if x > 0.0:
				return c + Vector3(0.22, -0.10 + up * 0.32, -0.36 + absf(up) * 0.06)
			return c + Vector3(-0.29, -0.44, -0.05)
		PlayerInfo.HAND_GUN:
			return c + (Vector3(0.14, 0.02 + up * 0.10, -0.10) if x > 0.0 else Vector3(0.02, 0.02 + up * 0.34, -0.40))
		PlayerInfo.HAND_TRAP:
			return c + Vector3(x * 0.20, -0.22, -0.34)
		PlayerInfo.HAND_TOOLS:
			return c + (Vector3(0.31, -0.50, -0.04) if x > 0.0 else Vector3(-0.29, -0.44, -0.05))
	if desk:
		return c + Vector3(x * 0.15, -0.38, -0.36)
	return c + Vector3(x * 0.3, -0.45, 0)


func _place_item(held: int, lit: bool) -> void:
	if held != _shown:
		_shown = held
		for k: int in _items:
			_items[k].visible = k == held
	var aim := Basis(Vector3.RIGHT, _look_up)
	var hand := joint(&"hand_r")
	match held:
		PlayerInfo.HAND_TOOLS:
			_items[held].transform = Transform3D(Basis.IDENTITY, hand + Vector3(0.0, -0.345, -0.02))
		PlayerInfo.HAND_LIGHT:
			_items[held].transform = Transform3D(aim, hand + aim * Vector3(0.0, -0.01, -0.07))
		PlayerInfo.HAND_GUN:
			_items[held].transform = Transform3D(aim, hand + aim * Vector3(-0.02, 0.05, -0.04))
		PlayerInfo.HAND_TRAP:
			_items[held].transform = Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * 0.8), (joint(&"hand_r") + joint(&"hand_l")) * 0.5 + Vector3(0, 0.02, -0.12))
	_light.visible = lit
	if lit:
		# Фонарик на поясе светит вперёд, даже если в руках что-то другое.
		var from := hand + aim * Vector3(0, 0, -0.20) if held == PlayerInfo.HAND_LIGHT else joint(&"chest") + Vector3(0.12, 0.05, -0.24)
		_light.transform = Transform3D(aim, from)


## Плавно завалиться на спину. Возвращает true, когда поза закончена.
func fall(delta: float) -> bool:
	_t += delta
	_dead = move_toward(_dead, 1.0, delta * 2.6)
	var e := _dead * _dead * (3.0 - 2.0 * _dead)
	begin(Vector3.ZERO)
	bend(&"spine", 0.10 * e, 0.12 * e)
	bend(&"chest", -0.12 * e, 0.10 * e)
	bend(&"neck", 0.1 * e, 0.35 * e)
	bend(&"head", 0.15 * e, 0.35 * e)
	solve()
	for side: Array in [[&"_l", -1.0], [&"_r", 1.0]]:
		var n: StringName = side[0]
		var x: float = side[1]
		reach("thigh" + n, "shin" + n, "foot" + n, rest_joint("foot" + n) + Vector3(x * 0.16, 0.16 if x > 0.0 else 0.03, -0.20 if x > 0.0 else 0.0) * e, Vector3(x * 0.5, 0, -1))
		reach("arm" + n, "fore" + n, "hand" + n, joint(&"chest") + Vector3(x * lerpf(0.30, 0.52, e), lerpf(-0.45, 0.10 if x > 0.0 else -0.25, e), 0.08), Vector3(x, -0.4, 0.3), Quaternion(Vector3.FORWARD, x * 1.1))
	commit()
	_place_item(0, false)
	skel.transform = Transform3D(Basis(Vector3.RIGHT, 1.45 * e), Vector3(0, 0.15 * e, 0))
	return _dead >= 1.0
