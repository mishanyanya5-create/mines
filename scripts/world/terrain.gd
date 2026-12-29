class_name Terrain
## Форма поверхности: ровная котловина, вокруг неё — склоны. Высота считается формулой,
## поэтому её используют и генератор сетки, и расстановка деревьев.

static var _n1: FastNoiseLite
static var _n2: FastNoiseLite


static func _static_init() -> void:
	_n1 = FastNoiseLite.new()
	_n1.seed = 3
	_n1.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_n1.frequency = 0.035
	_n1.fractal_octaves = 3
	_n2 = FastNoiseLite.new()
	_n2.seed = 8
	_n2.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_n2.frequency = 0.12
	_n2.fractal_octaves = 4
	_n2.fractal_type = FastNoiseLite.FRACTAL_RIDGED


## Расстояние до края котловины: меньше нуля — внутри.
static func bounds(x: float, z: float) -> float:
	var q := Vector2(absf(x - 4.0) - 32.0, absf(z - 4.0) - 24.0)
	var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 14.0
	return d + _n1.get_noise_2d(x * 1.3, z * 1.3) * 3.0 * (1.0 - _portal(x, z))


## 1 — у входа в шахту.
static func _portal(x: float, z: float) -> float:
	return smoothstep(13.0, 6.0, Vector2(x, maxf(z + 34.0, 0.0) * 0.6).length()) if z > -34.0 else smoothstep(13.0, 6.0, absf(x))


## 1 — на тропинке, у будки, у трансформатора и у вышки.
static func flat_mask(x: float, z: float) -> float:
	return maxf(old_flat(x, z), tower_mask(x, z))


## Поляна у вышки и дорожка к ней.
static func tower_mask(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return maxf(smoothstep(8.6, 4.9, p.distance_to(Vector2(Layout.TOWER.x, Layout.TOWER.z))), _along(Layout.TOWER_PATH, p) * 0.92)


## Западный пильщик у поваленной ели стоял бы в ложбине на полметра ниже восточного.
static func _saw_spot(x: float, z: float) -> float:
	return smoothstep(4.4, 1.9, Vector2(x, z).distance_to(Vector2(-4.6, -29.6)))


static func old_flat(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := smoothstep(10.5, 6.5, p.distance_to(Vector2(Layout.BOOTH.x, Layout.BOOTH.z)))
	m = maxf(m, smoothstep(6.5, 3.0, p.distance_to(Vector2(Layout.TRANSFORMER.x, Layout.TRANSFORMER.z))))
	for path: Array in Layout.PATHS:
		m = maxf(m, _along(path, p) * 0.92)
	return m


static func path_mask(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := _along(Layout.TOWER_PATH, p)
	for path: Array in Layout.PATHS:
		best = maxf(best, _along(path, p))
	return best


static func _along(path: Array, p: Vector2) -> float:
	var best := 99.0
	for i in path.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])))
	return smoothstep(3.6, 1.3, best)


static func height(x: float, z: float) -> float:
	var h := _n1.get_noise_2d(x, z) * 0.85 + _n2.get_noise_2d(x * 0.6, z * 0.6) * 0.16
	h *= 1.0 - maxf(flat_mask(x, z), _saw_spot(x, z))
	var d := bounds(x, z)
	if d > 0.0:
		var portal := _portal(x, z)
		var steep := lerpf(5.0, 2.4, portal)
		var rise := smoothstep(0.0, steep, d) * lerpf(4.6, 6.4, portal) + smoothstep(3.0, 34.0, d) * 12.0
		rise += (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 2.6 * smoothstep(0.0, 6.0, d) * (1.0 - portal * 0.6)
		h += rise
	return h
