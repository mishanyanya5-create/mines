extends Node
## Буря и ремонт вдвоём: tests/duo.sh storm:panels|antenna|saw ПОРТ, одному — storm:days, storm:alone,
## storm:chance (приходит ли буря как повезёт) и storm:news (где и когда пишут о поломках).
var t: Node
var game: Game
var part := ""

func _enter_tree() -> void: part = str(t.o.get("part", ""))
func step(n: int) -> void: game.share(&"step", n)
func at_step(n: int, sec := 40.0) -> bool:
	return await t.until(func() -> bool: return int(game.shared.get(&"step", 0)) >= n, sec)


func calm_mobs() -> void:
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.calm = 9999.0; y.visit_in = 9999.0
	var b: MineBrain = game.creatures.brain(Rules.Mob.MINE)
	b.set_state(&"hide"); b._hide = 9999.0; b.guise_in = 9999.0


func look(p: Vector3) -> void:
	var d := p - game.me.camera.global_position
	game.me.yaw = atan2(-d.x, -d.z)
	game.me.pitch = atan2(d.y, Vector2(d.x, d.z).length())


## Навести взгляд на предмет и нажать E, как это делает игрок.
func use(node: Node3D, action: StringName) -> bool:
	var me := game.me
	me.autopilot = {"move": Vector2.ZERO}
	for i in 12:
		look(node.global_position)
		await get_tree().process_frame
	var seen := me.target != null and me.target.action == action
	if not seen:
		t.say("не навёлся на %s: %s, до него %.2f м" % [action, me.target.action if me.target else "пусто", me.camera.global_position.distance_to(node.global_position)])
	me.autopilot = {"move": Vector2.ZERO, "interact": true}
	await t.wait(0.12)
	me.autopilot = {"move": Vector2.ZERO}
	await t.wait(0.12)
	return seen


func press_e() -> void:
	game.me.autopilot = {"move": Vector2.ZERO, "interact": true}
	await t.wait(0.12)
	game.me.autopilot = {"move": Vector2.ZERO}
	await t.wait(0.12)


## Щелчок или клавиша так, как их получает окно.
func mouse(p: Vector2, button := 0, down := true) -> void:
	var e: InputEventMouse
	if button > 0:
		var b := InputEventMouseButton.new()
		b.button_index = button
		b.pressed = down
		e = b
	else:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		e = m
	e.position = p; e.global_position = p
	# Последняя дорожка закрывает щиток, и отпустить кнопку уже не над чем.
	if game.hud.panel():
		game.hud.panel()._gui_input(e)


func fire() -> void:
	var e := InputEventAction.new()
	e.action = "fire"; e.pressed = true
	game.me._unhandled_input(e)


func kits() -> Array:
	return game.items.pickups.values().filter(func(d: Array) -> bool: return d[0] == "toolkit")


## Взять ближайший набор у стены.
func take_kit(i: int) -> void:
	var me := game.me
	me.teleport(Layout.toolkit_spot(i) + Vector3(0, 0.05, -1.1), PI)
	await t.wait(0.3)
	var id := -1
	for k: int in game.items.pickups:
		if game.items.pickups[k][0] == "toolkit" and (game.items.pickups[k][1] as Vector3).distance_to(Layout.toolkit_spot(i)) < 0.2:
			id = k
	if not t.check(id > 0, "набор номер %d стоит у стены" % (i + 1)): return
	var seen := await use(game.items._nodes[id], &"pickup")
	var ok: bool = await t.until(func() -> bool: return me.info.tools, 2.0)
	t.check(seen and ok, "взял набор инструментов")


func run_host() -> void:
	calm_mobs()
	await t.wait(0.4)
	match part:
		"days": await days()
		"chance": await chance()
		"news": await news()
		"alone": await alone()
		"late": await late_host()
		"climb": await climb_mob()
		"around": await around()
		_:
			t.check(await t.until(func() -> bool: return game.living().size() == 2, 15.0), "оба в игре")
			await call(part + "_host")
			step(99)
			await t.wait(1.0)


func run_client() -> void:
	await t.wait(0.3)
	await call(part + "_client")


# ================================================================ только кадры: WIN=1 tests/duo.sh storm:see ПОРТ shots=папка

func face(at: Vector3) -> void:
	for i in 12:
		var d := at - game.me.camera.global_position
		game.me.yaw = atan2(-d.x, -d.z)
		game.me.pitch = asin(d.normalized().y)
		await get_tree().process_frame
	await t.wait(0.5)


func see_host() -> void:
	var me := game.me
	t.give_light()
	me.info.tools = true
	game.storm.host_break("power")
	await t.wait(5.5)
	var c := Layout.panel_transform(0)
	var front := Vector3(0, 0, signf(c.origin.z - Layout.TRANSFORMER.z))
	me.teleport(c.origin + front * 2.6 + Vector3(0.9, 0.3, 0))
	await face(c.origin + Vector3(0, 1.1, 0))
	await t.shot("see_cabinet")
	me.select(PlayerInfo.HAND_TOOLS, true)
	me.teleport(c.origin + front * 1.6 + Vector3(0.0, 0.3, 0))
	await face(c.origin + Vector3(0, 1.0, 0))
	await t.shot("see_cabinet_tools")
	me.select(PlayerInfo.HAND_LIGHT, true)
	step(1)
	await t.wait(1.2)
	var a: Node3D = game.players[2].avatar
	me.teleport(a.global_position + Vector3(1.9, 0.2, -1.5))
	await face(a.global_position + Vector3(0, 0.9, 0))
	await t.shot("see_avatar_tools")
	t.check(game.world.booth.vote_count.text == "0 / 2", "на пульте видно, сколько игроков голосует: %s" % game.world.booth.vote_count.text)
	game.storm.host_fix("power", "Готово.")
	game.cart.place([Cart.Mode.RAIL, 0, 14.0, 1, Vector3.ZERO, 0.0, 0.0])
	me.light_on = false
	me.teleport(game.cart.global_transform * Vector3(1.9, 0.3, 1.5))
	for q: Array in [["see_lamp_front", 0.0, 0.0], ["see_lamp_left", 1.35, 0.1], ["see_lamp_back", 2.9, 0.15]]:
		game.cart.aim_lamp(q[1], q[2])
		await t.wait(0.6)
		await face(game.cart.global_transform * Vector3(0, 1.0, -0.6))
		await t.shot(q[0])
	me.light_on = true
	me.teleport(Layout.BOOTH + Vector3(0.1, 0.2, -0.6))
	for q: Array in [["see_memo", Layout.BOOTH + Vector3(-0.58, 1.58, -2.9)], ["see_kits", Layout.BOOTH + Vector3(1.70, 0.75, 2.8)]]:
		await face(q[1])
		await t.shot(q[0])


