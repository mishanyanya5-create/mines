class_name Hallucinations
extends Node3D
## Личные галлюцинации: кто слишком долго сидит под землёй, видит существо там, где его нет.
##
## Всё происходит только на этом компьютере: у каждого свой счётчик времени, свои случайности и
## свой призрак. Другие его не видят, на снимки он не попадает и вреда не наносит.

enum { NONE, STARE, CHARGE, CROSS, BEHIND }

const P := CreatureRig.Pose
const FADE_SECONDS := 0.32

var game: Game
## Сколько секунд игрок провёл под землёй. Наверху отпускает вчетверо быстрее.
var exposure := 0.0
var show := NONE
var ghost: Creature

var _rng := RandomNumberGenerator.new()
## Что именно чаще мерещится этому игроку: у каждого по-своему.
var _taste: Array[float] = []
var _next := 0.0
var _warned := false
var _t := 0.0
var _seen := 0.0
var _patience := 0.0
var _fade := -1.0
var _pos := Vector3.ZERO
var _yaw := 0.0
var _speed := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _replan := 0.0


func _ready() -> void:
	_rng.seed = hash([Net.my_id, Time.get_unix_time_from_system(), randi()])
	for i in 4:
		_taste.append(_rng.randf_range(0.4, 1.6))
	ghost = Creature.new()
	ghost.kind = Rules.Mob.MINE
	ghost.name = "Ghost"
	add_child(ghost)


func mad() -> bool:
	return exposure >= Rules.madness_after


## Призрак пугает не хуже настоящего: сердце стучит и темнеет по краям.
func dread(at: Vector3) -> float:
	if show == NONE or show == BEHIND and _seen <= 0.0 or _fade >= 0.0:
		return 0.0
	return clampf(1.0 - (_pos.distance_to(at) - 3.0) / 15.0, 0.0, 1.0) * 0.85


func _process(delta: float) -> void:
	var me := game.me
	if not me.info.alive or not game.is_night():
		exposure = 0.0
		_warned = false
		_stop()
		return
	var under := Layout.underground(me.global_position)
	exposure = exposure + delta if under else maxf(0.0, exposure - delta * Rules.MADNESS_RECOVER)
	if show != NONE:
		_play(delta, under)
		return
	if not mad():
		_warned = _warned and exposure > Rules.madness_after * 0.6
		return
	if not under:
		return
	if not _warned:
		_warned = true
		_next = _rng.randf_range(4.0, 14.0)
		game.said.emit("Вы под землёй слишком долго. Не всё, что вы теперь видите, настоящее.")
	_next -= delta
	if _next > 0.0 or me.busy or me.task != &"" or _real_near():
		return
	_next = _rng.randf_range(Rules.ghost_every.x, Rules.ghost_every.y)
	if not begin(_pick()):
		_next = 2.0


## Рядом с настоящим существом призраки не нужны.
func _real_near() -> bool:
	for m in game.creatures.present():
		if m.global_position.distance_to(game.me.global_position) < 18.0:
			return true
	return false


## В полной темноте призрака не разглядеть, зато его слышно за спиной.
func _dark() -> bool:
	var me := game.me
	return not me.light_on and not (game.shared[&"cart_lamp"] and game.cart.global_position.distance_to(me.global_position) < 11.0)


func _pick() -> int:
	if _dark():
		return BEHIND
	var weights := [1.0 * _taste[0], 0.9 * _taste[1], 0.7 * _taste[2], 0.7 * _taste[3]]
	var sum := 0.0
	for w: float in weights:
		sum += w
	var x := _rng.randf() * sum
	for i in weights.size():
		x -= weights[i]
		if x <= 0.0:
			return STARE + i
	return STARE


# ---------------------------------------------------------------- появление

func begin(what: int) -> bool:
	var me := game.me
	var at := Vector3.INF
	match what:
		STARE: at = _spot(7.0, 13.0, 0.45)
		CHARGE: at = _spot(9.0, 16.0, 0.40)
		CROSS: at = _spot(7.0, 14.0, 0.55)
		BEHIND: at = _spot(2.2, 3.2, 0.35, PI)
	if at == Vector3.INF:
		return false
	_path = PackedVector3Array()
	_path_i = 0
	_replan = 0.0
	if what == CROSS:
		# Перебегает дорогу: куда — решает случай, лишь бы было куда бежать.
		var a := _rng.randf() * TAU
		_path = _way(at, at + Vector3(cos(a), 0, sin(a)) * 11.0)
		if _length(_path) < 4.0:
			return false
		_path_i = 1
	show = what
	_t = 0.0
	_seen = 0.0
	_fade = -1.0
	_speed = 0.0
	_patience = _rng.randf_range(1.3, 3.2)
	_pos = at
	var d := me.global_position - at
	_yaw = atan2(-d.x, -d.z)
	ghost.set_dissolve(0.0)
	ghost.apply(_pos, _yaw, P.CALM, 0.0)
	ghost.snap()
	ghost.set_active(true)
	if what == CHARGE:
		ghost.event(&"spot")
	return true


