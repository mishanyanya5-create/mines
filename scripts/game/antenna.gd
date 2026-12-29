class_name Antenna
extends RepairWork
## Новая антенна на вышке: один держит, другой приваривает. Раз в десять секунд обоим выпадает
## проверка на реакцию, как при починке генератора в Dead by Daylight: надо щёлкнуть мышью, пока
## стрелка в зоне. Засчитывается, только если попали оба. Нужно семь таких раз.

const ROLES: Array[StringName] = [&"hold", &"weld"]
## За сколько секунд стрелка проходит круг, ширина зоны в долях круга, предупреждение заранее.
const TURN := 1.35
const ZONE := 0.15
const WARN := 0.55
## Запас на сеть, прежде чем считать, что игрок промолчал.
const SLACK := 1.4
const FIRST_CHECK := 4.0

## Проверка, которую видит этот игрок: {id, zone, t, done, ok}. Пусто — сейчас её нет.
var check := {}
## Итог последней проверки для экрана: текст, удача, сколько ещё показывать.
var verdict := ""
var verdict_ok := false
var verdict_t := 0.0

var _id := 0
var _next := FIRST_CHECK
var _deadline := -1.0
var _answers: Dictionary[int, bool] = {}
## Уже отошёл, но хост об этом ещё не знает.
var _leaving := false


## {hold, weld — кто на месте, hits — сколько раз попали}.
func data() -> Dictionary:
	return game.shared[&"antenna"]


func hits() -> int:
	return data()["hits"]


func role(id: int) -> StringName:
	for r in ROLES:
		if data()[r] == id and id != 0:
			return r
	return &""


func workers() -> Array[int]:
	var out: Array[int] = []
	for r in ROLES:
		if data()[r] != 0:
			out.append(data()[r])
	return out


## Хватает ли рук, чтобы дело шло.
func working() -> bool:
	return game.broken("link") and workers().size() >= crew()


func spot(r: StringName) -> Vector3:
	return game.world.tower.at(Layout.tower_spot(r))


func describe(r: StringName) -> Dictionary:
	if not game.is_night():
		return {"text": "Антенна", "why": "Днём на вышке делать нечего."}
	if not game.broken("link"):
		return {"text": "Антенна", "why": "Антенна на месте, связь работает."}
	var title := "Держать новую антенну" if r == &"hold" else "Приваривать антенну"
	var who: int = data()[r]
	if who != 0:
		return {"text": title + ": " + game.name_of(who), "why": "Это место занято, встаньте рядом с другой стороны."}
	var why := refusal(game.me.info)
	if why != "":
		return {"text": title, "why": why}
	return {"text": title, "ok": true}


# ---------------------------------------------------------------- хост

static func fresh() -> Dictionary:
	return {&"hold": 0, &"weld": 0, &"hits": 0}


func host_reset() -> void:
	_deadline = -1.0
	game.share(&"antenna", fresh())


func _change(what: Dictionary) -> void:
	var d := data().duplicate()
	d.merge(what, true)
	game.share(&"antenna", d)


func sv_antenna(from: int, r: StringName) -> void:
	if not r in ROLES or not game.broken("link") or data()[r] != 0 or role(from) != &"" or not _at_work(from, spot(r)):
		return
	_change({r: from})


func sv_antenna_leave(from: int) -> void:
	var r := role(from)
	if r != &"":
		_change({r: 0})


func host_patrol() -> void:
	for r in ROLES:
		var who: int = data()[r]
		if who != 0 and not (game.broken("link") and _at_work(who, spot(r))):
			_change({r: 0})


func _process(delta: float) -> void:
	super(delta)
	_tick_check(delta)
	if not game.is_host():
		return
	if not working():
		_next = maxf(_next, FIRST_CHECK)
		if _deadline >= 0.0:
			_deadline = -1.0
			Net.everyone("cl_check_off")
		return
	_next -= delta
	if _deadline >= 0.0:
		_deadline -= delta
		if _deadline < 0.0 or workers().all(func(id: int) -> bool: return _answers.has(id)):
			_judge()
	elif _next <= 0.0:
		_next = Rules.check_every
		_id += 1
		_answers.clear()
		_deadline = WARN + TURN + SLACK
		Net.everyone("cl_check", [_id, randf_range(0.34, 0.80)])


func sv_check(from: int, id: int, ok: bool) -> void:
	if id == _id and _deadline >= 0.0 and from in workers():
		_answers[from] = ok