func see_client() -> void:
	var me := game.me
	me.info.tools = true
	t.give_light()
	await at_step(1)
	me.teleport(Layout.BOOTH + Vector3(-1.6, 0.2, 0.3))
	me.yaw = -0.5
	me.select(PlayerInfo.HAND_TOOLS, true)
	await at_step(99, 60.0)


# ================================================================ щитки

func scheme(i: int, sol: Array) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 100 + i
	return Wiring.make(r, sol)


## Ведёт дорожки мышью. only — сколько пар соединить.
func wire(i: int, only := 99) -> void:
	var sol := []
	scheme(i, sol)
	var p := game.hud.panel()
	for k in sol.size():
		if k >= only or p == null or p.finished: break
		if p.is_complete(k): continue
		var path: PackedInt32Array = sol[k]
		mouse(p.center_of(path[0]), MOUSE_BUTTON_LEFT, true)
		for c in path: mouse(p.center_of(c))
		mouse(p.center_of(path[-1]), MOUSE_BUTTON_LEFT, false)
		await get_tree().process_frame


func panels_host() -> void:
	var me := game.me
	game.storm.host_break("power")
	await t.wait(0.3)
	t.check(not game.shared[&"power"] and game.panels.list().size() == 2, "трансформатор сгорел, щитков %d — по числу игроков" % game.panels.list().size())
	var cab := game.world.cabinets
	t.check(cab[0].state == Cabinet.State.BROKEN and cab[1].state == Cabinet.State.BROKEN and cab[2].state == Cabinet.State.IDLE, "два щитка искрят, остальные целы")
	game.storm.host_begin_night()
	await t.wait(0.2)
	t.check(kits().size() == 2, "в будке %d набора инструментов" % kits().size())
	for i in 2: game.panels._pairs[i] = scheme(i, [])
	for i in 2:
		var empty := []
		for k in 15: empty.append(PackedInt32Array())
		game.panels._tracks[i] = empty
	var info := game.interactions.describe(cab[0].use)
	t.check(not info.get("ok", false) and "набор" in str(info.get("why")), "без набора: «%s»" % info.get("why"))
	info = game.interactions.describe(game.world.transformer.get_node("UseTransformer"))
	t.check(not info.get("ok", false), "просто перезапустить нельзя: «%s»" % info.get("why"))
	await t.shot("kits_none")
	me.teleport(Vector3(0.4, 0.15, 11.2), PI + 0.55)
	me.info.flashlight = true; me.light_on = true
	await t.wait(0.4)
	await t.shot("kits")
	await take_kit(0)
	me.select(PlayerInfo.HAND_TOOLS, true)
	me.teleport(Vector3(30, 0.4, 20.0), -PI / 2.0 - 0.1)
	await t.wait(0.7)
	await t.shot("kit_hand")
	step(1)
	me.teleport(game.panels.spot(0) + Vector3(0, 0.3, 0), PI)
	await t.wait(0.3)
	look(cab[0].use.global_position)
	await t.wait(0.3)
	await t.shot("cabinet")
	var seen := await use(cab[0].use, &"panel")
	t.check(seen and game.hud.panel() != null and me.task == &"panel" and me.busy, "щиток открыт")
	t.check(game.panels.list()[0][1] == 1 and cab[0].state == Cabinet.State.BUSY, "он занят игроком")
	await wire(0, 6)
	await t.wait(0.2)
	await t.shot("panel_part")
	var p := game.hud.panel()
	t.check(p.complete_count() == 6, "соединено %d из 15" % p.complete_count())
	# Перерезать чужую дорожку и стереть свою.
	var sol := []
	scheme(0, sol)
	mouse(p.center_of(sol[0][0]), MOUSE_BUTTON_RIGHT, true)
	t.check(p.complete_count() == 5, "правая кнопка стирает дорожку")
	# Удар сгоняет с места, но сделанное не пропадает.
	game.hurt(me.info, 10.0, Vector3(40, 0, 10), "Проверка")
	await t.wait(0.2)
	t.check(game.hud.panel() == null and me.task == &"" and game.panels.list()[0][1] == 0, "ударили — щиток закрылся")
	await use(cab[0].use, &"panel")
	p = game.hud.panel()
	t.check(p != null and p.complete_count() == 5, "открыл снова: %d дорожек на месте" % (p.complete_count() if p else -1))
	await wire(0)
	await t.wait(0.25)
	t.check(game.panels.list()[0][0] and me.task == &"" and cab[0].state == Cabinet.State.FIXED, "первый щиток починен")
	await t.shot("panel_done")
	t.check(not game.shared[&"power"] and game.broken("power"), "но света ещё нет: готово %d из 2" % game.panels.fixed_count())
	step(2)
	var ok: bool = await t.until(func() -> bool: return not game.broken("power"), 30.0)
	t.check(ok and game.shared[&"power"] and game.power.charge() > 99.0, "второй щиток починил гость: электричество есть, %.0f %%" % game.power.charge())
	t.check(cab[0].state == Cabinet.State.FIXED and game.world.transformer.working, "лампочки зелёные")


func panels_client() -> void:
	var me := game.me
	await at_step(1)
	t.check(game.world.cabinets[1].state == Cabinet.State.BROKEN, "гость видит сгоревший щиток")
	await take_kit(1)
	me.teleport(game.panels.spot(0) + Vector3(0, 0.3, 0.3), 0)
	await t.wait(0.4)
	await t.until(func() -> bool: return game.panels.list()[0][1] != 0, 10.0)
	var info := game.interactions.describe(game.world.cabinets[0].use)
	t.check(not info.get("ok", false), "чужой щиток занят: «%s»" % info.get("text"))
	me.teleport(Layout.panel_transform(0) * Vector3(0.6, 0.3, 2.6), 0)
	await t.wait(0.2)
	look(Layout.panel_transform(0) * Vector3(0, 1.2, 0.8))
	await t.wait(0.6)
	await t.shot("panel_mate")
	await at_step(2)
	me.teleport(game.panels.spot(1) + Vector3(0, 0.3, 0), PI)
	await t.wait(0.3)
	var seen := await use(game.world.cabinets[1].use, &"panel")
	t.check(await t.until(func() -> bool: return game.hud.panel() != null, 2.0) and seen, "гость открыл второй щиток")
	# Поддельные дорожки хост не примет.
	var fake := []
	for k in 15: fake.append(PackedInt32Array([game.hud.panel().pairs[k][0], game.hud.panel().pairs[k][1]]))
	game.panels.send(fake)
	await t.wait(0.3)
	t.check(game.broken("power") and not game.panels.list()[1][0], "подделка не прошла")
	await wire(1)
	var ok: bool = await t.until(func() -> bool: return not game.broken("power"), 3.0)
	t.check(ok and me.task == &"" and game.shared[&"power"], "гость соединил всё, электричество вернулось")
	await at_step(99)


