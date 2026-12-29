class_name Rails
extends RefCounted
## Рельсовая сеть: форма путей, стрелки и движение тележки по ним.
##
## Положение на рельсах — это номер пути e и расстояние s от его начала (в метрах).

const STEP := 0.5

class Edge:
	var pts := PackedVector3Array()
	var length := 0.0
	var from := ""
	var to := ""

class Junction:
	var node := ""
	var stem := 0
	var left := 0
	var right := 0
	var names: Array = []
	## false — налево, true — направо.
	var to_right := false

	func branch() -> int:
		return right if to_right else left

var edges: Array[Edge] = []
var junctions: Array[Junction] = []


func _init() -> void:
	for spec: Array in Layout.EDGES:
		edges.append(_make_edge(spec))
	for spec: Dictionary in Layout.JUNCTIONS:
		var j := Junction.new()
		j.node = spec["node"]
		j.stem = spec["stem"]
		j.left = spec["left"]
		j.right = spec["right"]
		j.names = spec["names"]
		junctions.append(j)


## Точка пути. Ось -Z направлена вдоль пути в сторону роста s, ось Y — вверх.
func sample(e: int, s: float) -> Transform3D:
	var tangent := direction(e, s)
	return Transform3D(Basis.looking_at(tangent, Vector3.UP), position(e, s))


func position(e: int, s: float) -> Vector3:
	var edge := edges[e]
	var f := clampf(s, 0.0, edge.length) / edge.length * (edge.pts.size() - 1)
	var i := mini(int(f), edge.pts.size() - 2)
	return edge.pts[i].lerp(edge.pts[i + 1], f - i)


func direction(e: int, s: float) -> Vector3:
	var a := position(e, s - 0.45)
	var b := position(e, s + 0.45)
	return (b - a).normalized()


func length(e: int) -> float:
	return edges[e].length


## Продвигает тележку на ds метров (знак — вдоль или против роста s).
## face = +1, если перёд тележки смотрит в сторону роста s.
## Возвращает {e, s, face, stop}: stop — упёрлись в тупик, out — выехали с рельсов на поверхность.
func advance(e: int, s: float, face: int, ds: float) -> Dictionary:
	var stop := false
	var out := false
	s += ds
	for guard in 4:
		var edge := edges[e]
		if s >= 0.0 and s <= edge.length:
			break
		var at_end := s > edge.length
		var node := edge.to if at_end else edge.from
		var rest := s - edge.length if at_end else -s
		var next := next_edge(e, node)
		if next < 0:
			s = edge.length if at_end else 0.0
			stop = true
			out = node == "S"
			break
		var dir := 1 if at_end else -1
		var into_start := edges[next].from == node
		var new_dir := 1 if into_start else -1
		face = face * dir * new_dir
		e = next
		s = rest if into_start else edges[next].length - rest
	return {"e": e, "s": s, "face": face, "stop": stop, "out": out}


## Куда ведёт узел node, если приехать к нему по пути e. -1 — тупик.
func next_edge(e: int, node: String) -> int:
	for j in junctions:
		if j.node == node:
			return j.branch() if e == j.stem else j.stem
	return -1


## Ближайшая точка сети: {e, s, dist}.
func nearest(p: Vector3) -> Dictionary:
	var best := {"e": 0, "s": 0.0, "dist": INF}
	for e in edges.size():
		var pts := edges[e].pts
		for i in range(0, pts.size(), 2):
			var d := p.distance_to(pts[i])
			if d < float(best["dist"]):
				best = {"e": e, "s": i * edges[e].length / (pts.size() - 1), "dist": d}
	return best


func _make_edge(spec: Array) -> Edge:
	var edge := Edge.new()
	edge.from = spec[0]
	edge.to = spec[spec.size() - 1]
	var curve := Curve3D.new()
	curve.bake_interval = 0.1
	for i in spec.size():
		var node: Dictionary = Layout.NODES[spec[i]]
		var pos: Vector3 = node["pos"]
		var dir := Layout.heading(node["h"])
		var before := 0.0
		var after := 0.0
		if i > 0:
			before = pos.distance_to(Layout.NODES[spec[i - 1]]["pos"]) * 0.40
		if i < spec.size() - 1:
			after = pos.distance_to(Layout.NODES[spec[i + 1]]["pos"]) * 0.40
		# Путь может проходить через узел в обратную сторону (например, J6 -> J5).
		var flip := _leaves_backwards(spec, i)
		curve.add_point(pos, -dir * before * (-1.0 if flip else 1.0), dir * after * (-1.0 if flip else 1.0))
	edge.length = curve.get_baked_length()
	var n := maxi(2, roundi(edge.length / STEP))
	for i in n + 1:
		edge.pts.append(curve.sample_baked(edge.length * i / n, true))
	return edge


## Курс узла задан «от входа в шахту вглубь». Путь J6 -> J5 проходит оба узла навстречу курсу.
func _leaves_backwards(spec: Array, i: int) -> bool:
	return spec[0] == "J6" and spec[spec.size() - 1] == "J5"
