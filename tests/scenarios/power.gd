extends Node
## Запас электричества, гость у двери тёмной будки и скример.
var t: Node
var game: Game


func yard() -> YardBrain: return game.creatures.brain(Rules.Mob.YARD)


func sit() -> bool:
	game.me.teleport(Layout.OPERATOR_SPOT)
	await t.wait(0.2)
	Net.to_host("sv_computer", [true])
	return await t.until(func() -> bool: return game.me.at_desk, 2.0)


func run_host() -> void:
	var me := game.me
	await t.wait(0.4)
	var b := game.creatures.brain(0) as MineBrain
	b.set_state(&"hide"); b._hide = 9999.0
	var y := yard()
	y.calm = 9999.0; y.visit_in = 9999.0
	if t.o.get("part", "") != "scare":
		await run_charge()
	else:
		t.check(await sit(), "сел за компьютер")
		Net.to_host("sv_light")
		y.pos = Vector3(4, 0, 4)
	await run_scare()


func run_charge() -> void:
	var me := game.me
	var y := yard()
	# Расход.
	t.check(game.power.charge() > 98.0, "ночь начинается с полным запасом: %.1f %%" % game.power.charge())
	var c := game.power._charge
	var clock := game.time_left
	await t.wait(8.0)
	var lit := (c - game.power._charge) / (clock - game.time_left)
	Net.to_host("sv_light")
	await t.wait(0.1)
	c = game.power._charge; clock = game.time_left
	await t.wait(8.0)
	var dark := (c - game.power._charge) / (clock - game.time_left)
	t.check(dark > 0.05 and lit / dark > 4.5, "со светом уходит %.2f %%/с, без света %.2f %%/с (в %.1f раза меньше)" % [lit, dark, lit / dark])
	t.check(100.0 / dark > 900.0 and 100.0 / lit < 220.0, "без света хватит на %d мин, со светом на %.1f мин" % [int(100.0 / dark / 60.0), 100.0 / lit / 60.0])
	t.check(game.shared[&"power"] and not game.world.booth.is_lit() and game.computer.online(), "без света компьютер работает")
	# Запас кончился.
	t.check(await sit(), "сел за компьютер в темноте")
	await t.wait(1.0)
	await t.shot("power_desk")
	if t.o["shots"] != "":
		game.computer.screen.get_texture().get_image().save_png(t.o["shots"] + "/power_monitor.png")
	game.power.set_charge(0.4)
	var ok: bool = await t.until(func() -> bool: return not game.shared[&"power"], 8.0)
	t.check(ok and not me.at_desk and not game.computer.online(), "запас кончился: компьютер погас, игрок встал")
	me.teleport(Layout.TRANSFORMER + Vector3(-2.4, 0.3, 0))
	await t.wait(0.4)
	Net.to_host("sv_repair")
	t.check(game.shared[&"power"] and game.power.charge() > 99.0, "перезапустили трансформатор: %.0f %%" % game.power.charge())
	var info: Dictionary = game.interactions.describe(game.world.transformer.get_node("UseTransformer"))
	t.check(not info.get("ok", false), "полный запас перезапускать незачем: «%s»" % info.get("why"))
	game.power.set_charge(40.0)
	info = game.interactions.describe(game.world.transformer.get_node("UseTransformer"))
	t.check(info.get("ok", false), "а начатый можно: «%s»" % info.get("text"))
	Net.to_host("sv_repair")
	t.check(game.power.charge() > 99.0, "снова полный")
	# Гость у двери: включаем свет — уходит.
	t.check(await sit(), "сел за компьютер, света нет")
	y.calm = 0.0; y.visit_in = 0.0
	ok = await t.until(func() -> bool: return y.state == &"door", 40.0)
	t.check(ok, "ночное существо пришло к двери: %s" % y.pos)
	await t.wait(2.0)
	t.check(not Layout.in_booth(y.pos) and me.at_desk, "скребётся снаружи, даёт время включить свет")
	Net.to_host("sv_light")
	ok = await t.until(func() -> bool: return y.state in [&"scared", &"retreat"], 1.0)
	t.check(ok and int(me.info.hp) == 100, "включили свет — убежало, никого не тронув")
	Net.to_host("sv_light")


func run_scare() -> void:
	var me := game.me
	var y := yard()
	var ok := false
	# Света нет до конца — скример.
	await t.until(func() -> bool: return y.state == &"lurk", 30.0)
	y.calm = 0.0; y.visit_in = 0.0
	ok = await t.until(func() -> bool: return y.state == &"door", 40.0)
	t.check(ok and me.at_desk, "пришло снова, игрок смотрит в монитор")
	ok = await t.until(func() -> bool: return me.is_scared(), 12.0)
	t.check(ok and not me.at_desk, "ворвалось: игрока подбросило от компьютера")
	var shook := 0.0
	var best := 99.0
	var by := game.creatures.mobs[1]
	var n := 0
	while me._scare_t > 0.0:
		await get_tree().process_frame
		shook = maxf(shook, me._shake)
		var to := by.head() - me.camera.global_position
		best = minf(best, rad_to_deg((-me.camera.global_basis.z).angle_to(to)))
		for i in 3:
			if n == i and me._scare_t < [1.15, 0.85, 0.55][i]:
				n += 1
				await t.shot("scare%d" % n)
	t.check(best < 9.0, "взгляд рывком повернулся на существо: промах %.0f°" % best)
	t.check(shook > 1.0, "камера трясётся: %.1f" % shook)
	ok = await t.until(func() -> bool: return me.info.hp < 100.0, 6.0)
	t.check(ok and me.info.alive, "и ударило: здоровье %d" % int(me.info.hp))
	await t.wait(1.0)
	t.check(y.state == &"retreat" or y.state == &"lurk", "ударило один раз и ушло: %s" % y.state)