# ================================================================ антенна

func climb() -> bool:
	var w := game.world.tower
	var way := []
	for p: Vector3 in [Vector3(-3.0, 0, 2.3), Vector3(-1.7, 0, 2.3), Vector3(2.3, 0, 2.3), Vector3(2.3, 0, -2.3), Vector3(-2.3, 0, -2.3), Vector3(-2.3, 0, -0.6)]:
		way.append(w.at(p))
	return await t.walk_to(way, false, 0.35, 12.0)


## Щёлкает точно в зоне; на проверке номер miss — мимо.
func catch_moments(need: int, miss := -1) -> int:
	var a := game.antenna
	var seen := 0
	var last := -1
	var shots := 0
	var time := 0.0
	while game.broken("link") and time < 140.0 and (need < 0 or a.hits() < need):
		await get_tree().process_frame
		time += get_process_delta_time()
		if a.check.is_empty(): continue
		if int(a.check["id"]) != last:
			last = a.check["id"]
			seen += 1
		if a.check["done"]: continue
		var k := a.needle() - float(a.check["zone"])
		if seen == miss:
			if a.needle() > 0.05: fire()
			continue
		if k > Antenna.ZONE * 0.35:
			if shots == 0:
				shots = 1
				await t.shot("check")
			fire()
	return seen


func antenna_host() -> void:
	var me := game.me
	var a := game.antenna
	var tower := game.world.tower
	me.info.tools = true
	me.info.flashlight = true; me.light_on = true
	game.players[2].tools = true; game.players[2].flashlight = true
	game.push_player(game.players[2]); game.push_player(me.info)
	game.storm.host_break("link")
	await t.wait(0.4)
	t.check(tower.broken and tower.torn.visible and not tower.antenna.visible, "антенну сорвало")
	t.check(not game.computer.linked(), "компьютер не видит камеру")
	# Без связи ни снимка, ни поворота.
	me.teleport(Layout.OPERATOR_SPOT)
	await t.wait(0.3)
	Net.to_host("sv_computer", [true])
	await t.until(func() -> bool: return me.at_desk, 3.0)
	await t.wait(1.2)
	await t.shot("no_signal")
	var yaw := game.cart.cam_yaw
	game.computer.aim(0.5, 0.0)
	game.computer.sv_photo(1, 0, 0, 1)
	t.check(game.computer.photos().is_empty() and game.cart.cam_yaw == yaw, "камеру не повернуть и снимок не сделать")
	t.check(game.computer.online(), "но интернет работает")
	var home: Array = game.cart.pack()
	game.cart.place([Cart.Mode.RAIL, 0, 5.0, 1, Vector3.ZERO, 0.0, 0.0])
	t.check(game.voice.linked(), "и рация через тележку тоже")
	game.cart.place(home)
	Net.to_host("sv_computer", [false])
	await t.wait(0.3)
	# Подъём по лестнице ногами.
	me.teleport(tower.at(Vector3(-4.2, 0.3, 2.3)))
	await t.wait(0.4)
	var ok := await climb()
	t.check(ok and me.global_position.y > 7.0, "поднялся на вышку пешком: высота %.1f м" % me.global_position.y)
	var info := game.interactions.describe(tower.get_node("UseHold"))
	t.check(info.get("ok", false), "«%s»" % info.get("text"))
	me.teleport(tower.at(Vector3(1.9, 7.4, 1.3)))
	await t.wait(0.3)
	var seen := await use(tower.get_node("UseHold"), &"hold")
	t.check(seen and me.task == &"antenna" and a.role(1) == &"hold", "взялся держать антенну")
	await t.wait(0.7)
	t.check(tower.antenna.visible and not a.working(), "новая антенна в руках, без сварщика дело стоит")
	await t.shot("hold_wait")
	step(1)
	ok = await t.until(func() -> bool: return a.working(), 30.0)
	t.check(ok, "гость встал варить")
	await t.wait(1.0)
	look(tower.at(Vector3(0.5, 8.4, 0.2)))
	await t.wait(0.3)
	await t.shot("hold")
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.calm = 100.0
	var began := game.time_left
	var n := await catch_moments(-1)
	t.check(not game.broken("link") and a.hits() == 7, "антенна приварена за %d проверок: %.0f с" % [n, began - game.time_left])
	t.check(n == 8, "одну гость промазал, и она не засчиталась")
	t.check(y.calm < 100.0 - (began - game.time_left) - 8.0, "на хлопок тварь насторожилась: осталось %.0f с покоя" % y.calm)
	t.check((began - game.time_left) / n > 8.5, "проверки идут раз в %.1f с" % ((began - game.time_left) / n))
	await t.wait(0.3)
	t.check(me.task == &"" and game.computer.linked() and tower.antenna.visible and not tower.broken, "связь с камерой есть, руки свободны")
	await t.wait(0.5)
	await t.shot("antenna_done")


func antenna_client() -> void:
	var me := game.me
	await at_step(1)
	var tower := game.world.tower
	t.check(tower.broken and game.players[1].avatar != null, "гость видит сорванную антенну")
	me.teleport(tower.at(Vector3(-4.2, 0.3, 2.3)))
	await t.wait(0.4)
	t.check(await climb(), "гость поднялся на вышку")
	me.teleport(tower.at(Vector3(2.0, 7.4, -0.3)))
	await t.wait(0.3)
	look(tower.at(Vector3(0.6, 8.3, 1.0)))
	await t.wait(0.5)
	await t.shot("hold_mate")
	var seen := await use(tower.get_node("UseWeld"), &"weld")
	t.check(await t.until(func() -> bool: return me.task == &"antenna", 2.0) and seen, "гость взялся приваривать")
	await t.wait(0.8)
	await t.shot("weld")
	await catch_moments(-1, 3)
	t.check(await t.until(func() -> bool: return me.task == &"", 3.0) and game.computer.linked(), "гость: антенна на месте")
	await at_step(99)


# ================================================================ пила

## Пилит: свой ход тянет, в чужой отпускает. Скорость — середина зелёной зоны.
func do_saw(sec: float, until_cut := 2.0) -> void:
	var s := game.sawing
	var time := 0.0
	while game.broken("tree") and time < sec and s.cut() < until_cut:
		await get_tree().process_frame
		var d := get_process_delta_time()
		time += d
		if s.data()[&"jam"]:
			if fmod(time, 0.5) < d: fire()
			continue
		var z := s.zone()
		var v := (z.x + z.y) * 0.5
		if s.my_turn():
			s.on_mouse(Vector2(0, v * d) if int(s.data()[&"turn"]) == s.side(Net.my_id) else Vector2(0, -v * d))
		else:
			s.on_mouse(Vector2(0, -v * 0.4 * d))


