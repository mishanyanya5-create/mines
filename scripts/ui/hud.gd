class_name Hud
extends CanvasLayer
## Всё, что игрок видит поверх картинки: прицел, подсказки, вещи, здоровье, сообщения,
## итоги ночи, меню паузы и компьютер.

## Столько секунд виден номер ночи, если вместе с ним надо прочесть, что сломала буря.
const NEWS_SECONDS := 11.0

var game: Game

var _root: Control
var _fx: ShaderMaterial
var _cross: Crosshair
var _prompt: Label
var _toasts: VBoxContainer
var _task: Label
var _slots: Array[Label] = []
var _slot_boxes: Array[PanelContainer] = []
var _hp: ProgressBar
var _stamina: ProgressBar
var _clock: Label
var _status: Label
var _talk: VBoxContainer
var _talk_rows: Dictionary[int, HBoxContainer] = {}
var _center: Label
var _center_note: Label
## Что сломала буря: показывается вместе с номером ночи.
var _center_news: Label
var _watch: Label
var _info: PanelContainer
var _info_text: Label
var _info_side: Label
var _results: ResultsPanel = null
var _pause: Control = null
## Открытый щиток и тот, что уже починен, но ещё не убран с экрана.
var _panel: PanelTask = null
var _panel_done: PanelTask = null
var _overlay: ComputerOverlay
var _messages: VBoxContainer
var _at_desk := false
var _messages_width := 520.0

## Ещё столько секунд показываем, что у двери кто-то есть.
var _scratch := 0.0
var _hurt := 0.0
var _hurt_dir := Vector2.ZERO
var _flash := 0.0
var _black := 0.0
var _heart := 0.0
var _task_timer := 0.0
var _phase_note := 0.0
var _death_reason := ""


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.theme = UiStyle.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var fx := ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx = ShaderMaterial.new()
	_fx.shader = load("res://assets/shaders/screen_fx.gdshader")
	fx.material = _fx
	_root.add_child(fx)
	_cross = Crosshair.new()
	_cross.custom_minimum_size = Vector2(60, 60)
	_place(_cross, Control.PRESET_CENTER)
	_prompt = UiStyle.shadowed(UiStyle.label("", 22))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_prompt, Control.PRESET_CENTER, Vector2(0, 58))
	_build_corner()
	_build_items()
	_build_messages()
	_build_info()
	_overlay = ComputerOverlay.new()
	for task: Control in [AntennaTask.new(), SawTask.new(), _overlay]:
		task.set("game", game)
		_root.add_child(task)
	# Сообщения выше монитора: у того, кто за ним сидит, они ложатся прямо на экран.
	_root.move_child(_messages, -1)
	game.said.connect(toast)
	game.cart.flashed.connect(_on_flash)


## Ставит элемент в угол или в центр экрана, off — сдвиг от него.
func _place(c: Control, preset: Control.LayoutPreset, off := Vector2.ZERO) -> void:
	_root.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [Control.PRESET_CENTER, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP] else (Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT] else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM] else (Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER else Control.GROW_DIRECTION_END)
	c.offset_left += off.x
	c.offset_right += off.x
	c.offset_top += off.y
	c.offset_bottom += off.y


# ---------------------------------------------------------------- углы экрана

func _build_corner() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(box, Control.PRESET_TOP_RIGHT, Vector2(-32, 24))
	_clock = UiStyle.shadowed(UiStyle.label("", 26, UiStyle.TEXT, UiStyle.mono()))
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_clock)
	_status = UiStyle.shadowed(UiStyle.label("", 17, UiStyle.DIM))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_status)
	box.add_child(UiStyle.gap(10))
	_talk = VBoxContainer.new()
	_talk.add_theme_constant_override("separation", 4)
	_talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_talk)


func _build_items() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(row, Control.PRESET_BOTTOM_RIGHT, Vector2(-32, -28))
	for i in 4:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := UiStyle.label("", 18)
		p.add_child(l)
		row.add_child(p)
		_slots.append(l)
		_slot_boxes.append(p)
	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 7)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bars, Control.PRESET_BOTTOM_LEFT, Vector2(32, -34))
	_hp = _bar(UiStyle.RED, 7)
	_stamina = _bar(UiStyle.TEXT, 4)
	bars.add_child(_hp)
	bars.add_child(_stamina)


