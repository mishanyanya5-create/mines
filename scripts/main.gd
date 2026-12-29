class_name Main
extends Node
## Начало всего: мир на заднем плане, меню, лобби и сама игра.
##
## Отдельный сервер без картинки: godot --headless --path <папка> -- --server --port=9080
## (--bind=127.0.0.1 — принимать игроков только с этого же компьютера).

var world: World
var menu: Menu
var game: Game = null

var _camera: Camera3D
var _t := 0.0
## Страница, с которой просили войти: туда же возвращаемся, если не вышло.
var _asked_from := Menu.Page.MAIN


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--server" in args:
		_run_server(args)
		return
	if "--test" in args:
		Settings.test_mode = true
	world = (load("res://scenes/world/world.tscn") as PackedScene).instantiate()
	add_child(world)
	_camera = Camera3D.new()
	_camera.fov = 58
	_camera.far = 260.0
	add_child(_camera)
	menu = Menu.new()
	menu.name = "Menu"
	add_child(menu)
	menu.create_requested.connect(func(c: String, n: String, a: String) -> void:
		_asked_from = Menu.Page.CREATE
		menu.show_page(Menu.Page.WAIT, "Создаём лобби...")
		Net.create_lobby(c, n, a))
	menu.join_requested.connect(func(c: String, n: String, a: String) -> void:
		_asked_from = Menu.Page.JOIN
		menu.show_page(Menu.Page.WAIT, "Ищем лобби в вашей сети..." if a.strip_edges().is_empty() else "Подключаемся к серверу...")
		Net.join_lobby(c, n, a))
	menu.start_requested.connect(start_as_host)
	menu.leave_requested.connect(leave)
	Net.register(self)
	Net.lobby_entered.connect(_on_entered)
	Net.connection_failed.connect(_on_failed)
	Net.lobby_closed.connect(_on_closed)
	_to_menu("")


func _run_server(args: PackedStringArray) -> void:
	var port := RelayServer.DEFAULT_PORT
	var bind := "*"
	for a in args:
		if a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
		elif a.begins_with("--bind="):
			bind = a.get_slice("=", 1)
	var server := RelayServer.new()
	server.verbose = true
	add_child(server)
	if server.start(port, bind) != OK:
		printerr("Не удалось занять порт %d. Возможно, сервер уже запущен." % port)
		get_tree().quit(1)
		return
	Engine.max_fps = 120
	print("Сервер Mines работает на порту %d. Остановить: Ctrl+C." % port)


# ---------------------------------------------------------------- лобби

func _on_entered() -> void:
	if Net.game_started and not Net.is_host():
		cl_start_game()
	else:
		menu.show_page(Menu.Page.LOBBY)


func _on_failed(reason: String) -> void:
	menu.show_page(_asked_from, reason)


func _on_closed(reason: String) -> void:
	_end_game()
	_to_menu(reason)


func leave() -> void:
	Net.leave()
	Voice.reset()
	_end_game()
	_to_menu("")


func _to_menu(message: String) -> void:
	menu.visible = true
	menu.show_page(Menu.Page.MAIN, message)
	_camera.environment = world.view_env
	_camera.make_current()
	UiStyle.set_mouse(false)
	Sfx.set_ambience(&"menu")


# ---------------------------------------------------------------- игра

func start_as_host() -> void:
	if not Net.is_host() or game:
		return
	Net.mark_started(true)
	Net.to_all("cl_start_game")
	_begin()


func cl_start_game() -> void:
	if game == null:
		_begin()


func _begin() -> void:
	menu.visible = false
	game = Game.new()
	add_child(game)
	game.left_requested.connect(leave)
	game.setup(world)


func _end_game() -> void:
	if game == null:
		return
	game.queue_free()
	remove_child(game)
	game = null
	world.set_day(false)
	world.booth.set_state(true, true)
	world.booth.set_votes("", "")
	world.booth.show_screen(null)
	world.transformer.set_working(true)
	world.reset_storm()
	for i in world.levers.size():
		world.set_junction(i, false, true)
	RenderingServer.global_shader_parameter_set("rustle", Vector4(0, -999, 0, 0))
	for bus: String in ["World", "Voice"]:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_effect_enabled(i, 0, false)


func _process(delta: float) -> void:
	if world == null or game:
		return
	Voice.route_everyone_flat()
	# Камера меню медленно плывёт перед будкой.
	_t += delta
	var from := Vector3(8.2 + sin(_t * 0.07) * 1.4, 2.0 + sin(_t * 0.11) * 0.15, -3.5 + cos(_t * 0.05) * 1.2)
	_camera.look_at_from_position(from, Vector3(-3.4, 1.9 + sin(_t * 0.09) * 0.1, 10.5))
	world.tune_environment(world.view_env, from)
	world.update_visibility([from])
