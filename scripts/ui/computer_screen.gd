class_name ComputerScreen
extends SubViewport
## То, что показывает монитор в будке. Одна и та же картинка видна и на мониторе,
## и во весь экран у того, кто сидит за компьютером.

const W := 1024
const H := 768
const FEED := Rect2(16, 70, 736, 552)

var computer: Computer
var game: Game

var _root: Control
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _net: Label
var _money: Label
var _clock: Label
## Остаток электричества: число в шапке, полоса под ней и подробности рядом с картой.
var _charge: Control
var _charge_bar: Control
var _power_box: Control

var _feed: TextureRect
var _feed_mat: ShaderMaterial
## Помехи вместо картинки, пока антенна на вышке сорвана.
var _no_signal: Control
var _memory: Control
var _memory_text: Label
var _zoom_text: Label
var _result: Label
var _shoot: Button
var _lamp: Label
var _result_t := 0.0

var _grid: GridContainer
var _cells: Dictionary[int, Control] = {}
var _empty: Label
var _sell: Button
var _sell_note: Label
var _big: Control
var _big_pic: TextureRect
var _big_text: Label

var _shop_rows: Dictionary[String, Dictionary] = {}
var _shop_note: Label
var _transit: Label

var _online := false
var _timer := 0.0


func _ready() -> void:
	size = Vector2i(W, H)
	disable_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	gui_embed_subwindows = true
	_root = Control.new()
	_root.size = Vector2(W, H)
	_root.theme = UiStyle.theme()
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.030, 0.038, 0.036)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_build_header()
	for page: Control in [_build_camera(), _build_photos(), _build_shop()]:
		page.position = Vector2.ZERO
		page.size = Vector2(W, H)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(page)
		_pages.append(page)
	_build_preview()
	game.shared_changed.connect(_on_shared)
	computer.image_ready.connect(_on_image)
	computer.photo_result.connect(_on_result)
	_show_tab(0)
	_refresh_all()


# ---------------------------------------------------------------- шапка

func _build_header() -> void:
	_charge_bar = Control.new()
	_charge_bar.position = Vector2(0, 56)
	_charge_bar.size = Vector2(W, 5)
	_charge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge_bar.draw.connect(_draw_charge_bar)
	_root.add_child(_charge_bar)
	_charge = Control.new()
	_charge.position = Vector2(472, 14)
	_charge.size = Vector2(92, 32)
	_charge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge.draw.connect(_draw_charge)
	_root.add_child(_charge)
	var x := 16.0
	for i in 3:
		var b := Button.new()
		b.text = ["КАМЕРА", "СНИМКИ", "МАГАЗИН"][i]
		b.position = Vector2(x, 10)
		b.size = Vector2([124, 176, 136][i], 46)
		x += b.size.x + 6
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		for s: String in ["normal", "hover", "pressed", "disabled"]:
			var on := s == "disabled"
			b.add_theme_stylebox_override(s, UiStyle.box(Color(UiStyle.AMBER, 0.14 if on else (0.07 if s == "hover" else 0.0)), Vector2(12, 8), UiStyle.AMBER if on else Color.TRANSPARENT, 0, 3))
		b.add_theme_color_override("font_disabled_color", UiStyle.AMBER)
		b.pressed.connect(set_tab.bind(i))
		_root.add_child(b)
		_tabs.append(b)
	_net = UiStyle.label("", 17, UiStyle.TEXT, UiStyle.mono())
	_net.position = Vector2(566, 20)
	_net.size = Vector2(136, 24)
	_net.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_net)
	_money = UiStyle.label("", 20, UiStyle.AMBER, UiStyle.mono())
	_money.position = Vector2(708, 18)
	_money.size = Vector2(190, 26)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_money)
	_clock = UiStyle.label("", 20, UiStyle.TEXT, UiStyle.mono())
	_clock.position = Vector2(918, 18)
	_clock.size = Vector2(90, 26)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_clock)


## Цвет запаса: спокойный, тревожный и почти пустой.
func charge_color() -> Color:
	var c := game.power.charge()
	if c <= 10.0:
		return UiStyle.RED if fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.5 else Color(UiStyle.RED, 0.45)
	return UiStyle.RED if c <= 25.0 else (UiStyle.AMBER if c <= 50.0 else UiStyle.GREEN)


