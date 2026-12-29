class_name Layout
## План уровня: где что стоит. Отсюда берут координаты и генератор мира (tools/), и сама игра.
## Север — это -Z. Поверхность около y = 0, шахта — под землёй к северу от будки.

# ------------------------------------------------------------------ поверхность

## Центр будки. Проём (без двери) — в северной стене, тележка проходит в него свободно.
const BOOTH := Vector3(0, 0, 12)
const BOOTH_HALF := Vector2(3.6, 3.1)
const BOOTH_HEIGHT := 2.9
const DOOR_X := 1.7
const DOOR_HALF := 1.15
const DOOR_HEIGHT := 2.35

const DESK := Vector3(-1.55, 0, 14.55)
## Точка, где стоит оператор, и место экрана.
const OPERATOR_SPOT := Vector3(-1.55, 0.1, 13.55)
const COMPUTER_SPEAKER := Vector3(-2.35, 1.15, 14.7)
const CART_START := Vector3(1.7, 0, 12.1)
const FLASHLIGHT_RACK := Vector3(-3.5, 1.45, 11.2)
const LIGHT_SWITCH := Vector3(0.28, 1.35, 9.02)
const VOTE_PANEL := Vector3(3.5, 1.45, 12.6)
const BOOTH_LAMP := Vector3(0, 2.55, 12.0)

const TRANSFORMER := Vector3(36, 0, 22)
const DELIVERY := Vector3(5.7, 0, 11.6)

## Вышка с антенной: по другую сторону от будки, чем трансформатор.
const TOWER := Vector3(-31, 0, 4.5)
const TOWER_YAW := 180.0
const TOWER_TOP := 7.2

## Ель, которую буря валит на вход в шахту: корни, куда лёг ствол, где его пилят.
const TREE_ROOT := Vector3(-5.0, 0.72, -24.8)
const TREE_DIR := Vector3(0.41904, 0.02600, -0.90760)
const TREE_LENGTH := 12.8
const TREE_CUT := 4.7
const TREE_RADIUS := 0.33
## Дальше этого места по рельсам тележка не проедет, пока ель лежит.
const TREE_RAIL_LIMIT := 9.0

const SPAWNS: Array[Vector3] = [
	Vector3(-0.6, 0.15, 11.0), Vector3(-1.8, 0.15, 11.4), Vector3(-0.4, 0.15, 12.6),
	Vector3(-1.9, 0.15, 12.8), Vector3(-2.7, 0.15, 12.1), Vector3(0.3, 0.15, 13.6),
]

const RAIL_START := Vector3(0, 0, -20)
const PORTAL_Z := -36.0

## Кусты, в которых прячется ночное существо (x, z).
const BUSHES: Array[Vector2] = [
	Vector2(-9.5, 5), Vector2(10.5, 2), Vector2(-8, 21), Vector2(7.5, 21.5),
	Vector2(-8.5, -6), Vector2(9, -9), Vector2(-11, -18), Vector2(11.5, -20),
	Vector2(-7, -28), Vector2(8, -29), Vector2(14.5, 10.5), Vector2(18.5, 21),
	Vector2(22.5, 9.5), Vector2(27.5, 26), Vector2(30.5, 13.5), Vector2(40, 28.5),
	Vector2(42, 15.5), Vector2(34, 31.5), Vector2(-20, 1), Vector2(-23, 14),
	Vector2(-17, 28), Vector2(-29, -8), Vector2(-27, -22), Vector2(3, 31),
	Vector2(17, 33), Vector2(24, -6), Vector2(27, -20), Vector2(-33, 22),
]

