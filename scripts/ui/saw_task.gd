class_name SawTask
extends Control
## Экран пильщика: чей ход, скорость руки, срез ствола с сучками и ритм.

const WOOD := Color(0.72, 0.53, 0.32)
const KNOT := Color(0.34, 0.19, 0.09)

var game: Game
var _speed := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	visible = game.me.task == &"saw" and game.me.info.alive
	if not visible:
		return
	_t += delta
	var s := game.sawing
	var v := s.speed if int(s.data()[&"turn"]) == s.side(Net.my_id) or not s.solo() else -s.speed
	_speed = lerpf(_speed, maxf(v, 0.0), 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	var mid := size * 0.5
	_draw_trunk(Vector2(mid.x - 330.0, mid.y + 40.0))
	_draw_gauge(Vector2(mid.x + 320.0, mid.y + 40.0))
	_draw_call(Vector2(mid.x, size.y - 210.0))


## Срез ствола: сколько уже прошли и где ждут сучки.
func _draw_trunk(c: Vector2) -> void:
	var r := 92.0
	var cut := game.sawing.cut()
	draw_circle(c, r + 9.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(c, r + 4.0, Color(0.21, 0.13, 0.08), true, -1.0, true)
	draw_circle(c, r, WOOD, true, -1.0, true)
	for i in range(1, 6):
		draw_arc(c, r * i / 6.0, 0, TAU, 48, Color(0.45, 0.30, 0.16, 0.55), 1.6, true)
	for k in Sawing.KNOTS:
		_band(c, r, k.x, k.y, Color(KNOT, 0.80))
	_band(c, r, 0.0, cut, Color(0.03, 0.025, 0.02, 0.86))
	var y := lerpf(-r, r, cut)
	var half := sqrt(maxf(r * r - y * y, 0.0))
	draw_line(c + Vector2(-half - 26.0, y), c + Vector2(half + 26.0, y), Color(0.85, 0.87, 0.88), 3.5, true)
	_text(c + Vector2(0, r + 38.0), "%d %%" % int(cut * 100.0), 26, UiStyle.TEXT, UiStyle.mono())
	if Sawing.in_knot(cut):
		_text(c + Vector2(0, -r - 22.0), "СУЧОК", 22, UiStyle.AMBER, UiStyle.title_font())


## Часть круга между глубинами a и b (0 — верх, 1 — низ).
func _band(c: Vector2, r: float, a: float, b: float, col: Color) -> void:
	if b - a < 0.004:
		return
	var pts := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var y := lerpf(-r, r, lerpf(a, b, float(i) / n))
		pts.append(c + Vector2(sqrt(maxf(r * r - y * y, 0.0)), y))
	for i in range(n, -1, -1):
		var y := lerpf(-r, r, lerpf(a, b, float(i) / n))
		pts.append(c + Vector2(-sqrt(maxf(r * r - y * y, 0.0)), y))
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		draw_colored_polygon(pts, col)


## Скорость руки: держать стрелку в зелёном.
func _draw_gauge(c: Vector2) -> void:
	var s := game.sawing
	var z := s.zone()
	var h := 210.0
	var w := 26.0
	var top := z.z * 1.22
	var y := func(v: float) -> float: return c.y + h * 0.5 - h * clampf(v / top, 0.0, 1.0)
	draw_rect(Rect2(c.x - w * 0.5 - 4, c.y - h * 0.5 - 4, w + 8, h + 8), Color(0, 0, 0, 0.55))
	for seg: Array in [[0.0, z.x, Color(1, 1, 1, 0.13)], [z.x, z.y, Color(UiStyle.GREEN, 0.85)], [z.y, z.z, Color(UiStyle.AMBER, 0.75)], [z.z, top, Color(UiStyle.RED, 0.85)]]:
		var y0: float = y.call(seg[1])
		var y1: float = y.call(seg[0])
		draw_rect(Rect2(c.x - w * 0.5, y0, w, y1 - y0), seg[2])
	var at: float = y.call(_speed)
	var on := s.my_turn()
	var col := UiStyle.TEXT if on else UiStyle.DIM
	draw_rect(Rect2(c.x - w * 0.5 - 8, at - 2.5, w + 16, 5), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(c.x - w * 0.5 - 7, at - 1.5, w + 14, 3), col)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x + w * 0.5 + 10, at), Vector2(c.x + w * 0.5 + 24, at - 8), Vector2(c.x + w * 0.5 + 24, at + 8)]), col)
	_text(c + Vector2(0, h * 0.5 + 34.0), "СКОРОСТЬ", 17, UiStyle.DIM, UiStyle.mono())
	# Ритм: чем ровнее чередование, тем глубже берёт пила.
	var beat: int = s.data()[&"beat"]
	for i in Sawing.BEAT_MAX:
		draw_circle(c + Vector2(92.0, h * 0.5 - 8.0 - i * 21.0), 5.5, UiStyle.AMBER if i < beat else Color(1, 1, 1, 0.15), true, -1.0, true)
	_text(c + Vector2(92.0, h * 0.5 + 34.0), "РИТМ", 17, UiStyle.DIM, UiStyle.mono())