func saw_host() -> void:
	var me := game.me
	var s := game.sawing
	var tree := game.world.tree
	me.info.tools = true; me.info.flashlight = true; me.light_on = true
	game.players[2].tools = true; game.players[2].flashlight = true
	game.push_player(game.players[2]); game.push_player(me.info)
	# Стоим там, куда упадёт ель.
	me.teleport(Vector3(-1.2, 0.6, -31.0), 0.6)
	await t.wait(0.3)
	t.check(FallenTree.under(me.global_position), "игрок стоит на пути ствола")
	game.storm.host_break("tree")
	await t.wait(0.9)
	await t.shot("tree_falling")
	var ok: bool = await t.until(func() -> bool: return tree.state == FallenTree.State.LYING, 4.0)
	await t.wait(0.1)
	t.check(ok and not FallenTree.under(me.global_position), "ель упала, игрок отскочил: %s" % me.global_position)
	# Вход закрыт и пешком, и на тележке.
	for x: float in [0.0, 1.3, -1.6]:
		me.teleport(Vector3(x, 0.4, -27.5))
		await t.wait(0.15)
		await t.walk_to([Vector3(x, 0, -30), Vector3(0, 0, -36), Vector3(0, 0, -42)], true, 0.5, 3.0)
		t.check(me.global_position.z > -36.0, "через вход не пройти: остановился на z %.1f" % me.global_position.z)
	game.cart.place([Cart.Mode.RAIL, 0, 5.0, 1, Vector3.ZERO, 0.0, 0.0])
	me.teleport(game.cart.handle(1) + Vector3(0, 0.2, 0.3))
	await t.wait(0.3)
	Net.to_host("sv_grab", [1])
	await t.wait(0.3)
	me.yaw = 0.0
	me.autopilot = {"move": Vector2(0, 1)}
	await t.wait(4.0)
	me.autopilot = {"move": Vector2.ZERO}
	t.check(absf(game.cart.s - Layout.TREE_RAIL_LIMIT) < 0.1 and game.cart.edge == 0, "тележка упёрлась в ель: s = %.2f" % game.cart.s)
	await t.shot("tree_cart")
	await press_e()
	game.cart.place([Cart.Mode.RAIL, 0, 1.0, 1, Vector3.ZERO, 0.0, 0.0])
	# За пилу.
	me.teleport(FallenTree.stand_at(1) + Vector3(0.5, 0.6, 0.6))
	await t.wait(0.4)
	var seen := await use(tree.get_node("UseEast"), &"saw")
	t.check(seen and me.task == &"saw" and s.side(1) == 1, "хост взялся за пилу с востока")
	await t.wait(0.8)
	t.check(not s.working(), "одному не пилить: нужен напарник")
	await t.shot("saw_wait")
	step(1)
	ok = await t.until(func() -> bool: return s.working(), 30.0)
	t.check(ok, "гость взялся с другой стороны")
	await t.wait(0.4)
	var began := game.time_left
	await do_saw(20.0, 0.10)
	await t.shot("saw_cut")
	t.check(s.cut() >= 0.10, "пропил %d %% за %.0f с, ритм %d" % [int(s.cut() * 100), began - game.time_left, int(s.data()[&"beat"])])
	# Рывок закусывает полотно.
	step(2)
	await t.until(func() -> bool: return s.my_turn(), 4.0)
	var depth := s.cut()
	for i in 60:
		s.on_mouse(Vector2(0, 11.0 * get_process_delta_time()))
		await get_tree().process_frame
		if s.data()[&"jam"]: break
	t.check(s.data()[&"jam"] and int(s.data()[&"beat"]) == 0, "рванул — полотно закусило, ритм сбит")
	await t.wait(0.2)
	await t.shot("saw_jam")
	fire()
	await t.wait(1.2)
	t.check(s.data()[&"jam"], "один не высвободит")
	step(3)
	ok = false
	for i in 40:
		fire()
		await t.wait(0.2)
		if not s.data()[&"jam"]:
			ok = true
			break
	t.check(ok and absf(s.cut() - depth) < 0.05, "дёрнули вместе — пила свободна")
	await do_saw(30.0, 0.35)
	await t.shot("saw_knot")
	t.check(Sawing.in_knot(s.cut()), "дошли до сучка: %d %%" % int(s.cut() * 100))
	await do_saw(90.0)
	t.check(not game.broken("tree"), "ель распилена за %.0f с" % (began - game.time_left))
	await t.wait(1.0)
	await t.shot("tree_open")
	ok = await t.until(func() -> bool: return tree.state == FallenTree.State.CLEARED, 5.0)
	t.check(ok and me.task == &"" and game.cart.gate == INF, "крона скатилась, путь открыт")
	me.teleport(Vector3(1.2, 0.4, -25.0))
	await t.wait(0.3)
	ok = await t.walk_to([Vector3(0.9, 0, -33), Vector3(0.6, 0, -44)], true, 0.6, 8.0)
	t.check(ok, "в шахту можно войти: z %.1f" % me.global_position.z)
	var last := game.world.rails.length(0)
	game.cart.place([Cart.Mode.RAIL, 0, last - 3.0, 1, Vector3.ZERO, 0.0, 0.0])
	me.teleport(game.cart.handle(1) + Vector3(0, 0.2, 0.0))
	await t.wait(0.3)
	Net.to_host("sv_grab", [1])
	await t.wait(0.3)
	me.autopilot = {"move": Vector2(0, 1)}
	ok = await t.until(func() -> bool: return game.cart.edge != 0, 6.0)
	me.autopilot = {"move": Vector2.ZERO}
	t.check(ok, "тележка проезжает первую развилку: путь %d" % game.cart.edge)


func saw_client() -> void:
	var me := game.me
	await at_step(1, 60.0)
	var tree := game.world.tree
	t.check(tree.state == FallenTree.State.LYING, "гость видит упавшую ель")
	# Обойти комель пешком: с запада к пиле.
	me.teleport(Vector3(-1.5, 0.6, -22.5))
	await t.wait(0.3)
	var ok: bool = await t.walk_to([Vector3(-5.2, 0, -21.6), Vector3(-7.6, 0, -24.6), Vector3(-5.6, 0, -29.6)], false, 0.6, 12.0)
	t.check(ok, "гость обошёл корни пешком")
	look(tree.handle(1).origin)
	await t.wait(0.4)
	await t.shot("saw_mate")
	var seen := await use(tree.get_node("UseWest"), &"saw")
	t.check(await t.until(func() -> bool: return me.task == &"saw", 2.0) and seen, "гость взялся за пилу с запада")
	while int(game.shared.get(&"step", 0)) < 2:
		await do_saw(0.2)
	await t.wait(0.5)
	await t.shot("saw_west")
	await at_step(3)
	await do_saw(130.0)
	t.check(not game.broken("tree"), "гость: ствол перепилен")
	await t.wait(3.2)
	t.check(tree.state == FallenTree.State.CLEARED and me.task == &"", "гость: вход открыт")
	await at_step(99)