## Тропинки: по ним ровно и нет деревьев.
const PATHS: Array[Array] = [
	[Vector2(1.7, 8.5), Vector2(1.2, 0), Vector2(0, -12), Vector2(0, -34)],
	[Vector2(2.6, 8.2), Vector2(9.5, 7.0), Vector2(18, 14.5), Vector2(27, 19), Vector2(34.2, 20.6)],
]
## Тропинка к вышке. Отдельно: генератор леса расчищает её, не сдвигая остальные деревья.
const TOWER_PATH: Array[Vector2] = [
	Vector2(1.2, 7.6), Vector2(-4, 7.2), Vector2(-10.5, 8.4), Vector2(-18.5, 6.4), Vector2(-26.4, 2.4),
]

# ------------------------------------------------------------------ рельсы

## Узлы: положение и курс в градусах (0 — на север, плюс — вправо).
const NODES := {
	"S": {"pos": Vector3(0, 0, -20), "h": 0.0},
	"P": {"pos": Vector3(0, 0, -39), "h": 0.0},
	"J1": {"pos": Vector3(0, -15, -98), "h": 0.0},
	"J2": {"pos": Vector3(-36, -17, -128), "h": -55.0},
	"J3": {"pos": Vector3(34, -16, -130), "h": 50.0},
	"J4": {"pos": Vector3(-52, -20, -176), "h": 5.0},
	"J5": {"pos": Vector3(50, -18, -178), "h": -5.0},
	"J6": {"pos": Vector3(0, -21, -218), "h": 0.0},
	"D1": {"pos": Vector3(-82, -18.5, -120), "h": -112.0},
	"D2": {"pos": Vector3(82, -14.5, -118), "h": 108.0},
	"D3": {"pos": Vector3(-94, -23, -206), "h": -72.0},
	"D4": {"pos": Vector3(92, -20, -208), "h": 72.0},
	"D5": {"pos": Vector3(0, -24, -264), "h": 0.0},
}

## Пути между узлами. Имена выводятся на указателях у стрелок.
const EDGES: Array[Array] = [
	["S", "P", "J1"],
	["J1", "J2"], ["J1", "J3"],
	["J2", "D1"], ["J2", "J4"],
	["J3", "J5"], ["J3", "D2"],
	["J4", "D3"], ["J4", "J6"],
	["J6", "J5"], ["J5", "D4"],
	["J6", "D5"],
]

## Стрелки. stem — общий путь, left/right — куда ведёт рычаг, если ехать от общего пути.
const JUNCTIONS: Array[Dictionary] = [
	{"node": "J1", "stem": 0, "left": 1, "right": 2, "names": ["Старый забой", "Склад"]},
	{"node": "J2", "stem": 1, "left": 3, "right": 4, "names": ["Старый забой", "Глубина"]},
	{"node": "J3", "stem": 2, "left": 5, "right": 6, "names": ["Глубина", "Склад"]},
	{"node": "J4", "stem": 4, "left": 7, "right": 8, "names": ["Затопленный забой", "Гнездо"]},
	{"node": "J5", "stem": 5, "left": 9, "right": 10, "names": ["Гнездо", "Кристаллы"]},
	{"node": "J6", "stem": 11, "left": 9, "right": 8, "names": ["Восток", "Запад"]},
]

## Залы: центр, радиусы по x, y, z.
const CHAMBERS: Array[Dictionary] = [
	{"name": "J1", "pos": Vector3(0, -15, -100), "r": Vector3(6.5, 4.2, 7.0)},
	{"name": "J2", "pos": Vector3(-38, -17, -129.5), "r": Vector3(5.0, 3.9, 5.0)},
	{"name": "J3", "pos": Vector3(36, -16, -131.5), "r": Vector3(5.0, 3.9, 5.0)},
	{"name": "J4", "pos": Vector3(-52, -20, -178), "r": Vector3(5.0, 3.9, 5.0)},
	{"name": "J5", "pos": Vector3(50, -18, -180), "r": Vector3(5.0, 3.9, 5.0)},
	{"name": "J6", "pos": Vector3(0, -21, -217), "r": Vector3(5.5, 4.2, 5.5)},
	{"name": "Старый забой", "pos": Vector3(-84, -18.5, -119), "r": Vector3(9.0, 5.2, 8.0)},
	{"name": "Склад", "pos": Vector3(84, -14.5, -117.3), "r": Vector3(8.5, 4.4, 8.5)},
	{"name": "Затопленный забой", "pos": Vector3(-96, -23, -206.7), "r": Vector3(10.0, 5.2, 9.0)},
	{"name": "Кристаллы", "pos": Vector3(94, -20, -208.6), "r": Vector3(9.0, 6.0, 9.5)},
	{"name": "Гнездо", "pos": Vector3(0, -24, -267), "r": Vector3(13.0, 7.5, 12.0)},
	{"name": "Перекур", "pos": Vector3(0, -17.8, -158), "r": Vector3(5.5, 3.8, 5.0)},
]

