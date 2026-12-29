class_name CreatureRig
extends Rig
## Общая походка обоих существ. Чем отличаются позы, задают наследники.

enum Pose { CALM, HUNT, ATTACK, STUN, FLEE, HIDE, SCARED }

## Таблица поз: drop, fwd — сдвиг таза; spine, chest, neck, head — наклоны; ground — опираются ли
## руки о землю; reach, spread, height — где кисти; cycle — метров за один шаг; lift — подъём лап.
var poses: Array[Dictionary] = []
var limb_scale := 1.0

var _p: Dictionary = {}
var _phase := 0.0
var _t := 0.0
var _jaw := 0.0
var _jaw_want := 0.0
var _look := 0.0
var _look_want := 0.0
var _twitch := 0.0
var _swipe := 2.0
var _swipe_side := 1.0
var _walk := 0.0


func _ready() -> void:
	super()
	_p = poses[0].duplicate()


## Удар лапой: запускает взмах поверх текущей позы.
func swipe() -> void:
	_swipe = 0.0
	_swipe_side = -_swipe_side


func open_jaw(amount: float) -> void:
	_jaw = maxf(_jaw, amount)


func animate(delta: float, speed: float, pose: int) -> void:
	_t += delta
	var target := poses[pose]
	var k := 1.0 - exp(-7.0 * delta)
	for key: String in _p:
		_p[key] = lerpf(_p[key], target[key], k)
	_walk = lerpf(_walk, clampf(speed / 1.0, 0.0, 1.0), k)
	var cycle: float = _p["cycle"]
	_phase = fposmod(_phase + speed * delta / cycle, 1.0)
	_swipe += delta
	_twitch -= delta
	if _twitch <= 0.0:
		_twitch = randf_range(0.25, 2.8)
		_look_want = randf_range(-0.6, 0.6) if pose == Pose.CALM or pose == Pose.HIDE else randf_range(-0.12, 0.12)
		_jaw_want = randf_range(0.0, 0.25)
	_look = lerpf(_look, _look_want, 1.0 - exp(-14.0 * delta))
	var hot := pose == Pose.HUNT or pose == Pose.ATTACK
	_jaw = lerpf(_jaw, 0.42 if hot else _jaw_want, 1.0 - exp(-6.0 * delta))
	var shiver := 0.0
	if pose == Pose.STUN or pose == Pose.SCARED:
		shiver = sin(_t * 47.0) * 0.05
	var g: float = _p["ground"]
	var stride := cycle * 0.6
	var gallop := sin(_phase * TAU)
	var bounce := (absf(gallop) * 0.05 * (1.0 - g) + gallop * 0.09 * g) * _walk
	begin(Vector3(shiver * 0.2, -float(_p["drop"]) + bounce, _p["fwd"]))
	var breath := sin(_t * (5.0 if hot else 1.9)) * 0.025
	var arch := gallop * 0.20 * g * _walk
	bend(&"hips", float(_p["spine"]) * 0.5 - arch * 0.7, 0.0, shiver)
	bend(&"spine", float(_p["spine"]) * 0.5 + arch + breath, sin(_phase * TAU) * 0.08 * (1.0 - g) * _walk)
	bend(&"chest", float(_p["chest"]) + arch * 0.6 + breath, 0.0, shiver)
	bend(&"neck", float(_p["neck"]) - arch, _look * 0.4, shiver)
	bend(&"head", float(_p["head"]) - arch * 0.5 + shiver, _look * 0.6, _look * 0.25)
	bend(&"jaw", -_jaw)
	solve()
	for side: Array in [[&"_l", -1.0, 0.0, 0.52], [&"_r", 1.0, 0.5, 0.40]]:
		var n: StringName = side[0]
		var x: float = side[1]
		# В галопе задние лапы идут почти вместе, на шаге — по очереди.
		var leg_phase := _phase + lerpf(side[2], 0.12 if x > 0.0 else 0.0, g)
		var f := footfall(leg_phase, stride, _p["lift"], lerpf(0.6, 0.42, g)) * _walk
		var foot := rest_joint("foot" + n) + Vector3(x * 0.05 * g, 0, float(_p["fwd"]) * 0.6 - 0.10 * g)
		var toe := -0.7 * clampf(f.y / maxf(float(_p["lift"]), 0.01), 0.0, 1.0)
		reach("thigh" + n, "shin" + n, "foot" + n, foot + f, Vector3(x * 0.35, 0.15, -1), Quaternion(Vector3.RIGHT, toe))
		var shoulder := joint("arm" + n)
		var arm_phase := _phase + float(side[3]) + 0.12
		var af := footfall(arm_phase, stride * 1.05, float(_p["lift"]) * 1.2, 0.42) * _walk
		var on_ground := Vector3(shoulder.x + x * float(_p["spread"]), 0.24 * limb_scale, shoulder.z + float(_p["reach"])) + af
		var hang := shoulder + Vector3(x * float(_p["spread"]), float(_p["height"]) - 1.45, float(_p["reach"]))
		hang += Vector3(0, 0, -footfall(_phase + float(side[2]) + 0.5, stride * 0.7, 0.0).z * 0.6) * _walk
		hang += Vector3(sin(_t * 1.3 + x), cos(_t * 1.1 + x * 2.0), 0) * 0.018
		var want := hang.lerp(on_ground, g)
		var tip := Quaternion(Vector3.FORWARD, x * 0.75) * Quaternion(Vector3.RIGHT, lerpf(0.0, 0.5, g))
		if _swipe < 0.75 and x == _swipe_side:
			# Замах назад-вверх и удар вперёд-вниз.
			var u := _swipe / 0.75
			var up := shoulder + Vector3(x * 0.45, 0.62, 0.20)
			var down := shoulder + Vector3(-x * 0.22, -0.28, -0.98) * limb_scale
			var blow := up.lerp(down, smoothstep(0.35, 0.62, u))
			want = want.lerp(blow, smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.72, 1.0, u)))
			tip = Quaternion(Vector3.RIGHT, lerpf(-0.8, 1.2, u)) * tip
		reach("arm" + n, "fore" + n, "hand" + n, want, Vector3(x * 0.8, 0.35, 0.7), tip)
	commit()
