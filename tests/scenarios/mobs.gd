extends Node
## Существа: заметило, погналось, ударило, испугалось вспышки, капкан, дробовик, ночная тварь и свет.
var t: Node
var game: Game


func mine() -> MineBrain: return game.creatures.brain(Rules.Mob.MINE)
func yard() -> YardBrain: return game.creatures.brain(Rules.Mob.YARD)


func put_player(p: Vector3) -> void:
	game.me.teleport(p)
	game.me.info.pos = p


## part=mine — только шахта, part=yard — только поверхность, без part — всё подряд.
func run_host() -> void:
	var part: String = t.o.get("part", "")
	await t.wait(0.6)
	if part != "yard":
		await run_mine()
	if part != "mine":
		await run_yard()


func run_mine() -> void:
	var me := game.me
	# Ночную тварь пока держим в покое.
	yard().calm = 9999.0
	var b := mine()
	t.check(b.pos.distance_to(Vector3(0, -24, -262)) < 40.0, "шахтное существо появилось в гнезде: %s" % b.pos)
	var from := b.pos
	await t.wait(9.0)
	t.check(b.pos.distance_to(from) > 1.0, "оно бродит: ушло на %.1f м, состояние %s" % [b.pos.distance_to(from), b.state])
	# Игрок рядом в прямой видимости.
	b.pos = Vector3(0, -24, -262); b.clear_path(); b.mob.apply(b.pos, 0, 0, 0); b.mob.snap()
	b.set_state(&"wander")
	put_player(Vector3(0.0, -23.6, -252))
	me.info.hp = 100.0
	var ok: bool = await t.until(func() -> bool: return b.state == &"spot", 8.0)
	t.check(ok, "заметило игрока, который стоит в 10 м")
	ok = await t.until(func() -> bool: return me.info.hp < 100.0, 12.0)
	t.check(ok, "догнало и ударило: здоровье %d" % int(me.info.hp))
	# Снимок: камера на тележке смотрит на существо.
	me.info.hp = 100.0
	game.cart.place([Cart.Mode.RAIL, 11, 24.0, 1, Vector3.ZERO, 0.0, 0.0])
	b.set_state(&"hunt"); b.target_id = 1
	put_player(game.cart.global_position + Vector3(0, 0.3, 3.0))
	b.pos = game.cart.global_position + Vector3(0, 0, -7.0); b.clear_path(); b.mob.apply(b.pos, 0, 1, 0); b.mob.snap()
	game.share(&"operator", 1)
	await t.wait(0.35)
	var c := game.cart
	var to := b.mob.chest() - c.pan.global_position
	var local := c.global_basis.inverse() * to
	game.computer.aim(-(atan2(-local.x, -local.z) - c.cam_yaw), 0.0)
	var before := b.pos
	game.computer.request_photo()
	await t.wait(0.1)
	var p: Dictionary = game.computer.photos().back() if not game.computer.photos().is_empty() else {}
	t.check(not p.is_empty() and int(p["value"]) > 300, "снимок с %.1f м стоит %s" % [p.get("dist", 0.0), Rules.money(p.get("value", 0))])
	t.check(b.state == &"scared", "вспышка напугала существо: %s" % b.state)
	await t.until(func() -> bool: return b.state == &"hide", 30.0)
	t.check(b.pos.distance_to(before) > 45.0, "убежало на %.0f м и прячется" % b.pos.distance_to(before))
	t.check(int(me.info.hp) == 100, "после вспышки никого не ударило")
	ok = await t.until(func() -> bool: return b.state == &"wander", 30.0)
	t.check(ok, "снова вышло бродить")
	game.share(&"operator", 0)
	# Капкан.
	b.pos = Vector3(0, -24, -262); b.clear_path()
	put_player(Vector3(0.0, -23.6, -250.5))
	me.info.traps = 1
	Net.to_host("sv_place_trap", [game.items.ground(Vector3(0, -23.6, -253.5)), 0.0])
	t.check(game.items.traps.size() == 1 and me.info.traps == 0, "капкан стоит")
	b.target_id = 1; b.set_state(&"hunt")
	ok = await t.until(func() -> bool: return b.state == &"stun", 8.0)
	t.check(ok, "существо попалось в капкан")
	var clock := game.time_left
	await t.until(func() -> bool: return b.state != &"stun", 6.0)
	t.check(absf(clock - game.time_left - 3.0) < 0.3, "обезврежено на %.1f с" % (clock - game.time_left))
	# Дробовик.
	me.info.shotgun = true; me.info.loaded = 2; me.info.hp = 100.0
	b.pos = Vector3(0, -24, -264); b.clear_path(); b.set_state(&"hunt"); b.target_id = 1
	b.mob.apply(b.pos, 0, 1, 0); b.mob.snap()
	await t.wait(0.15)
	me.held = PlayerInfo.HAND_GUN
	var aim := b.mob.chest() - me.camera.global_position
	me.yaw = atan2(-aim.x, -aim.z); me.pitch = asin(aim.normalized().y)
	await t.wait(0.1)
	me.use_held()
	await t.wait(0.05)
	t.check(b.state == &"stun" and me.info.loaded == 1, "выстрел с %.0f м остановил существо, в стволах %d" % [aim.length(), me.info.loaded])
	me.info.shells = 2
	me.start_reload()
	await t.wait(Rules.RELOAD_SECONDS + 0.2)
	t.check(me.info.loaded == 2 and me.info.shells == 1, "перезарядил: %d + %d" % [me.info.loaded, me.info.shells])


## Наверху, у кустов.
func run_yard() -> void:
	var me := game.me
	var ok := false
	var b := mine()
	b.set_state(&"hide"); b._hide = 9999.0
	var y := yard()
	put_player(Vector3(8, 0.3, -2))
	me.info.hp = 100.0
	y.calm = 0.0
	y.pos = y.bush_pos(1); y.clear_path(); y.set_state(&"lurk")
	ok = await t.until(func() -> bool: return me.info.hp < 100.0, 15.0)
	t.check(ok, "ночная тварь выскочила из куста и ударила: здоровье %d" % int(me.info.hp))
	await t.wait(0.3)
	ok = await t.until(func() -> bool: return y.state == &"lurk", 20.0)
	t.check(ok, "и снова спряталась в кусты")
	# В освещённой будке безопасно.
	put_player(Layout.SPAWNS[0])
	me.info.hp = 100.0
	y.calm = 0.0
	y.pos = y.bush_pos(0); y.clear_path(); y.set_state(&"lurk")
	await t.wait(20.0)
	t.check(int(me.info.hp) == 100 and not Layout.in_booth(y.pos), "пока в будке горит свет, внутрь не заходит")
	Net.to_host("sv_light")
	t.check(not game.world.booth.is_lit(), "свет выключен")
	y.calm = 0.0
	y.visit_in = 0.0
	ok = await t.until(func() -> bool: return Layout.in_booth(y.pos), 50.0)
	t.check(ok, "без света зашла в будку")
	ok = await t.until(func() -> bool: return me.info.hp < 100.0, 8.0)
	t.check(ok, "и ударила: здоровье %d" % int(me.info.hp))
	# Свет снова включили — убегает.
	await t.until(func() -> bool: return y.state == &"lurk", 20.0)
	y.calm = 0.0
	y.visit_in = 0.0
	ok = await t.until(func() -> bool: return Layout.in_booth(y.pos), 50.0)
	Net.to_host("sv_light")
	ok = ok and await t.until(func() -> bool: return y.state in [&"scared", &"retreat"], 2.0)
	t.check(ok, "включили свет — убежала: %s" % y.state)
