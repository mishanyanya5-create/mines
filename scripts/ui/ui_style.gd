class_name UiStyle
## Цвета, шрифты и готовые элементы интерфейса.

const AMBER := Color("e8a33d")
const RED := Color("d0452f")
const GREEN := Color("8fb36a")
const TEXT := Color("d8d4c8")
const DIM := Color("8f8b7d")
const PANEL := Color(0.040, 0.046, 0.050, 0.95)
const LINE := Color(1.0, 1.0, 1.0, 0.12)

static var _theme: Theme = null


static func font() -> Font:
	return load("res://assets/fonts/ui.tres")


static func mono() -> Font:
	return load("res://assets/fonts/mono.tres")


static func title_font() -> Font:
	return load("res://assets/fonts/title.tres")


static func box(bg: Color, pad := Vector2(16, 10), border := Color.TRANSPARENT, left := 0, bottom := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.border_width_left = left
	b.border_width_bottom = bottom
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	return b


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	for c: String in ["Button", "OptionButton", "CheckButton"]:
		t.set_color("font_color", c, TEXT)
		t.set_color("font_hover_color", c, AMBER)
		t.set_color("font_focus_color", c, TEXT)
		t.set_color("font_pressed_color", c, AMBER)
		t.set_color("font_hover_pressed_color", c, AMBER)
		t.set_color("font_disabled_color", c, Color(DIM, 0.55))
	for c: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, box(Color(1, 1, 1, 0.055), Vector2(18, 10), LINE, 0, 1))
		t.set_stylebox("hover", c, box(Color(AMBER, 0.13), Vector2(18, 10), AMBER, 0, 1))
		t.set_stylebox("pressed", c, box(Color(AMBER, 0.22), Vector2(18, 10), AMBER, 0, 1))
		t.set_stylebox("disabled", c, box(Color(1, 1, 1, 0.025), Vector2(18, 10), Color(1, 1, 1, 0.05), 0, 1))
		var focus := box(Color.TRANSPARENT, Vector2(18, 10))
		focus.draw_center = false
		focus.border_color = Color(AMBER, 0.65)
		focus.set_border_width_all(1)
		t.set_stylebox("focus", c, focus)
	for s: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(s, "CheckButton", box(Color.TRANSPARENT, Vector2(0, 6)))
	t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.45), Vector2(14, 10), LINE, 0, 1))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0.25), Vector2(14, 10), AMBER, 0, 2))
	t.set_stylebox("read_only", "LineEdit", box(Color(0, 0, 0, 0.3), Vector2(14, 10)))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(DIM, 0.7))
	t.set_color("caret_color", "LineEdit", AMBER)
	t.set_color("selection_color", "LineEdit", Color(AMBER, 0.35))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Vector2(28, 24)))
	t.set_stylebox("panel", "PopupMenu", box(Color(0.06, 0.065, 0.07, 1.0), Vector2(8, 8)))
	t.set_stylebox("hover", "PopupMenu", box(Color(AMBER, 0.18), Vector2(8, 4)))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", AMBER)
	var rail := box(Color(1, 1, 1, 0.14), Vector2.ZERO)
	rail.content_margin_top = 2
	rail.content_margin_bottom = 2
	var fill := box(AMBER, Vector2.ZERO)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.12), Vector2.ZERO))
	t.set_stylebox("fill", "ProgressBar", box(AMBER, Vector2.ZERO))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 12)
	_theme = t
	return t


static func label(text: String, size := 20, color := TEXT, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if f:
		l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Текст, который переносится по словам в пределах заданной ширины.
static func paragraph(text: String, width: float, size := 18, color := DIM) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(text: String, action: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func() -> void:
		Sfx.play("ui", -12.0, 0.04)
		action.call())
	return b


static func gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Тень под текстом, чтобы он читался поверх картинки.
static func shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.78))
	l.add_theme_constant_override("outline_size", 6)
	return l


## Должна ли мышь сейчас крутить камеру (в проверках настоящая мышь не захватывается).
static var mouse_captured := false


## Захватить или отпустить мышь. В проверках мышь не трогаем.
static func set_mouse(captured: bool) -> void:
	mouse_captured = captured
	if Settings.test_mode:
		return
	var want := Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want:
		Input.mouse_mode = want


## Захватить мышь заново: в Windows захват иногда «замирает» после переключения окон.
static func recapture_mouse() -> void:
	if Settings.test_mode or not mouse_captured:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
