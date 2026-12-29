class_name Menu
extends CanvasLayer
## Главное меню и лобби.

signal create_requested(code: String, player_name: String, address: String)
signal join_requested(code: String, player_name: String, address: String)
signal start_requested
signal leave_requested

enum Page { MAIN, CREATE, JOIN, WAIT, LOBBY }

var _root: Control
var _panel: VBoxContainer
var _page := Page.MAIN
var _message := ""
var _list: VBoxContainer
var _start: Button
var _mic: ProgressBar
var _mute: Button
var _rows: Dictionary[int, HBoxContainer] = {}


func _ready() -> void:
	layer = 4
	_root = Control.new()
	_root.theme = UiStyle.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.013, 0.016, 0.90))
	g.set_color(1, Color(0.01, 0.013, 0.016, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.18, 0)
	tex.fill_to = Vector2(0.72, 0)
	shade.texture = tex
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 110)
	margin.add_theme_constant_override("margin_top", 84)
	margin.add_theme_constant_override("margin_bottom", 60)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)
	_panel = VBoxContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel.custom_minimum_size.x = 470
	_panel.add_theme_constant_override("separation", 10)
	margin.add_child(_panel)
	var version := UiStyle.shadowed(UiStyle.label("Версия " + str(ProjectSettings.get_setting("application/config/version")), 18, UiStyle.DIM))
	version.name = "Version"
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	Net.players_changed.connect(_refresh_list)
	show_page(Page.MAIN)


func show_page(page: Page, message := "") -> void:
	_page = page
	_message = message
	for c in _panel.get_children():
		c.queue_free()
	_rows.clear()
	_list = null
	_start = null
	_mic = null
	match page:
		Page.MAIN: _main()
		Page.CREATE: _create()
		Page.JOIN: _join()
		Page.WAIT: _wait()
		Page.LOBBY: _lobby()


func _title(text: String, size := 58) -> void:
	_panel.add_child(UiStyle.label(text, size, UiStyle.TEXT, UiStyle.title_font()))


func _note() -> void:
	if _message != "":
		_panel.add_child(UiStyle.paragraph(_message, 470, 19, UiStyle.RED))


func _field(title: String, value: String, hint: String, max_length := 0) -> LineEdit:
	_panel.add_child(UiStyle.label(title, 17, UiStyle.DIM))
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	e.max_length = max_length
	e.add_theme_font_size_override("font_size", 24)
	e.custom_minimum_size = Vector2(470, 52)
	_panel.add_child(e)
	return e


# ---------------------------------------------------------------- страницы

func _main() -> void:
	_title("MINES", 132)
	_panel.add_child(UiStyle.paragraph("Ночь, старая шахта и камера на тележке. Снимите того, кто внизу, и вернитесь живыми.", 470, 20))
	_note()
	_panel.add_child(UiStyle.gap(14))
	var player_name := _field("Ваше имя", Settings.player_name, "Как вас зовут", 16)
	player_name.text_changed.connect(func(t: String) -> void: Settings.player_name = t.strip_edges())
	_panel.add_child(UiStyle.gap(10))
	for b: Array in [["Создать лобби", func() -> void: _go(Page.CREATE)], ["Войти в лобби", func() -> void: _go(Page.JOIN)], ["Настройки", _settings], ["Выйти из игры", func() -> void: get_tree().quit()]]:
		var btn := UiStyle.button(b[0], b[1], 25)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(470, 56)
		_panel.add_child(btn)


func _go(page: Page) -> void:
	if Settings.player_name.strip_edges().is_empty():
		Settings.player_name = "Шахтёр %d" % randi_range(10, 99)
	Settings.commit()
	show_page(page)


func _create() -> void:
	_title("Новое лобби")
	_panel.add_child(UiStyle.paragraph("Придумайте код и скажите его друзьям: по нему они войдут.", 470))
	_note()
	var code := _field("Код лобби", Settings.lobby_code, "Например, ШАХТА7", 16)
	var address := _field("Свой сервер (необязательно)", Settings.server_address, "Пусто — сервер запустится у вас")
	_panel.add_child(UiStyle.gap(10))
	var go := func() -> void:
		Settings.lobby_code = code.text.strip_edges()
		Settings.server_address = address.text.strip_edges()
		Settings.commit()
		create_requested.emit(code.text, Settings.player_name, address.text)
	code.text_submitted.connect(func(_t: String) -> void: go.call())
	_pair("Создать", go)
	code.grab_focus.call_deferred()


