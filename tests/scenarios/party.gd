extends Node
## Трое играют вместе, четвёртый входит посреди ночи. Хост ведёт по шагам, гости повторяют и сверяют.
var t: Node
var game: Game


func step(n: int) -> void:
	game.share(&"step", n)


func at_step(n: int, sec := 25.0) -> bool:
	return await t.until(func() -> bool: return int(game.shared.get(&"step", 0)) >= n, sec)


func calm_mobs() -> void:
	(game.creatures.brain(1) as YardBrain).calm = 9999.0
	var b := game.creatures.brain(0) as MineBrain
	b.set_state(&"hide"); b._hide = 9999.0


func run_host() -> void:
	var me := game.me
	var ok: bool = await t.until(func() -> bool: return game.living().size() == 3, 20.0)
	t.check(ok, "все трое в игре: %s" % ", ".join(game.living().map(func(p: PlayerInfo) -> String: return p.name)))
	calm_mobs()
	await t.wait(0.5)
	t.check(game.players[2].avatar != null and game.players[3].avatar != null, "гости видны")
	step(1)
	# Гость 2 берёт фонарик и садится за компьютер, гость 3 катит тележку.
	ok = await t.until(func() -> bool: return game.players[2].flashlight, 8.0)
	t.check(ok and game.items.pickups.size() == 5, "гость взял фонарик, на стене осталось 5")
	ok = await t.until(func() -> bool: return game.shared[&"operator"] == 2, 8.0)
	t.check(ok, "гость сел за компьютер")
	ok = await t.until(func() -> bool: return absf(game.cart.cam_yaw - 0.8) < 0.05, 8.0)
	t.check(ok, "он поворачивает камеру: %.2f рад" % game.cart.cam_yaw)
	ok = await t.until(func() -> bool: return game.computer.photos().size() == 1, 8.0)
	t.check(ok, "снимок гостя попал в память")
	step(2)
	ok = await t.until(func() -> bool: return game.cart.global_position.z < 0.0, 30.0)
	t.check(ok, "второй гость укатил тележку: %s" % game.cart.global_position)
	t.check(game.players[3].avatar.global_position.distance_to(game.cart.global_position) < 2.6, "и сам идёт за ней: %.1f м" % game.players[3].avatar.global_position.distance_to(game.cart.global_position))
	step(3)
	ok = await t.until(func() -> bool: return game.shared[&"pusher"] == 0, 10.0)
	t.check(ok, "гость отпустил тележку")
	# Стрелка от гостя.
	ok = await t.until(func() -> bool: return game.shared[&"switches"][3], 8.0)
	t.check(ok and game.world.rails.junctions[3].to_right, "гость перевёл стрелку")
	# Гибель гостя.
	game.hurt(game.players[3], 60.0, Vector3.ZERO, "Проверка.")
	await t.wait(0.3)
	game.hurt(game.players[3], 60.0, Vector3.ZERO, "Проверка.")
	t.check(not game.players[3].alive, "гость погиб")
	step(4)
	ok = await t.until(func() -> bool: return Net.players.size() == 4, 30.0)
	t.check(ok, "четвёртый вошёл посреди ночи")
	ok = await t.until(func() -> bool: return game.players.has(4) and game.players[4].ready, 15.0)
	t.check(ok and game.players[4].alive, "и сразу в игре")
	await t.wait(1.0)
	step(5)
	# Ночь закрывают голосованием: погибший не мешает.
	me.teleport(Layout.SPAWNS[0])
	await t.wait(0.6)
	Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.RESULTS, 12.0)
	t.check(ok, "трое живых проголосовали, погибший не нужен")
	Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.DAY, 20.0)
	t.check(ok and game.players[3].alive, "утром погибший вернулся")
	step(6)
	await t.wait(1.5)
	Net.leave()
	await t.wait(1.8)


func run_client() -> void:
	var me := game.me
	var late := Net.my_id == 4
	var ok: bool = await t.until(func() -> bool: return game.players.size() >= 3 and game.items.pickups.size() > 0, 20.0)
	t.check(ok, "получил состояние игры: игроков %d, вещей %d, %s" % [game.players.size(), game.items.pickups.size(), game.clock_text()])
	t.check(game.creatures.present().size() == 2 or await t.until(func() -> bool: return game.creatures.present().size() == 2, 3.0), "видит обоих существ")
	if late:
		t.check(not game.players[3].alive and game.players[3].avatar._dead, "видит, что третий погиб")
		t.check(game.computer.photos().size() == 1, "снимок в памяти на месте")
		t.check(game.shared[&"switches"][3] and game.world.rails.junctions[3].to_right, "стрелка в верном положении")
		t.check(game.cart.global_position.z < 1.0, "тележка там, где её оставили: %s" % game.cart.global_position)
	await at_step(1, 40.0)
	if Net.my_id == 2:
		await t.wait(0.3)
		Net.to_host("sv_pick", [game.items.pickups.keys()[0]])
		ok = await t.until(func() -> bool: return me.info.flashlight, 4.0)
		t.check(ok, "взял фонарик")
		me.toggle_light()
		me.teleport(Layout.OPERATOR_SPOT)
		await t.wait(0.4)
		Net.to_host("sv_computer", [true])
		ok = await t.until(func() -> bool: return me.at_desk, 4.0)
		t.check(ok, "сидит за компьютером")
		game.computer.aim(-0.8, 0.0)
		await t.wait(0.5)
		game.computer.request_photo()
		ok = await t.until(func() -> bool: return game.computer.photos().size() == 1, 4.0)
		t.check(ok, "сделал снимок")
	elif Net.my_id == 3:
		await at_step(2)
		me.teleport(game.cart.handle(1))
		await t.wait(0.4)
		Net.to_host("sv_grab", [1])
		ok = await t.until(func() -> bool: return me.pushing == 1, 4.0)
		t.check(ok, "взялся за тележку")
		ok = await t.push_to([Vector3(1.7, 0, 7.6), Vector3(1.2, 0, -1.0)], 0.8, 25.0)
		t.check(ok, "докатил: %s" % game.cart.global_position)
		await at_step(3)
		Net.to_host("sv_release")
		await t.wait(0.4)
		t.check(me.pushing == 0, "отпустил")
		Net.to_host("sv_lever", [3])
		ok = await t.until(func() -> bool: return game.shared[&"switches"][3], 4.0)
		t.check(ok, "перевёл стрелку")
		ok = await t.until(func() -> bool: return not me.info.alive, 10.0)
		t.check(ok, "погиб")
		ok = await t.until(func() -> bool: return me.spectating != 0, 12.0)
		t.check(ok, "наблюдает за игроком %s" % Net.player_name(me.spectating))
	await at_step(5, 60.0)
	if me.info.alive:
		Net.to_host("sv_computer", [false])
		me.teleport(Layout.SPAWNS[Net.my_id - 1])
		await t.wait(0.6)
		Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.RESULTS, 20.0)
	t.check(ok, "итоги: %s" % game.shared[&"summary"].get("why"))
	Net.to_host("sv_vote")
	ok = await t.until(func() -> bool: return game.phase() == Game.Phase.DAY, 20.0)
	t.check(ok and me.info.alive, "наступил день, я жив")
	# Хост ушёл — всех возвращает в меню.
	ok = await t.until(func() -> bool: return t.main.game == null, 20.0)
	t.check(ok and t.main.menu.visible, "хост вышел — вернулся в меню: «%s»" % t.main.menu._message)
