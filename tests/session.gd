extends Node
## Проверка целой игры без людей. Каждый процесс — один игрок:
##   godot --headless --path . res://tests/session.tscn -- role=host scenario=solo
##   godot --headless --path . res://tests/session.tscn -- role=client scenario=party port=19100
## С картинкой вместо --headless: --windowed --position 6000,100 --audio-driver Dummy.

var o := {"role": "host", "scenario": "solo", "port": "19100", "code": "ПРОВЕРКА", "players": "1", "speed": "1", "name": "", "shots": "", "size": ""}
var main: Main
var game: Game
var failed := 0
var passed := 0
var tag := ""
var started_ms := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.test_mode = true
	Settings.push_to_talk = false
	Settings.mic_gain = 1.5
	hide_window(o["size"] if o["size"] != "" else "1600x900")
	Settings.player_name = o["name"] if o["name"] != "" else ("Хост" if o["role"] == "host" else "Гость")
	Net.bind_address = "127.0.0.1"
	if o.has("delay"):
		await get_tree().create_timer(float(o["delay"])).timeout
	Net.port = int(o["port"])
	tag = "[%s] " % Settings.player_name
	started_ms = Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	_run.call_deferred()


## Окно проверки не должно мешать тому, кто работает за компьютером.
static func hide_window(size: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1))))
	DisplayServer.window_set_position(Vector2i(5000, 200))
	# Если оконный менеджер растянет окно, картинка всё равно останется с пропорциями 16:9.
	(Engine.get_main_loop() as SceneTree).root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP


func say(text: String) -> void:
	print(tag, "%5.1f  " % ((Time.get_ticks_msec() - started_ms) / 1000.0), text)


func check(ok: bool, what: String) -> bool:
	if ok: passed += 1
	else: failed += 1
	say(("ok    " if ok else "FAIL  ") + what)
	return ok


## Ждёт условие; sec — в игровых секундах.
func until(cond: Callable, sec := 5.0) -> bool:
	var t := 0.0
	var playing := game != null
	while not cond.call():
		await get_tree().process_frame
		if playing and not is_instance_valid(game):
			say("игра закончилась раньше времени")
			finish()
			await wait(9.0)
			return false
		t += get_process_delta_time()
		if t > sec:
			return false
	return true


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func finish() -> void:
	say("ИТОГ: %d ok, %d FAIL" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## Дать игроку включённый фонарик.
func give_light() -> void:
	game.me.info.flashlight = true
	game.me.select(PlayerInfo.HAND_LIGHT, true)
	game.me.light_on = true


func shot(shot_name: String) -> void:
	if o["shots"] == "" or DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [o["shots"], shot_name])


func _run() -> void:
	await get_tree().process_frame
	if o["role"] == "host":
		Net.create_lobby(o["code"], Settings.player_name)
	else:
		for i in 20:
			Net.join_lobby(o["code"], Settings.player_name, "127.0.0.1:%s" % o["port"])
			if await until(func() -> bool: return Net.is_online() or Net.state == Net.State.OFFLINE, 6.0) and Net.is_online():
				break
			await wait(0.4)
	if not check(await until(func() -> bool: return Net.is_online()), "вошёл в лобби %s" % Net.code):
		finish()
		return
	if o["role"] == "host":
		check(await until(func() -> bool: return Net.players.size() >= int(o["players"]), 30.0), "в лобби %d игроков" % Net.players.size())
		await wait(0.3)
		main.start_as_host()
	check(await until(func() -> bool: return main.game != null, 40.0), "игра началась")
	game = main.game
	if game == null:
		finish()
		return
	Engine.time_scale = float(o["speed"])
	Engine.physics_ticks_per_second = int(60 * float(o["speed"]))
	Engine.max_physics_steps_per_frame = 32
	var s: GDScript = load("res://tests/scenarios/%s.gd" % o["scenario"])
	var sc: Node = s.new()
	sc.name = "Scenario"
	sc.set("t", self)
	sc.set("game", game)
	add_child(sc)
	await sc.call("run_" + o["role"])
	finish()


# ---------------------------------------------------------------- помощь сценариям

## Ведёт игрока по точкам через автопилот. Возвращает true, если дошёл.
func walk_to(points: Array, run := false, close := 0.6, sec := 40.0) -> bool:
	var me := game.me
	for p: Vector3 in points:
		var t := 0.0
		while true:
			var d := p - me.global_position
			d.y = 0.0
			if d.length() < close:
				break
			me.yaw = atan2(-d.x, -d.z)
			me.autopilot = {"move": Vector2(0, 1), "run": run}
			await get_tree().process_frame
			t += get_process_delta_time()
			if t > sec or not me.info.alive:
				me.autopilot = {"move": Vector2.ZERO}
				return false
	me.autopilot = {"move": Vector2.ZERO}
	return true


## Катит тележку к точке, поворачивая туда взгляд.
func push_to(points: Array, close := 0.8, sec := 60.0, run := false) -> bool:
	var me := game.me
	for p: Vector3 in points:
		var t := 0.0
		while true:
			var d := p - game.cart.global_position
			d.y = 0.0
			if d.length() < close:
				break
			me.yaw = atan2(-d.x, -d.z)
			me.autopilot = {"move": Vector2(0, 1), "run": run}
			await get_tree().process_frame
			t += get_process_delta_time()
			if t > sec or me.pushing == 0:
				me.autopilot = {"move": Vector2.ZERO}
				return false
	me.autopilot = {"move": Vector2.ZERO}
	return true
