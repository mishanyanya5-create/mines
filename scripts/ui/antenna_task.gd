class_name AntennaTask
extends Control
## Экран того, кто держит или приваривает антенну: ход работы и проверка на реакцию.

const R := 78.0

var game: Game
var _show := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	visible = game.me.task == &"antenna" and game.me.info.alive
	if not visible:
		_show = 0.0
		return
	_show = move_toward(_show, 0.0 if game.antenna.check.is_empty() else 1.0, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	var a := game.antenna
	var mid := size * 0.5
	_draw_progress(Vector2(mid.x, size.y - 176.0))
	if not a.check.is_empty():
		_draw_check(mid, a.check)
	elif a.verdict_t > 0.0:
		var k := clampf(a.verdict_t / 0.6, 0.0, 1.0)
		_text(Vector2(mid.x, mid.y - 92.0), a.verdict, 34, Color(UiStyle.GREEN if a.verdict_ok else UiStyle.RED, k), UiStyle.title_font())


func _draw_progress(at: Vector2) -> void:
	var a := game.antenna
	var hold := a.role(Net.my_id) == &"hold"
	_text(at, "ВЫ ДЕРЖИТЕ АНТЕННУ" if hold else "ВЫ ПРИВАРИВАЕТЕ АНТЕННУ", 28, UiStyle.TEXT, UiStyle.title_font())
	var w := 46.0
	var x := at.x - (w + 6.0) * Rules.CHECKS * 0.5 + 3.0
	for i in Rules.CHECKS:
		var r := Rect2(x + i * (w + 6.0), at.y + 16.0, w, 12.0)
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))
		draw_rect(r, UiStyle.AMBER if i < a.hits() else Color(1, 1, 1, 0.14))
	var note := "Слушайте сигнал. Когда стрелка войдёт в белую зону — ЛКМ. Попасть должны оба"
	if not a.working():
		note = "Нужен второй: пусть встанет рядом и %s. У него тоже должен быть набор инструментов" % ("приваривает" if hold else "держит антенну")
	elif a.workers().size() == 1:
		note = "Слушайте сигнал. Когда стрелка войдёт в белую зону — ЛКМ"
	_text(at + Vector2(0, 58), note, 18, UiStyle.TEXT if a.working() else UiStyle.AMBER)
	_text(at + Vector2(0, 84), "E — отойти", 17, UiStyle.DIM)


## Кольцо, белая зона и красная стрелка.
func _draw_check(mid: Vector2, c: Dictionary) -> void:
	var k := 1.0 - pow(1.0 - _show, 3.0)
	var r := R * lerpf(1.25, 1.0, k)
	var needle := game.antenna.needle()
	var from := float(c["zone"]) * TAU - PI / 2.0
	var to := from + Antenna.ZONE * TAU
	draw_circle(mid, r + 13.0, Color(0, 0, 0, 0.42 * k), true, -1.0, true)
	draw_arc(mid, r, 0, TAU, 96, Color(UiStyle.TEXT, 0.50 * k), 3.0, true)
	var zone := Color(1, 1, 1, 0.95 * k)
	if c["done"]:
		zone = Color(UiStyle.GREEN if c["ok"] else UiStyle.RED, 0.95)
	draw_arc(mid, r, from, to, 24, zone, 13.0, true)
	if not c["done"] or c["ok"]:
		var n := clampf(needle, 0.0, 1.0)
		var dir := Vector2.from_angle(n * TAU - PI / 2.0)
		draw_line(mid + dir * 24.0, mid + dir * (r + 14.0), Color(0, 0, 0, 0.7 * k), 7.0, true)
		draw_line(mid + dir * 24.0, mid + dir * (r + 14.0), Color(UiStyle.RED, k), 4.0, true)
	draw_circle(mid, 25.0, Color(0.04, 0.045, 0.05, 0.92 * k), true, -1.0, true)
	_text(mid + Vector2(0, 7), "ЛКМ", 18, Color(UiStyle.TEXT, k), UiStyle.mono())
	if c["done"]:
		_text(mid + Vector2(0, r + 50.0), "Есть! Ждём напарника" if c["ok"] and game.antenna.workers().size() > 1 else ("Есть!" if c["ok"] else "Мимо"), 24, UiStyle.GREEN if c["ok"] else UiStyle.RED)


func _text(at: Vector2, s: String, fs: int, col: Color, f: Font = null) -> void:
	if f == null:
		f = UiStyle.font()
	var p := Vector2(at.x - 700.0, at.y)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_CENTER, 1400.0, fs, 7, Color(0.02, 0.02, 0.03, 0.75 * col.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_CENTER, 1400.0, fs, col)
