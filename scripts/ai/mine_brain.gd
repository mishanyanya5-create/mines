class_name MineBrain
extends Brain
## Шахтное существо: бродит, идёт на шум, гонится до тех пор, пока его не сфотографируют.
## Вспышка прогоняет его далеко, и искать приходится заново.

const WALK_SPEED := 1.7
const PROWL_SPEED := 2.6
const HUNT_SPEED := 4.65
const FLEE_SPEED := 8.6
const DAMAGE := 55.0
const SENSE := 12.0
## Шаг в чужом обличье — как у обычного человека.
const GUISE_SPEED := 2.7

## Насколько долго группа не встречала существо: со временем оно само идёт навстречу.
var boredom := 0.0
var alert := 0.0
## Через сколько секунд снова сможет прийти в чужом обличье.
var guise_in := 0.0

var _pause := 0.0
var _wait := 0.0
var _lost := 0.0
var _hide := 0.0


func prey() -> Array[PlayerInfo]:
	var out: Array[PlayerInfo] = []
	for p in game.living():
		if Layout.underground(p.pos):
			out.append(p)
	return out


func start(at: Vector3) -> void:
	super(at)
	set_state(&"wander")
	_wait = randf_range(3.0, 8.0)
	guise_in = randf_range(Rules.guise_first.x, Rules.guise_first.y)


func tick(delta: float) -> void:
	guise_in -= delta
	match state:
		&"mimic": _mimic(delta)
		&"reveal": _reveal(delta)
		&"turn": _turn(delta)
		&"wander": _wander(delta)
		&"spot": _spot(delta)
		&"hunt": _hunt(delta)
		&"attack": _attack(delta)
		&"scared": _scared(delta)
		&"flee": _flee(delta)
		&"hide": _hide_away(delta)
		&"stun":
			if tick_stun(delta):
				set_state(&"hunt" if target() else &"wander")


# ---------------------------------------------------------------- поиск

func _wander(delta: float) -> void:
	pose = P.CALM
	if guise_in <= 0.0 and _take_guise():
		return
	var list := prey()
	boredom = boredom + delta if not list.is_empty() else 0.0
	var sharp := _notice(list, delta)
	if sharp:
		target_id = sharp.id
		set_state(&"spot")
		event(&"spot")
		_count_meeting()
		return
	if _wait > 0.0:
		_wait -= delta
		speed = move_toward(speed, 0.0, 5.0 * delta)
		if alert > 0.25 and not list.is_empty():
			# Прислушивается: поворачивается туда, где шумят.
			face(_loudest(list).pos, delta, 2.0)
		return
	if _path_i >= _path.size():
		if randf() < 0.35 and _goal != Vector3.INF:
			_wait = randf_range(1.5, 5.0)
			if randf() < 0.5:
				event(&"call")
		_goal = Vector3.INF
		_choose_goal(list)
	walk(PROWL_SPEED if boredom > 45.0 or alert > 0.3 else WALK_SPEED, delta)


## Копит внимание к шуму; возвращает того, кого наконец почуяло.
func _notice(list: Array[PlayerInfo], delta: float) -> PlayerInfo:
	var best: PlayerInfo = null
	var gain := 0.0
	for p in list:
		var d := pos.distance_to(p.pos)
		var g := 0.0
		if d < SENSE and sees(p):
			g = 0.9 + 2.5 * (1.0 - d / SENSE)
			if p.has(PlayerInfo.CROUCH) and not p.has(PlayerInfo.LIGHT):
				g *= 0.35
		elif d < 26.0 and p.has(PlayerInfo.LIGHT) and sees(p):
			g = 0.4
		var r := noise(p)
		if d < r:
			g = maxf(g, (0.9 if sees(p) else 0.45) * (1.3 - d / r))
		if g > gain:
			gain = g
			best = p
	alert = clampf(alert + (gain if gain > 0.0 else -0.25) * delta, 0.0, 1.0)
	if alert >= 1.0 and best:
		alert = 0.0
		return best
	if gain > 0.0 and best and alert > 0.35 and _goal.distance_to(best.pos) > 6.0:
		# Пошумели — идёт проверять.
		_wait = 0.0
		plan(best.pos)
	return null


func _loudest(list: Array[PlayerInfo]) -> PlayerInfo:
	var best := list[0]
	for p in list:
		if pos.distance_to(p.pos) < pos.distance_to(best.pos):
			best = p
	return best


