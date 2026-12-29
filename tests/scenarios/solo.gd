extends Node
## Один игрок проходит всё по очереди: вещи, компьютер, тележка, рельсы, стрелки.
var t: Node
var game: Game


func run_host() -> void:
	var me := game.me
	await t.wait(0.5)
	t.check(game.phase() == Game.Phase.NIGHT, "идёт ночь, на часах %s" % game.clock_text())
	t.check(game.items.pickups.size() == 6, "на стене 6 фонариков")
	t.check(Layout.in_booth(me.global_position) and me.is_on_floor(), "игрок стоит в будке: %s" % me.global_position)
	t.check(game.creatures.present().size() == 2, "оба существа в мире")
	# Фонарик.
	Net.to_host("sv_pick", [game.items.pickups.keys()[0]])
	t.check(me.info.flashlight and game.items.pickups.size() == 5, "фонарик взят")
	me.toggle_light()
	await t.wait(0.2)
	t.check(me.flashlight.visible, "фонарик светит")
	# Компьютер.
	Net.to_host("sv_computer", [true])
	await t.wait(0.8)
	t.check(game.computer.operating() and me.at_desk and me.busy, "сел за компьютер")
	t.check(game.computer.online(), "тележка в будке — интернет есть")
	game.computer.request_photo()
	await t.wait(0.2)
	t.check(game.computer.photos().size() == 1 and game.computer.total() == 0, "пустой снимок занял память и ничего не стоит")
	game.computer.request_photo()
	await t.wait(0.2)
	t.check(game.computer.photos().size() == 1, "второй снимок сразу не сделать")
	Net.to_host("sv_delete", [game.computer.photos()[0]["id"]])
	t.check(game.computer.photos().is_empty(), "снимок удалён")
	# Магазин: денег на старте хватает не на всё.
	Net.to_host("sv_order", ["shotgun"])
	t.check(game.shared[&"orders"].is_empty(), "дробовик без денег не заказать")
	Net.to_host("sv_computer", [false])
	await t.wait(0.6)
	t.check(not me.at_desk and not me.busy, "встал из-за компьютера")
	# Тележка до рельсов.
	me.teleport(game.cart.handle(1))
	Net.to_host("sv_grab", [1])
	await t.wait(0.2)
	t.check(me.pushing == 1, "взялся за тележку")
	var clock := game.time_left
	var ok: bool = await t.push_to([Vector3(1.7, 0, 7.6), Vector3(1.2, 0, 0), Vector3(0.1, 0, -13), Vector3(0, 0, -24)], 0.8, 40.0)
	t.check(ok and game.cart.mode == Cart.Mode.RAIL, "тележка на рельсах у входа (%d с)" % int(clock - game.time_left))
	t.check(not game.computer.online(), "тележка уехала — интернета нет")
	# Вниз до первой развилки и дальше к складу.
	Net.to_host("sv_lever", [0])
	t.check(game.shared[&"switches"][0] == true, "стрелка у первой развилки переведена направо")
	me.autopilot = {"move": Vector2(0, 1)}
	clock = game.time_left
	await t.until(func() -> bool: return game.cart.edge == 2, 60.0)
	t.check(game.cart.edge == 2, "после развилки тележка поехала направо, к складу (%d с в пути)" % int(clock - game.time_left))
	Net.to_host("sv_lever", [0])
	t.check(game.shared[&"switches"][0] == true, "под тележкой стрелку не перевести")
	await t.until(func() -> bool: return game.cart.s > 8.0, 10.0)
	me.autopilot = {"move": Vector2.ZERO}
	await t.wait(0.5)
	t.check(me.global_position.distance_to(game.cart.global_position) < 2.2, "игрок держится за тележкой: %.2f м" % me.global_position.distance_to(game.cart.global_position))
	Net.to_host("sv_release")
	await t.wait(0.5)
	t.check(me.pushing == 0 and me.is_on_floor(), "отпустил тележку и стоит на полу")
	# Обратно наверх.
	me.teleport(game.cart.handle(-1))
	Net.to_host("sv_grab", [-1])
	await t.wait(0.2)
	me.autopilot = {"move": Vector2(0, 1), "run": true}
	clock = game.time_left
	await t.until(func() -> bool: return game.cart.mode == Cart.Mode.FREE, 80.0)
	t.check(game.cart.mode == Cart.Mode.FREE, "выкатил тележку обратно на поверхность (%d с)" % int(clock - game.time_left))
	ok = await push_back([Vector3(0.6, 0, -10), Vector3(1.5, 0, 0), Vector3(1.7, 0, 7.0), Vector3(1.7, 0, 12.4)])
	t.check(ok and game.computer.online(), "тележка вернулась в будку, интернет снова есть: %s" % game.cart.global_position)
	Net.to_host("sv_release")


## Тянем спереди: тележка едет за игроком в сторону взгляда.
func push_back(points: Array) -> bool:
	var me := game.me
	for p: Vector3 in points:
		var time := 0.0
		while true:
			var d := p - game.cart.global_position
			d.y = 0.0
			if d.length() < 0.8:
				break
			me.yaw = atan2(-d.x, -d.z)
			me.autopilot = {"move": Vector2(0, 1)}
			await get_tree().process_frame
			time += get_process_delta_time()
			if time > 40.0 or me.pushing == 0:
				return false
	me.autopilot = {"move": Vector2.ZERO}
	return true
