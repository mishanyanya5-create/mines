class_name PNoise
## Бесшовный шум для генератора текстур: период по x и y задаётся целым числом клеток.

const G: Array[Vector2] = [
	Vector2(1, 0), Vector2(0.924, 0.383), Vector2(0.707, 0.707), Vector2(0.383, 0.924),
	Vector2(0, 1), Vector2(-0.383, 0.924), Vector2(-0.707, 0.707), Vector2(-0.924, 0.383),
	Vector2(-1, 0), Vector2(-0.924, -0.383), Vector2(-0.707, -0.707), Vector2(-0.383, -0.924),
	Vector2(0, -1), Vector2(0.383, -0.924), Vector2(0.707, -0.707), Vector2(0.924, -0.383),
]

static func hash2(x: int, y: int, s: int) -> int:
	var h := (x * 374761393 + y * 668265263 + s * 974634777) & 0x7fffffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffffffff
	return (h ^ (h >> 16)) & 0x7fffffff

static func rnd(x: int, y: int, s: int) -> float:
	return (hash2(x, y, s) & 0xffff) / 65535.0

static func perlin(x: float, y: float, px: int, py: int, s: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * xf * (xf * (xf * 6.0 - 15.0) + 10.0)
	var v := yf * yf * yf * (yf * (yf * 6.0 - 15.0) + 10.0)
	var x0 := posmod(xi, px)
	var x1 := (x0 + 1) % px
	var y0 := posmod(yi, py)
	var y1 := (y0 + 1) % py
	var a := G[hash2(x0, y0, s) & 15]
	var b := G[hash2(x1, y0, s) & 15]
	var c := G[hash2(x0, y1, s) & 15]
	var d := G[hash2(x1, y1, s) & 15]
	var ab := lerpf(a.x * xf + a.y * yf, b.x * (xf - 1.0) + b.y * yf, u)
	var cd := lerpf(c.x * xf + c.y * (yf - 1.0), d.x * (xf - 1.0) + d.y * (yf - 1.0), u)
	return lerpf(ab, cd, v) * 1.5

## u, v в пределах 0..1 на всю текстуру, px/py — число клеток первой октавы.
static func fbm(u: float, v: float, px: int, py: int, oct: int, s: int) -> float:
	var sum := 0.0
	var amp := 0.5
	for i in oct:
		sum += amp * perlin(u * px, v * py, px, py, s + i * 17)
		px *= 2
		py *= 2
		amp *= 0.5
	return sum

static func ridged(u: float, v: float, px: int, py: int, oct: int, s: int) -> float:
	var sum := 0.0
	var amp := 0.5
	for i in oct:
		var n := 1.0 - absf(perlin(u * px, v * py, px, py, s + i * 31))
		sum += amp * n * n
		px *= 2
		py *= 2
		amp *= 0.5
	return sum

## Возвращает (расстояние до ближайшей точки, до второй, случайное число клетки).
static func worley(u: float, v: float, px: int, py: int, s: int) -> Vector3:
	var x := u * px
	var y := v * py
	var xi := floori(x)
	var yi := floori(y)
	var f1 := 9.0
	var f2 := 9.0
	var id := 0.0
	for j in range(-1, 2):
		for i in range(-1, 2):
			var cx := posmod(xi + i, px)
			var cy := posmod(yi + j, py)
			var h := hash2(cx, cy, s)
			var dx := xi + i + (h & 1023) / 1023.0 - x
			var dy := yi + j + ((h >> 10) & 1023) / 1023.0 - y
			var d := dx * dx + dy * dy
			if d < f1:
				f2 = f1
				f1 = d
				id = ((h >> 20) & 1023) / 1023.0
			elif d < f2:
				f2 = d
	return Vector3(sqrt(f1), sqrt(f2), id)
