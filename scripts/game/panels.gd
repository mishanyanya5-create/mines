class_name Panels
extends RepairWork
## Щитки у трансформатора. Их столько же, сколько игроков; в каждом 15 пар проводов, которые
## соединяют дорожками, не пересекая их. Когда готовы все щитки, возвращается электричество.

## Номер щитка, открытого у этого игрока, или -1.
var mine := -1

## Схемы щитков и уже проложенные дорожки. Знает их только хост.
var _pairs: Dictionary[int, Array] = {}
var _tracks: Dictionary[int, Array] = {}


## Щитки: [починен, кто сейчас за ним].
func list() -> Array:
	return game.shared[&"panels"]


func fixed_count() -> int:
	return list().reduce(func(n: int, p: Array) -> int: return n + int(p[0]), 0)


func spot(i: int) -> Vector3:
	return Layout.panel_transform(i) * Vector3(0, 0, 0.75)


func describe(i: int) -> Dictionary:
	var title := "Щиток %d" % (i + 1)
	if not game.is_night():
		return {"text": title, "why": "Днём щитки не открывают."}
	if not game.broken("power") or i >= list().size():
		return {"text": title, "why": "Этот щиток исправен."}
	var p: Array = list()[i]
	if p[0]:
		return {"text": title + ": починен", "why": "Здесь всё готово."}
	if p[1] != 0:
		return {"text": title + ": чинит " + game.name_of(p[1]), "why": "У этого щитка уже работают."}
	var why := refusal(game.me.info)
	if why != "":
		return {"text": title + ": провода сгорели", "why": why}
	return {"text": "Чинить щиток %d" % (i + 1), "ok": true}


# ---------------------------------------------------------------- хост

func host_reset() -> void:
	_pairs.clear()
	_tracks.clear()
	game.share(&"panels", [])
	_resize()


func host_begin_night() -> void:
	if game.broken("power"):
		_resize()


## Щитков столько, сколько сейчас игроков. Починенные и начатые не пропадают.
func _resize() -> void:
	var n := clampi(game.headcount(), 1, 6)
	var now := list().duplicate(true)
	while now.size() < n:
		now.append([false, 0])
	while now.size() > n:
		now.pop_back()
	game.share(&"panels", now)
	_check_all()


func _mark(i: int, done: bool, who: int) -> void:
	var now := list().duplicate(true)
	now[i] = [done, who]
	game.share(&"panels", now)


func _check_all() -> void:
	if game.broken("power") and list().all(func(p: Array) -> bool: return p[0]):
		game.storm.host_fix("power", "Щитки починены: электричество вернулось.")


func host_patrol() -> void:
	for i in list().size():
		var who: int = list()[i][1]
		if who != 0 and not (game.broken("power") and _at_work(who, spot(i))):
			_mark(i, list()[i][0], 0)


func sv_panel_open(from: int, i: int) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not game.broken("power") or i < 0 or i >= list().size() or not _at_work(from, spot(i)):
		return
	if list()[i][0] or list()[i][1] != 0 or list().any(func(q: Array) -> bool: return q[1] == from):
		return
	if not _pairs.has(i):
		var r := RandomNumberGenerator.new()
		r.randomize()
		_pairs[i] = Wiring.make(r)
		var empty := []
		for k in Wiring.PAIRS:
			empty.append(PackedInt32Array())
		_tracks[i] = empty
	_mark(i, false, from)
	Net.to_peer(from, "cl_panel", [i, _pairs[i], _tracks[i]])


func sv_panel_close(from: int) -> void:
	for i in list().size():
		if list()[i][1] == from:
			_mark(i, list()[i][0], 0)


## Игрок проложил или стёр дорожку. Хост хранит их, чтобы работа не пропала, если его прогонят.
func sv_panel_tracks(from: int, i: int, tracks: Array) -> void:
	if i < 0 or i >= list().size() or list()[i][1] != from or not _pairs.has(i) or not Wiring.valid(_pairs[i], tracks):
		return
	_tracks[i] = tracks
	for t: PackedInt32Array in tracks:
		if t.is_empty():
			return
	_mark(i, true, 0)
	var p: PlayerInfo = game.players.get(from)
	if fixed_count() < list().size():
		game.announce("%s: щиток %d починен. Готово %d из %d." % [p.name, i + 1, fixed_count(), list().size()])
	_check_all()


# ---------------------------------------------------------------- у игрока

func cl_panel(i: int, pairs: Array, tracks: Array) -> void:
	mine = i
	game.me.begin_task(&"panel")
	game.hud.open_panel(i, pairs, tracks)
	Sfx.play_at("equip", spot(i) + Vector3.UP, -4.0, 14.0)


func send(tracks: Array) -> void:
	if mine >= 0:
		Net.to_host("sv_panel_tracks", [mine, tracks])


func leave() -> void:
	if mine < 0:
		return
	mine = -1
	game.me.end_task()
	game.hud.close_panel(false)
	Net.to_host("sv_panel_close")


## Щитки изменились: перекрасить лампочки и закрыть схему, если её больше не чиним.
func refresh() -> void:
	var now := list()
	var night := game.broken("power")
	for i in game.world.cabinets.size():
		var s := Cabinet.State.IDLE
		if i < now.size():
			if now[i][0]:
				s = Cabinet.State.FIXED
			elif night:
				s = Cabinet.State.BUSY if now[i][1] != 0 else Cabinet.State.BROKEN
		game.world.cabinets[i].set_state(s)
	if mine >= 0 and (mine >= now.size() or now[mine][1] != Net.my_id):
		var done: bool = mine < now.size() and now[mine][0]
		mine = -1
		game.me.end_task()
		game.hud.close_panel(done)
