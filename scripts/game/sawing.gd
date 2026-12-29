class_name Sawing
extends RepairWork
## Ель поперёк входа: её пилят двуручной пилой, стоя по разные стороны ствола.
##
## Пилу тянут по очереди: свой ход — это плавное движение мышью на себя, пока указатель скорости
## в зелёной зоне. Медленно — пила едва берёт, рывком или не в свой ход — полотно закусывает, и
## высвобождать его надо вдвоём. Чем ровнее чередование, тем глубже идёт пила. В сучках зелёная
## зона уже и медленнее.

## Сколько радиан мыши занимает один ход и насколько он углубляет пропил.
const STROKE := 1.9
const BITE := 0.0195
## Скорость руки, рад/с: снизу хорошо, сверху хорошо, полотно закусывает.
const SOFT := Vector3(1.6, 4.4, 6.0)
const KNOT := Vector3(0.7, 1.9, 2.9)
## На какой глубине в стволе сучки.
const KNOTS: Array[Vector2] = [Vector2(0.30, 0.43), Vector2(0.67, 0.79)]
const BEAT_MAX := 10
## Дольше этого между ходами — ритм сбился.
const BEAT_SECONDS := 2.3
const SEND := 1.0 / 14.0

## Мой ход: сколько протянуто (0..1), скорость руки и какая доля хода прошла хорошо.
var pull := 0.0
var speed := 0.0
var hint := ""
var hint_t := 0.0

var _moved := 0.0
var _score := 0.0
var _hot := 0.0
var _fight := 0.0
var _since := 0.0
## Уже отошёл, но хост об этом ещё не знает.
var _leaving := false
var _waiting := false
var _waited := 0.0
var _send := 0.0
var _blade_from := -1.0

# У хоста.
var _last := -100.0
var _tugs: Dictionary[int, float] = {}


## {e, w — кто с восточной и западной стороны, cut — глубина, turn — чей ход (1 — восток),
## jam — закусило, beat — сколько ровных ходов подряд}.
func data() -> Dictionary:
	return game.shared[&"saw"]


func cut() -> float:
	return data()[&"cut"]


## С какой стороны стоит игрок: 1 — восток, -1 — запад, 0 — не пилит.
func side(id: int) -> int:
	if id == 0:
		return 0
	return 1 if data()[&"e"] == id else (-1 if data()[&"w"] == id else 0)


func workers() -> Array[int]:
	var out: Array[int] = []
	for k: StringName in [&"e", &"w"]:
		if data()[k] != 0:
			out.append(data()[k])
	return out


func working() -> bool:
	return game.broken("tree") and workers().size() >= crew()


## Пилит один: тянет и толкает сам.
func solo() -> bool:
	return workers().size() == 1


static func in_knot(depth: float) -> bool:
	return KNOTS.any(func(k: Vector2) -> bool: return depth >= k.x and depth < k.y)


## Хорошие скорости на нынешней глубине.
func zone() -> Vector3:
	return KNOT if in_knot(cut()) else SOFT


## Мой ли сейчас ход.
func my_turn() -> bool:
	var s := side(Net.my_id)
	return s != 0 and not _waiting and (solo() or int(data()[&"turn"]) == s)


func boost() -> float:
	return 1.0 + float(data()[&"beat"]) / BEAT_MAX


func spot(s: int) -> Vector3:
	return FallenTree.stand_at(s)


func describe(index: int) -> Dictionary:
	if not game.broken("tree") or not game.is_night():
		return {"text": ""}
	var s := 1 if index == 0 else -1
	var who: int = data()[&"e" if s > 0 else &"w"]
	if who != 0:
		return {"text": "Пилит " + game.name_of(who), "why": "Встаньте с другой стороны ствола."}
	var why := refusal(game.me.info)
	if why != "":
		return {"text": "Ель перегородила вход", "why": why}
	return {"text": "Взяться за пилу", "ok": true}