func _draw_charge() -> void:
	var col := charge_color()
	# Молния.
	_charge.draw_colored_polygon(PackedVector2Array([Vector2(11, 3), Vector2(2, 18), Vector2(8, 18), Vector2(5, 30), Vector2(16, 13), Vector2(9, 13), Vector2(13, 3)]), col)
	_charge.draw_string(UiStyle.mono(), Vector2(22, 24), "%d%%" % ceili(game.power.charge()), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)


func _draw_charge_bar() -> void:
	_charge_bar.draw_rect(Rect2(Vector2.ZERO, _charge_bar.size), Color(1, 1, 1, 0.10))
	_charge_bar.draw_rect(Rect2(0, 0, W * game.power.charge() / 100.0, _charge_bar.size.y), charge_color())


## Блок рядом с картой: сколько осталось, на сколько хватит и что тратит.
func _draw_power_box() -> void:
	var f := UiStyle.mono()
	var w := _power_box.size.x
	var col := charge_color()
	_power_box.draw_string(f, Vector2(0, 13), "ЭЛЕКТРИЧЕСТВО", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiStyle.DIM)
	_power_box.draw_string(f, Vector2(0, 50), "%d %%" % ceili(game.power.charge()), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, col)
	var left := game.power.seconds_left()
	var time := "днём заряжается" if left < 0.0 else "хватит на %d:%02d" % [int(left) / 60, int(left) % 60]
	_power_box.draw_string(f, Vector2(0, 46), time, HORIZONTAL_ALIGNMENT_RIGHT, w, 15, UiStyle.TEXT)
	_power_box.draw_rect(Rect2(0, 60, w, 10), Color(1, 1, 1, 0.10))
	_power_box.draw_rect(Rect2(0, 60, w * game.power.charge() / 100.0, 10), col)
	var light: bool = game.shared[&"light"]
	_power_box.draw_string(f, Vector2(0, 90), "Свет горит: расход ×5" if light else "Свет выключен", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiStyle.AMBER if light else UiStyle.TEXT)


func set_tab(i: int) -> void:
	if computer.operating() and i != int(game.shared[&"tab"]):
		Sfx.play_at("key", Layout.COMPUTER_SPEAKER, -8.0, 12.0)
		_big.visible = false
		Net.to_host("sv_tab", [i])


func _show_tab(i: int) -> void:
	for k in 3:
		_pages[k].visible = k == i
		_tabs[k].disabled = k == i
	if i != 1:
		_big.visible = false


# ---------------------------------------------------------------- камера

func _build_camera() -> Control:
	var page := Control.new()
	_feed = TextureRect.new()
	_feed.texture = computer.feed.get_texture()
	_feed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_feed.position = FEED.position
	_feed.size = FEED.size
	_feed_mat = ShaderMaterial.new()
	_feed_mat.shader = load("res://assets/shaders/feed.gdshader")
	_feed.material = _feed_mat
	_feed.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_feed.gui_input.connect(_on_feed_input)
	page.add_child(_feed)
	_no_signal = Control.new()
	_no_signal.position = FEED.position
	_no_signal.size = FEED.size
	_no_signal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_no_signal.visible = false
	_no_signal.draw.connect(_draw_no_signal)
	page.add_child(_no_signal)
	var frame := Control.new()
	frame.position = FEED.position
	frame.size = FEED.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(_draw_frame.bind(frame))
	page.add_child(frame)

	var x := FEED.end.x + 16.0
	var w := W - x - 16.0
	var head := UiStyle.label("СХЕМА ПУТЕЙ", 15, UiStyle.DIM, UiStyle.mono())
	head.position = Vector2(x, 70)
	page.add_child(head)
	var map := RailMap.new()
	map.game = game
	map.position = Vector2(x, 94)
	map.size = Vector2(w, 306)
	page.add_child(map)
	_power_box = Control.new()
	_power_box.position = Vector2(x, 414)
	_power_box.size = Vector2(w, 96)
	_power_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_box.draw.connect(_draw_power_box)
	page.add_child(_power_box)
	_lamp = UiStyle.label("", 15, UiStyle.TEXT, UiStyle.mono())
	_lamp.position = Vector2(x, 518)
	page.add_child(_lamp)
	var keys := UiStyle.label("Камера    мышь или WASD\nФонарь    стрелки\nСнимок    пробел\nЗум       колесо\nВкладки   1  2  3\nВыйти     E", 14, UiStyle.DIM, UiStyle.mono())
	keys.position = Vector2(x, 548)
	keys.add_theme_constant_override("line_spacing", -1)
	page.add_child(keys)

	_shoot = Button.new()
	_shoot.text = "СНИМОК"
	_shoot.focus_mode = Control.FOCUS_NONE
	_shoot.add_theme_font_size_override("font_size", 26)
	_shoot.position = Vector2(16, 640)
	_shoot.size = Vector2(196, 112)
	_shoot.pressed.connect(shoot)
	page.add_child(_shoot)
	_memory_text = UiStyle.label("", 17, UiStyle.TEXT, UiStyle.mono())
	_memory_text.position = Vector2(236, 640)
	page.add_child(_memory_text)
	_memory = Control.new()
	_memory.position = Vector2(236, 668)
	_memory.size = Vector2(516, 20)
	_memory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_memory.draw.connect(_draw_memory)
	page.add_child(_memory)
	_result = UiStyle.label("", 20, UiStyle.TEXT)
	_result.position = Vector2(236, 704)
	_result.size = Vector2(516, 48)
	page.add_child(_result)
	_zoom_text = UiStyle.label("", 17, UiStyle.TEXT, UiStyle.mono())
	_zoom_text.position = Vector2(x, 672)
	_zoom_text.size = Vector2(w, 72)
	page.add_child(_zoom_text)
	return page