# ================================================================ дни и поломки

func quick_day(chance_of_storm := 1.0) -> void:
	Rules.storm_chance = chance_of_storm
	Rules.storm_clouds = Vector2(1.0, 1.0); Rules.storm_strike = Vector2(1.5, 1.5); Rules.storm_rest = Vector2(1.5, 1.5)


# ================================================================ как повезёт

func chance() -> void:
	t.check(is_equal_approx(Rules.storm_chance, 0.5), "шанс бури на день: %d %%" % int(Rules.storm_chance * 100.0))
	# Четыре тысячи рассветов подряд: какая доля с бурей и помнит ли день о вчерашнем.
	var n := 4000
	var came := 0
	var after := {true: [0, 0], false: [0, 0]}
	var was := false
	for i in n:
		game.storm.host_begin_day()
		var now := game.storm._stage != Storm.Stage.DONE
		came += int(now)
		if i > 0:
			after[was][0] += 1
			after[was][1] += int(now)
		was = now
	var share := 100.0 * came / n
	t.check(absf(share - 50.0) < 4.0, "из %d дней буря пришла в %.1f %%" % [n, share])
	for k: bool in after:
		var p: float = 100.0 * after[k][1] / after[k][0]
		t.check(absf(p - 50.0) < 6.0, "назавтра после дня %s — в %.1f %%" % ["с бурей" if k else "без бури", p])
	game.storm._stage = Storm.Stage.DONE
	# Теперь по-настоящему: четырнадцать дней от рассвета до ночи.
	quick_day(0.5)
	var heard: Array[String] = []
	game.said.connect(func(s: String) -> void: heard.append(s))
	var wrong: Array[String] = []
	var seen := ""
	for day in 14:
		game._end_night("Проверка")
		await t.wait(0.1)
		heard.clear()
		game._begin_day()
		var due := game.storm._stage != Storm.Stage.DONE
		seen += "б" if due else "·"
		var skip := day % 5 == 4
		if not skip: await t.wait(3.2)
		var level := int(game.shared[&"storm"])
		var warned := heard.any(func(s: String) -> bool: return s.begins_with("Надвигается буря"))
		if not skip and (warned != due or (level > 0) != due): wrong.append("день %d: ждали бурю %s, тучи %d, предупреждение %s" % [day, due, level, warned])
		game._begin_night()
		await t.wait(0.3)
		var broke := (game.shared[&"broken"] as Dictionary).size()
		if broke != int(due): wrong.append("день %d: буря %s, поломок %d" % [day, due, broke])
		if kits().size() != int(due): wrong.append("день %d: буря %s, наборов %d" % [day, due, kits().size()])
		if (game.hud._center_news.text != "") != due: wrong.append("день %d: буря %s, а в заголовке «%s»" % [day, due, game.hud._center_news.text])
		for k: String in (game.shared[&"broken"] as Dictionary).keys(): game.storm.host_fix(k, "")
		calm_mobs()
		await t.wait(0.2)
	t.check(wrong.is_empty(), "14 дней, буря в %d из них (%s): сломано и рассказано ровно тогда%s" % [seen.count("б"), seen, "" if wrong.is_empty() else ". " + "; ".join(wrong)])
	t.check(seen.count("б") in range(1, 14), "бывают дни и с бурей, и без неё")


# ================================================================ где и когда пишут о поломках

## Слова, которые выдали бы поломку.
const SPOILERS: Array[String] = ["щит", "антенн", " ель", " ели ", "ствол", "вход", "электрич", "трансформ", "слом", "лома", "почин", "чинить", "ремонт", "сорв", "сгор", "сожг", "связ", "сигнал", "инструмент"]


func spoiled(text: String) -> Array:
	return SPOILERS.filter(func(w: String) -> bool: return w in " " + text.to_lower())


## Надписи у всего, что может сломать буря.
func prompts() -> Array:
	var w := game.world
	return [w.cabinets[0].use, w.cabinets[1].use, w.tower.get_node("UseHold"), w.tower.get_node("UseWeld"),
		w.transformer.get_node("UseTransformer"), w.tree.get_node("UseWest")].map(func(u: Interactable) -> Dictionary: return game.interactions.describe(u))


func info_text() -> String:
	game.hud._refresh_info()
	return game.hud._info_text.text


