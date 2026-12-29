extends Node
## Двойник: существо приходит в шахту в виде того, кто сидит в будке. Хост внизу, гость за компьютером.
var t: Node
var game: Game

const ME := Vector3(0, -23.6, -250)


func mob() -> Creature: return game.creatures.mobs[Rules.Mob.MINE]
func brain() -> MineBrain: return game.creatures.brain(Rules.Mob.MINE)


func place(b: Brain, p: Vector3) -> void:
	b.pos = p
	b.clear_path()
	b.mob.apply(p, 0, 0, 0)
	b.mob.snap()


## Третий входит, когда двойник уже ходит по шахте, а потом тот, чьё это лицо, выходит из игры.
func late_host() -> void:
	var b := brain()
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.calm = 9999.0; y.visit_in = 9999.0
	t.check(await t.until(func() -> bool: return int(game.shared[&"operator"]) == 2, 15.0), "второй за компьютером")
	game.cart.place([Cart.Mode.RAIL, 11, 24.0, 1, Vector3.ZERO, 0.0, 0.0])
	Net.to_all("any_cart", [game.cart.pack()])
	game.me.teleport(game.cart.global_position + Vector3(0.9, 0.3, 1.5))
	await t.wait(0.3)
	place(b, game.cart.global_position + Vector3(0, 0, -7.0))
	game.creatures.host_guise(2)
	b.set_state(&"mimic")
	b._pause = 9999.0
	t.check(await t.until(func() -> bool: return game.living().size() == 3, 30.0), "третий вошёл")
	await t.wait(3.0)
	t.check(b.state == &"mimic" and mob().guise != null, "двойник всё ещё притворяется")
	game.share(&"step", 1)
	t.check(await t.until(func() -> bool: return not game.players.has(2), 10.0), "второй вышел из игры")
	await t.wait(0.5)
	t.check(b.state != &"mimic" and mob().guise == null and mob().rig.visible, "его лицо больше не носят: %s" % b.state)
	await t.wait(2.0)


func late_client() -> void:
	if t.o["name"] == "Третий":
		await t.wait(0.6)
		t.check(mob().guise != null and mob().guise.name == "Второй", "опоздавший видит двойника с именем «%s»" % (mob().guise.name if mob().guise else "?"))
		t.check(not mob().rig.visible and mob()._double.visible, "а не само существо")
		t.check(await t.until(func() -> bool: return bool(game.shared[&"jammed"]), 3.0) and not game.voice.linked(), "и рация у него молчит")
		t.check(await t.until(func() -> bool: return mob().guise == null, 15.0) and mob().rig.visible, "второй вышел — существо снова в своём виде")
		return
	game.me.teleport(Layout.OPERATOR_SPOT)
	await t.wait(0.3)
	Net.to_host("sv_computer", [true])
	await t.until(func() -> bool: return int(game.shared.get(&"step", 0)) >= 1, 50.0)


func run_host() -> void:
	if t.o.get("part", "") == "late":
		await late_host()
		return
	var me := game.me
	var b := brain()
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.calm = 9999.0
	y.visit_in = 9999.0
	b.set_state(&"hide"); b._hide = 9999.0
	t.check(b.guise_in >= Rules.guise_first.x - 2.0, "в первый раз не раньше чем через %d с" % int(b.guise_in))
	await t.until(func() -> bool: return game.players.size() == 2, 10.0)
	var guest: PlayerInfo = null
	for p: PlayerInfo in game.players.values():
		if p.id != me.info.id:
			guest = p
	t.check(await t.until(func() -> bool: return int(game.shared[&"operator"]) == guest.id, 15.0), "гость сел за компьютер")
	# Тележка с рацией рядом с хостом.
	game.cart.place([Cart.Mode.RAIL, 11, 24.0, 1, Vector3.ZERO, 0.0, 0.0])
	Net.to_all("any_cart", [game.cart.pack()])
	var c := game.cart.global_position
	me.teleport(c + Vector3(0.9, 0.3, 1.5))
	t.give_light()
	await t.wait(0.3)
	t.check(game.voice.linked() and game.voice.on_air(), "рация работает")
	# Самое дальнее место, откуда игрока не видно.
	place(b, Vector3(-60, -20, -215))
	var from := NavigationServer3D.map_get_closest_point(b.map(), b.pos)
	place(b, from)
	b.set_state(&"wander"); b._wait = 0.0; b.guise_in = 0.0
	var ok: bool = await t.until(func() -> bool: return b.state == &"mimic", 12.0)
	t.check(ok, "существо приняло чужой вид в %.0f м от людей" % b.pos.distance_to(me.global_position))
	await t.wait(0.3)
	var g := mob().guise
	t.check(g != null and g.id == guest.id and g.name == guest.name, "вид: «%s», цвет одежды игрока %d" % [g.name if g else "?", g.id if g else 0])
	t.check(not mob().rig.visible and mob()._double.visible, "вместо существа — обычный игрок с именем «%s»" % mob()._double.label.text)
	t.check(game.voice.linked(), "пока он далеко, рация ещё работает")
	ok = await t.until(func() -> bool: return bool(game.shared[&"jammed"]), 60.0)
	t.check(ok and not game.voice.linked(), "в %.0f м от людей рация замолчала" % b.pos.distance_to(me.global_position))
	# Смотрим на него, пока он подходит.
	var shots := 0
	var stood := 0.0
	var time := 0.0
	while b.state == &"mimic" and time < 60.0:
		var d := b.pos + Vector3.UP * 1.3 - me.camera.global_position
		me.yaw = atan2(-d.x, -d.z)
		me.pitch = asin(d.normalized().y)
		await get_tree().process_frame
		time += get_process_delta_time()
		if b.speed < 0.05 and b.sees(me.info):
			stood += get_process_delta_time()
		if shots == 0 and b.sees(me.info) and d.length() < 7.0:
			shots = 1
			await t.shot("mimic_far")
			# Снимок двойника ничего не стоит и не пугает.
	t.check(b.state == &"reveal", "подошёл на %.2f м, по дороге стоял %.1f с" % [b.pos.distance_to(me.global_position), stood])
	var d2 := b.pos.distance_to(me.global_position)
	t.check(d2 < 2.2, "превращение начинается с двух метров: %.2f" % d2)
	var clock := game.time_left
	await t.wait(0.8)
	await t.shot("mimic_near")
	t.check(mob().guise != null and not game.voice.linked() and int(me.info.hp) == 100, "стоит и смотрит, рация молчит")
	ok = await t.until(func() -> bool: return mob().guise == null, 4.0)
	t.check(ok and absf(clock - game.time_left - 2.0) < 0.35, "простоял %.1f с и превратился" % (clock - game.time_left))
	t.check(mob().rig.visible and b.state == &"turn", "теперь это обычное существо")
	await t.wait(0.15)
	await t.shot("mimic_turn")
	t.check(game.voice.linked(), "рация снова работает")
	ok = await t.until(func() -> bool: return b.state in [&"hunt", &"attack"], 2.0)
	t.check(ok, "погналось")
	ok = await t.until(func() -> bool: return me.info.hp < 100.0, 6.0)
	t.check(ok, "и ударило: здоровье %d" % int(me.info.hp))
	t.check(b.guise_in > Rules.guise_again.x - 20.0, "следующий раз не раньше чем через %d с" % int(b.guise_in))
	await more(b, guest)