func _draw_no_signal() -> void:
	var s := _no_signal.size
	_no_signal.draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.040, 0.042))
	for i in 150:
		var y := randf() * s.y
		var x := randf() * s.x
		_no_signal.draw_rect(Rect2(x, y, minf(randf_range(8, 150), s.x - x), randf_range(1, 3)), Color(1, 1, 1, randf_range(0.02, 0.13)))
	var roll := fmod(Time.get_ticks_msec() * 0.07, s.y + 120.0) - 120.0
	_no_signal.draw_rect(Rect2(0, maxf(roll, 0.0), s.x, minf(120.0, s.y - roll)).intersection(Rect2(Vector2.ZERO, s)), Color(1, 1, 1, 0.035))
	# Днём на экране одни помехи: словами о поломке станет известно только ночью.
	if not game.is_night():
		return
	_no_signal.draw_rect(Rect2(s.x * 0.5 - 200, s.y * 0.5 - 42, 400, 84), Color(0.02, 0.022, 0.024, 0.9))
	_no_signal.draw_string(UiStyle.mono(), Vector2(0, s.y * 0.5 + 15), "НЕТ СИГНАЛА", HORIZONTAL_ALIGNMENT_CENTER, s.x, 42, UiStyle.RED)


func _draw_frame(c: Control) -> void:
	if not computer.linked():
		return
	var s := c.size
	var col := Color(UiStyle.TEXT, 0.55)
	var mid := s * 0.5
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p := mid + Vector2(sx * s.x * 0.36, sy * s.y * 0.36)
			c.draw_line(p, p - Vector2(sx * 34, 0), col, 2.0)
			c.draw_line(p, p - Vector2(0, sy * 34), col, 2.0)
	c.draw_line(mid - Vector2(9, 0), mid + Vector2(9, 0), Color(col, 0.35), 1.0)
	c.draw_line(mid - Vector2(0, 9), mid + Vector2(0, 9), Color(col, 0.35), 1.0)
	var f := UiStyle.mono()
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 1.2) < 0.7
	if blink:
		c.draw_circle(Vector2(26, 26), 6.0, UiStyle.RED, true, -1.0, true)
	c.draw_string(f, Vector2(40, 32), "ТЕЛЕЖКА", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiStyle.TEXT, 0.85))
	# Куда повёрнута камера относительно тележки.
	var bar := Rect2(mid.x - 120, s.y - 22, 240, 2)
	c.draw_rect(bar, Color(col, 0.35))
	c.draw_rect(Rect2(mid.x - 1, s.y - 27, 2, 12), Color(col, 0.6))
	c.draw_circle(Vector2(mid.x - game.cart.cam_yaw / Cart.PAN_LIMIT * 120.0, s.y - 21), 4.0, UiStyle.AMBER, true, -1.0, true)


