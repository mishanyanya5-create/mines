extends Node
## Проходит игру так, как это делает человек: нажимает кнопки меню, печатает код, ходит
## клавишами, садится за компьютер и щёлкает по его экрану.
##   godot --headless --path . res://tests/ui_play.tscn -- role=host port=19500
##   godot --headless --path . res://tests/ui_play.tscn -- role=client port=19500
## address=127.0.0.1:19700 — играть через отдельный сервер, адрес вписывается в меню.

var o := {"role": "host", "port": "19500", "code": "Кирка9", "address": ""}
var main: Main
var game: Game
var passed := 0
var failed := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.test_mode = true
	(load("res://tests/session.gd") as GDScript).hide_window("1600x900")
	Settings.player_name = ""
	Settings.lobby_code = ""
	Settings.server_address = ""
	Net.bind_address = "127.0.0.1"
	Net.port = int(o["port"])
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	if ok: passed += 1
	else: failed += 1
	print("[%s] %s %5.1f  %s%s" % [o["role"], Time.get_time_string_from_system(), Time.get_ticks_msec() / 1000.0, "ok    " if ok else "FAIL  ", what])
	return ok


func until(cond: Callable, sec := 5.0) -> bool:
	var t := 0.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > sec: return false
	return true


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


# ---------------------------------------------------------------- «руки»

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


func type(text: String) -> void:
	for c in text:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.keycode = c.to_upper().unicode_at(0) as Key
			e.unicode = c.unicode_at(0) if down else 0
			e.pressed = down
			Input.parse_input_event(e)
		await get_tree().process_frame
	await wait(0.05)


## Адрес отдельного сервера — во второе поле страницы.
func type_address() -> void:
	if o["address"] == "": return
	await click_at(field(1).get_global_rect().get_center())
	await type(o["address"])