# ---------------------------------------------------------------- хост

static func fresh() -> Dictionary:
	return {&"e": 0, &"w": 0, &"cut": 0.0, &"turn": 1, &"jam": false, &"beat": 0}


func host_reset() -> void:
	game.share(&"saw", fresh())


func _change(what: Dictionary) -> void:
	var d := data().duplicate()
	d.merge(what, true)
	game.share(&"saw", d)


func sv_saw(from: int, index: int) -> void:
	var s := 1 if index == 0 else -1
	var k := &"e" if s > 0 else &"w"
	if not game.broken("tree") or data()[k] != 0 or side(from) != 0 or not _at_work(from, spot(s)):
		return
	# Ход достаётся тому, кто взялся первым.
	_change({k: from} if workers().size() > 0 else {k: from, &"turn": s})


func sv_saw_leave(from: int) -> void:
	var s := side(from)
	if s != 0:
		_change({&"e" if s > 0 else &"w": 0, &"beat": 0})


func host_patrol() -> void:
	for s: int in [1, -1]:
		var k := &"e" if s > 0 else &"w"
		var who: int = data()[k]
		if who != 0 and not (game.broken("tree") and _at_work(who, spot(s))):
			_change({k: 0, &"beat": 0})


## Игрок закончил ход. quality — какая его часть прошла с хорошей скоростью.
func sv_stroke(from: int, quality: float) -> void:
	var s := side(from)
	var now := Time.get_ticks_msec() / 1000.0
	if s == 0 or not working() or data()[&"jam"] or not solo() and int(data()[&"turn"]) != s or now - _last < 0.18:
		return
	quality = clampf(quality, 0.0, 1.0)
	var beat: int = data()[&"beat"]
	beat = mini(beat + 1, BEAT_MAX) if quality > 0.55 and now - _last < BEAT_SECONDS else 0
	_last = now
	var depth := cut() + BITE * (0.35 + 0.65 * quality) * (1.0 + float(beat) / BEAT_MAX)
	if depth >= 1.0:
		_change({&"cut": 1.0, &"beat": 0, &"e": 0, &"w": 0})
		game.storm.host_fix("tree", "Ствол перепилен: вход в шахту свободен.")
		return
	_change({&"cut": depth, &"turn": -int(data()[&"turn"]), &"beat": beat})


## why: 0 — рванул слишком быстро, 1 — потянул не в свой ход.
func sv_saw_jam(from: int, why: int) -> void:
	if side(from) == 0 or not working() or data()[&"jam"]:
		return
	_tugs.clear()
	_change({&"jam": true, &"beat": 0})
	Net.everyone("cl_saw_jam", [from, why])


## Рывок, чтобы высвободить полотно. Все, кто пилит, должны дёрнуть почти одновременно.
func sv_saw_tug(from: int) -> void:
	if side(from) == 0 or not data()[&"jam"]:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_tugs[from] = now
	Net.everyone("cl_saw_tug")
	if workers().size() >= crew() and workers().all(func(id: int) -> bool: return now - float(_tugs.get(id, -9.0)) < 0.75):
		_last = now
		_change({&"jam": false})


# ---------------------------------------------------------------- у игрока

func on_mouse(d: Vector2) -> void:
	_moved += d.y


func press() -> void:
	if data()[&"jam"]:
		Net.to_host("sv_saw_tug")


func cl_saw_jam(who: int, why: int) -> void:
	var tree := game.world.tree
	tree.tremble(1.0)
	Sfx.play_at("saw_jam", Layout.tree_point(Layout.TREE_CUT), 3.0, 60.0)
	if side(Net.my_id) == 0:
		return
	game.me.shake(0.5)
	var name := "Вы" if who == Net.my_id else game.name_of(who)
	hint = ("%s: слишком резко" if why == 0 else "%s: не в свой ход") % name
	hint_t = 3.0