func _draw_memory() -> void:
	var cap := computer.capacity()
	var n := computer.photos().size()
	var w := (_memory.size.x - 4.0 * (cap - 1)) / cap
	for i in cap:
		var r := Rect2(i * (w + 4.0), 0, w, _memory.size.y)
		if i < n:
			_memory.draw_rect(r, UiStyle.AMBER if n < cap else UiStyle.RED)
		else:
			_memory.draw_rect(r, Color(1, 1, 1, 0.10))


func _on_feed_input(event: InputEvent) -> void:
	if not computer.operating():
		return
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		# Картинку «берут» мышью: она едет за курсором.
		var k := deg_to_rad(Computer.FEED_FOV) / FEED.size.y
		computer.aim(-event.relative.x * k * 1.4, -event.relative.y * k * 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_step(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_step(-1)


func zoom_step(dir: int) -> void:
	if not game.shared[&"zoom"]:
		game.say("Зум не куплен: он есть в магазине.")
		return
	computer.set_zoom(game.cart.zoom + 0.25 * dir)
	Sfx.play_at("key", Layout.COMPUTER_SPEAKER, -14.0, 10.0)


func shoot() -> void:
	if computer.operating() and int(game.shared[&"tab"]) == 0:
		computer.request_photo()


func _on_result(photo: Dictionary) -> void:
	var v := int(photo["value"])
	_result_t = 9.0
	if v > 0:
		_result.text = "Существо в кадре, %d м. Снимок стоит %s" % [roundi(photo["dist"]), Rules.money(v)]
		_result.add_theme_color_override("font_color", UiStyle.GREEN)
	elif int(photo["kind"]) == Rules.Mob.YARD:
		_result.text = "Это тварь из кустов, %d м. За неё не платят: нужна та, что в шахте" % roundi(photo["dist"])
		_result.add_theme_color_override("font_color", UiStyle.AMBER)
	else:
		_result.text = "Существа в кадре нет: за этот снимок не заплатят"
		_result.add_theme_color_override("font_color", UiStyle.DIM)


# ---------------------------------------------------------------- снимки

func _build_photos() -> Control:
	var page := Control.new()
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.position = Vector2(16, 72)
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	page.add_child(_grid)
	_empty = UiStyle.label("Снимков пока нет.\nОни появятся здесь, как только вы сфотографируете существо камерой тележки.", 20, UiStyle.DIM)
	_empty.position = Vector2(16, 300)
	_empty.size = Vector2(W - 32, 80)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_empty)
	_sell = UiStyle.button("", func() -> void: Net.to_host("sv_sell"), 24)
	_sell.focus_mode = Control.FOCUS_NONE
	_sell.position = Vector2(16, 676)
	_sell.size = Vector2(440, 74)
	page.add_child(_sell)
	_sell_note = UiStyle.paragraph("", 530, 18)
	_sell_note.position = Vector2(478, 686)
	page.add_child(_sell_note)
	return page


func _make_cell(p: Dictionary) -> Control:
	var id: int = p["id"]
	var c := Control.new()
	c.custom_minimum_size = Vector2(188, 180)
	var pic := TextureRect.new()
	pic.name = "Pic"
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.size = Vector2(188, 141)
	pic.texture = computer.images.get(id)
	pic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pic.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_preview(p))
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.05)
	back.size = pic.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(back)
	c.add_child(pic)
	var v := int(p["value"])
	var price := UiStyle.label(Rules.money(v) if v > 0 else "пусто", 18, UiStyle.AMBER if v > 0 else UiStyle.DIM, UiStyle.mono())
	price.position = Vector2(0, 146)
	c.add_child(price)
	var del := Button.new()
	del.text = "удалить"
	del.focus_mode = Control.FOCUS_NONE
	del.add_theme_font_size_override("font_size", 14)
	del.add_theme_color_override("font_color", UiStyle.DIM)
	for s: String in ["normal", "hover", "pressed"]:
		del.add_theme_stylebox_override(s, UiStyle.box(Color(1, 1, 1, 0.10 if s == "hover" else 0.0), Vector2(6, 3)))
	del.position = Vector2(122, 146)
	del.size = Vector2(66, 26)
	del.pressed.connect(func() -> void: Net.to_host("sv_delete", [id]))
	c.add_child(del)
	return c


