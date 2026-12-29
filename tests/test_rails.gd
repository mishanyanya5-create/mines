extends SceneTree
## Проверка рельсов: гладкость путей, стрелки, тупики.  godot --headless --path . -s tests/test_rails.gd
var failed := 0
func check(ok: bool, what: String) -> void:
	if not ok: failed += 1
	print("  ", "ok   " if ok else "FAIL ", what)

func _init() -> void:
	var r := Rails.new()
	var total := 0.0
	for e in r.edges.size():
		var ed := r.edges[e]
		total += ed.length
		var worst := 0.0
		var slope := 0.0
		for i in range(1, ed.pts.size() - 1):
			var a := (ed.pts[i] - ed.pts[i - 1])
			var b := (ed.pts[i + 1] - ed.pts[i])
			worst = maxf(worst, Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)) / Vector2(a.x, a.z).length() if true else 0.0)
			worst = maxf(worst, absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) / Vector2(a.x, a.z).length())
			slope = maxf(slope, rad_to_deg(asin(absf(a.normalized().y))))
		print("  путь %2d %s→%s  %.1f м, мин. радиус %.1f м, уклон до %.1f°" % [e, ed.from, ed.to, ed.length, 1.0 / maxf(worst, 0.0001), slope])
		check(1.0 / maxf(worst, 0.0001) > 6.0, "поворот плавный")
	print("  всего рельсов: %.0f м" % total)
	# На каждой стрелке все пути касаются друг друга: общий и обе ветки идут в одну сторону.
	for j in r.junctions:
		var out := func(e: int) -> Vector3:
			return r.direction(e, 0.0) if r.edges[e].from == j.node else -r.direction(e, r.length(e))
		var stem: Vector3 = -out.call(j.stem)
		check(stem.dot(out.call(j.left)) > 0.99 and stem.dot(out.call(j.right)) > 0.99, "%s: ветки продолжают общий путь" % j.node)
	# Поездка с поверхности в «Гнездо» и обратно.
	var st := {"e": 0, "s": 0.0, "face": 1}
	var want := {"J1": false, "J2": true, "J4": true}
	for j in r.junctions: j.to_right = want.get(j.node, false)
	var dist := 0.0
	var prev := r.position(0, 0.0)
	var jump := 0.0
	while dist < 2000.0:
		st = r.advance(st["e"], st["s"], st["face"], 0.1 * st["face"])
		var p := r.position(st["e"], st["s"])
		jump = maxf(jump, p.distance_to(prev))
		prev = p
		dist += 0.1
		if st["stop"]: break
	check(r.edges[st["e"]].to == "D5" and st["face"] == 1, "доехали до гнезда за %.0f м" % dist)
	check(jump < 0.2, "без рывков на стыках (%.2f м)" % jump)
	# Обратно задом наперёд через восток: на J6 рычаг налево.
	for j in r.junctions:
		if j.node == "J6": j.to_right = false
	dist = 0.0
	while dist < 2000.0:
		st = r.advance(st["e"], st["s"], st["face"], -0.1 * st["face"])
		dist += 0.1
		if st["stop"]: break
	check(st["out"] and st["face"] == 1, "вернулись на поверхность через восток за %.0f м" % dist)
	quit(1 if failed else 0)
