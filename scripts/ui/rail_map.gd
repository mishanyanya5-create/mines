class_name RailMap
extends Control
## Схема путей на компьютере: где сейчас тележка и куда повёрнуты стрелки.

const LABELS := {
	"Старый забой": Vector2(-84, -106), "Склад": Vector2(80, -104), "Затопленный забой": Vector2(-72, -222),
	"Кристаллы": Vector2(78, -224), "Гнездо": Vector2(26, -268),
}

## Номера стрелок: такие же висят на табличках в шахте. Сдвиг от стрелки на схеме.
const NUMBERS := {"J1": Vector2(8, 13), "J2": Vector2(8, 4), "J3": Vector2(-15, 4), "J4": Vector2(9, 6), "J5": Vector2(-16, 6), "J6": Vector2(9, -2)}

var game: Game
var _lines: Array[PackedVector2Array] = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_build)
	_build()


func to_map(p: Vector3) -> Vector2:
	# Мир: x от -106 до 106, z от -285 до 22.
	var k := minf(size.x / 212.0, size.y / 307.0)
	return Vector2(size.x * 0.5 + p.x * k, (p.z + 285.0) * k)


func _build() -> void:
	_lines.clear()
	if game == null:
		return
	var rails := game.world.rails
	for e in rails.edges.size():
		var line := PackedVector2Array()
		var l := rails.length(e)
		var n := maxi(3, int(l / 5.0))
		for i in n + 1:
			line.append(to_map(rails.position(e, l * i / n)))
		_lines.append(line)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if _lines.is_empty():
		return
	var rails := game.world.rails
	for line in _lines:
		draw_polyline(line, Color(UiStyle.TEXT, 0.30), 2.0, true)
	# Куда ведут стрелки прямо сейчас.
	for n in rails.junctions.size():
		var j := rails.junctions[n]
		var at: Vector3 = Layout.NODES[j.node]["pos"]
		var e: int = j.right if j.to_right else j.left
		var from_start: bool = rails.edges[e].from == j.node
		var l := rails.length(e)
		var pts := PackedVector2Array()
		for i in 5:
			var s := 4.0 * i
			pts.append(to_map(rails.position(e, s if from_start else l - s)))
		draw_polyline(pts, UiStyle.AMBER, 3.0, true)
		draw_circle(to_map(at), 3.5, UiStyle.AMBER, true, -1.0, true)
		draw_string(UiStyle.mono(), to_map(at) + (NUMBERS.get(j.node, Vector2(8, 4)) as Vector2), str(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiStyle.AMBER)
	var f := UiStyle.mono()
	for text: String in LABELS:
		var p: Vector2 = LABELS[text]
		var at := to_map(Vector3(p.x, 0, p.y))
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		at.x = clampf(at.x - w * 0.5, 0.0, size.x - w)
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UiStyle.TEXT, 0.62))
	# Будка.
	var b := to_map(Layout.BOOTH)
	draw_rect(Rect2(b - Vector2(6, 5), Vector2(12, 10)), Color(UiStyle.TEXT, 0.65), false, 1.5)
	draw_string(f, b + Vector2(11, 5), "Будка", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UiStyle.TEXT, 0.62))
	# Тележка и направление камеры.
	var c := to_map(game.cart.global_position)
	var look := -game.cart.pan.global_basis.z
	var dir := Vector2(look.x, look.z).normalized()
	var side := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([c, c + dir * 24.0 + side * 10.0, c + dir * 24.0 - side * 10.0]), Color(UiStyle.RED, 0.28))
	draw_circle(c, 5.0 + 1.6 * absf(sin(_t * 3.0)), Color(UiStyle.RED, 0.35), true, -1.0, true)
	draw_circle(c, 4.0, UiStyle.RED, true, -1.0, true)
