class_name Brain
extends RefCounted
## Общее для обоих существ: ходьба по карте путей, слух, зрение, удар и оглушение.
## Живёт только у хоста.

const P := CreatureRig.Pose

var game: Game
var mob: Creature
var layers := 1

var pos := Vector3.ZERO
var yaw := 0.0
var pose: int = P.CALM
var speed := 0.0
var state := &"idle"
var state_t := 0.0
var target_id := 0

var _path := PackedVector3Array()
var _path_i := 0
var _repath := 0.0
var _goal := Vector3.INF
var _hit_done := false
var _after_stun := &"idle"
var _stuck := 0.0


func start(at: Vector3) -> void:
	pos = at
	mob.apply(pos, yaw, pose, 0.0)
	mob.snap()


func set_state(s: StringName) -> void:
	state = s
	state_t = 0.0
	_hit_done = false


func event(what: StringName) -> void:
	Net.everyone("cl_mob_event", [mob.kind, what])


func target() -> PlayerInfo:
	var p: PlayerInfo = game.players.get(target_id)
	return p if p and p.alive else null


# ---------------------------------------------------------------- движение

func map() -> RID:
	return mob.get_world_3d().navigation_map


func plan(to: Vector3) -> void:
	_goal = to
	_path = NavigationServer3D.map_get_path(map(), pos, to, true, layers)
	_path_i = 1


func clear_path() -> void:
	_path = PackedVector3Array()
	_path_i = 0


func path_length() -> float:
	var l := 0.0
	var from := pos
	for i in range(_path_i, _path.size()):
		l += from.distance_to(_path[i])
		from = _path[i]
	return l


## Держит путь к точке свежим и идёт по нему. true — пришли.
func go(to: Vector3, top: float, delta: float, refresh := 0.35) -> bool:
	_repath -= delta
	if _repath <= 0.0 and (_goal.distance_to(to) > 0.6 or _path.is_empty()):
		_repath = refresh
		plan(to)
	return walk(top, delta)


func walk(top: float, delta: float) -> bool:
	if _path_i >= _path.size():
		speed = move_toward(speed, 0.0, 14.0 * delta)
		return true
	speed = move_toward(speed, top, (9.0 if top > 3.0 else 4.0) * delta)
	var left := speed * delta
	var before := pos
	while left > 0.0 and _path_i < _path.size():
		var to := _path[_path_i] - pos
		to.y = 0.0
		var d := to.length()
		if d <= maxf(left, 0.05):
			pos.x = _path[_path_i].x
			pos.z = _path[_path_i].z
			left -= d
			_path_i += 1
			continue
		face(pos + to, delta, 7.0)
		pos += to / d * left
		left = 0.0
	pos.y = ground(pos)
	_stuck = _stuck + delta if before.distance_to(pos) < speed * delta * 0.2 else 0.0
	return _path_i >= _path.size()


func face(at: Vector3, delta: float, rate := 6.0) -> void:
	var d := at - pos
	if Vector2(d.x, d.z).length() > 0.05:
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-rate * delta))


func ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.3, p + Vector3.DOWN * 3.0, 1)
	var hit := mob.get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"].y if hit else p.y


# ---------------------------------------------------------------- чувства

func eye() -> Vector3:
	return pos + Vector3.UP * 1.5


func sees(p: PlayerInfo) -> bool:
	var space := mob.get_world_3d().direct_space_state
	for at: Vector3 in [p.head(), p.chest()]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye(), at, 1)).is_empty():
			return true
	return false


## На каком расстоянии игрока сейчас слышно.
func noise(p: PlayerInfo) -> float:
	var r := 1.5
	if p.speed > 0.4:
		r = 3.0 if p.has(PlayerInfo.CROUCH) else (17.0 if p.has(PlayerInfo.RUN) else 9.0)
		if p.has(PlayerInfo.PUSH):
			r = 14.0
	return maxf(r, 17.0 * game.voice.loudness(p.id))


# ---------------------------------------------------------------- бой

## Замах, удар в середине замаха, пауза. true — всё закончено.
func attack(delta: float, damage: float, who: String, windup := 0.42, total := 1.25, reach := 2.5) -> bool:
	var p := target()
	speed = move_toward(speed, 0.0, 12.0 * delta)
	pose = P.ATTACK
	if p:
		face(p.pos, delta, 9.0)
	if not _hit_done and state_t >= windup:
		_hit_done = true
		if p and pos.distance_to(p.pos) < reach and sees(p):
			game.hurt(p, damage, pos, who)
	return state_t >= total


func stun(seconds: float, then: StringName) -> void:
	set_state(&"stun")
	_after_stun = then
	_stun_left = seconds
	speed = 0.0
	clear_path()
	event(&"stun")


var _stun_left := 0.0


func is_stunned() -> bool:
	return state == &"stun"


func tick_stun(delta: float) -> bool:
	pose = P.STUN
	speed = 0.0
	_stun_left -= delta
	return _stun_left <= 0.0


## Капканы ловят на бегу и на шаге.
func check_traps() -> void:
	if is_stunned() or speed < 0.1:
		return
	var id := game.items.armed_trap_near(pos)
	if id >= 0:
		pos = game.items.traps[id][0]
		game.items.spring_trap(id)
		on_trapped()


func on_trapped() -> void:
	pass


func on_shot() -> void:
	pass


func on_flash() -> void:
	pass


func tick(_delta: float) -> void:
	pass


func update(delta: float) -> void:
	state_t += delta
	tick(delta)
	check_traps()
	mob.apply(pos, yaw, pose, speed)
