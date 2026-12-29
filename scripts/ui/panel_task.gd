class_name PanelTask
extends Control
## Щиток вблизи: плата, на которой 15 пар контактов соединяют дорожками своего цвета.
##
## Дорожку ведут от контакта по клеткам. Через чужую дорожку можно провести свою — чужая при
## этом перережется. Законченные дорожки запоминает хост, поэтому отойти можно в любой момент.

const W := Wiring.W
const H := Wiring.H
const COLORS: Array[Color] = [
	Color("e5352b"), Color("f28c28"), Color("f6d32d"), Color("9bd13c"), Color("2fa84f"),
	Color("1fb5a6"), Color("6fdcf5"), Color("2f6fe0"), Color("6a52d8"), Color("b45cf0"),
	Color("ef4fb4"), Color("f7b3c2"), Color("9a5a2c"), Color("f0efe6"), Color("8c9196"),
]

var game: Game
var index := 0
var pairs: Array = []
## Дорожки: клетки от одного контакта к другому. Незаконченные тоже лежат здесь.
var tracks: Array[PackedInt32Array] = []
var finished := false

## Клетка -> номер пары, чей это контакт.
var _pad: Dictionary[int, int] = {}
var _drag := -1
var _sent: Array = []
var _cell := 40.0
var _origin := Vector2.ZERO
var _hover := -1
var _t := 0.0
var _gone := 0.0
## Дорожка, которую только что закончили, вспыхивает.
var _glow: Dictionary[int, float] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS


func start(i: int, p_pairs: Array, p_tracks: Array) -> void:
	index = i
	pairs = p_pairs
	tracks.clear()
	for k in pairs.size():
		_pad[pairs[k][0]] = k
		_pad[pairs[k][1]] = k
		tracks.append(p_tracks[k] as PackedInt32Array)
	_sent = _complete_ones()


## done — щиток готов: показываем это и только потом убираем схему.
func close(done: bool) -> void:
	if not done:
		queue_free()
		return
	finished = true
	_gone = 1.4
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.play("check_ok", -2.0)


func is_complete(k: int) -> bool:
	var t := tracks[k]
	return t.size() > 1 and _pad.get(t[-1], -1) == k


func complete_count() -> int:
	var n := 0
	for k in tracks.size():
		n += int(is_complete(k))
	return n


# ---------------------------------------------------------------- проводка

## Чья дорожка проходит по клетке, или -1.
func track_at(c: int) -> int:
	for k in tracks.size():
		if tracks[k].has(c):
			return k
	return -1


## Взяться за контакт или за уже проложенную дорожку.
func grab(c: int) -> void:
	if finished or c < 0:
		return
	if _pad.has(c):
		_drag = _pad[c]
		tracks[_drag] = PackedInt32Array([c])
	else:
		_drag = track_at(c)
		if _drag < 0:
			return
		tracks[_drag] = tracks[_drag].slice(0, tracks[_drag].find(c) + 1)
	Sfx.play("wire_step", -9.0, 0.06)


## Довести дорожку до клетки: по пути проходим все соседние, даже если мышь двигали рывком.
func drag(c: int) -> void:
	if finished or c < 0:
		return
	for guard in 48:
		if _drag < 0:
			return
		var last := tracks[_drag][-1]
		if last == c:
			return
		var dx := c % W - last % W
		var dy := c / W - last / W
		var ways: Array[int] = []
		if dx != 0:
			ways.append(last + signi(dx))
		if dy != 0:
			ways.append(last + signi(dy) * W)
		if absi(dy) > absi(dx):
			ways.reverse()
		var moved := false
		for n in ways:
			if _step(n):
				moved = true
				break
		if not moved:
			return


func drop() -> void:
	if _drag >= 0 and tracks[_drag].size() < 2:
		tracks[_drag] = PackedInt32Array()
	_drag = -1
	_send()