func _choose_goal(list: Array[PlayerInfo]) -> void:
	var goal: Vector3
	if not list.is_empty() and randf() < clampf(boredom / 80.0, 0.0, 0.92):
		# Группа давно ходит спокойно — выходим к ней.
		var p: PlayerInfo = list.pick_random()
		goal = p.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * maxf(3.0, 22.0 - boredom * 0.15)
	else:
		var c: Dictionary = Layout.CHAMBERS.pick_random()
		goal = c["pos"] + Vector3(randf_range(-0.5, 0.5) * c["r"].x, 0, randf_range(-0.5, 0.5) * c["r"].z)
	plan(NavigationServer3D.map_get_closest_point(map(), goal))


func _count_meeting() -> void:
	boredom = 0.0
	var st: Dictionary = game.shared[&"stats"].duplicate(true)
	st["meets"] = int(st.get("meets", 0)) + 1
	game.share(&"stats", st)


# ---------------------------------------------------------------- чужое обличье

## Чьё лицо взять: того, кто сидит за компьютером, или любого в будке.
func _face_to_take() -> PlayerInfo:
	var op: PlayerInfo = game.players.get(int(game.shared[&"operator"]))
	if op and op.alive:
		return op
	for p in game.living():
		if Layout.in_booth(p.pos):
			return p
	return null


func _unseen() -> bool:
	for p in prey():
		if pos.distance_to(p.pos) < 45.0 and sees(p):
			return false
	return true


## Меняется только вдали от глаз и только когда под землёй есть кого обмануть.
func _take_guise() -> bool:
	var who := _face_to_take()
	var list := prey()
	if who == null or list.is_empty() or pos.distance_to(_loudest(list).pos) < 14.0 or not _unseen():
		guise_in = 4.0
		return false
	game.creatures.host_guise(who.id)
	set_state(&"mimic")
	clear_path()
	_pause = 0.0
	return true


func _drop_guise() -> void:
	game.creatures.host_guise(0)
	guise_in = randf_range(Rules.guise_again.x, Rules.guise_again.y)


## Идёт к людям спокойным шагом, как напарник, который решил спуститься.
func _mimic(delta: float) -> void:
	pose = P.CALM
	var list := prey()
	var who: PlayerInfo = game.players.get(int(game.shared[&"guise"]))
	if who == null:
		# Хозяин лица вышел из игры: притворяться больше некем.
		_unmask()
		set_state(&"wander")
		clear_path()
		return
	# Обман не удался: хозяин лица вышел из будки или под землёй никого не осталось.
	if (list.is_empty() or not who.alive or not Layout.in_booth(who.pos) or state_t > 160.0) and _unseen():
		_drop_guise()
		set_state(&"wander")
		clear_path()
		return
	if list.is_empty():
		speed = 0.0
		return
	var p := _loudest(list)
	var d := pos.distance_to(p.pos)
	if d < Rules.GUISE_JAM and not game.shared[&"jammed"]:
		game.share(&"jammed", true)
	var close := sees(p)
	if close and d <= Rules.GUISE_REACH:
		target_id = p.id
		speed = 0.0
		set_state(&"reveal")
		_count_meeting()
		return
	if close and d < 5.5:
		# Останавливается поодаль, ждёт, что подойдут сами, потом делает ещё пару шагов.
		_pause -= delta
		if _pause < -1.3:
			_pause = randf_range(1.4, 3.2)
		if _pause > 0.0:
			speed = move_toward(speed, 0.0, 9.0 * delta)
			face(p.pos, delta, 4.0)
			return
		go(p.pos, 1.6, delta, 0.4)
		return
	go(p.pos, GUISE_SPEED if d < 34.0 else 4.0, delta, 0.6)


## Подошло вплотную: две секунды просто стоит и смотрит.
func _reveal(delta: float) -> void:
	pose = P.CALM
	speed = 0.0
	var p := target()
	if p:
		face(p.pos, delta, 5.0)
	if state_t >= Rules.GUISE_SECONDS:
		_drop_guise()
		event(&"turn")
		set_state(&"turn")


func _turn(delta: float) -> void:
	pose = P.ATTACK
	speed = 0.0
	var p := target()
	if p:
		face(p.pos, delta, 8.0)
	if state_t > 0.7:
		clear_path()
		set_state(&"hunt")


