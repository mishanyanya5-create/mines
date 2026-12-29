extends Node
## Фонарь тележки: крутят его мышью те, кто рядом или катит её, и стрелками оператор.
##   tests/duo.sh lamp ПОРТ;  LATE=8 tests/duo.sh lamp:late ПОРТ players=1
var t: Node
var game: Game


func step(n: int) -> void: game.share(&"step", n)
func at_step(n: int, sec := 30.0) -> bool:
	return await t.until(func() -> bool: return int(game.shared.get(&"step", 0)) >= n, sec)


func mouse(dx: float, dy: float) -> void:
	UiStyle.mouse_captured = true
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(dx, dy)
	e.relative = e.screen_relative
	game.me._unhandled_input(e)


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func hold(what: Dictionary) -> void:
	what["move"] = what.get("move", Vector2.ZERO)
	game.me.autopilot = what


func setup() -> void:
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.calm = 9999.0; y.visit_in = 9999.0
	var b: MineBrain = game.creatures.brain(Rules.Mob.MINE)
	b.set_state(&"hide"); b._hide = 9999.0; b.guise_in = 9999.0


func run_host() -> void:
	setup()
	var me := game.me
	var c := game.cart
	c.place([Cart.Mode.RAIL, 0, 6.0, 1, Vector3.ZERO, 0.0, 0.0])
	Net.to_all("any_cart", [c.pack()])
	if t.o.get("part", "") == "late":
		c.aim_lamp(1.1, -0.4)
		t.check(await t.until(func() -> bool: return game.living().size() == 2, 30.0), "второй вошёл")
		await t.wait(2.5)
		return
	t.check(await t.until(func() -> bool: return game.living().size() == 2, 20.0), "оба в игре")
	t.check(await t.until(func() -> bool: return int(game.shared[&"operator"]) == 2, 10.0), "гость за компьютером")
	# Стоя рядом.
	var lamp: Interactable = null
	for n in c.find_children("*", "Interactable", true, false):
		if (n as Interactable).action == &"cart_lamp": lamp = n
	me.teleport(c.global_transform * Vector3(1.05, 0.2, -0.7))
	hold({})
	await t.wait(0.3)
	for i in 10:
		var d := lamp.global_position - me.camera.global_position
		me.yaw = atan2(-d.x, -d.z); me.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await get_tree().process_frame
	t.check(me.target == lamp, "навёлся на фонарь: %s" % (me.target.action if me.target else "пусто"))
	t.say("подсказка: «%s»" % game.hud._prompt.text)
	hold({"alt_fire": true})
	await t.wait(0.15)
	t.check(me.turning_lamp, "зажал правую кнопку")
	var yaw := me.yaw
	var was := c.lamp_yaw
	mouse(-380.0, 0.0); mouse(0.0, 60.0)
	await t.wait(0.5)
	t.check(absf(angle_difference(was, c.lamp_yaw)) > 0.5 and me.yaw == yaw, "мышь крутит фонарь, а не голову: %.2f рад, наклон %.2f" % [c.lamp_yaw, c.lamp_pitch])
	t.check(absf(angle_difference(c.lamp_pan.rotation.y, c.lamp_yaw)) < 0.05, "лампа и правда повернулась")
	await t.shot("lamp_side")
	hold({})
	await t.wait(0.1)
	was = c.lamp_yaw
	mouse(100.0, 0.0)
	t.check(me.yaw != yaw and c.lamp_yaw == was, "отпустил кнопку — мышь снова крутит голову")
	# За ручкой тележки.
	me.teleport(c.handle(1) + Vector3(0, 0.2, 0.3))
	await t.wait(0.2)
	Net.to_host("sv_grab", [1])
	await t.wait(0.3)
	hold({"alt_fire": true, "move": Vector2(0, 1)})
	await t.wait(0.2)
	var s := c.s
	was = c.lamp_yaw
	mouse(900.0, 0.0)
	await t.wait(0.6)
	t.check(me.pushing == 1 and c.s > s + 0.3 and absf(angle_difference(was, c.lamp_yaw)) > 1.0, "на ходу тоже: проехал %.1f м, фонарь смотрит на %.2f рад" % [c.s - s, c.lamp_yaw])
	hold({})
	await t.wait(0.3)
	was = c.lamp_yaw
	step(1)
	t.check(await t.until(func() -> bool: return angle_difference(was, c.lamp_yaw) > 0.6, 10.0), "оператор повернул фонарь стрелкой, хост это видит: %.2f" % c.lamp_yaw)
	await t.wait(2.5)


func run_client() -> void:
	var c := game.cart
	await t.wait(0.4)
	if t.o.get("part", "") == "late":
		t.check(absf(c.lamp_yaw - 1.1) < 0.01 and absf(c.lamp_pitch + 0.4) < 0.01, "опоздавший видит фонарь повёрнутым: %.2f, %.2f" % [c.lamp_yaw, c.lamp_pitch])
		await t.wait(0.5)
		return
	game.me.teleport(Layout.OPERATOR_SPOT)
	await t.wait(0.3)
	Net.to_host("sv_computer", [true])
	t.check(await t.until(func() -> bool: return game.me.at_desk, 3.0), "сел за компьютер")
	await at_step(1)
	await t.wait(0.4)
	t.check(absf(c.lamp_yaw) > 0.3, "гость видит, куда хост повернул фонарь: %.2f" % c.lamp_yaw)
	var was := c.lamp_yaw
	key(KEY_LEFT, true)
	await t.wait(0.6)
	key(KEY_LEFT, false)
	t.check(angle_difference(was, c.lamp_yaw) > 0.6, "стрелкой влево повернул его сам: %.2f" % c.lamp_yaw)
	game.said.emit("Надвигается буря. Успейте продать снимки и сделать заказ.")
	game.said.emit("Осталось 25 % электричества.")
	await t.wait(0.6)
	await t.shot("desk_messages")
	await t.wait(1.0)