func _bar(color: Color, height: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(230, height)
	b.max_value = 1.0
	b.step = 0.0
	b.add_theme_font_size_override("font_size", 1)
	b.add_theme_stylebox_override("fill", UiStyle.box(color, Vector2.ZERO))
	b.add_theme_stylebox_override("background", UiStyle.box(Color(0, 0, 0, 0.45), Vector2.ZERO))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _build_messages() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(box, Control.PRESET_TOP_LEFT, Vector2(32, 26))
	_messages = box
	_task = UiStyle.shadowed(UiStyle.paragraph("", 520, 19, UiStyle.AMBER))
	box.add_child(_task)
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_toasts)
	# Заголовок стоит на строке чуть выше прицела и растёт вверх, сколько бы под ним ни было новостей.
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 4)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(middle, Control.PRESET_CENTER, Vector2(0, -24))
	middle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_center = UiStyle.shadowed(UiStyle.label("", 76, UiStyle.TEXT, UiStyle.title_font()))
	_center_note = UiStyle.shadowed(UiStyle.label("", 23, UiStyle.TEXT))
	_center_news = UiStyle.shadowed(UiStyle.label("", 23, UiStyle.AMBER))
	for l: Label in [_center, _center_note, _center_news]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		middle.add_child(l)
	_watch = UiStyle.shadowed(UiStyle.label("", 21, UiStyle.TEXT))
	_watch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_watch, Control.PRESET_CENTER_BOTTOM, Vector2(0, -60))


func toast(text: String, sec := 5.5) -> void:
	var l := UiStyle.shadowed(UiStyle.paragraph(text, _messages_width, 20, UiStyle.TEXT))
	_back(l, _at_desk)
	_toasts.add_child(l)
	if _toasts.get_child_count() > 5:
		_toasts.get_child(0).queue_free()
	var tw := l.create_tween()
	l.modulate.a = 0.0
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.tween_interval(sec)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


## Тёмная подложка: на мониторе текст без неё не прочесть.
func _back(l: Control, on: bool) -> void:
	if on:
		l.add_theme_stylebox_override("normal", UiStyle.box(Color(0.02, 0.02, 0.02, 0.86), Vector2(14, 8), UiStyle.AMBER, 3))
	else:
		l.remove_theme_stylebox_override("normal")


func _place_messages(desk: bool) -> void:
	var on := desk and _overlay.visible
	var wires: PanelTask = _panel if _panel else (_panel_done if is_instance_valid(_panel_done) else null)
	var at := Vector2(32, 26)
	var width := 520.0
	if on:
		at = _overlay.area().position + Vector2(24, _overlay.area().size.y * 0.115)
	elif wires and wires.area().size.x > 100.0:
		# Щиток занимает середину экрана: сообщения встают узким столбцом слева от него.
		at.x = 24.0
		width = clampf(wires.area().position.x - 44.0, 180.0, 520.0)
	if _messages.position != at:
		_messages.position = at
	if _messages_width != width:
		_messages_width = width
		for l: Control in [_task] + _toasts.get_children():
			l.custom_minimum_size.x = width
		_messages.reset_size()
	if on == _at_desk:
		return
	_at_desk = on
	_back(_task, on)
	for l in _toasts.get_children():
		_back(l, on)
	_task_timer = 0.0


# ---------------------------------------------------------------- сведения по Tab