func _refresh_photos() -> void:
	var list := computer.photos()
	var seen := {}
	for p: Dictionary in list:
		seen[p["id"]] = true
		if not _cells.has(p["id"]):
			var c := _make_cell(p)
			_grid.add_child(c)
			_cells[p["id"]] = c
	for id: int in _cells.keys():
		if not seen.has(id):
			_cells[id].queue_free()
			_cells.erase(id)
	_empty.visible = list.is_empty()
	_tabs[1].text = "СНИМКИ %d/%d" % [list.size(), computer.capacity()]
	_memory_text.text = "ПАМЯТЬ  %d из %d" % [list.size(), computer.capacity()]
	_memory.queue_redraw()
	_refresh_net()


func _on_image(id: int) -> void:
	if _cells.has(id):
		(_cells[id].get_node("Pic") as TextureRect).texture = computer.images.get(id)


func _build_preview() -> void:
	_big = Control.new()
	_big.size = Vector2(W, H)
	_big.visible = false
	_root.add_child(_big)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.88)
	shade.size = _big.size
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_big.visible = false)
	_big.add_child(shade)
	_big_pic = TextureRect.new()
	_big_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big_pic.position = Vector2(96, 44)
	_big_pic.size = Vector2(832, 624)
	_big_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(_big_pic)
	_big_text = UiStyle.label("", 22, UiStyle.TEXT)
	_big_text.position = Vector2(96, 688)
	_big_text.size = Vector2(832, 40)
	_big.add_child(_big_text)


func _preview(p: Dictionary) -> void:
	_big_pic.texture = computer.images.get(p["id"])
	var v := int(p["value"])
	var what := "Тварь из кустов: за неё не платят" if int(p["kind"]) == Rules.Mob.YARD else "Существа в кадре нет"
	_big_text.text = "Снимок %d.  %s" % [p["id"], "Расстояние %d м, цена %s" % [roundi(p["dist"]), Rules.money(v)] if v > 0 else what]
	_big.visible = true


# ---------------------------------------------------------------- магазин

func _build_shop() -> Control:
	var page := Control.new()
	var y := 74.0
	var tier := -1
	for it in Rules.SHOP:
		if it["tier"] != tier:
			tier = it["tier"]
			var t := UiStyle.label(Rules.TIER_NAMES[tier], 14, UiStyle.DIM, UiStyle.mono())
			t.position = Vector2(20, y)
			page.add_child(t)
			y += 22
		var row := Panel.new()
		row.add_theme_stylebox_override("panel", UiStyle.box(Color(1, 1, 1, 0.045), Vector2.ZERO))
		row.position = Vector2(16, y)
		row.size = Vector2(W - 32, 86)
		page.add_child(row)
		var title := UiStyle.label(it["name"], 23)
		title.position = Vector2(18, 13)
		row.add_child(title)
		var about := UiStyle.label(it["about"], 17, UiStyle.DIM)
		about.position = Vector2(18, 47)
		row.add_child(about)
		var price := UiStyle.label(Rules.money(it["price"]), 24, UiStyle.AMBER, UiStyle.mono())
		price.position = Vector2(620, 27)
		price.size = Vector2(140, 32)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)
		var id: String = it["id"]
		var b := UiStyle.button("Заказать", func() -> void: Net.to_host("sv_order", [id]), 19)
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(782, 17)
		b.size = Vector2(194, 52)
		row.add_child(b)
		_shop_rows[id] = {"button": b, "price": price}
		y += 94
	_transit = UiStyle.paragraph("", W - 40, 18, UiStyle.TEXT)
	_transit.position = Vector2(20, y + 10)
	page.add_child(_transit)
	_shop_note = UiStyle.paragraph("", W - 40, 18, UiStyle.DIM)
	_shop_note.position = Vector2(20, y + 40)
	page.add_child(_shop_note)
	return page