func _judge() -> void:
	_deadline = -1.0
	var late: Array[String] = []
	for id in workers():
		if not _answers.get(id, false):
			late.append(game.name_of(id))
	var ok := late.is_empty()
	if ok:
		_change({&"hits": hits() + 1})
	else:
		# Хлопок слышно далеко: тварь в кустах настораживается.
		var yard := game.creatures.brain(Rules.Mob.YARD) as YardBrain
		if yard:
			yard.calm = maxf(0.0, yard.calm - 10.0)
	Net.everyone("cl_check_end", [ok, ", ".join(late)])
	if hits() >= Rules.CHECKS:
		game.storm.host_fix("link", "Антенна приварена: компьютер снова видит камеру тележки.")


# ---------------------------------------------------------------- у игрока

func cl_check(id: int, zone: float) -> void:
	if role(Net.my_id) == &"":
		return
	check = {"id": id, "zone": zone, "t": 0.0, "done": false, "ok": false}
	verdict_t = 0.0
	Sfx.play("check_warn", -3.0)


func cl_check_off() -> void:
	check = {}


## Где сейчас стрелка, в долях круга. Меньше нуля — ещё не пошла.
func needle() -> float:
	return (float(check["t"]) - WARN) / TURN if not check.is_empty() else -1.0


func _tick_check(delta: float) -> void:
	verdict_t = maxf(0.0, verdict_t - delta)
	if check.is_empty():
		return
	check["t"] += delta
	if not check["done"] and needle() > float(check["zone"]) + ZONE + 0.02:
		_answer(false)
	if needle() > 1.9:
		check = {}


## Щелчок мышью: попал ли в зону.
func press() -> void:
	if check.is_empty() or check["done"] or needle() < 0.0:
		return
	var k := needle() - float(check["zone"])
	_answer(k > -0.008 and k < ZONE + 0.008)


func _answer(ok: bool) -> void:
	check["done"] = true
	check["ok"] = ok
	Sfx.play("check_ok" if ok else "wire_cut", -2.0)
	Net.to_host("sv_check", [check["id"], ok])


func cl_check_end(ok: bool, late: String) -> void:
	var tower := game.world.tower
	var at := tower.at(Layout.antenna_mount().origin)
	tower.burst(not ok)
	if ok:
		Sfx.play_at("spark", at, 2.0, 40.0)
	else:
		Sfx.play_at("blast", at, 4.0, 90.0)
	check = {}
	if role(Net.my_id) == &"":
		return
	verdict_ok = ok
	verdict_t = 2.6
	verdict = "Шов держит" if ok else "Мимо: " + late
	if not ok:
		game.me.shake(0.7)


func leave() -> void:
	_leaving = true
	game.me.end_task()
	check = {}
	Net.to_host("sv_antenna_leave")


## Руки того, кто держит, или того, кто варит: face — оси хвата (X вдоль штанги), right и left —
## куда ложатся ладони, top — с какой стороны штанги, torch — горелка в правой руке.
func grip(r: StringName) -> Dictionary:
	var t := game.world.tower
	var face := t.global_basis * Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))
	var z := Layout.tower_spot(r).z
	var boom := t.antenna.global_transform
	if r == &"hold":
		return {"face": face, "right": boom * Vector3(0, 0, z - 0.19), "left": boom * Vector3(0, 0, z + 0.19), "top": -0.7}
	var tip := boom * Vector3(0.05, -0.01, 0.0)
	var dir := (t.global_basis * Vector3(0.80, -0.42, -0.36)).normalized()
	var at := tip + dir * (0.29 + sin(Time.get_ticks_msec() * 0.004) * 0.006)
	return {"face": face, "right": at, "left": boom * Vector3(0, 0, z + 0.36), "top": -0.5,
		"torch": Transform3D(Basis.looking_at(tip - at, Vector3.UP), at)}


## Роли или ход работы изменились.
func refresh() -> void:
	var d := data()
	var broken := game.broken("link")
	game.world.tower.show_state(broken, broken and (d[&"hold"] != 0 or crew() == 1 and d[&"weld"] != 0), working(), float(hits()) / Rules.CHECKS)
	var r := role(Net.my_id) if broken else &""
	_leaving = _leaving and r != &""
	if r != &"" and not _leaving and game.me.task != &"antenna":
		var t := game.world.tower
		game.me.begin_task(&"antenna", spot(r), t.face_yaw(), -0.05 if r == &"hold" else -0.24)
	elif r == &"" and game.me.task == &"antenna":
		check = {}
		game.me.end_task()