func _build_info() -> void:
	_info = PanelContainer.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.visible = false
	_place(_info, Control.PRESET_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	_info.add_child(row)
	_info_text = UiStyle.label("", 20)
	_info_text.custom_minimum_size = Vector2(400, 0)
	row.add_child(_info_text)
	_info_side = UiStyle.label("", 18, UiStyle.DIM, UiStyle.mono())
	row.add_child(_info_side)


func _refresh_info() -> void:
	var sh := game.shared
	var lines: Array[String] = ["Лобби %s" % Net.code, ""]
	for p: PlayerInfo in game.players.values():
		lines.append("%s%s" % [p.name, "" if p.alive else ", погиб"])
	lines.append("")
	lines.append("На счету: %s" % Rules.money(sh[&"money"]))
	lines.append("Снимков в памяти: %d из %d" % [game.computer.photos().size(), game.computer.capacity()])
	# Днём о поломках молчим и здесь.
	if sh[&"power"] or game.is_night():
		lines.append("Электричество: %s" % ("%d %%" % ceili(game.power.charge()) if sh[&"power"] else "НЕТ"))
	var under := int(game.hallucinations.exposure)
	if under >= 60:
		lines.append("Вы под землёй: %d мин%s" % [under / 60, ", рассудок подводит" if game.hallucinations.mad() else ""])
	var orders: Dictionary = sh[&"orders"]
	if not orders.is_empty():
		var names: Array[String] = []
		for id: String in orders:
			names.append(str(Rules.shop_item(id)["name"]) + (" ×%d" % orders[id] if int(orders[id]) > 1 else ""))
		lines.append("В пути: " + ", ".join(names))
	_info_text.text = "\n".join(lines)
	_info_side.text = "WASD    ходить\nShift   бежать\nCtrl    присесть\nПробел  прыгнуть\nE       действие, отпустить тележку\nF       фонарик\n1 2 3 4 вещи в руках\nЛКМ     выстрелить, поставить капкан\nПКМ     повернуть фонарь тележки\nR       перезарядить\nG       положить вещь\nV       говорить (если включено в настройках)\nM       выключить микрофон\nEsc     меню"


# ---------------------------------------------------------------- события

func show_damage(from_pos: Vector3) -> void:
	_hurt = 1.0
	var d := from_pos - game.me.global_position
	var local := Basis(Vector3.UP, -game.me.yaw) * d
	_hurt_dir = Vector2(local.x, local.z).normalized()


## Скример: на миг темнеет по краям.
func on_scare() -> void:
	_hurt = 0.55
	_hurt_dir = Vector2.ZERO


## Кто-то скребётся у двери: пора включать свет.
func on_scratch() -> void:
	_scratch = 3.0
	_task_timer = 0.0


## Схема щитка на весь экран.
func open_panel(i: int, pairs: Array, tracks: Array) -> void:
	close_panel(false)
	_panel = PanelTask.new()
	_panel.game = game
	_root.add_child(_panel)
	# Под сообщениями и часами, но поверх картинки.
	_root.move_child(_panel, 1)
	_panel.start(i, pairs, tracks)


func close_panel(done: bool) -> void:
	if _panel:
		_panel.close(done)
		_panel_done = _panel
		_panel = null


func panel() -> PanelTask:
	return _panel


func on_death(who: String) -> void:
	_death_reason = who.replace("Его ", "Вас ")
	_hurt = 1.0


func on_phase() -> void:
	if _results:
		_results.queue_free()
		_results = null
	match game.phase():
		Game.Phase.NIGHT:
			_phase_note = 6.0
			_center.text = "Ночь %d" % int(game.shared[&"night"])
			_center_note.text = "До рассвета %d мин. Снимите существо и вернитесь в будку." % roundi(Rules.night_seconds / 60.0)
			_black = 1.0
			Sfx.play("night_start", -4.0)
		Game.Phase.RESULTS:
			_phase_note = 0.0
			_results = ResultsPanel.new()
			_results.game = game
			_place(_results, Control.PRESET_CENTER)
			Sfx.play("results", -6.0)
		Game.Phase.DAY:
			_phase_note = 6.0
			_center.text = "День"
			_center_note.text = "Заберите заказ, подготовьтесь и проголосуйте, чтобы начать ночь."
			_black = 1.0
			Sfx.play("day_start", -6.0)


## Вспышка слепит тех, кто стоит перед камерой.
func _on_flash() -> void:
	var eye := game.cart.eye.global_transform
	var me := game.me.camera.global_transform
	var d := eye.origin.distance_to(me.origin)
	if d > 26.0:
		return
	var q := PhysicsRayQueryParameters3D.create(eye.origin, me.origin, 1)
	if not game.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	var to_me := (me.origin - eye.origin).normalized()
	var facing := maxf(0.0, -me.basis.z.dot(-to_me)) * maxf(0.0, -eye.basis.z.dot(to_me))
	_flash = clampf(0.10 + facing * 1.1 * (1.0 - d / 30.0), 0.0, 0.95)


# ---------------------------------------------------------------- пауза

func toggle_pause() -> void:
	if _pause:
		_pause.queue_free()
		_pause = null
		return
	_pause = Control.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_pause)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 380
	panel.add_child(box)
	box.add_child(UiStyle.label("Меню", 36, UiStyle.TEXT, UiStyle.title_font()))
	box.add_child(UiStyle.paragraph("Код лобби: %s. Игра не останавливается: существа вас по-прежнему ищут." % Net.code, 380))
	box.add_child(UiStyle.gap(6))
	box.add_child(UiStyle.button("Продолжить", toggle_pause))
	box.add_child(UiStyle.button("Настройки", func() -> void:
		panel.visible = false
		var s := SettingsPanel.new()
		center.add_child(s)
		s.closed.connect(func() -> void: panel.visible = true)))
	box.add_child(UiStyle.button("Выйти из игры" if not game.is_host() else "Закончить игру для всех", func() -> void: game.left_requested.emit()))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mute"):
		Voice.muted = not Voice.muted
		toast("Микрофон выключен." if Voice.muted else "Микрофон включён.")


