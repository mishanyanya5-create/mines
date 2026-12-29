extends Node
## Личные галлюцинации. Вдвоём: у каждого свой призрак, другой игрок его не видит.
var t: Node
var game: Game

const SPOT := Vector3(0, -23.6, -250)


func calm_down() -> void:
	for b in game.creatures.brains:
		b.set_state(&"hide")
		b.set("_hide", 9999.0)
		b.set("calm", 9999.0)
		b.set("visit_in", 9999.0)
		b.pos = Vector3(-88, -15, -207) if b is MineBrain else b.pos


func run_host() -> void:
	var me := game.me
	var h := game.hallucinations
	await t.wait(0.4)
	calm_down()
	t.check(is_equal_approx(Rules.madness_after, 420.0), "начинаются через %d мин под землёй" % int(Rules.madness_after / 60.0))
	await t.wait(1.0)
	t.check(h.exposure == 0.0, "наверху время не копится")
	me.teleport(SPOT)
	t.give_light()
	await t.wait(2.0)
	t.check(h.exposure > 1.5 and h.exposure < 2.6, "под землёй копится: %.1f с" % h.exposure)
	h.exposure = 418.5
	t.check(not h.mad() and h.show == Hallucinations.NONE, "до семи минут всё спокойно")
	Rules.ghost_every = Vector2(2.0, 4.0)
	await t.wait(2.0)
	t.check(h.mad() and h._warned, "семь минут прошло: предупреждение на экране")
	await t.shot("phantom_warn")
	var ok: bool = await t.until(func() -> bool: return h.show != Hallucinations.NONE, 25.0)
	t.check(ok, "привиделось существо, вид %d, в %.1f м" % [h.show, h._pos.distance_to(me.global_position)])
	t.check(game.creatures.present().size() == 2 and not h.ghost in game.creatures.mobs, "настоящих существ по-прежнему два")
	h._stop()
	Rules.ghost_every = Vector2(9999, 9999)
	h._next = 9999.0
	await each_kind()
	t.check(int(me.info.hp) == 100, "призраки никого не ранят")
	# Наверху отпускает.
	h.exposure = 500.0
	me.teleport(Layout.SPAWNS[0])
	await t.wait(3.0)
	t.check(h.exposure < 490.0 and h.exposure > 485.0, "наверху отпускает вчетверо быстрее: за 3 с — %.0f с" % (500.0 - h.exposure))
	if int(t.o["players"]) > 1:
		await personal()


func look_at_ghost() -> void:
	var me := game.me
	var d := game.hallucinations._pos + Vector3.UP * 1.3 - me.camera.global_position
	me.yaw = atan2(-d.x, -d.z)
	me.pitch = asin(d.normalized().y)


func start(kind: int) -> bool:
	for i in 12:
		if game.hallucinations.begin(kind):
			return true
		game.me.yaw += 0.7
		await t.wait(0.05)
	return false