func _join() -> void:
	_title("Вход в лобби")
	_panel.add_child(UiStyle.paragraph("В одной сети лобби найдётся по коду. Если не нашлось, спросите у создателя адрес: он показан у него в лобби.", 470))
	_note()
	var code := _field("Код лобби", Settings.lobby_code, "Код от создателя лобби", 16)
	var address := _field("Адрес сервера (необязательно)", Settings.server_address, "Пусто — искать в своей сети")
	_panel.add_child(UiStyle.gap(10))
	var go := func() -> void:
		Settings.lobby_code = code.text.strip_edges()
		Settings.server_address = address.text.strip_edges()
		Settings.commit()
		join_requested.emit(code.text, Settings.player_name, address.text)
	code.text_submitted.connect(func(_t: String) -> void: go.call())
	_pair("Войти", go)
	code.grab_focus.call_deferred()


func _pair(title: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	_panel.add_child(row)
	var a := UiStyle.button(title, action, 25)
	a.custom_minimum_size = Vector2(290, 56)
	row.add_child(a)
	var b := UiStyle.button("Назад", func() -> void: show_page(Page.MAIN), 25)
	b.custom_minimum_size = Vector2(168, 56)
	row.add_child(b)


func _wait() -> void:
	_title("Подключаемся")
	_panel.add_child(UiStyle.paragraph(_message, 470, 20, UiStyle.TEXT))
	_panel.add_child(UiStyle.gap(10))
	_panel.add_child(UiStyle.button("Отмена", func() -> void: leave_requested.emit(), 25))


func _lobby() -> void:
	_panel.add_child(UiStyle.label("Код лобби", 19, UiStyle.DIM))
	var row := HBoxContainer.new()
	_panel.add_child(row)
	row.add_child(UiStyle.label(Net.code, 70, UiStyle.AMBER, UiStyle.title_font()))
	var copy := UiStyle.button("Скопировать", func() -> void: DisplayServer.clipboard_set(Net.code), 18)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(copy)
	_note()
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_panel.add_child(_list)
	_panel.add_child(UiStyle.gap(8))
	var mic_row := HBoxContainer.new()
	_panel.add_child(mic_row)
	mic_row.add_child(UiStyle.label("Микрофон", 19, UiStyle.DIM))
	_mic = ProgressBar.new()
	_mic.show_percentage = false
	_mic.max_value = 0.3
	_mic.custom_minimum_size = Vector2(170, 8)
	_mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mic_row.add_child(_mic)
	_mute = UiStyle.button("Выключить", func() -> void: Voice.muted = not Voice.muted, 17)
	mic_row.add_child(_mute)
	if Net.runs_local_server():
		var list := ", ".join(Net.local_addresses())
		if Net.port != Net.DEFAULT_PORT:
			list = ", ".join(Array(Net.local_addresses()).map(func(a: String) -> String: return "%s:%d" % [a, Net.port]))
		if list != "":
			_panel.add_child(UiStyle.paragraph("Если друг не находит лобби по коду, пусть впишет один из адресов: %s" % list, 470, 17))
	_panel.add_child(UiStyle.gap(6))
	if Net.is_host():
		_start = UiStyle.button("Начать игру", func() -> void: start_requested.emit(), 27)
		_start.custom_minimum_size = Vector2(470, 62)
		_panel.add_child(_start)
	else:
		_panel.add_child(UiStyle.paragraph("Игру начнёт создатель лобби.", 470, 20, UiStyle.TEXT))
	var row2 := HBoxContainer.new()
	_panel.add_child(row2)
	row2.add_child(UiStyle.button("Настройки", _settings, 20))
	row2.add_child(UiStyle.button("Выйти из лобби", func() -> void: leave_requested.emit(), 20))
	_refresh_list()


func _refresh_list() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	for id: int in Net.players:
		var row := HBoxContainer.new()
		var dot := ColorRect.new()
		dot.color = MinerRig.TINTS[posmod(id - 1, MinerRig.TINTS.size())].lightened(0.2)
		dot.custom_minimum_size = Vector2(6, 26)
		row.add_child(dot)
		var l := UiStyle.label(Net.player_name(id) + (" (вы)" if id == Net.my_id else "") + (", создатель" if id == Net.HOST_ID else ""), 23)
		l.custom_minimum_size.x = 340
		row.add_child(l)
		var b := ProgressBar.new()
		b.show_percentage = false
		b.max_value = 0.3
		b.custom_minimum_size = Vector2(90, 6)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		_list.add_child(row)
		_rows[id] = row


func _settings() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_root.add_child(holder)
	var s := SettingsPanel.new()
	holder.add_child(s)
	s.closed.connect(func() -> void:
		holder.queue_free()
		shade.queue_free())


func _process(_delta: float) -> void:
	if not visible or _page != Page.LOBBY or _mic == null:
		return
	_mic.value = 0.0 if Voice.muted else Voice.mic_level
	_mute.text = "Включить" if Voice.muted else "Выключить"
	for id: int in _rows:
		var on := Voice.is_speaking(id)
		(_rows[id].get_child(2) as ProgressBar).value = Voice.level(id) if on else 0.0
		(_rows[id].get_child(1) as Label).add_theme_color_override("font_color", UiStyle.AMBER if on else UiStyle.TEXT)
