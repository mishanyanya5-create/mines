class_name SettingsPanel
extends PanelContainer
## Настройки: управление, картинка, звук и микрофон. Открывается из меню и из паузы.

signal closed

const QUALITY := ["Низкое", "Среднее", "Высокое"]

var _level: ProgressBar
var _mic: OptionButton
var _status: Label
var _mic_test_was := false


func _ready() -> void:
	theme = UiStyle.theme()
	custom_minimum_size = Vector2(760, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UiStyle.label("Настройки", 32, UiStyle.TEXT, UiStyle.title_font()))
	box.add_child(UiStyle.gap(4))
	_slider(box, "Чувствительность мыши", 0.2, 3.0, 0.05, "mouse_sensitivity", "%.2f")
	_slider(box, "Угол обзора", 50, 90, 1, "fov", "%d°")
	_option(box, "Качество картинки", QUALITY, Settings.quality, func(i: int) -> void:
		Settings.quality = i
		Settings.commit())
	_check(box, "Во весь экран (F11)", "fullscreen")
	_check(box, "Подсказки, что делать дальше", "show_hints")
	box.add_child(UiStyle.gap(6))
	_slider(box, "Общая громкость", 0, 1, 0.01, "master_volume", "%")
	_slider(box, "Звуки", 0, 1, 0.01, "sound_volume", "%")
	_slider(box, "Голоса игроков", 0, 2.0, 0.01, "voice_volume", "%")
	box.add_child(UiStyle.gap(6))
	var devices: Array = Array(AudioServer.get_input_device_list())
	var names := devices.map(func(d: String) -> String: return "По умолчанию" if d == "Default" else d)
	_mic = _option(box, "Микрофон", names, maxi(devices.find(Settings.mic_device), 0), func(i: int) -> void:
		Settings.mic_device = devices[i]
		Settings.commit())
	_slider(box, "Усиление микрофона", 0.2, 5.0, 0.1, "mic_gain", "%.1f×")
	_slider(box, "Порог речи", 0.002, 0.15, 0.002, "mic_threshold", "%.3f")
	_check(box, "Говорить, зажав клавишу V", "push_to_talk")
	var row := _row(box, "Проверка микрофона")
	_level = ProgressBar.new()
	_level.max_value = 0.3
	_level.show_percentage = false
	_level.custom_minimum_size = Vector2(300, 10)
	_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_level)
	_status = UiStyle.label("", 16, UiStyle.DIM)
	_status.custom_minimum_size.x = 80
	row.add_child(_status)
	box.add_child(UiStyle.gap(8))
	var back := UiStyle.button("Готово", close)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(back)
	_mic_test_was = Voice.mic_test
	Voice.mic_test = true


func _exit_tree() -> void:
	Voice.mic_test = _mic_test_was


func close() -> void:
	Settings.commit()
	closed.emit()
	queue_free()


func _process(_delta: float) -> void:
	_level.value = Voice.mic_level
	if Voice.mic_error != "":
		_status.text = "нет звука"
	else:
		_status.text = "слышно" if Voice.mic_level > Settings.mic_threshold else "тихо"


func _row(box: Container, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UiStyle.label(title, 19)
	l.custom_minimum_size.x = 330
	row.add_child(l)
	box.add_child(row)
	return row


func _slider(box: Container, title: String, from: float, to: float, step: float, field: String, format: String) -> void:
	var row := _row(box, title)
	var s := HSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = step
	s.custom_minimum_size = Vector2(300, 24)
	s.value = Settings.get(field)
	row.add_child(s)
	var v := UiStyle.label("", 18, UiStyle.DIM, UiStyle.mono())
	v.custom_minimum_size.x = 80
	row.add_child(v)
	var show := func(x: float) -> void:
		v.text = "%d%%" % roundi(x * 100.0) if format == "%" else format % x
	show.call(s.value)
	s.value_changed.connect(func(x: float) -> void:
		Settings.set(field, x)
		Settings.apply()
		show.call(x))
	s.drag_ended.connect(func(_c: bool) -> void: Settings.commit())


func _check(box: Container, title: String, field: String) -> void:
	var row := _row(box, title)
	var c := CheckButton.new()
	c.button_pressed = Settings.get(field)
	c.toggled.connect(func(on: bool) -> void:
		Sfx.play("ui", -12.0, 0.04)
		Settings.set(field, on)
		Settings.commit())
	row.add_child(c)


func _option(box: Container, title: String, items: Array, chosen: int, action: Callable) -> OptionButton:
	var row := _row(box, title)
	var o := OptionButton.new()
	o.custom_minimum_size.x = 390
	o.clip_text = true
	for it: String in items:
		o.add_item(it)
	if items.size() > 0:
		o.select(clampi(chosen, 0, items.size() - 1))
	o.item_selected.connect(action)
	row.add_child(o)
	return o