## Щелчок в точке холста (не в точке окна).
func click_at(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var p := get_viewport().get_final_transform() * at
	var m := InputEventMouseMotion.new()
	m.position = p; m.global_position = p
	Input.parse_input_event(m)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = p; e.global_position = p
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await wait(0.08)


func find_button(text: String, root: Node = null) -> Button:
	for b in (root if root else get_tree().root).find_children("*", "Button", true, false):
		if (b as Button).text == text and (b as Button).is_visible_in_tree() and not b.is_queued_for_deletion(): return b
	return null


func press(text: String) -> bool:
	var b := find_button(text)
	if not check(b != null, "есть кнопка «%s»" % text): return false
	await click_at(b.get_global_rect().get_center())
	return true


## Встать на место и посмотреть на предмет, с которым можно что-то сделать.
func look_at_thing(action: StringName, from: Vector3) -> void:
	var me := game.me
	me.teleport(from)
	await wait(0.4)
	var best: Interactable = null
	for n in get_tree().root.find_children("*", "Interactable", true, false):
		var it := n as Interactable
		if it.action == action and (best == null or it.global_position.distance_to(from) < best.global_position.distance_to(from)):
			best = it
	if not check(best != null, "рядом есть «%s»" % action): return
	var at := best.global_position
	for c in best.get_children():
		if c is CollisionShape3D: at = (c as CollisionShape3D).global_position
	var d := at - me.camera.global_position
	me.yaw = atan2(-d.x, -d.z)
	me.pitch = asin(d.normalized().y)
	await wait(0.3)
	check(me.target != null and me.target.action == action, "взгляд попадает в «%s»" % action)


func overlay() -> ComputerOverlay:
	return game.hud.find_children("*", "ComputerOverlay", true, false)[0]


## Щелчок по кнопке на экране компьютера через наложенную картинку.
func click_screen(b: Control) -> void:
	var pic := overlay()._pic
	var at := pic.global_position + b.get_global_rect().get_center() * pic.size.x / ComputerScreen.W
	await click_at(at)
	var over := get_viewport().gui_get_hovered_control()
	if over != overlay():
		print("[%s]       мышь над %s" % [o["role"], over.get_path() if over else "пустотой"])
	if "debug" in o:
		print("[%s]       точка %s, картинка %s %s, экран над %s, окно %s" % [o["role"], at, pic.global_position, pic.size, game.computer.screen.gui_get_hovered_control(), get_viewport().get_visible_rect().size])


func field(i: int) -> LineEdit:
	var list: Array[LineEdit] = []
	for e in main.menu.find_children("*", "LineEdit", true, false):
		if (e as LineEdit).is_visible_in_tree() and not e.is_queued_for_deletion(): list.append(e)
	return list[i]


# ---------------------------------------------------------------- сценарии

func _run() -> void:
	await wait(0.6)
	await click_at(field(0).get_global_rect().get_center())
	await type("Аня" if o["role"] == "client" else "Боря")
	check(Settings.player_name == ("Аня" if o["role"] == "client" else "Боря"), "имя введено: «%s»" % Settings.player_name)
	if failed > 0:
		get_tree().quit(1)
		return
	if o["role"] == "host": await _host()
	else: await _client()
	print("[%s] ИТОГ: %d ok, %d FAIL" % [o["role"], passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _host() -> void:
	await press("Создать лобби")
	await wait(0.2)
	await press("Создать")
	await wait(0.3)
	check(main.menu._page == Menu.Page.CREATE and main.menu._message != "", "без кода лобби не создаётся: «%s»" % main.menu._message)
	await click_at(field(0).get_global_rect().get_center())
	await type(o["code"])
	await type_address()
	await press("Создать")
	if not check(await until(func() -> bool: return Net.is_online(), 5.0), "лобби создано"): return
	check(Net.runs_local_server() == (o["address"] == ""), "сервер: %s" % ("отдельный, " + Net.server_url if o["address"] != "" else "свой"))
	check(Net.code == str(o["code"]).to_upper(), "код лобби «%s»" % Net.code)
	if not check(await until(func() -> bool: return Net.players.size() == 2, 25.0), "друг вошёл"): return
	print("[host] игроки: ", Net.players)
	await wait(0.5)
	await press("Начать игру")
	if not check(await until(func() -> bool: return main.game != null and main.game.me != null, 20.0), "игра началась"): return
	game = main.game
	await wait(1.0)
	var me := game.me
	(game.creatures.brain(1) as YardBrain).calm = 9999.0
	# Ходьба и камера.
	var from := me.global_position
	key(KEY_W, true); await wait(0.5); key(KEY_W, false)
	check(me.global_position.distance_to(from) > 0.4, "W двигает вперёд: %.1f м" % me.global_position.distance_to(from))
	from = me.global_position
	key(KEY_D, true); await wait(0.4); key(KEY_D, false)
	var side := (me.global_position - from).dot(Vector3(cos(me.yaw), 0, -sin(me.yaw)))
	check(side > 0.2, "D двигает вправо: %.1f м" % side)
	# Фонарик со стены: подойти, посмотреть, E.
	await look_at_thing(&"pickup", Vector3(Layout.FLASHLIGHT_RACK.x + 1.0, 0.2, Layout.FLASHLIGHT_RACK.z))
	await tap(KEY_E)
	check(await until(func() -> bool: return me.info.flashlight, 2.0), "E снимает фонарик со стены")
	await tap(KEY_F)
	check(me.light_on, "F включает фонарик")
	await tap(KEY_F)
	# Компьютер.
	await look_at_thing(&"computer", Layout.OPERATOR_SPOT + Vector3(0, 0, -0.3))
	await tap(KEY_E)
	check(await until(func() -> bool: return overlay().visible, 3.0), "E сажает за компьютер")
	var pc := game.computer
	var s := pc.screen
	await click_screen(s._tabs[2])
	check(int(game.shared[&"tab"]) == 2, "щелчок открывает вкладку «Магазин»")
	game.share(&"money", 5000)
	await wait(0.2)
	await click_screen(s._shop_rows["trap"]["button"])
	check(int(game.shared[&"orders"].get("trap", 0)) == 1, "щелчок «Заказать» заказывает капкан, осталось %d ₽" % game.shared[&"money"])
	await click_screen(s._tabs[0])
	check(int(game.shared[&"tab"]) == 0, "щелчок возвращает на вкладку «Камера»")
	await click_screen(s._shoot)
	check(await until(func() -> bool: return pc.photos().size() == 1, 2.0), "щелчок «Снимок» делает снимок")
	await wait(Rules.PHOTO_COOLDOWN + 0.2)
	await tap(KEY_SPACE)
	check(await until(func() -> bool: return pc.photos().size() == 2, 2.0), "пробел делает снимок")
	# Поворот камеры: тянем картинку мышью, потом клавишей.
	var pan := game.cart.cam_yaw
	var c := overlay()._pic.global_position + Vector2(330, 260) * overlay()._pic.size.x / ComputerScreen.W
	await _drag(c, c + Vector2(-140, 0))
	check(absf(game.cart.cam_yaw - pan) > 0.05, "мышь поворачивает камеру: %.2f рад" % (game.cart.cam_yaw - pan))
	pan = game.cart.cam_yaw
	key(KEY_A, true); await wait(0.4); key(KEY_A, false)
	check(absf(game.cart.cam_yaw - pan) > 0.05, "A поворачивает камеру: %.2f рад" % (game.cart.cam_yaw - pan))
	await tap(KEY_2)
	check(int(game.shared[&"tab"]) == 1, "клавиша 2 открывает «Снимки»")
	await wait(0.3)
	var del := _delete_button(s)
	if check(del != null, "у снимка есть кнопка «удалить»"):
		await click_screen(del)
		check(await until(func() -> bool: return pc.photos().size() == 1, 2.0), "щелчок удаляет снимок")
	await tap(KEY_E)
	check(await until(func() -> bool: return not pc.operating() and not overlay().visible, 3.0), "E поднимает из-за компьютера")
	await wait(0.5)
	check(not pc.operating(), "и не сажает обратно")
	# Меню паузы.
	await tap(KEY_ESCAPE)
	check(find_button("Продолжить") != null, "Esc открывает меню")
	await press("Настройки")
	await press("Готово")
	await press("Продолжить")
	check(find_button("Продолжить") == null, "«Продолжить» закрывает меню")
	# Голосование кнопкой на стене.
	await look_at_thing(&"vote", Layout.VOTE_PANEL + Vector3(-1.0, -1.2, 0))
	await tap(KEY_E)
	check(await until(func() -> bool: return game.phase() == Game.Phase.RESULTS, 12.0), "оба проголосовали, ночь закончилась")
	await wait(0.6)
	await press("Продолжить")
	check(await until(func() -> bool: return game.phase() == Game.Phase.DAY, 8.0), "оба нажали «Продолжить», наступил день")
	await wait(1.0)
	await tap(KEY_ESCAPE)
	await press("Закончить игру для всех")
	check(await until(func() -> bool: return main.game == null and main.menu.visible, 5.0), "игра закончена, снова меню")


func _client() -> void:
	await wait(2.0)
	await press("Войти в лобби")
	await wait(0.2)
	await type("НЕТТАКОГО")
	await press("Войти")
	check(await until(func() -> bool: return main.menu._page == Menu.Page.JOIN and main.menu._message != "", 6.0), "неверный код: «%s»" % main.menu._message)
	await wait(0.2)
	check(field(0).text == "НЕТТАКОГО", "код остался в поле, можно поправить")
	field(0).select_all()
	await type(str(o["code"]).to_lower())
	await type_address()
	# Хост мог ещё не успеть создать лобби: пробуем снова, как сделал бы человек.
	var tries := 0
	while not Net.is_online() and tries < 8:
		tries += 1
		await click_at(find_button("Войти").get_global_rect().get_center())
		await until(func() -> bool: return Net.is_online() or main.menu._page == Menu.Page.JOIN, 9.0)
		await wait(0.3)
	if not check(Net.is_online(), "вошёл по коду с попытки %d, адрес «%s»" % [tries, o["address"]]): return
	check(not Net.runs_local_server(), "свой сервер у гостя не запущен")
	await until(func() -> bool: return main.menu._page == Menu.Page.LOBBY, 2.0)
	check(find_button("Начать игру") == null, "гость не может начать игру")
	if not check(await until(func() -> bool: return main.game != null and main.game.me != null, 25.0), "игра началась"): return
	game = main.game
	await wait(1.0)
	if not check(await until(func() -> bool: return main.game == null or game.computer.photos().size() == 2, 40.0) and main.game != null, "снимки хоста видны гостю"): return
	await look_at_thing(&"vote", Layout.VOTE_PANEL + Vector3(-1.1, -1.2, 0.4))
	await tap(KEY_E)
	check(await until(func() -> bool: return game.shared[&"votes"].has(Net.my_id), 3.0), "E на пульте голосует")
	if not check(await until(func() -> bool: return main.game == null or game.phase() == Game.Phase.RESULTS, 40.0) and main.game != null, "итоги ночи показаны"): return
	await wait(0.6)
	await press("Продолжить")
	check(await until(func() -> bool: return game.phase() == Game.Phase.DAY, 8.0), "наступил день")
	check(await until(func() -> bool: return main.game == null and main.menu.visible, 15.0), "хост закончил игру, гость снова в меню")


func _drag(a: Vector2, b: Vector2) -> void:
	var tr := get_viewport().get_final_transform()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.pressed = true
	e.position = tr * a; e.global_position = tr * a
	Input.parse_input_event(e)
	await get_tree().process_frame
	for i in 10:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.position = tr * a.lerp(b, (i + 1) / 10.0); m.global_position = m.position
		m.relative = tr.basis_xform((b - a) / 10.0)
		Input.parse_input_event(m)
		await get_tree().process_frame
	e = e.duplicate()
	e.pressed = false
	e.button_mask = 0
	e.position = tr * b; e.global_position = tr * b
	Input.parse_input_event(e)
	await wait(0.4)


func _delete_button(s: ComputerScreen) -> Button:
	for b in s.find_children("*", "Button", true, false):
		if (b as Button).text == "удалить" and (b as Button).is_visible_in_tree(): return b
	return null
