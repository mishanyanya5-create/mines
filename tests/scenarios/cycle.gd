extends Node
## Поломка, починка, продажа, заказ, голосование, итоги, день, доставка, смерть и утро.
var t: Node
var game: Game


func fake_photo(value: int) -> void:
	var list := game.computer.photos().duplicate()
	list.append({"id": 100 + list.size(), "value": value, "dist": 5.0, "kind": 0, "night": 1})
	game.share(&"photos", list)


func run_host() -> void:
	var me := game.me
	await t.wait(0.4)
	for b in game.creatures.brains:
		b.set_state(&"hide" if b is MineBrain else &"lurk")
	(game.creatures.brain(1) as YardBrain).calm = 9999.0
	(game.creatures.brain(0) as MineBrain)._hide = 9999.0
	# Электричество.
	Net.to_host("sv_computer", [true])
	await t.wait(0.2)
	game.power.host_break()
	await t.wait(0.2)
	t.check(not game.shared[&"power"] and game.shared[&"operator"] == 0, "свет погас, компьютер выключился")
	t.check(not game.world.booth.is_lit() and not game.computer.online(), "в будке темно, интернета нет")
	Net.to_host("sv_computer", [true])
	t.check(game.shared[&"operator"] == 0, "без тока за компьютер не сесть")
	# До трансформатора идём ногами.
	var clock := game.time_left
	var ok: bool = await t.walk_to([Vector3(1.7, 0, 11), Vector3(1.7, 0, 7.6), Vector3(9.5, 0, 7), Vector3(18, 0, 14.5), Vector3(27, 0, 19), Vector3(34.4, 0, 21.4)], true)
	t.check(ok, "дошёл до трансформатора за %d с: %s" % [int(clock - game.time_left), me.global_position])
	var box := Layout.TRANSFORMER - me.global_position
	me.yaw = atan2(-box.x, -box.z)
	me.pitch = -0.15
	me.autopilot = {"interact": true}
	ok = await t.until(func() -> bool: return game.shared[&"power"], 9.0)
	me.autopilot = {"move": Vector2.ZERO}
	t.check(ok, "держал E и починил (цель: %s)" % (me.target.action if me.target else &"нет"))
	ok = await t.walk_to([Vector3(27, 0, 19), Vector3(18, 0, 14.5), Vector3(9.5, 0, 7), Vector3(1.7, 0, 7.4), Vector3(1.2, 0, 10.5)], true)
	t.check(ok and Layout.in_booth(me.global_position), "вернулся в будку")
	# Продажа и заказ.
	me.teleport(Layout.SPAWNS[0])
	await t.wait(0.1)
	Net.to_host("sv_computer", [true])
	await t.wait(0.1)
	for i in 10: fake_photo(1000)
	t.check(game.computer.capacity() == 10 and game.computer.photos().size() == 10, "в памяти 10 снимков из 10")
	game.computer._last_photo = -99.0
	Net.to_host("sv_photo", [0.0, 0.0, 1.0])
	t.check(game.computer.photos().size() == 10, "одиннадцатый не помещается")
	Net.to_host("sv_sell")
	t.check(int(game.shared[&"money"]) == 10300 and game.computer.photos().is_empty(), "продано: на счету %s, память пуста" % Rules.money(game.shared[&"money"]))
	for id: String in ["shotgun", "shells", "memory", "memory", "zoom", "trap"]:
		Net.to_host("sv_order", [id])
	t.check(game.shared[&"orders"].size() == 4 and int(game.shared[&"orders"]["memory"]) == 1, "заказано: %s, осталось %s" % [game.shared[&"orders"], Rules.money(game.shared[&"money"])])
	t.check(not game.shared[&"memory_up"], "до утра расширения памяти ещё нет")
	Net.to_host("sv_computer", [false])
	# Голосование: из-за двери голос не считается.
	me.teleport(Vector3(1.7, 0.2, 4))
	await t.wait(0.4)
	Net.to_host("sv_vote")
	await t.wait(0.6)
	t.check(game.is_night() and game.shared[&"votes"].is_empty(), "снаружи голос не засчитан")
	me.teleport(Layout.SPAWNS[0])
	await t.wait(0.4)
	Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.RESULTS, 2.0)
	t.check(ok, "все в будке проголосовали — ночь закончилась")
	t.check(int(game.shared[&"summary"]["earned"]) == 10000, "итоги: %s" % str(game.shared[&"summary"]))
	await t.shot("results")
	Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.DAY, 2.0)
	t.check(ok and game.world.is_day, "наступил день, на часах %s" % game.clock_text())
	t.check(game.creatures.present().is_empty(), "днём существ нет")
	var kinds := game.items.pickups.values().map(func(p: Array) -> String: return p[0])
	t.check(kinds.has("shells") and not kinds.has("trap") and game.shared[&"memory_up"], "привезли: %s, память теперь на %d" % [", ".join(kinds.filter(func(k: String) -> bool: return k != "flashlight")), game.computer.capacity()])
	t.check(game.shared[&"zoom"] and not game.shared[&"orders"].has("trap"), "зум поставлен, на капкан денег не хватило: потрачено %s" % str(game.shared[&"summary"]["spent"]))
	Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.NIGHT, 2.0)
	t.check(ok and int(game.shared[&"night"]) == 2, "началась ночь 2")
	# Погибли все — ночь заканчивается сама, утром все живы.
	await t.wait(0.4)
	me.info.flashlight = true
	var before := game.items.pickups.size()
	game.hurt(me.info, 500.0, Vector3.ZERO, "Проверка.")
	await t.wait(0.2)
	t.check(not me.info.alive and game.items.pickups.size() > before, "игрок погиб, вещи остались на месте")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.RESULTS, 9.0)
	t.check(ok, "живых не осталось — ночь закончилась: %s" % game.shared[&"summary"].get("why"))
	Net.to_host("sv_vote")
	await t.until(func() -> bool: return game.phase() == Game.Phase.DAY, 3.0)
	await t.wait(0.3)
	t.check(me.info.alive and int(me.info.hp) == 100 and Layout.in_booth(me.global_position), "утром игрок снова жив и стоит в будке")
	# Время вышло само.
	game.time_left = 0.5
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.NIGHT, 3.0)
	t.check(ok, "день закончился по времени")
	game.time_left = 0.5
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.RESULTS, 3.0)
	t.check(ok, "ночь закончилась по времени: %s" % game.shared[&"summary"].get("why"))