func news() -> void:
	quick_day(0.0)
	var hud := game.hud
	var booth := game.world.booth
	var heard: Array[String] = []
	game.said.connect(func(s: String) -> void: heard.append(s))
	t.check(hud._center.text == "Ночь 1" and hud._center_news.text == "" and not hud._center_news.visible, "первая ночь: в заголовке нет поломок")
	await t.wait(0.6)
	await t.shot("news_night1")
	# Ясный день.
	game._end_night("Проверка"); await t.wait(0.2); game._begin_day()
	await t.wait(3.2)
	t.check(int(game.shared[&"storm"]) == 0 and game.shared[&"broken"].is_empty(), "ясный день: туч нет, всё цело")
	t.check(not heard.any(func(s: String) -> bool: return "буря" in s.to_lower()), "и о буре ни слова")
	var whole := prompts()
	var calm_hint := hud._task_text()
	# Буря ломает всё сразу. Молнии — настоящие, как в игре.
	heard.clear()
	for i in 3:
		game.storm._strike(false)
		await t.wait(0.9)
	await t.wait(2.0)
	t.check(game.shared[&"broken"].size() == 3 and game.phase() == Game.Phase.DAY, "днём молнии сломали всё: %s" % ", ".join(game.shared[&"broken"].keys()))
	t.check(heard.is_empty(), "сообщений об этом днём нет%s" % ("" if heard.is_empty() else ": " + " / ".join(heard)))
	t.check(spoiled(hud._task_text()).is_empty(), "подсказка молчит: «%s»" % hud._task_text())
	t.check(not "лектричество" in info_text(), "в сведениях по Tab об электричестве ни слова")
	var now := prompts()
	t.check(str(now) == str(whole), "у щитков, вышки, трансформатора и ели надписи те же, что у целых")
	for d: Dictionary in now: t.say("      днём: «%s» — «%s»" % [d["text"], d.get("why", "")])
	for q: Array in [["компьютер", booth.get_node("UseComputer")], ["выключатель", booth.get_node("UseSwitch")]]:
		var d := game.interactions.describe(q[1])
		t.check(not d.get("ok", false) and spoiled(str(d["text"]) + str(d["why"])).is_empty(), "%s днём: «%s» — «%s»" % [q[0], d["text"], d["why"]])
	# Компьютер при живом электричестве, но без антенны: одни помехи.
	game.storm.host_fix("power", "Проверка.")
	heard.clear()
	clear_toasts()
	await sit(true)
	game.computer.request_photo()
	await t.wait(0.4)
	t.check(game.computer.operating() and game.computer.screen._no_signal.visible, "днём за компьютером: камеры нет, на экране помехи")
	t.check(heard.is_empty() and game.computer.screen._shoot.text == "СНИМОК" and game.computer.screen._shoot.disabled, "и ни слова почему")
	await t.shot("news_day_desk")
	# Ночь застала за компьютером: заголовок закрыт монитором, и новости приходят сообщением.
	heard.clear()
	game._begin_night()
	await t.wait(0.5)
	var over := toasts()
	t.check(over.any(func(s: String) -> bool: return Storm.NEWS["link"] in s and Storm.NEWS["tree"] in s), "сидящий за компьютером читает о поломках поверх монитора")
	t.check(heard.any(func(s: String) -> bool: return "наборы инструментов" in s), "и о наборах: «%s»" % (heard[0] if heard else ""))
	t.check(game.computer.screen._shoot.text == "НЕТ\nСВЯЗИ", "ночью на кнопке снимка: «%s»" % game.computer.screen._shoot.text.replace("\n", " "))
	await t.wait(1.2)
	await t.shot("news_night_desk")
	await sit(false)
	# Начало следующей ночи со всеми тремя бедами.
	game._end_night("Проверка"); await t.wait(0.2); game._begin_day(); await t.wait(0.3)
	game.storm.host_break("power")
	game.me.teleport(Layout.BOOTH + Vector3(1.2, 0.3, 0.2), -PI / 2.0)
	await t.wait(0.4)
	heard.clear()
	clear_toasts()
	game._begin_night()
	calm_mobs()
	await t.wait(0.4)
	t.check(hud._center.visible and hud._center_news.visible and hud._center_news.text.split("\n").size() == 3, "в начале ночи рассказано всё: «%s»" % hud._center_news.text.replace("\n", " / "))
	t.check(hud._phase_note > 10.0, "читать можно %.0f с" % hud._phase_note)
	t.check(hud._task_text() == "", "пока виден заголовок, подсказка его не повторяет")
	t.check("НЕТ" in info_text(), "по Tab видно, что электричества нет")
	await t.wait(1.8)
	await t.shot("news_night_all")
	t.check(not hud._center.get_global_rect().intersects(hud._center_news.get_global_rect()) and hud._center_news.get_global_rect().end.y < hud._root.size.y * 0.5, "строки не налезают ни друг на друга, ни на прицел")
	await t.until(func() -> bool: return hud._phase_note <= 0.0, 14.0)
	await t.wait(0.1)
	t.check(not hud._center.visible and not hud._center_news.visible, "заголовок погас")
	t.check(hud._task_text().split("\n").size() == 4, "теперь подсказка, как чинить (прошло %.0f с ночи): «%s»" % [Rules.night_seconds - game.time_left, hud._task_text().replace("\n", " / ")])
	await t.wait(0.7)
	await t.shot("news_night_hint")
	game.time_left = Rules.night_seconds - Rules.STORM_NEWS_SECONDS + 1.0
	t.check(hud._task_text() != "", "и на %.0f-й секунде тоже" % (Rules.STORM_NEWS_SECONDS - 1.0))
	game.time_left = Rules.night_seconds - Rules.STORM_NEWS_SECONDS - 0.5
	t.check(hud._task_text() == "", "начало ночи прошло — подсказки о поломках больше нет")
	await t.wait(0.7)
	t.check(not hud._task.visible, "и на экране её нет")
	await t.shot("news_night_later")
	for k: String in Storm.KINDS: game.storm.host_fix(k, "Починено.")
	await t.wait(0.7)
	t.check(hud._task_text() != "" and spoiled(hud._task_text()).is_empty(), "починили — обычные подсказки вернулись: «%s»" % hud._task_text())
	t.check(calm_hint != "", "днём без бури подсказка была: «%s»" % calm_hint)


# ---------------------------------------------------------------- то же глазами гостя: tests/duo.sh storm:told

func told_host() -> void:
	quick_day()
	game._end_night("Проверка"); await t.wait(0.3); game._begin_day()
	t.check(await t.until(func() -> bool: return game.any_broken(), 8.0), "днём буря сломала: %s" % ", ".join(game.shared[&"broken"].keys()))
	await t.wait(1.0)
	step(1)
	t.check(await t.until(func() -> bool: return game.shared[&"storm"] == 0, 20.0), "буря утихла")
	await t.wait(0.5)
	game._begin_night()
	calm_mobs()
	await t.wait(1.0)
	step(2)
	await t.wait(1.0)
	game.time_left = Rules.night_seconds - Rules.STORM_NEWS_SECONDS - 1.0
	Net.to_all("cl_time", [game.time_left])
	await t.wait(0.5)
	step(3)
	await t.wait(1.0)
	# День пропустили раньше бури: гость узнаёт о второй поломке там же, в начале ночи.
	game._end_night("Проверка"); await t.wait(0.3); game._begin_day(); await t.wait(0.5)
	game._begin_night()
	calm_mobs()
	await t.wait(1.0)
	t.check(game.shared[&"broken"].size() == 2, "день пропустили, буря взяла своё: %s" % ", ".join(game.shared[&"broken"].keys()))
	step(4)
	await t.wait(1.0)


func told_client() -> void:
	var hud := game.hud
	var heard: Array[String] = []
	game.said.connect(func(s: String) -> void: heard.append(s))
	await at_step(1)
	t.check(game.any_broken() and game.phase() == Game.Phase.DAY, "гость: днём сломалось: %s" % ", ".join(game.shared[&"broken"].keys()))
	t.check(heard.all(func(s: String) -> bool: return spoiled(s).is_empty()), "гостю об этом не пишут: %s" % str(heard))
	t.check(spoiled(hud._task_text()).is_empty(), "и подсказка молчит: «%s»" % hud._task_text())
	await at_step(2)
	var one := hud._center_news.text
	t.check(one == game.storm.news() and one != "" and hud._center_news.visible, "ночью гость читает: «%s»" % one)
	hud._phase_note = 0.0
	t.check(hud._task_text() == hud._repair_text(), "а после заголовка подсказку, как чинить")
	await at_step(3)
	t.check(hud._task_text() == "", "через полторы минуты подсказки у гостя нет")
	await at_step(4)
	t.check(hud._center_news.visible and hud._center_news.text.split("\n").size() == 2 and hud._phase_note > 5.0, "на вторую ночь — обе поломки: «%s»" % hud._center_news.text.replace("\n", " / "))
	await at_step(99)


func clear_toasts() -> void:
	for l in game.hud._toasts.get_children(): l.free()


func toasts() -> Array:
	return game.hud._toasts.get_children().map(func(l: Label) -> String: return l.text)