## Что делать прямо сейчас.
func _draw_call(at: Vector2) -> void:
	var s := game.sawing
	var d := s.data()
	var title := ""
	var note := ""
	var col := UiStyle.TEXT
	var arrow := 0.0
	if not s.working():
		title = "НУЖЕН НАПАРНИК"
		note = "Пила двуручная: второй берётся за неё с другой стороны ствола"
		col = UiStyle.AMBER
	elif d[&"jam"]:
		title = "ПОЛОТНО ЗАКУСИЛО"
		note = "Дёрните одновременно: ЛКМ" if not s.solo() else "Дёрните: ЛКМ"
		col = UiStyle.RED if fmod(_t, 0.7) < 0.45 else UiStyle.AMBER
	elif s.solo():
		var pull := int(d[&"turn"]) == s.side(Net.my_id)
		title = "ТЯНИТЕ НА СЕБЯ" if pull else "ТОЛКАЙТЕ ОТ СЕБЯ"
		note = "Ведите мышь %s плавно, держите скорость в зелёной зоне" % ("вниз" if pull else "вверх")
		arrow = 1.0 if pull else -1.0
	elif s.my_turn():
		title = "ТЯНИТЕ НА СЕБЯ"
		note = "Сучок: ведите мышь вниз медленно" if Sawing.in_knot(s.cut()) else "Ведите мышь вниз плавно, держите скорость в зелёной зоне"
		arrow = 1.0
	else:
		var other := 0
		for id in s.workers():
			if id != Net.my_id:
				other = id
		title = "ОТПУСКАЙТЕ"
		note = "Тянет %s: не дёргайте, отведите мышь вверх" % game.name_of(other)
		col = UiStyle.DIM
	if s.hint_t > 0.0:
		_text(at + Vector2(0, -92), s.hint, 24, Color(UiStyle.RED, minf(s.hint_t, 1.0)))
	_text(at, title, 38, col, UiStyle.title_font())
	_text(at + Vector2(0, 32), note, 19, UiStyle.TEXT)
	_text(at + Vector2(0, 60), "E — отойти", 17, UiStyle.DIM)
	if arrow != 0.0:
		for side: float in [-1.0, 1.0]:
			_draw_arrow(at + Vector2(side * 262.0, -14.0), arrow, s.pull)


func _draw_arrow(c: Vector2, dir: float, fill: float) -> void:
	var h := 62.0
	var shape := PackedVector2Array([Vector2(-7, -h * 0.5), Vector2(7, -h * 0.5), Vector2(7, 6), Vector2(19, 6), Vector2(0, h * 0.5), Vector2(-19, 6), Vector2(-7, 6)])
	for i in shape.size():
		shape[i].y *= dir
		shape[i] += c
	draw_colored_polygon(shape, Color(1, 1, 1, 0.18))
	var bar := Rect2(c.x - 24.0, c.y - h * 0.5, 48.0, h * clampf(fill, 0.0, 1.0))
	if dir < 0.0:
		bar.position.y = c.y + h * 0.5 - bar.size.y
	if bar.size.y < 1.0:
		return
	var clip := PackedVector2Array([bar.position, bar.position + Vector2(bar.size.x, 0), bar.end, bar.position + Vector2(0, bar.size.y)])
	for poly in Geometry2D.intersect_polygons(shape, clip):
		if Geometry2D.triangulate_polygon(poly).size() > 0:
			draw_colored_polygon(poly, UiStyle.AMBER)


func _text(at: Vector2, s: String, fs: int, col: Color, f: Font = null) -> void:
	if f == null:
		f = UiStyle.font()
	var p := Vector2(at.x - 700.0, at.y)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_CENTER, 1400.0, fs, 7, Color(0.02, 0.02, 0.03, 0.75 * col.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_CENTER, 1400.0, fs, col)
