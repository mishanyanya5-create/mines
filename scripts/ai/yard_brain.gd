class_name YardBrain
extends Brain
## Ночное существо: сидит в кустах, подкрадывается к тем, кто вышел наружу, бьёт и уходит.
##
## Время от времени оно приходит к будке: скребётся у порога, а потом врывается внутрь — если там
## темно. Пока горит свет, не подходит, а включили при нём — убегает.

const CREEP_SPEED := 2.3
const VISIT_SPEED := 3.2
const HUNT_SPEED := 5.5
const BURST_SPEED := 7.5
const BURST_SECONDS := 1.5
const FLEE_SPEED := 7.0
const DAMAGE := 50.0
const NOTICE := 13.0
## Дальше на север оно не заходит: там вход в шахту.
const NORTH_LIMIT := -30.0
## Где оно стоит, пока скребётся.
const DOORSTEP := Vector3(Layout.DOOR_X, 0.0, 7.5)

var bush := 0
## Сколько ещё секунд существо не нападает.
var calm := 0.0
## Через сколько секунд придёт к будке. Считает, только пока внутри кто-то есть.
var visit_in := 0.0

var _next_move := 0.0
var _chase := 0.0
var _door := 0.0
var _scratch := 0.0
var _was_inside := false


func start(at: Vector3) -> void:
	super(at)
	set_state(&"lurk")
	calm = 40.0
	visit_in = randf_range(Rules.first_visit.x, Rules.first_visit.y)
	_next_move = randf_range(8.0, 16.0)


func bush_pos(i: int) -> Vector3:
	var b := Layout.BUSHES[i]
	return Vector3(b.x, Terrain.height(b.x, b.y), b.y)


func lit() -> bool:
	return game.world.booth.is_lit()


## Можно ли тронуть игрока: он снаружи или в будке темно.
func reachable(p: PlayerInfo) -> bool:
	if Layout.underground(p.pos) or p.pos.z < NORTH_LIMIT or p.pos.y > 9.5:
		return false
	return not (Layout.near_booth(p.pos, 1.2) and lit())


## Кого можно поймать под открытым небом.
func prey() -> Array[PlayerInfo]:
	var out: Array[PlayerInfo] = []
	for p in game.living():
		if reachable(p) and not Layout.in_booth(p.pos):
			out.append(p)
	return out


## Кто сидит в будке.
func guests() -> Array[PlayerInfo]:
	var out: Array[PlayerInfo] = []
	for p in game.living():
		if Layout.in_booth(p.pos):
			out.append(p)
	return out


func _nearest(list: Array[PlayerInfo]) -> PlayerInfo:
	var best: PlayerInfo = null
	for p in list:
		if best == null or pos.distance_to(p.pos) < pos.distance_to(best.pos):
			best = p
	return best


func tick(delta: float) -> void:
	calm = maxf(0.0, calm - delta)
	if state in [&"lurk", &"creep"] and not guests().is_empty():
		# Без электричества свет не включить, и приходит оно чаще.
		visit_in -= delta * (1.0 if game.shared[&"power"] else 2.5)
	match state:
		&"lurk": _lurk(delta)
		&"creep": _creep(delta)
		&"visit": _visit(delta)
		&"door": _at_door(delta)
		&"burst": _burst(delta)
		&"spot": _spot(delta)
		&"hunt": _hunt(delta)
		&"attack": _attack(delta)
		&"scared":
			pose = P.SCARED
			speed = 0.0
			if state_t > 0.6:
				retreat()
		&"retreat": _retreat(delta)
		&"stun":
			if tick_stun(delta):
				calm = randf_range(18.0, 28.0)
				retreat()
	# Переступило порог тёмной будки: тот, кто сидит за компьютером, об этом узнает.
	var inside := Layout.in_booth(pos)
	if inside and not _was_inside and not lit():
		game.creatures.host_scare()
	_was_inside = inside


# ---------------------------------------------------------------- засада

func _lurk(delta: float) -> void:
	pose = P.HIDE
	speed = 0.0
	var near := _nearest(prey())
	if near:
		face(near.pos, delta, 2.0)
	if calm <= 0.0 and near and _wants(near):
		_notice(near)
		return
	if visit_in <= 0.0 and calm <= 0.0:
		if lit() or guests().is_empty():
			# Ждёт, пока погасят свет.
			visit_in = randf_range(8.0, 16.0)
		else:
			set_state(&"visit")
			plan(DOORSTEP)
			return
	_next_move -= delta
	if _next_move <= 0.0:
		_next_move = randf_range(9.0, 20.0)
		_move_closer(near)


func _wants(p: PlayerInfo) -> bool:
	var r := NOTICE * (1.25 if p.has(PlayerInfo.RUN) else (0.6 if p.has(PlayerInfo.CROUCH) else 1.0))
	return pos.distance_to(p.pos) < r


func _notice(p: PlayerInfo) -> void:
	target_id = p.id
	set_state(&"spot")
	event(&"spot")


## Перебирается в куст поближе к тому, кто снаружи, а если света нет — к дороге на трансформатор.
func _move_closer(near: PlayerInfo) -> void:
	var around := near.pos if near else Vector3(randf_range(-15, 25), 0, randf_range(-20, 25))
	if near == null and not game.shared[&"power"]:
		around = Vector3(20, 0, 14)
	var best := bush
	var score := 1e9
	for i in Layout.BUSHES.size():
		var at := bush_pos(i)
		var d := Vector2(at.x - around.x, at.z - around.z).length()
		# Не вплотную: ему нужно место для разбега.
		var v := absf(d - 9.0) + randf() * 7.0 + at.distance_to(pos) * 0.10
		if v < score:
			score = v
			best = i
	if best != bush:
		bush = best
		set_state(&"creep")
		plan(bush_pos(bush))


