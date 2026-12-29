extends Node
## Снимки меню и лобби: res://tests/look_menu.tscn -- shots=C:/папка
func _ready() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): dir = a.substr(6)
	Settings.test_mode = true
	(load("res://tests/session.gd") as GDScript).hide_window("1600x900")
	Settings.player_name = "Миша"
	Net.bind_address = "127.0.0.1"
	Net.port = 19400
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	await shot(dir, "m1_main")
	main.menu.show_page(Menu.Page.CREATE)
	await get_tree().create_timer(0.3).timeout
	await shot(dir, "m2_create")
	Net.create_lobby("Шахта7", "Миша")
	await get_tree().create_timer(0.8).timeout
	Net.players[2] = "Аня"
	Net.players[3] = "Костя"
	Net.players_changed.emit()
	await get_tree().create_timer(0.2).timeout
	await shot(dir, "m3_lobby")
	main.menu._settings()
	await get_tree().create_timer(0.3).timeout
	await shot(dir, "m4_settings")
	get_tree().quit()
func shot(dir: String, n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