func more(b: MineBrain, guest: PlayerInfo) -> void:
	var me := game.me
	# Снимок двойника.
	me.info.hp = 100.0
	place(b, game.cart.global_position + Vector3(0, 0, -7.0))
	game.creatures.host_guise(guest.id)
	b.set_state(&"mimic")
	b._pause = 9999.0
	me.teleport(game.cart.global_position + Vector3(0, 0.3, 3.0))
	me.info.pos = me.global_position
	game.share(&"jammed", true)
	await t.wait(0.4)
	var c := game.cart
	var to: Vector3 = b.mob.global_position + Vector3.UP * 1.3 - c.pan.global_position
	var local := c.global_basis.inverse() * to
	var count := game.computer.photos().size()
	game.computer.sv_photo(guest.id, atan2(-local.x, -local.z), 0.0, 1.0)
	await t.wait(0.2)
	var p: Dictionary = game.computer.photos().back() if game.computer.photos().size() > count else {}
	t.check(not p.is_empty() and int(p["value"]) == 0, "снимок двойника ничего не стоит: %s" % Rules.money(p.get("value", -1)))
	t.check(b.state == &"mimic" and b.mob.guise != null, "вспышка его не выдала: %s" % b.state)
	# Дробь срывает обличье.
	b.on_shot()
	await t.wait(0.1)
	t.check(b.state == &"stun" and b.mob.guise == null and not game.shared[&"jammed"], "выстрел сорвал обличье: %s" % b.state)
	b.set_state(&"hide"); b._hide = 9999.0
	# Хозяин лица вышел из будки.
	place(b, NavigationServer3D.map_get_closest_point(b.map(), Vector3(-60, -20, -215)))
	game.creatures.host_guise(guest.id)
	b.set_state(&"mimic")
	guest.pos = Vector3(6, 0, 4)
	await t.wait(0.05)
	var ok: bool = await t.until(func() -> bool: return b.state != &"mimic", 3.0)
	t.check(ok and b.mob.guise == null, "хозяин лица вышел из будки — обман отменён")
	FileAccess.open("user://mimic_done.txt", FileAccess.WRITE).store_string("1")
	await t.wait(1.5)


func run_client() -> void:
	if t.o.get("part", "") == "late":
		await late_client()
		return
	DirAccess.remove_absolute("user://mimic_done.txt")
	await t.wait(0.5)
	game.me.teleport(Layout.OPERATOR_SPOT)
	await t.wait(0.3)
	Net.to_host("sv_computer", [true])
	t.check(await t.until(func() -> bool: return game.me.at_desk, 3.0), "сел за компьютер")
	var ok: bool = await t.until(func() -> bool: return mob().guise != null, 40.0)
	t.check(ok and mob().guise.id == Net.my_id, "существо взяло лицо гостя")
	ok = await t.until(func() -> bool: return bool(game.shared[&"jammed"]), 60.0)
	t.check(ok and not game.voice.linked() and game.voice.jammed_here(), "рация в будке глушится")
	await t.wait(1.0)
	await t.shot("mimic_booth")
	ok = await t.until(func() -> bool: return mob().guise == null, 60.0)
	t.check(ok and game.voice.linked(), "после превращения связь вернулась")
	await t.until(func() -> bool: return FileAccess.file_exists("user://mimic_done.txt"), 30.0)