# ---------------------------------------------------------------- каждый кадр

func _process(delta: float) -> void:
	var me := game.me
	var desk := game.computer.operating() and me.info.alive
	var menu := _pause != null or _results != null
	me.busy = desk or menu or _panel != null
	var wires := _panel != null or is_instance_valid(_panel_done)
	UiStyle.set_mouse(not me.busy)
	_update_prompt(me, menu or wires, desk)
	_update_items(me, menu or wires)
	_update_corner(desk)
	_update_center(delta, me, menu)
	_update_fx(delta, me)
	_place_messages(desk)
	_info.visible = Input.is_action_pressed("info") and not menu
	if _info.visible:
		_refresh_info()
	_scratch -= delta
	_task_timer -= delta
	if _task_timer <= 0.0:
		_task_timer = 0.5
		_task.text = _task_text() if Settings.show_hints and me.info.alive and not menu and not wires else ""
	_task.visible = _task.text != ""


func _update_prompt(me: LocalPlayer, menu: bool, desk: bool) -> void:
	_cross.visible = me.info.alive and not menu and not desk
	_cross.progress = me.hold_progress
	_cross.active = me.target != null
	var text := ""
	var ok := true
	if menu or desk or not me.info.alive or me.task != &"":
		pass
	elif me.pushing != 0:
		if me.turning_lamp:
			text = "Двигайте мышь: фонарь поворачивается"
		elif absf(game.cart.speed) < 0.1:
			text = "W и S — катить, Shift — быстрее, ПКМ — повернуть фонарь, E — отпустить"
	elif me.turning_lamp:
		text = "Двигайте мышь: фонарь поворачивается"
	elif me.target:
		var d := game.interactions.describe(me.target)
		ok = d.get("ok", false)
		text = d.get("text", "")
		if ok and text != "":
			text = ("E (держать) — " if float(d.get("hold", 0.0)) > 0.0 else "E — ") + text + str(d.get("more", ""))
	_prompt.text = text
	_prompt.add_theme_color_override("font_color", UiStyle.TEXT if ok else UiStyle.DIM)


func _update_items(me: LocalPlayer, menu: bool) -> void:
	var p := me.info
	var texts := [
		"1  Фонарик" if p.flashlight else "",
		"2  Дробовик  %d + %d" % [p.loaded, p.shells] if p.shotgun else ("Патроны  %d" % p.shells if p.shells > 0 else ""),
		"3  Капкан  %d" % p.traps if p.traps > 0 else "",
		"4  Инструменты" if p.tools else "",
	]
	for i in 4:
		var box := _slot_boxes[i]
		box.visible = texts[i] != "" and p.alive and not menu and not _at_desk
		_slots[i].text = texts[i]
		var on := me.held == i + 1 or (i == 0 and me.light_on)
		_slots[i].add_theme_color_override("font_color", UiStyle.AMBER if on else UiStyle.TEXT)
		if box.get_meta("on", -1) != int(on):
			box.set_meta("on", int(on))
			box.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0.5), Vector2(14, 8), UiStyle.AMBER if on else Color.TRANSPARENT, 0, 2))
	_hp.value = p.hp / Rules.HP_MAX
	_hp.visible = p.alive and p.hp < Rules.HP_MAX - 0.5 and not menu
	_stamina.value = me.stamina
	_stamina.visible = p.alive and me.stamina < 0.995 and not menu
	_stamina.modulate = UiStyle.RED if me.tired else Color.WHITE