func cl_saw_tug() -> void:
	game.world.tree.tremble(0.6)
	Sfx.play_at("saw_tug", Layout.tree_point(Layout.TREE_CUT), 0.0, 40.0)


func any_blade(from: int, at: float) -> void:
	if side(from) != 0 and from != Net.my_id:
		game.world.tree.blade = clampf(at, -1.0, 1.0)


func leave() -> void:
	_leaving = true
	game.me.end_task()
	Net.to_host("sv_saw_leave")


## Руки пильщика: face — оси хвата (X вдоль ручки), right и left — ладони, top — с какой стороны.
func grip(s: int) -> Dictionary:
	var h := game.world.tree.handle(s)
	return {"face": h.basis, "right": h * Vector3(0.10, 0, 0), "left": h * Vector3(-0.10, 0, 0), "top": 0.9}


func _process(delta: float) -> void:
	super(delta)
	hint_t = maxf(0.0, hint_t - delta)
	var raw := _moved / maxf(delta, 0.001)
	_moved = 0.0
	var s := side(Net.my_id)
	if s == 0 or game.me.task != &"saw":
		speed = 0.0
		return
	speed = lerpf(speed, raw, 1.0 - exp(-16.0 * delta))
	_since += delta
	if _waiting and _since > _waited + 1.0:
		# Хост не принял ход: начинаем его заново.
		_waiting = false
		pull = 0.0
		_score = 0.0
	_send -= delta
	var tree := game.world.tree
	# Корпус подаётся вслед за пилой.
	game.me.lean = Layout.tree_side() * (tree.blade * 0.13) + Vector3.DOWN * (0.05 * (1.0 + tree.blade * s) + cut() * 0.10)
	if not working() or data()[&"jam"]:
		return
	var turn: int = data()[&"turn"]
	if my_turn():
		_saw(delta, speed if turn == s else -speed, turn)
	elif turn != s:
		# Ход напарника: руку можно только отпускать.
		if speed > SOFT.x * 0.6 and _since > 0.4:
			_fight += speed * delta
		else:
			_fight = maxf(0.0, _fight - delta * 1.5)
		if _fight > 0.85:
			_fight = 0.0
			Net.to_host("sv_saw_jam", [1])


func _saw(delta: float, v: float, turn: int) -> void:
	var z := zone()
	if v > 0.15:
		var step := v * delta / STROKE
		pull += step
		var q := 1.0
		if v < z.x:
			q = 0.55 * v / z.x
		elif v > z.y:
			q = 0.45
		_score += step * q
	_hot = _hot + delta if v > z.z else maxf(0.0, _hot - delta * 2.0)
	if _hot > 0.09:
		_hot = 0.0
		Net.to_host("sv_saw_jam", [0])
		return
	var at := lerpf(_blade_from, float(turn), clampf(pull, 0.0, 1.0))
	game.world.tree.blade = at
	if _send <= 0.0 or pull >= 1.0:
		_send = SEND
		Net.to_all("any_blade", [snappedf(at, 0.01)])
	if pull >= 1.0:
		_waiting = true
		_waited = _since
		Net.to_host("sv_stroke", [snappedf(_score / pull, 0.01)])


## Глубина, очередь или пильщики изменились.
func refresh() -> void:
	var d := data()
	var tree := game.world.tree
	tree.set_cut(cut())
	tree.show_saw(not workers().is_empty())
	pull = 0.0
	_score = 0.0
	_hot = 0.0
	_fight = 0.0
	_since = 0.0
	_waiting = false
	_blade_from = tree.blade
	var s := side(Net.my_id) if game.broken("tree") else 0
	_leaving = _leaving and s != 0
	if s != 0 and not _leaving and game.me.task != &"saw":
		tree.blade = 0.0 if workers().size() == 1 else tree.blade
		_blade_from = tree.blade
		game.me.begin_task(&"saw", spot(s), FallenTree.face_yaw(s), -0.52)
	elif s == 0 and game.me.task == &"saw":
		game.me.end_task()
