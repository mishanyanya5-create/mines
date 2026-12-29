class_name Crosshair
extends Control
## Точка в центре экрана и кольцо, которое заполняется, пока держат клавишу.

var progress := 0.0
var active := false
var _k := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_k = move_toward(_k, 1.0 if active else 0.0, delta * 8.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, 2.6, Color(0, 0, 0, 0.5), true, -1.0, true)
	draw_circle(c, 1.7, Color(UiStyle.TEXT, 0.75), true, -1.0, true)
	if _k > 0.0:
		draw_arc(c, 9.0 + 4.0 * _k, 0, TAU, 40, Color(UiStyle.TEXT, 0.45 * _k), 1.5, true)
	if progress > 0.0:
		draw_arc(c, 22.0, -PI / 2.0, -PI / 2.0 + TAU, 48, Color(0, 0, 0, 0.5), 5.0, true)
		draw_arc(c, 22.0, -PI / 2.0, -PI / 2.0 + TAU * minf(progress, 1.0), 48, UiStyle.AMBER, 4.0, true)
