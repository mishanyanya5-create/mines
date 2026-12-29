class_name ResultsPanel
extends PanelContainer
## Итоги ночи.

var game: Game
var _button: Button
var _timer: Label


func _ready() -> void:
	theme = UiStyle.theme()
	custom_minimum_size = Vector2(980, 0)
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, Vector2(44, 34)))
	var s: Dictionary = game.shared[&"summary"]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	box.add_child(UiStyle.label("Ночь %d закончена" % int(s.get("night", 1)), 50, UiStyle.TEXT, UiStyle.title_font()))
	box.add_child(UiStyle.label(str(s.get("why", "")), 21, UiStyle.DIM))
	box.add_child(UiStyle.gap(16))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 48)
	box.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 470
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	_line(left, "Снимков сделано", str(int(s.get("taken", 0))))
	_line(left, "Снимков продано", str(int(s.get("sold", 0))))
	_line(left, "Встреч с существом", str(int(s.get("meets", 0))))
	_line(left, "Заработано", Rules.money(int(s.get("earned", 0))), UiStyle.GREEN if int(s.get("earned", 0)) > 0 else UiStyle.TEXT)
	_line(left, "Потрачено в магазине", Rules.money(int(s.get("spent", 0))))
	_line(left, "На счету", Rules.money(int(s.get("money", 0))), UiStyle.AMBER)
	left.add_child(UiStyle.gap(10))
	var dead: Array = s.get("deaths", [])
	var alive: Array = s.get("survivors", [])
	left.add_child(UiStyle.paragraph("Вернулись: %s" % (", ".join(alive) if not alive.is_empty() else "никто"), 470, 19, UiStyle.TEXT))
	if not dead.is_empty():
		left.add_child(UiStyle.paragraph("Погибли: %s. Утром снова будут в строю." % ", ".join(dead), 470, 19, UiStyle.RED))
	if int(s.get("left", 0)) > 0:
		left.add_child(UiStyle.paragraph("В памяти остались непроданные снимки: %d. Их можно продать днём." % int(s["left"]), 470, 19, UiStyle.DIM))
	var right := VBoxContainer.new()
	cols.add_child(right)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(374, 280)
	pic.texture = game.computer.images.get(int(s.get("best_id", 0)))
	if pic.texture and int(s.get("best", 0)) > 0:
		right.add_child(pic)
		right.add_child(UiStyle.label("Лучший снимок ночи: %s" % Rules.money(int(s["best"])), 19, UiStyle.AMBER))
	else:
		var none := UiStyle.paragraph("Ни одного удачного снимка за эту ночь.", 374, 20)
		none.custom_minimum_size.y = 200
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(none)
	box.add_child(UiStyle.gap(14))
	var row := HBoxContainer.new()
	box.add_child(row)
	_button = UiStyle.button("Продолжить", _continue, 24)
	_button.custom_minimum_size = Vector2(300, 58)
	row.add_child(_button)
	_timer = UiStyle.label("", 19, UiStyle.DIM)
	_timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_timer)


func _continue() -> void:
	if not game.shared[&"votes"].has(Net.my_id):
		Net.to_host("sv_vote")


func _line(box: Container, title: String, value: String, color := UiStyle.TEXT) -> void:
	var row := HBoxContainer.new()
	var a := UiStyle.label(title, 21, UiStyle.DIM)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	row.add_child(UiStyle.label(value, 22, color, UiStyle.mono()))
	box.add_child(row)


func _process(_delta: float) -> void:
	var votes: Dictionary = game.shared[&"votes"]
	var need := game.voters().size()
	_button.disabled = votes.has(Net.my_id)
	_button.text = "Ждём остальных: %d из %d" % [votes.size(), need] if votes.has(Net.my_id) else "Продолжить"
	_timer.text = "Утро наступит через %d с" % ceili(game.time_left)