func _update_corner(desk: bool) -> void:
	_clock.text = game.clock_text()
	_clock.get_parent().visible = _results == null
	var lines: Array[String] = []
	if desk and not _at_desk:
		lines.append("E — встать из-за компьютера")
	if game.voice.on_air():
		lines.append("Рация: связь есть")
	elif game.voice.jammed_here():
		lines.append("Рация: помехи, связи нет")
	if Voice.muted:
		lines.append("Микрофон выключен (M)")
	elif Voice.mic_error != "":
		lines.append(Voice.mic_error)
	var votes: Dictionary = game.shared[&"votes"]
	if not votes.is_empty() and game.phase() != Game.Phase.RESULTS:
		lines.append("Голосов за %s: %d из %d" % ["конец ночи" if game.is_night() else "начало ночи", votes.size(), game.voters().size()])
	_status.text = "\n".join(lines)
	_status.visible = not lines.is_empty()
	for p: PlayerInfo in game.players.values():
		var on := Voice.is_speaking(p.id) and (p.id == Net.my_id or _hears(p))
		if on and not _talk_rows.has(p.id):
			_talk_rows[p.id] = _talk_row(p)
		elif not on and _talk_rows.has(p.id):
			_talk_rows[p.id].queue_free()
			_talk_rows.erase(p.id)
	for id: int in _talk_rows.keys():
		if not game.players.has(id):
			_talk_rows[id].queue_free()
			_talk_rows.erase(id)
		else:
			(_talk_rows[id].get_child(1) as ProgressBar).value = clampf(Voice.level(id) * 5.0, 0.0, 1.0)


func _talk_row(p: PlayerInfo) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiStyle.shadowed(UiStyle.label(p.name, 18, UiStyle.AMBER if p.id == Net.my_id else UiStyle.TEXT))
	row.add_child(l)
	var b := _bar(UiStyle.GREEN, 5)
	b.custom_minimum_size.x = 60
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	_talk.add_child(row)
	return row


## Имя говорящего показываем только тем, кто его слышит: иначе оно выдавало бы, кто жив.
func _hears(p: PlayerInfo) -> bool:
	return Voice.audible(p.id, game.me.camera.global_position)


func _update_center(delta: float, me: LocalPlayer, menu: bool) -> void:
	_phase_note = maxf(0.0, _phase_note - delta)
	var news := game.storm.news() if _phase_note > 0.0 and game.is_night() else ""
	if news != "" and _center_news.text == "":
		_phase_note = NEWS_SECONDS
		if _at_desk:
			# Монитор закрывает середину экрана: сидящему за ним пишем поверх монитора.
			toast(news, NEWS_SECONDS)
	_center_news.text = news
	var dead := not me.info.alive
	if dead and game.phase() != Game.Phase.RESULTS and _phase_note <= 0.0:
		_center.text = "Вы погибли"
		_center_note.text = _death_reason
		var watched: PlayerInfo = game.players.get(me.spectating)
		_watch.text = "Вы наблюдаете за игроком %s.  ЛКМ и ПКМ — сменить.  Утром вы вернётесь." % watched.name if watched else "Живых не осталось."
	else:
		_watch.text = ""
	var shown := not menu and (_phase_note > 0.0 or dead)
	var a := clampf(_phase_note / 1.2, 0.0, 1.0) if _phase_note > 0.0 else (0.55 if dead else 0.0)
	_center.visible = shown
	_center_note.visible = shown
	_center_news.visible = shown and news != ""
	_center.modulate.a = a
	_center_note.modulate.a = a
	_center_news.modulate.a = a
	_watch.visible = not menu


func _update_fx(delta: float, me: LocalPlayer) -> void:
	_hurt = move_toward(_hurt, 0.0, delta * 0.8)
	_flash = move_toward(_flash, 0.0, delta * 1.3)
	_black = move_toward(_black, 0.0, delta * 0.7)
	var dread := 0.0
	if me.info.alive and game.is_night():
		dread = maxf(game.creatures.dread(me.camera.global_position), game.hallucinations.dread(me.camera.global_position))
	_fx.set_shader_parameter("hurt", _hurt)
	_fx.set_shader_parameter("hurt_dir", _hurt_dir)
	_fx.set_shader_parameter("weak", (1.0 - me.info.hp / Rules.HP_MAX) if me.info.alive else 0.0)
	_fx.set_shader_parameter("dread", dread)
	_fx.set_shader_parameter("flash", _flash)
	_fx.set_shader_parameter("black", _black)
	# Чем ближе опасность и чем хуже здоровье, тем чаще стучит сердце.
	var fear := maxf(dread, (1.0 - me.info.hp / Rules.HP_MAX) * 0.9 if me.info.alive else 0.0)
	_heart -= delta
	if fear > 0.12 and _heart <= 0.0:
		_heart = lerpf(1.25, 0.52, fear)
		Sfx.play("heartbeat", lerpf(-20.0, -3.0, fear))


