extends Node
## Поворот взгляда мышью и рычаги: во всех состояниях игры, как это делает человек.
##   godot --headless --path . res://tests/look_mouse.tscn -- port=19520
var game: Game
var main: Main
var failed := 0


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed += 1


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await wait(0.08)
	key(code, false)
	await wait(0.08)


func mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)


func center() -> Vector2:
	return get_viewport().get_final_transform() * (get_viewport().get_visible_rect().size * 0.5)


## Захваченная мышь всегда «стоит» в середине окна.
func turns(what: String, want := true, at := center()) -> void:
	var from := game.me.yaw if game.me.info.alive else game.me._spectate_yaw
	for i in 5:
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		m.relative = Vector2(20, 0)
		m.screen_relative = Vector2(20, 0)
		Input.parse_input_event(m)
		await get_tree().process_frame
	await get_tree().process_frame
	var now := game.me.yaw if game.me.info.alive else game.me._spectate_yaw
	var d := absf(wrapf(now - from, -PI, PI))
	var over := get_viewport().gui_get_hovered_control()
	check((absf(d - 0.22) < 0.02) == want, "%s: поворот %.2f рад, под мышью %s, busy=%s, захват=%s" % [what, d, over.get_path() if over else "ничего", game.me.busy, UiStyle.mouse_captured])


func press(text: String, hold := false) -> void:
	for b: Button in get_tree().root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			var at := get_viewport().get_final_transform() * b.get_global_rect().get_center()
			mouse(at, true)
			await wait(0.05)
			if not hold:
				mouse(at, false)
				await wait(0.1)
			return
	check(false, "нет кнопки «%s»" % text)


func _ready() -> void:
	Settings.test_mode = true
	Net.bind_address = "127.0.0.1"
	Net.port = 19520
	for a in OS.get_cmdline_user_args():
		if a.begins_with("port="): Net.port = int(a.get_slice("=", 1))
	Engine.max_fps = 120
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	_run.call_deferred()


func _run() -> void:
	await wait(0.3)
	Net.create_lobby("ВЗГЛЯД", "Проверка", "")
	while not Net.is_online(): await get_tree().process_frame
	await wait(0.3)
	await press("Начать игру")
	await wait(0.6)
	game = main.game
	var me := game.me
	(game.creatures.brain(1) as YardBrain).calm = 9999.0
	(game.creatures.brain(0) as MineBrain).set_state(&"hide")
	(game.creatures.brain(0) as MineBrain)._hide = 9999.0
	await turns("сразу после начала")
	for i in 5: game.hud.toast("Сообщение %d" % i)
	await turns("пять сообщений")
	key(KEY_TAB, true); await wait(0.1)
	await turns("открыты сведения по Tab")
	key(KEY_TAB, false); await wait(0.1)
	await turns("после Tab")
	mouse(center(), true); await wait(0.05)
	await turns("зажата левая кнопка")
	mouse(center(), false)
	key(KEY_V, true); key(KEY_W, true); await wait(0.1)
	await turns("зажаты V и W")
	key(KEY_V, false); key(KEY_W, false)
	# Компьютер.
	me.teleport(Layout.OPERATOR_SPOT)
	await wait(0.2)
	Net.to_host("sv_computer", [true])
	await wait(0.8)
	await turns("за компьютером", false)
	mouse(center(), true); await wait(0.05)
	await tap(KEY_E)
	await wait(0.6)
	await turns("встал из-за компьютера с зажатой кнопкой")
	mouse(center(), false)
	await turns("кнопка отпущена")
	Net.to_host("sv_computer", [true])
	await wait(0.8)
	game.power.host_break()
	await wait(0.6)
	await turns("свет погас, пока сидел за компьютером")
	game.share(&"power", true)
	# Меню.
	await tap(KEY_ESCAPE)
	await turns("открыто меню", false)
	await tap(KEY_ESCAPE)
	await turns("меню закрыто клавишей")
	await tap(KEY_ESCAPE)
	await press("Продолжить")
	await turns("меню закрыто кнопкой")
	await tap(KEY_ESCAPE)
	await press("Настройки")
	await press("Готово")
	await press("Продолжить")
	await turns("после настроек")
	await tap(KEY_ESCAPE)
	await press("Настройки")
	var list: OptionButton = null
	for o: OptionButton in game.hud.find_children("*", "OptionButton", true, false): list = o; break
	list.show_popup(); await wait(0.1)
	await tap(KEY_ESCAPE)
	await wait(0.1)
	if game.hud._pause: await tap(KEY_ESCAPE)
	if game.hud._pause: await tap(KEY_ESCAPE)
	await turns("меню закрыто при открытом списке")
	await tap(KEY_ESCAPE)
	await press("Продолжить", true)
	await tap(KEY_ESCAPE)
	await turns("меню закрыто клавишей при зажатой кнопке")
	mouse(center(), false)
	# Тележка.
	me.teleport(game.cart.handle(1))
	Net.to_host("sv_grab", [1]); await wait(0.2)
	await turns("толкает тележку")
	Net.to_host("sv_release"); await wait(0.2)
	await turns("отпустил тележку")
	# Рычаги: подойти, посмотреть, нажать E.
	for i in 6:
		var l := game.world.levers[i]
		for back in 2:
			me.teleport(l.global_position + l.global_basis.z * 1.3 * (1.0 if back == 0 else -1.0) + Vector3.UP * 0.15)
			await wait(0.35)
			var d := l.global_position + Vector3.UP - me.camera.global_position
			me.yaw = atan2(-d.x, -d.z); me.pitch = asin(d.normalized().y)
			await wait(0.1)
			var was: Array = game.shared[&"switches"].duplicate()
			await tap(KEY_E)
			await wait(0.35)
			var now: Array = game.shared[&"switches"]
			var changed: Array[int] = []
			for n in 6:
				if was[n] != now[n]: changed.append(n + 1)
			check(changed.size() == 1 and changed[0] == i + 1 and l.to_right == now[i] and absf(l.arm.rotation_degrees.z - (-36.0 if now[i] else 36.0)) < 1.0,
				"рычаг %d %s: переключились %s" % [i + 1, "спереди" if back == 0 else "сзади", changed])
	# Итоги и день.
	me.teleport(Layout.SPAWNS[0]); await wait(0.2)
	game._end_night("Проверка"); await wait(0.3)
	await turns("итоги ночи", false)
	game._begin_day(); await wait(0.3)
	await turns("наступил день")
	game._begin_night(); await wait(0.2)
	await turns("новая ночь")
	game.hurt(me.info, 500.0, Vector3.ZERO, "Проверка.")
	await wait(0.5)
	await turns("погиб")
	game._respawn_dead(); await wait(0.2)
	await turns("снова жив")
	print("ИТОГ: %d FAIL" % failed)
	get_tree().quit(1 if failed else 0)