func each_kind() -> void:
	var me := game.me
	var h := game.hallucinations
	# Стоит и смотрит, подойдёшь — рассыпается.
	if t.o.get("part", "") == "look":
		await t.wait(3.0)
	me.teleport(SPOT)
	await t.wait(0.2)
	t.check(await start(Hallucinations.STARE), "стоит впереди в %.1f м" % h._pos.distance_to(me.global_position))
	h._patience = 99.0
	look_at_ghost()
	await t.wait(0.7)
	await t.shot("phantom_stare")
	t.check(h.show == Hallucinations.STARE and h.dread(me.global_position) > 0.2, "видно, сердце стучит: %.2f" % h.dread(me.global_position))
	var d := (h._pos - me.global_position)
	me.teleport(me.global_position + Vector3(d.x, 0, d.z) * (1.0 - 3.6 / d.length()) + Vector3.UP * 0.2)
	look_at_ghost()
	var ok: bool = await t.until(func() -> bool: return h._fade > 0.35, 1.5)
	await t.shot("phantom_dust")
	t.check(ok, "подошли вплотную — рассыпался")
	await t.until(func() -> bool: return h.show == Hallucinations.NONE, 1.0)
	t.check(h.show == Hallucinations.NONE and not h.ghost.visible, "и пропал")
	# Бросается и исчезает перед самым лицом.
	me.teleport(SPOT)
	await t.wait(0.2)
	t.check(await start(Hallucinations.CHARGE), "бросается с %.1f м" % h._pos.distance_to(me.global_position))
	look_at_ghost()
	ok = await t.until(func() -> bool: return h._fade >= 0.0, 8.0)
	var near := h._pos.distance_to(me.global_position)
	await t.shot("phantom_charge")
	t.check(ok and near < 1.9, "исчез в %.1f м от лица, здоровье %d" % [near, int(me.info.hp)])
	await t.wait(0.5)
	# Перебегает дорогу.
	t.check(await start(Hallucinations.CROSS), "перебегает впереди")
	var from := h._pos
	ok = await t.until(func() -> bool: return h._fade >= 0.0, 8.0)
	t.check(ok and h._pos.distance_to(from) > 3.0, "пробежал %.1f м и пропал" % h._pos.distance_to(from))
	await t.wait(0.5)
	# За спиной.
	t.check(await start(Hallucinations.BEHIND), "встал за спиной в %.1f м" % h._pos.distance_to(me.global_position))
	await t.wait(1.5)
	t.check(h.show == Hallucinations.BEHIND and h._seen == 0.0, "пока не обернёшься — стоит и дышит")
	look_at_ghost()
	await t.wait(0.2)
	await t.shot("phantom_behind")
	ok = await t.until(func() -> bool: return h._fade >= 0.0, 1.5)
	t.check(ok, "обернулся — исчез")
	await t.wait(0.5)
	# Выстрел рассеивает.
	t.check(await start(Hallucinations.STARE), "снова стоит")
	h._patience = 99.0
	look_at_ghost()
	await t.wait(0.1)
	h.on_shot(me.camera.global_position, me.look_dir())
	t.check(h._fade >= 0.0, "выстрел рассеял призрака")
	await t.wait(0.5)


## Оба сидят под землёй: у каждого свои видения.
func personal() -> void:
	game.me.teleport(SPOT)
	Rules.ghost_every = Vector2(0.6, 1.6)
	game.hallucinations.exposure = 430.0
	game.hallucinations._warned = true
	game.hallucinations._next = 1.0
	var mine: Array[String] = await collect()
	FileAccess.open("user://phantom_host.txt", FileAccess.WRITE).store_string("\n".join(mine))
	await t.wait(1.5)
	var other := FileAccess.get_file_as_string("user://phantom_guest.txt")
	t.say("хост видел:  " + "; ".join(mine))
	t.say("гость видел: " + "; ".join(other.split("\n")))
	t.check(mine.size() >= 3 and other != "" and other != "\n".join(mine), "у двоих в одном месте галлюцинации разные")


func collect() -> Array[String]:
	var h := game.hallucinations
	var out: Array[String] = []
	var was := Hallucinations.NONE
	var time := 0.0
	var turn := 2.5
	while time < 16.0:
		await get_tree().process_frame
		time += get_process_delta_time()
		# Тот, что стоит за спиной, ждёт, пока на него обернутся.
		if time > turn:
			turn += 2.5
			game.me.yaw += PI
		if h.show != was:
			was = h.show
			if was != Hallucinations.NONE:
				out.append("вид %d на %.0f-й с в (%.0f, %.0f)" % [was, time, h._pos.x, h._pos.z])
	return out


func run_client() -> void:
	var h := game.hallucinations
	DirAccess.remove_absolute("user://phantom_guest.txt")
	await t.until(func() -> bool: return game.players.has(1) and game.players[1].pos.distance_to(SPOT) < 30.0, 20.0)
	# Пока призраки мерещатся хосту, гость их не видит.
	game.me.teleport(SPOT + Vector3(1.5, 0, 2.0))
	h.exposure = 0.0
	var seen := false
	var time := 0.0
	while time < 20.0:
		await get_tree().process_frame
		time += get_process_delta_time()
		seen = seen or h.show != Hallucinations.NONE or h.ghost.visible
		if Layout.in_booth(game.players[1].pos):
			break
	t.check(not seen, "чужих призраков гость не видит (%.0f с рядом)" % time)
	await t.wait(3.0)
	t.give_light()
	Rules.ghost_every = Vector2(0.6, 1.6)
	h.exposure = 430.0
	h._warned = true
	h._next = 1.0
	var list: Array[String] = await collect()
	FileAccess.open("user://phantom_guest.txt", FileAccess.WRITE).store_string("\n".join(list))
	t.check(list.size() >= 3, "гость видел %d призраков" % list.size())
	await t.wait(3.0)