# ---------------------------------------------------------------- подсказка, что делать

func _task_text() -> String:
	var sh := game.shared
	var cart := game.cart
	var here := Layout.in_booth(game.me.global_position)
	var n := game.computer.photos().size()
	if _scratch > 0.0 and here and not game.world.booth.is_lit() and not game.me.is_scared():
		return "У двери кто-то скребётся! " + ("Включите свет!" if sh[&"power"] else "Света нет: отбивайтесь или бегите.")
	if _at_desk:
		# Остальное оператор видит на самом мониторе.
		return ""
	if game.phase() == Game.Phase.DAY:
		# Днём о поломках ни слова: что натворила буря, расскажет начало ночи.
		if int(sh[&"storm"]) == 1 and not game.storm.struck():
			return "Надвигается буря. Успейте продать снимки и сделать заказ."
		if not sh[&"power"]:
			return "День. Проголосуйте на пульте в будке, чтобы начать ночь."
		if not game.computer.online():
			return "День. Верните тележку в будку: без роутера компьютер не выйдет в интернет."
		if n > 0:
			return "День. Продайте оставшиеся снимки на компьютере."
		return "День. Закажите, что нужно, и проголосуйте на пульте в будке, чтобы начать ночь."
	if game.any_broken():
		# Сначала о поломках говорит заголовок ночи, за ним подсказка, как чинить. Начало ночи прошло —
		# молчим: обычные советы до починки только сбивали бы с толку.
		return _repair_text() if _phase_note <= 0.0 and game.storm.telling() else ""
	if not sh[&"power"]:
		return "Электричество кончилось. Возьмите фонарик и перезапустите трансформатор: к нему ведёт тропинка направо от будки."
	if here and sh[&"light"] and game.is_night() and game.power.charge() < 99.0:
		return "Выключите свет: он тратит электричество в пять раз быстрее. Включайте, только когда у двери кто-то скребётся."
	if cart.underground():
		if n >= game.computer.capacity():
			return "Память заполнена. Везите тележку обратно в будку."
		if sh[&"operator"] == 0:
			return "За компьютером никого нет: снимать некому."
		return "Ищите существо. Оно погонится за вами, пока оператор не сделает снимок."
	if cart.in_booth():
		if n > 0:
			return "Тележка в будке, интернет есть. Продайте снимки на компьютере."
		if int(sh[&"stats"].get("sold", 0)) > 0:
			return "Снимки проданы. Можно вернуться в шахту или собраться в будке и проголосовать за конец ночи."
		if not game.me.info.flashlight and here:
			return "Возьмите фонарик со стены. Один игрок остаётся за компьютером, остальные катят тележку в шахту."
		return "Выкатите тележку из будки и довезите до рельсов прямо по дороге."
	if n > 0:
		return "Верните тележку в будку: без роутера снимки не продать."
	return "Заведите тележку на рельсы и спускайтесь в шахту. Стрелки на развилках переводятся рычагом."


## Что сломала буря и как это чинить.
func _repair_text() -> String:
	var lines: Array[String] = []
	var pair := "вдвоём" if game.repair_crew() > 1 else "в одиночку"
	if game.broken("tree"):
		lines.append("Ель перегородила вход в шахту: распилите её %s, распилено %d %%." % [pair, int(game.sawing.cut() * 100.0)])
	if game.broken("power"):
		lines.append("Щитки у трансформатора сгорели: починено %d из %d. К нему ведёт тропинка направо от будки." % [game.panels.fixed_count(), game.panels.list().size()])
	if game.broken("link"):
		lines.append("Антенну сорвало, компьютер не видит камеру. Поставьте новую %s: вышка слева от будки, готово %d из %d." % [pair, game.antenna.hits(), Rules.CHECKS])
	if not game.me.info.tools:
		lines.append("Набор инструментов возьмите в будке, у стены слева от компьютера.")
	return "\n".join(lines)