## Сесть за компьютер или встать из-за него.
func sit(on: bool) -> void:
	if on:
		game.me.teleport(Layout.OPERATOR_SPOT, PI)
		await t.wait(0.3)
	Net.to_host("sv_computer", [on])
	await t.wait(1.2)


func days() -> void:
	quick_day()
	t.check(game.shared[&"broken"].is_empty() and kits().is_empty(), "в первую ночь всё цело")
	var broke: Array[String] = []
	for day in 3:
		game._end_night("Проверка")
		await t.wait(0.2)
		game._begin_day()
		var was := (game.shared[&"broken"] as Dictionary).size()
		t.check(kits().is_empty() and not game.me.info.tools, "утром наборы убраны")
		if day == 2:
			# День пропустили до бури: сломалось всё равно.
			await t.wait(0.3)
			game._begin_night()
			await t.wait(0.2)
		else:
			t.check(await t.until(func() -> bool: return game.shared[&"storm"] == 1, 3.0) and game.world.weather != null, "собираются тучи")
			await t.wait(0.4)
			t.check(game.hud._task_text().begins_with("Надвигается буря"), "подсказка: «%s»" % game.hud._task_text())
			t.check(await t.until(func() -> bool: return game.shared[&"storm"] == 2, 4.0), "ударила молния")
			await t.wait(1.0)
			await t.shot("storm_day%d" % day)
		var now: Dictionary = game.shared[&"broken"]
		t.check(now.size() == was + 1, "сломалось ровно одно: %s" % ", ".join(now.keys()))
		for k: String in now:
			if not k in broke: broke.append(k)
		if day < 2:
			game.me.info.tools = true
			var why := game.panels.refusal(game.me.info)
			game.me.info.tools = false
			t.check("ночью" in why, "днём не починить: «%s»" % why)
			t.check(await t.until(func() -> bool: return game.shared[&"storm"] == 0, 20.0), "буря утихла")
			game._begin_night()
			await t.wait(0.2)
		t.check(kits().size() == 1, "ночью в будке %d набор — по числу игроков" % kits().size())
		t.say("в заголовке ночи: " + game.hud._center_news.text.replace("\n", " / "))
		calm_mobs()
	t.check(broke.size() == 3, "за три дня случились все три беды: %s" % ", ".join(broke))
	# Если ель досталась пропущенному дню, она падает уже в начале ночи.
	var down: bool = await t.until(func() -> bool: return game.world.tree.state == FallenTree.State.LYING, 4.0)
	t.check(not game.shared[&"power"] and down and game.world.tower.broken, "и все видны в мире")
	# Всё сломано — новая буря ничего не добавит. Починка чинит.
	game._end_night("Проверка"); await t.wait(0.1); game._begin_day()
	await t.until(func() -> bool: return game.shared[&"storm"] == 2, 6.0)
	t.check(game.shared[&"broken"].size() == 3, "четвёртой поломки не бывает")
	game._begin_night(); await t.wait(0.2)
	for k: String in ["power", "link", "tree"]: game.storm.host_fix(k, "Проверка: починено.")
	await t.wait(3.2)
	t.check(game.shared[&"power"] and game.world.tree.state == FallenTree.State.CLEARED and not game.world.tower.broken, "всё починено")
	game._end_night("Проверка"); await t.wait(0.1); game._begin_day(); await t.wait(0.1)
	t.check(game.world.tree.state == FallenTree.State.STANDING and game.sawing.cut() == 0.0, "утром на месте распиленной ели стоит новая")


## Последний выживший справляется в одиночку.
func alone() -> void:
	var me := game.me
	me.info.tools = true; me.info.flashlight = true; me.light_on = true
	game.push_player(me.info)
	t.check(game.repair_crew() == 1, "живой один — и рук нужно две")
	game.storm.host_break("tree")
	await t.wait(2.2)
	me.teleport(FallenTree.stand_at(-1) + Vector3(-0.4, 0.8, -0.2))
	await t.wait(0.4)
	await use(game.world.tree.get_node("UseWest"), &"saw")
	t.check(me.task == &"saw" and game.sawing.working() and game.sawing.solo(), "один взялся за двуручную пилу")
	var began := game.time_left
	await do_saw(2.0)
	await t.shot("saw_solo")
	await do_saw(120.0)
	t.check(not game.broken("tree"), "и перепилил ель за %.0f с" % (began - game.time_left))
	game.storm.host_break("link")
	await t.wait(0.3)
	me.teleport(game.world.tower.at(Vector3(2.0, 7.4, -0.3)))
	await t.wait(0.4)
	await use(game.world.tower.get_node("UseWeld"), &"weld")
	t.check(me.task == &"antenna" and game.antenna.working(), "один взялся за антенну")
	await catch_moments(2)
	t.check(game.antenna.hits() == 2, "моменты засчитываются")
	await press_e()
	t.check(me.task == &"" and game.antenna.workers().is_empty(), "E — отошёл")
	# Ночь кончилась — работа брошена, а сделанное осталось.
	await use(game.world.tower.get_node("UseWeld"), &"weld")
	t.check(me.task == &"antenna", "взялся снова: готово %d из 7" % game.antenna.hits())
	game._end_night("Проверка")
	await t.wait(0.6)
	t.check(me.task == &"" and game.antenna.hits() == 2, "ночь кончилась — отпустило, прогресс цел")


# ================================================================ тварь у мест ремонта

func put_mob(p: Vector3) -> YardBrain:
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.pos = p; y.clear_path(); y.mob.apply(p, 0, 0, 0); y.mob.snap()
	return y


## Достанет ли тварь того, кто чинит антенну наверху.
func climb_mob() -> void:
	var me := game.me
	me.info.tools = true
	game.storm.host_break("link")
	await t.wait(0.3)
	var tower := game.world.tower
	me.teleport(tower.at(Vector3(2.0, 7.4, -0.3)))
	await t.wait(0.4)
	await use(tower.get_node("UseWeld"), &"weld")
	t.check(me.task == &"antenna", "игрок варит антенну")
	var y := put_mob(tower.at(Vector3(-7.0, 0.0, 6.0)))
	y.target_id = 1; y.set_state(&"hunt"); y._chase = 60.0
	var time := 0.0
	var worst := 0.0
	while me.info.hp > 99.0 and time < 25.0:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
		var q := tower.global_transform.affine_inverse() * y.pos
		if absf(q.x) < 3.4 and absf(q.z) < 3.4: worst = maxf(worst, absf(y.pos.y - y.ground(y.pos)))
	t.check(me.info.hp < 99.0, "тварь поднялась по лестнице и ударила через %.1f с, высота %.1f м" % [time, y.pos.y])
	t.check(worst < 0.3, "по дороге не висела в воздухе: %.2f м" % worst)
	await t.wait(0.2)
	t.check(me.task == &"" and game.antenna.workers().is_empty(), "от удара руки сорвались")
	var ok: bool = await t.until(func() -> bool: return y.state == &"lurk", 20.0)
	t.check(ok and y.pos.y < 3.0, "ушла вниз, в кусты: высота %.1f м" % y.pos.y)