func _someone_close(r: float) -> bool:
	var p := _nearest(prey())
	if calm > 0.0 or p == null or pos.distance_to(p.pos) > r:
		return false
	_notice(p)
	return true


func _creep(delta: float) -> void:
	pose = P.CALM
	if _someone_close(7.0):
		return
	if walk(CREEP_SPEED, delta) or state_t > 25.0:
		set_state(&"lurk")


# ---------------------------------------------------------------- гость у будки

## Идёт к порогу. Загорелся свет — тихо поворачивает назад.
func _visit(delta: float) -> void:
	pose = P.CALM
	if _someone_close(6.0):
		return
	if lit() or guests().is_empty() or state_t > 45.0:
		visit_in = randf_range(30.0, 50.0)
		retreat()
		return
	if walk(VISIT_SPEED, delta):
		set_state(&"door")
		_door = randf_range(Rules.door_seconds.x, Rules.door_seconds.y)
		_scratch = 0.0


## Стоит у входа и скребётся: последняя возможность включить свет.
func _at_door(delta: float) -> void:
	pose = P.CALM
	speed = 0.0
	face(Vector3(-0.4, 0, 12.5), delta, 4.0)
	if lit():
		_shy_away()
		return
	if _someone_close(6.0):
		return
	if guests().is_empty():
		visit_in = randf_range(20.0, 40.0)
		retreat()
		return
	_scratch -= delta
	if _scratch <= 0.0:
		_scratch = randf_range(1.2, 1.9)
		event(&"scratch")
	if state_t > _door:
		var p: PlayerInfo = game.players.get(int(game.shared[&"operator"]))
		if p == null or not p.alive:
			p = _nearest(guests())
		target_id = p.id
		set_state(&"burst")
		event(&"burst")
		clear_path()
		speed = 4.5


## Врывается и замирает над жертвой, прежде чем ударить.
func _burst(delta: float) -> void:
	var p := target()
	if lit():
		_shy_away()
		return
	if p == null or not reachable(p):
		visit_in = randf_range(20.0, 40.0)
		retreat()
		return
	var d := pos.distance_to(p.pos)
	if d > 1.7:
		pose = P.HUNT
		go(p.pos, BURST_SPEED, delta, 0.15)
	else:
		pose = P.ATTACK
		speed = 0.0
		face(p.pos, delta, 14.0)
	if state_t > BURST_SECONDS and d < 1.95 and sees(p):
		set_state(&"attack")
		event(&"attack")
	elif state_t > 4.0:
		set_state(&"hunt")
		_chase = 6.0


func _shy_away() -> void:
	event(&"scared")
	set_state(&"scared")
	visit_in = randf_range(Rules.next_visit.x, Rules.next_visit.y)


# ---------------------------------------------------------------- нападение

func _spot(delta: float) -> void:
	pose = P.ATTACK
	speed = 0.0
	var p := target()
	if p:
		face(p.pos, delta, 8.0)
	if state_t > 0.8:
		set_state(&"hunt")
		clear_path()
		_chase = randf_range(9.0, 13.0)


func _hunt(delta: float) -> void:
	pose = P.HUNT
	var p := target()
	_chase -= delta
	# Свет в будке включили, пока оно было внутри.
	if lit() and Layout.near_booth(pos, 0.6):
		_shy_away()
		return
	if p == null or not reachable(p) or _chase <= 0.0:
		retreat()
		return
	if pos.distance_to(p.pos) < 1.95 and sees(p):
		set_state(&"attack")
		event(&"attack")
		return
	go(p.pos, HUNT_SPEED, delta, 0.25)


func _attack(delta: float) -> void:
	if not attack(delta, DAMAGE, "Его утащило то, что живёт в кустах.", 0.38, 1.0):
		return
	# Пока люди чинят то, что сломал шторм, оно отдыхает дольше: иначе работу не закончить.
	calm = randf_range(28.0, 48.0) if game.any_broken() else randf_range(9.0, 18.0)
	visit_in = maxf(visit_in, randf_range(45.0, 80.0))
	retreat()


func retreat() -> void:
	set_state(&"retreat")
	calm = maxf(calm, randf_range(7.0, 14.0))
	target_id = 0
	var best := bush
	var score := -1.0
	for i in Layout.BUSHES.size():
		var at := bush_pos(i)
		var d := at.distance_to(pos)
		if d < 10.0 or d > 34.0:
			continue
		var near := 60.0
		for p in game.living():
			near = minf(near, at.distance_to(p.pos))
		var v := near + randf() * 12.0
		if v > score:
			score = v
			best = i
	bush = best
	plan(bush_pos(bush))


func _retreat(delta: float) -> void:
	pose = P.FLEE
	if walk(FLEE_SPEED, delta) or state_t > 14.0:
		set_state(&"lurk")
		_next_move = randf_range(6.0, 14.0)


func on_trapped() -> void:
	stun(Rules.STUN_SECONDS, &"retreat")


func on_shot() -> void:
	if not is_stunned():
		stun(Rules.STUN_SECONDS, &"retreat")
