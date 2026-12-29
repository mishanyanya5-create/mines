extends SceneTree
## Схемы щитков: всегда ли есть решение, сколько клеток занято, легко ли решить «в лоб».
##   godot --headless --path . -s tests/test_panels.gd -- 400
func _init() -> void: _run.call_deferred()


## Кратчайший путь по свободным клеткам.
func route(a: int, b: int, used: PackedByteArray) -> PackedInt32Array:
	var from := {a: a}
	var q: Array[int] = [a]
	while not q.is_empty():
		var c: int = q.pop_front()
		if c == b: break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var x := c % Wiring.W + d.x
			var y := c / Wiring.W + d.y
			if x < 0 or y < 0 or x >= Wiring.W or y >= Wiring.H: continue
			var n := y * Wiring.W + x
			if from.has(n) or (used[n] and n != b): continue
			from[n] = c
			q.append(n)
	var out := PackedInt32Array()
	if not from.has(b): return out
	var c := b
	while c != a:
		out.append(c)
		c = from[c]
	out.append(a)
	out.reverse()
	return out


## Соединяет пары подряд кратчайшими путями. Сколько удалось.
func greedy(pairs: Array, order: Array) -> int:
	var used := PackedByteArray(); used.resize(Wiring.W * Wiring.H)
	for p: Array in pairs: used[p[0]] = 1; used[p[1]] = 1
	var n := 0
	for k: int in order:
		var t := route(pairs[k][0], pairs[k][1], used)
		if t.is_empty(): continue
		n += 1
		for c in t: used[c] = 1
	return n


func _run() -> void:
	var count := int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 300
	# Если генератор буксует, увидим это сразу, а не будем ждать его вечно.
	var tries := 0; var won := 0; var by := Time.get_ticks_msec() + 4000
	var probe := RandomNumberGenerator.new(); probe.seed = 3
	while Time.get_ticks_msec() < by and tries < 300:
		tries += 1
		won += int(not Wiring.attempt(probe, []).is_empty())
	print("с первой попытки раскладывается %d из %d (%d %%)" % [won, tries, 100 * won / tries])
	if won * 20 < tries:
		quit(1)
		return
	var r := RandomNumberGenerator.new(); r.seed = 7
	var bad := 0; var cells := 0; var apart := 99; var longest := 0
	var got := [0, 0]; var solved := [0, 0]; var bent := 0
	var t0 := Time.get_ticks_usec(); var worst := 0
	for i in count:
		var sol := []
		var t1 := Time.get_ticks_usec()
		var pairs := Wiring.make(r, sol)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		if pairs.size() != Wiring.PAIRS or not Wiring.valid(pairs, sol): bad += 1
		for k in sol.size():
			cells += (sol[k] as PackedInt32Array).size()
			longest = maxi(longest, (sol[k] as PackedInt32Array).size())
			apart = mini(apart, Wiring._apart(pairs[k][0], pairs[k][1]))
			bent += int((sol[k] as PackedInt32Array).size() - 1 > Wiring._apart(pairs[k][0], pairs[k][1]))
	var made := (Time.get_ticks_usec() - t0) / 1000.0 / count
	for i in mini(count, 120):
		var pairs := Wiring.make(r)
		var plain := range(pairs.size())
		var near := plain.duplicate()
		near.sort_custom(func(a: int, b: int) -> bool: return Wiring._apart(pairs[a][0], pairs[a][1]) < Wiring._apart(pairs[b][0], pairs[b][1]))
		for m in 2:
			var n := greedy(pairs, plain if m == 0 else near)
			got[m] += n
			solved[m] += int(n == pairs.size())
	var g := float(mini(count, 120))
	print("схем %d, негодных %d, создание %.2f мс в среднем, %.1f мс худшее" % [count, bad, made, worst / 1000.0])
	print("занято клеток %d %%, самая длинная дорожка %d, концы не ближе %d, с изгибом в обход %d %%" % [int(100.0 * cells / count / (Wiring.W * Wiring.H)), longest, apart, int(100.0 * bent / count / Wiring.PAIRS)])
	print("в лоб подряд: %.1f из 15, решено целиком %d %%" % [got[0] / g, int(100.0 * solved[0] / g)])
	print("в лоб от коротких: %.1f из 15, решено целиком %d %%" % [got[1] / g, int(100.0 * solved[1] / g)])
	quit(1 if bad else 0)