func _refresh_shop() -> void:
	for id: String in _shop_rows:
		var b: Button = _shop_rows[id]["button"]
		var why := computer.refusal(id)
		b.disabled = why != "" or not _online
		b.text = why if why != "" else "Заказать"
	var orders: Dictionary = game.shared[&"orders"]
	if orders.is_empty():
		_transit.text = "В пути ничего нет."
	else:
		var names: Array[String] = []
		for id: String in orders:
			names.append(str(Rules.shop_item(id)["name"]) + (" ×%d" % orders[id] if int(orders[id]) > 1 else ""))
		_transit.text = "В пути: %s. Привезут %s." % [", ".join(names), "утром" if game.is_night() else "к началу ночи"]
	_shop_note.text = "Заказ привозят на следующее время суток. Коробки оставят у входа в будку." if _online \
		else "Нет интернета. Роутер лежит в тележке: магазин откроется, когда она вернётся в будку."
	_shop_note.add_theme_color_override("font_color", UiStyle.DIM if _online else UiStyle.RED)


# ---------------------------------------------------------------- обновление

func _on_shared(key: StringName) -> void:
	match key:
		&"tab": _show_tab(game.shared[&"tab"])
		&"photos", &"memory_up": _refresh_photos()
		&"money", &"orders", &"zoom", &"phase": _refresh_all()
		&"cart_lamp", &"broken": _refresh_all()


func _refresh_all() -> void:
	_money.text = Rules.money(game.shared[&"money"])
	_zoom_text.text = "ЗУМ  %.2f×" % game.cart.zoom if game.shared[&"zoom"] else "ЗУМ  не куплен"
	_lamp.text = "Фонарь тележки: " + ("горит" if game.shared[&"cart_lamp"] else "выключен")
	_refresh_photos()
	_refresh_shop()


func _refresh_net() -> void:
	_net.text = "ИНТЕРНЕТ ЕСТЬ" if _online else "НЕТ ИНТЕРНЕТА"
	_net.add_theme_color_override("font_color", UiStyle.GREEN if _online else UiStyle.RED)
	var n := computer.photos().size()
	_sell.disabled = n == 0 or not _online
	_sell.text = "Продать всё за %s" % Rules.money(computer.total()) if n > 0 else "Продавать нечего"
	if _online:
		_sell_note.text = "Снимки уйдут покупателю, память компьютера очистится."
		_sell_note.add_theme_color_override("font_color", UiStyle.DIM)
	else:
		_sell_note.text = "Нет интернета. Роутер лежит в тележке: верните её в будку, чтобы продать снимки."
		_sell_note.add_theme_color_override("font_color", UiStyle.RED)


func _process(delta: float) -> void:
	var on := computer.online()
	if on != _online:
		_online = on
		_refresh_net()
		_refresh_shop()
	_clock.text = game.clock_text()
	if game.shared[&"zoom"]:
		_zoom_text.text = "ЗУМ  %.2f×" % game.cart.zoom
	_feed_mat.set_shader_parameter("noise", computer.interference())
	_feed_mat.set_shader_parameter("flash", game.cart.flash_level())
	_no_signal.visible = not computer.linked()
	_shoot.disabled = _no_signal.visible or computer.cooldown() > 0.0 or computer.photos().size() >= computer.capacity()
	if _no_signal.visible and game.is_night():
		_shoot.text = "НЕТ\nСВЯЗИ"
	elif computer.photos().size() >= computer.capacity():
		_shoot.text = "ПАМЯТЬ\nПОЛНА"
	else:
		_shoot.text = "ЗАРЯДКА\nВСПЫШКИ" if computer.cooldown() > 0.0 else "СНИМОК"
	if _result_t > 0.0:
		_result_t -= delta
		if _result_t <= 0.0:
			_result.text = ""
	# Монитор виден только рядом с будкой: издалека его не перерисовываем.
	if DisplayServer.get_name() == "headless":
		return
	if computer.operating():
		render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_timer -= delta
		if _timer <= 0.0:
			_timer = 0.12
			var near := game.me.camera.global_position.distance_to(Layout.DESK) < 16.0
			render_target_update_mode = SubViewport.UPDATE_ONCE if near and game.shared[&"power"] else SubViewport.UPDATE_DISABLED
	_charge.queue_redraw()
	_charge_bar.queue_redraw()
	for c in _pages[0].get_children():
		if c is Control and c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			(c as Control).queue_redraw()
