class_name Wiring
## Схема щитка: поле из клеток, на нём 15 пар контактов. Проверка дорожек и придумывание схем.

const W := 16
const H := 11
const PAIRS := 15
## Сколько клеток занимает дорожка в придуманном решении. Длиннее нельзя: 15 дорожек не уместятся.
const LENGTH := Vector2i(6, 11)


## Годятся ли дорожки: каждая ведёт от своего конца к своему и ни с кем не пересекается.
static func valid(pairs: Array, tracks: Array) -> bool:
	if tracks.size() != pairs.size():
		return false
	var used := {}
	for q: Array in pairs:
		used[q[0]] = true
		used[q[1]] = true
	for k in tracks.size():
		if not tracks[k] is PackedInt32Array:
			return false
		var t: PackedInt32Array = tracks[k]
		if t.is_empty():
			continue
		var ends: Array = pairs[k]
		if not (t[0] == ends[0] and t[-1] == ends[1] or t[0] == ends[1] and t[-1] == ends[0]):
			return false
		for n in t.size():
			var c := t[n]
			if c < 0 or c >= W * H or n > 0 and not near(t[n - 1], c):
				return false
			if n > 0 and n < t.size() - 1:
				if used.has(c):
					return false
				used[c] = true
	return true


## Соседние ли клетки.
static func near(a: int, b: int) -> bool:
	return absi(a % W - b % W) + absi(a / W - b / W) == 1


# ---------------------------------------------------------------- схема

## Придумывает схему, у которой точно есть решение: сначала прокладывает 15 дорожек, потом
## оставляет от них одни концы. В solution складывает сами дорожки — они нужны проверкам.
static func make(r: RandomNumberGenerator, solution: Array = []) -> Array:
	while true:
		var pairs := attempt(r, solution)
		if not pairs.is_empty():
			return pairs
	return []


## Одна попытка разложить все дорожки. Пусто — не хватило места.
static func attempt(r: RandomNumberGenerator, solution: Array) -> Array:
	solution.clear()
	var used := PackedByteArray()
	used.resize(W * H)
	for k in PAIRS:
		var best := PackedInt32Array()
		for i in 30:
			var p := _wander(used, r, r.randi_range(LENGTH.x, LENGTH.y))
			if p.size() > best.size() and _apart(p[0], p[-1]) >= 3:
				best = p
			if best.size() >= LENGTH.x:
				break
		if best.size() < 4:
			return []
		for c in best:
			used[c] = 1
		solution.append(best)
	for i in range(solution.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t: PackedInt32Array = solution[i]
		solution[i] = solution[j]
		solution[j] = t
	return solution.map(func(p: PackedInt32Array) -> Array: return [p[0], p[-1]])


static func _apart(a: int, b: int) -> int:
	return absi(a % W - b % W) + absi(a / W - b / W)


## Дорожка наугад по свободным клеткам. Сама к себе она не прижимается: иначе её можно спрямить.
static func _wander(used: PackedByteArray, r: RandomNumberGenerator, length: int) -> PackedInt32Array:
	var path := PackedInt32Array()
	var c := r.randi_range(0, W * H - 1)
	# Занято — берём следующую свободную клетку.
	for i in W * H:
		if not used[c]:
			break
		c = (c + 7) % (W * H)
	path.append(c)
	var dir := Vector2i.ZERO
	while path.size() < length:
		var x := c % W
		var y := c / W
		var options: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx := x + d.x
			var ny := y + d.y
			if nx < 0 or ny < 0 or nx >= W or ny >= H or used[ny * W + nx]:
				continue
			var n := ny * W + nx
			var touch := false
			for q in path.size() - 1:
				if path[q] == n or near(path[q], n):
					touch = true
					break
			if touch:
				continue
			options.append(d)
			# Прямо идёт охотнее, чем сворачивает.
			if d == dir:
				options.append(d)
		if options.is_empty():
			break
		dir = options[r.randi_range(0, options.size() - 1)]
		c = (y + dir.y) * W + x + dir.x
		path.append(c)
	return path