## Капкан или дробь срывают обличье сразу.
func _unmask() -> void:
	if mob.guise or game.shared[&"guise"] != 0:
		_drop_guise()
		event(&"turn")


# ---------------------------------------------------------------- погоня

func _spot(delta: float) -> void:
	pose = P.ATTACK
	speed = move_toward(speed, 0.0, 10.0 * delta)
	var p := target()
	if p:
		face(p.pos, delta, 6.0)
	if state_t > 1.15:
		set_state(&"hunt")
		clear_path()


func _hunt(delta: float) -> void:
	pose = P.HUNT
	var p := target()
	if p == null or not Layout.underground(p.pos):
		if not _next_target():
			set_state(&"wander")
			clear_path()
			_wait = 2.0
			return
		p = target()
	var d := pos.distance_to(p.pos)
	if d < 2.0 and sees(p):
		set_state(&"attack")
		event(&"attack")
		return
	# Ближняя жертва важнее дальней.
	if state_t > 3.0:
		state_t = 0.0
		for q in prey():
			if pos.distance_to(q.pos) < d * 0.5:
				target_id = q.id
	go(p.pos, HUNT_SPEED, delta, 0.25)
	if _path.size() > 0 and _path_i >= _path.size() and d > 2.4:
		# Не дотянуться: человек залез туда, куда не пройти.
		_lost += delta
		if _lost > 6.0:
			_lost = 0.0
			set_state(&"wander")
	else:
		_lost = 0.0


func _next_target() -> bool:
	var best: PlayerInfo = null
	for p in prey():
		if best == null or pos.distance_to(p.pos) < pos.distance_to(best.pos):
			best = p
	if best and pos.distance_to(best.pos) < 60.0:
		target_id = best.id
		return true
	return false


func _attack(delta: float) -> void:
	if attack(delta, DAMAGE, "Его настигло существо из шахты."):
		if target():
			set_state(&"hunt")
		else:
			clear_path()
			set_state(&"hunt" if _next_target() else &"wander")
			_wait = 3.0


# ---------------------------------------------------------------- вспышка, капкан, выстрел

func on_flash() -> void:
	if state in [&"flee", &"scared", &"mimic", &"reveal"]:
		return
	set_state(&"scared")
	speed = 0.0
	event(&"scared")


func _scared(delta: float) -> void:
	pose = P.SCARED
	speed = 0.0
	if state_t > 0.75:
		set_state(&"flee")
		target_id = 0
		_plan_escape()


## Убегает туда, где дальше всего от людей, и по возможности не мимо них.
func _plan_escape() -> void:
	var best := PackedVector3Array()
	var score := -INF
	for c: Dictionary in Layout.CHAMBERS:
		var at := NavigationServer3D.map_get_closest_point(map(), c["pos"])
		var way := NavigationServer3D.map_get_path(map(), pos, at, true, layers)
		if way.size() < 2:
			continue
		var near := 110.0
		var through := false
		for p in prey():
			near = minf(near, at.distance_to(p.pos))
			var close := minf(4.0, pos.distance_to(p.pos) - 0.5)
			for i in range(1, way.size()):
				if Geometry3D.get_closest_point_to_segment(p.pos, way[i - 1], way[i]).distance_to(p.pos) < close:
					through = true
					break
		var v := near + randf() * 30.0
		if at.distance_to(pos) < 45.0:
			v -= 100.0
		if through:
			v -= 200.0
		if v > score:
			score = v
			best = way
	if best.is_empty():
		clear_path()
		return
	_goal = best[-1]
	_path = best
	_path_i = 1


func _flee(delta: float) -> void:
	pose = P.FLEE
	if walk(FLEE_SPEED, delta) or state_t > 25.0:
		set_state(&"hide")
		_hide = randf_range(12.0, 25.0)


func _hide_away(delta: float) -> void:
	pose = P.HIDE
	speed = 0.0
	if state_t > _hide:
		set_state(&"wander")
		boredom = 25.0
		_wait = 0.0


func on_trapped() -> void:
	_unmask()
	stun(Rules.STUN_SECONDS, &"hunt")


func on_shot() -> void:
	if not is_stunned():
		_unmask()
		stun(Rules.STUN_SECONDS, &"hunt")