## Стереть дорожку, которая проходит по клетке или начинается в ней.
func erase(c: int) -> void:
	if finished or c < 0:
		return
	var k := _pad[c] if _pad.has(c) else track_at(c)
	if k < 0 or tracks[k].is_empty():
		return
	tracks[k] = PackedInt32Array()
	_drag = -1
	Sfx.play("wire_cut", -8.0, 0.05)
	_send()


func _step(n: int) -> bool:
	var t := tracks[_drag]
	var back := t.find(n)
	if back >= 0:
		tracks[_drag] = t.slice(0, back + 1)
		return true
	if _pad.has(n) and _pad[n] != _drag:
		return false
	var other := track_at(n)
	if other >= 0:
		tracks[other] = tracks[other].slice(0, tracks[other].find(n))
		if tracks[other].size() < 2:
			tracks[other] = PackedInt32Array()
		Sfx.play("wire_cut", -10.0, 0.05)
	t.append(n)
	tracks[_drag] = t
	if is_complete(_drag):
		_glow[_drag] = 1.0
		_drag = -1
		Sfx.play("wire_done", -5.0, 0.03)
		_send()
	else:
		Sfx.play("wire_step", -13.0, 0.10)
	return true


func _complete_ones() -> Array:
	var out := []
	for k in tracks.size():
		out.append(tracks[k] if is_complete(k) else PackedInt32Array())
	return out


func _send() -> void:
	var now := _complete_ones()
	if now != _sent:
		_sent = now
		game.panels.send(now)


# ---------------------------------------------------------------- ввод

func _input(event: InputEvent) -> void:
	if finished:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		game.panels.leave()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab(cell_at(event.position))
			else:
				drop()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			erase(cell_at(event.position))
		accept_event()
	elif event is InputEventMouseMotion:
		_hover = cell_at(event.position)
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and _hover >= 0:
			drag(_hover)
		accept_event()


func cell_at(p: Vector2) -> int:
	var q := (p - _origin) / _cell
	if q.x < 0.0 or q.y < 0.0 or q.x >= W or q.y >= H:
		return -1
	return int(q.y) * W + int(q.x)


## Место самого щитка на экране вместе с рамкой.
func area() -> Rect2:
	return Rect2(_origin, Vector2(W, H) * _cell).grow_individual(26, 70, 26, 82)


func center_of(c: int) -> Vector2:
	return _origin + Vector2(c % W + 0.5, c / W + 0.5) * _cell


func _process(delta: float) -> void:
	_t += delta
	# По бокам остаётся место для сообщений.
	_cell = floorf(minf((size.x - 580.0) / W, (size.y - 226.0) / H))
	_origin = ((size - Vector2(W, H) * _cell) * 0.5 + Vector2(0, -4)).round()
	for k: int in _glow.keys():
		_glow[k] -= delta * 2.2
		if _glow[k] <= 0.0:
			_glow.erase(k)
	if finished:
		_gone -= delta
		modulate.a = clampf(_gone / 0.35, 0.0, 1.0)
		if _gone <= 0.0:
			queue_free()
	queue_redraw()


# ---------------------------------------------------------------- вид

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.52))
	var board := Rect2(_origin, Vector2(W, H) * _cell)
	var box := area()
	draw_rect(box.grow(4), Color(0.02, 0.022, 0.024))
	draw_rect(box, Color(0.155, 0.17, 0.17))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 3)), Color(1, 1, 1, 0.10))
	for p: Vector2 in [Vector2(14, 14), Vector2(box.size.x - 14, 14), Vector2(14, box.size.y - 14), box.size - Vector2(14, 14)]:
		draw_circle(box.position + p, 6.5, Color(0.36, 0.37, 0.37), true, -1.0, true)
		draw_line(box.position + p - Vector2(4, 2), box.position + p + Vector2(4, 2), Color(0.08, 0.08, 0.08), 1.6, true)
	draw_rect(board, Color(0.040, 0.105, 0.070))
	for c in W * H:
		draw_circle(center_of(c), maxf(1.5, _cell * 0.035), Color(0.36, 0.52, 0.40, 0.42), true, -1.0, true)
	if _hover >= 0 and not finished:
		draw_rect(Rect2(_origin + Vector2(_hover % W, _hover / W) * _cell, Vector2.ONE * _cell).grow(-2), Color(1, 1, 1, 0.055))
	for k in tracks.size():
		_draw_track(k)
	for k in pairs.size():
		_draw_pad(pairs[k][0], k)
		_draw_pad(pairs[k][1], k)
	_draw_text(box)