## Упавшую ель тварь обходит, а не проходит насквозь.
func around() -> void:
	var me := game.me
	game.storm.host_break("tree")
	await t.wait(2.4)
	for i in 30: await get_tree().physics_frame
	me.teleport(FallenTree.stand_at(-1) + Vector3(0, 0.8, 0))
	await t.wait(0.3)
	var y := put_mob(FallenTree.stand_at(1) + Vector3(1.5, 0.0, 2.0))
	y.target_id = 1; y.set_state(&"hunt"); y._chase = 60.0
	var time := 0.0
	var near := 99.0
	while me.info.hp > 99.0 and time < 20.0:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
		var d := y.pos - Layout.TREE_ROOT
		var along := Vector2(d.x, d.z).dot(Vector2(Layout.TREE_DIR.x, Layout.TREE_DIR.z).normalized())
		if along > 0.0 and along < 10.0: near = minf(near, absf(d.dot(Layout.tree_side())))
	t.check(me.info.hp < 99.0, "тварь обошла ель и ударила через %.1f с" % time)
	t.check(near > 0.5, "ближе %.2f м к оси ствола не подходила" % near)


# ================================================================ напарник вылетел посреди ремонта: what=power|link|tree

func quit_host() -> void:
	var me := game.me
	var what: String = t.o["what"]
	game.players[2].tools = true
	me.info.tools = true
	game.storm.host_break(what)
	await t.wait(3.0)
	for i in 30: await get_tree().physics_frame
	match what:
		"power":
			for i in 2:
				game.panels._pairs[i] = scheme(i, [])
				var empty := []
				for k in 15: empty.append(PackedInt32Array())
				game.panels._tracks[i] = empty
			me.teleport(game.panels.spot(0) + Vector3(0, 0.3, 0), 0)
			await t.wait(0.3)
			await use(game.world.cabinets[0].use, &"panel")
			t.check(game.hud.panel() != null, "хост открыл первый щиток")
		"link":
			me.teleport(game.world.tower.at(Vector3(2.0, 7.4, 1.3)))
			await t.wait(0.4)
			await use(game.world.tower.get_node("UseHold"), &"hold")
			if me.task != &"antenna": Net.to_host("sv_antenna", [&"hold"])
			await t.wait(0.2)
			t.check(me.task == &"antenna", "хост держит антенну")
		"tree":
			me.teleport(FallenTree.stand_at(1) + Vector3(0.5, 0.6, 0.6))
			await t.wait(0.4)
			await use(game.world.tree.get_node("UseEast"), &"saw")
			t.check(me.task == &"saw", "хост взялся за пилу")
	step(1)
	var busy := func() -> bool:
		match what:
			"power": return int(game.panels.list()[1][1]) == 2
			"link": return game.antenna.working()
		return game.sawing.working()
	t.check(await t.until(busy, 15.0), "гость занял второе место")
	await t.wait(0.5)
	step(2)
	t.check(await t.until(func() -> bool: return not game.players.has(2), 10.0), "гость вылетел")
	await t.wait(0.6)
	match what:
		"power":
			t.check(int(game.panels.list()[1][1]) == 0, "его щиток освободился")
			await wire(0)
			await t.wait(1.7)
			me.teleport(game.panels.spot(1) + Vector3(0, 0.3, 0), PI)
			await t.wait(0.3)
			await use(game.world.cabinets[1].use, &"panel")
			t.check(game.hud.panel() != null, "хост открыл щиток вылетевшего")
			await wire(1)
			await t.wait(0.4)
		"link":
			t.check(me.task == &"antenna" and game.antenna.workers().size() == 1 and game.antenna.working(), "хост не отпустил антенну и может доделать один")
			await catch_moments(2)
			t.check(game.antenna.hits() >= 2, "моменты засчитываются: %d" % game.antenna.hits())
			return
		"tree":
			t.check(me.task == &"saw" and game.sawing.workers().size() == 1 and game.sawing.working(), "хост остался у пилы и может пилить один")
			await do_saw(60.0)
	t.check(not game.broken(what), "починил один")


func quit_client() -> void:
	var me := game.me
	me.info.tools = true
	await at_step(1)
	match t.o["what"]:
		"power":
			me.teleport(game.panels.spot(1) + Vector3(0, 0.3, 0), PI)
			await t.wait(0.3)
			await use(game.world.cabinets[1].use, &"panel")
		"link":
			me.teleport(game.world.tower.at(Vector3(2.0, 7.4, -0.3)))
			await t.wait(0.4)
			await use(game.world.tower.get_node("UseWeld"), &"weld")
		"tree":
			me.teleport(FallenTree.stand_at(-1) + Vector3(0, 0.8, 0))
			await t.wait(0.4)
			await use(game.world.tree.get_node("UseWest"), &"saw")
	await at_step(2)


# ================================================================ опоздавший

func late_host() -> void:
	var s := game.sawing
	game.storm.host_break("tree"); game.storm.host_break("link"); game.storm.host_break("power")
	await t.wait(2.4)
	game.storm.host_begin_night()
	s._change({&"cut": 0.4})
	game.antenna._change({&"hits": 3})
	t.check(kits().size() == 1, "набор один")
	var ok: bool = await t.until(func() -> bool: return game.living().size() == 2, 30.0)
	t.check(ok, "второй вошёл посреди ночи")
	await t.wait(0.5)
	t.check(kits().size() == 2, "и ему нашёлся набор: %d" % kits().size())
	step(1)
	await t.wait(1.5)
	game.storm.host_fix("tree", "Проверка: ель убрана.")
	s._change({&"cut": 1.0})
	step(2)
	await t.wait(4.0)


func late_client() -> void:
	await t.wait(0.6)
	await at_step(1)
	var w := game.world
	t.check(w.tree.state == FallenTree.State.LYING and absf(w.tree.cut - 0.4) < 0.01, "опоздавший видит ель с пропилом %d %%" % int(w.tree.cut * 100))
	t.check(w.tower.broken and game.antenna.hits() == 3 and not game.computer.linked(), "и сорванную антенну: готово %d из 7" % game.antenna.hits())
	t.check(not game.shared[&"power"] and w.cabinets[0].state == Cabinet.State.BROKEN, "и сгоревший щиток")
	t.check(is_equal_approx(game.cart.gate, Layout.TREE_RAIL_LIMIT), "рельсы перекрыты и у него")
	t.check(game.hud._center_news.text.split("\n").size() == 3, "вошёл и сразу прочёл обо всех поломках")
	await at_step(2)
	t.check(await t.until(func() -> bool: return w.tree.state == FallenTree.State.CLEARED, 5.0), "ель убрали при нём")