## Пешие лазы без рельсов. Концы привязаны к пути: [номер пути, доля длины] или к точке.
const PASSAGES: Array[Array] = [
	[[4, 0.5], Vector3(-30, -18.2, -160), Vector3(-14, -17.9, -155), Vector3(0, -17.8, -158),
		Vector3(16, -17.6, -162), Vector3(32, -17.3, -154), [5, 0.5]],
	[Vector3(-84, -18.5, -122), Vector3(-93, -19.6, -140), Vector3(-88, -21, -160),
		Vector3(-97, -22.2, -182), Vector3(-96, -23, -201)],
]

# ------------------------------------------------------------------ проверки места

static func in_booth(p: Vector3) -> bool:
	return absf(p.x - BOOTH.x) < BOOTH_HALF.x + 0.1 and absf(p.z - BOOTH.z) < BOOTH_HALF.y + 0.1 \
		and p.y > -1.5 and p.y < 4.0


## Свет из будки накрывает и порог: туда существо тоже не суётся.
static func near_booth(p: Vector3, margin := 1.4) -> bool:
	return absf(p.x - BOOTH.x) < BOOTH_HALF.x + margin and absf(p.z - BOOTH.z) < BOOTH_HALF.y + margin \
		and p.y > -2.0 and p.y < 5.0


## Где в будке ночью стоят наборы инструментов.
static func toolkit_spot(i: int) -> Vector3:
	return BOOTH + Vector3(0.55 + (i % 6) * 0.46, 0.1, 2.68)


## Место у щитка номер i (0..5): три с северной стороны трансформатора, три с южной.
static func panel_transform(i: int) -> Transform3D:
	var side := -1.0 if i < 3 else 1.0
	return Transform3D(Basis(Vector3.UP, PI if side < 0.0 else 0.0), TRANSFORMER + Vector3((i % 3 - 1) * 1.15 * -side + 0.1, 0, side * 1.72))


## Точка на оси поваленного ствола: along — метров от корней.
static func tree_point(along: float) -> Vector3:
	return TREE_ROOT + TREE_DIR * along


## Поперёк ствола, на восток, к рельсам.
static func tree_side() -> Vector3:
	return TREE_DIR.cross(Vector3.UP).normalized()


## Как лежит поваленный ствол: ось Y сетки идёт от корней к макушке, Z смотрит вверх.
static func tree_lying() -> Transform3D:
	var y := TREE_DIR.normalized()
	var x := tree_side()
	return Transform3D(Basis(x, y, x.cross(y)), TREE_ROOT)


## Крепление антенны на мачте, в осях вышки. Штанга антенны идёт вдоль Z.
static func antenna_mount() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.34, TOWER_TOP + 1.42, 0.0))


## Где на вышке стоит тот, кто держит антенну (hold), и тот, кто варит (weld). В осях вышки.
static func tower_spot(role: StringName) -> Vector3:
	return Vector3(1.02, TOWER_TOP, 1.08 if role == &"hold" else -0.10)


static func underground(p: Vector3) -> bool:
	return p.z < PORTAL_Z - 0.5 and p.y < 4.2


static func heading(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a), 0.0, -cos(a))