func _draw_track(k: int) -> void:
	var t := tracks[k]
	if t.size() < 2:
		return
	var pts := PackedVector2Array()
	for c in t:
		pts.append(center_of(c))
	var full := is_complete(k)
	var col := COLORS[k].lerp(Color.WHITE, 0.6 * float(_glow.get(k, 0.0)))
	var w := _cell * (0.34 if full else 0.26)
	_thick(pts, w + 5.0, Color(0, 0, 0, 0.6))
	_thick(pts, w, col if full else Color(col, 0.75))
	_thick(pts, w * 0.22, Color(1, 1, 1, 0.30 if full else 0.12))


func _thick(pts: PackedVector2Array, w: float, col: Color) -> void:
	if col.a >= 1.0:
		draw_polyline(pts, col, w, true)
		for p in pts:
			draw_circle(p, w * 0.5, col, true, -1.0, true)
	else:
		draw_polyline(pts, col, w, true)


func _draw_pad(c: int, k: int) -> void:
	var p := center_of(c)
	var full := is_complete(k)
	var r := _cell * 0.40
	if _drag == k:
		draw_circle(p, r + 5.0 + sin(_t * 9.0) * 2.0, Color(COLORS[k], 0.35), true, -1.0, true)
	draw_circle(p, r + 2.0, Color(0.02, 0.02, 0.02), true, -1.0, true)
	draw_circle(p, r, Color(0.70, 0.66, 0.54) if not full else Color(0.92, 0.90, 0.80), true, -1.0, true)
	draw_circle(p, r * 0.84, COLORS[k], true, -1.0, true)
	var dark := COLORS[k].get_luminance() > 0.35
	var f := UiStyle.font()
	var fs := int(_cell * 0.36)
	draw_string(f, p + Vector2(-_cell, fs * 0.36), str(k + 1), HORIZONTAL_ALIGNMENT_CENTER, _cell * 2.0, fs, Color(0.05, 0.05, 0.05) if dark else Color(1, 1, 1))


func _draw_text(box: Rect2) -> void:
	var f := UiStyle.title_font()
	var n := complete_count()
	var x := box.position.x + 36
	var w := box.size.x - 72
	draw_string(f, Vector2(x, box.position.y + 46), "ЩИТОК %d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UiStyle.TEXT)
	draw_string(UiStyle.mono(), Vector2(x, box.position.y + 44), "СОЕДИНЕНО %d ИЗ %d" % [n, pairs.size()], HORIZONTAL_ALIGNMENT_RIGHT, w, 21, UiStyle.GREEN if n == pairs.size() else UiStyle.AMBER)
	draw_string(UiStyle.font(), Vector2(x, box.end.y - 48), "Соедините контакты одного цвета. Дорожки не должны пересекаться.", HORIZONTAL_ALIGNMENT_CENTER, w, 19, UiStyle.TEXT)
	draw_string(UiStyle.font(), Vector2(x, box.end.y - 20), "ЛКМ — вести дорожку     ПКМ — стереть     E — отойти, сделанное сохранится", HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiStyle.DIM)
	if finished:
		var mid := box.get_center()
		draw_rect(Rect2(mid - Vector2(280, 56), Vector2(560, 112)), Color(0.02, 0.03, 0.02, 0.92))
		draw_string(f, Vector2(mid.x - 280, mid.y + 17), "ЩИТОК ПОЧИНЕН", HORIZONTAL_ALIGNMENT_CENTER, 560, 46, UiStyle.GREEN)