## Место на полу шахты в прямой видимости. turn — куда смотреть: 0 — вперёд, PI — за спину.
func _spot(near: float, far: float, spread: float, turn := 0.0) -> Vector3:
	var me := game.me
	var map := get_world_3d().navigation_map
	for i in 18:
		var a := me.yaw + turn + _rng.randf_range(-spread, spread)
		var guess := me.global_position + Vector3(-sin(a), 0, -cos(a)) * _rng.randf_range(near, far)
		var at := NavigationServer3D.map_get_closest_point(map, guess)
		if Vector2(at.x - guess.x, at.z - guess.z).length() > 1.8 or not Layout.underground(at):
			continue
		at.y = _floor(at)
		if at.distance_to(me.global_position) > near * 0.75 and _clear(me.camera.global_position, at + Vector3.UP * 1.5):
			return at
	return Vector3.INF


func _clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()


func _floor(p: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.3, p + Vector3.DOWN * 3.0, 1))
	return hit["position"].y if hit else p.y


func _way(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true, 1)


func _length(way: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, way.size()):
		l += way[i - 1].distance_to(way[i])
	return l


# ---------------------------------------------------------------- представление

func _play(delta: float, under: bool) -> void:
	var me := game.me
	_t += delta
	if _fade >= 0.0:
		_fade += delta / FADE_SECONDS
		ghost.set_dissolve(_fade)
		if _fade >= 1.0:
			_stop()
		return
	if not under or _t > 14.0:
		vanish(false)
		return
	var eye := me.camera.global_position
	var to := _pos + Vector3.UP * 1.4 - eye
	var d := _pos.distance_to(me.global_position)
	# Смотрит ли игрок прямо на призрака.
	var looking := me.look_dir().angle_to(to) < 0.42 and _clear(eye, _pos + Vector3.UP * 1.5)
	if looking:
		_seen += delta
	var pose: int = P.CALM
	match show:
		STARE:
			_speed = 0.0
			_face(me.global_position, delta, 5.0)
			if d < 4.5 or _seen > _patience:
				if d > 5.0 and _rng.randf() < 0.45:
					# Постоял, посмотрел — и бросился.
					show = CHARGE
					_t = 0.0
					ghost.event(&"spot")
				else:
					vanish(d < 4.5)
		CHARGE:
			pose = P.ATTACK
			_face(me.global_position, delta, 8.0)
			if _t > 0.8:
				pose = P.HUNT
				_chase(8.0, delta)
				if d < 1.7:
					vanish(true)
				elif _t > 6.0:
					vanish(false)
		CROSS:
			pose = P.HUNT
			if _follow(7.5, delta):
				vanish(false)
		BEHIND:
			# Дышит в спину, пока игрок не обернётся.
			if d > 3.0:
				_chase(minf(5.0, d), delta)
			else:
				_speed = 0.0
				_face(me.global_position, delta, 8.0)
			if looking:
				pose = P.ATTACK
			if _seen > 0.30:
				vanish(true)
			elif _t > 9.0:
				vanish(false)
	if show != NONE:
		ghost.apply(_pos, _yaw, pose, _speed)


func _chase(top: float, delta: float) -> void:
	_replan -= delta
	if _replan <= 0.0:
		_replan = 0.2
		_path = _way(_pos, game.me.global_position)
		_path_i = 1
	_follow(top, delta)


## Идёт по проложенному пути. true — путь кончился.
func _follow(top: float, delta: float) -> bool:
	_speed = move_toward(_speed, top, 16.0 * delta)
	var left := _speed * delta
	while left > 0.0 and _path_i < _path.size():
		var step := _path[_path_i] - _pos
		step.y = 0.0
		var l := step.length()
		if l <= left:
			_pos.x = _path[_path_i].x
			_pos.z = _path[_path_i].z
			left -= l
			_path_i += 1
			continue
		_face(_pos + step, delta, 10.0)
		_pos += step / l * left
		left = 0.0
	_pos.y = _floor(_pos)
	return _path_i >= _path.size()


func _face(at: Vector3, delta: float, rate: float) -> void:
	var d := at - _pos
	if Vector2(d.x, d.z).length() > 0.05:
		_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), 1.0 - exp(-rate * delta))


## Призрак рассыпается. shock — прямо перед лицом: с толчком и мигнувшим фонариком.
func vanish(shock: bool) -> void:
	if show == NONE or _fade >= 0.0:
		return
	_fade = 0.0
	game.me.flicker(0.55 if shock else 0.25)
	if shock:
		game.me.shake(1.25)
		game.hud.on_scare()
		Sfx.play("vanish", 0.0, 0.06)
	else:
		Sfx.play_at("vanish", _pos + Vector3.UP * 1.4, -3.0, 40.0)


func _stop() -> void:
	if show == NONE:
		return
	show = NONE
	_fade = -1.0
	ghost.set_active(false)


## По призраку можно выстрелить: он исчезнет, а патрон пропадёт.
func on_shot(origin: Vector3, dir: Vector3) -> void:
	if show == NONE:
		return
	var to := _pos + Vector3.UP * 1.3 - origin
	var along := to.dot(dir)
	if along > 0.0 and along < Rules.SHOTGUN_RANGE and (to - dir * along).length() < 0.8 + along * 0.03:
		vanish(false)
