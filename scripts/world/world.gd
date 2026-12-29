class_name World
extends Node3D
## Мир: рельсы, стрелки, будка, свет неба. Живёт и в меню, и в игре.

## Слои видимости: что лежит на поверхности, а что под землёй.
const LAYER_SURFACE := 1
const LAYER_MINE := 2
## Вещи в своих руках: камера тележки их не видит.
const LAYER_HANDS := 512
const LAYER_HANDS_MINE := 1024

const NIGHT := preload("res://assets/env/night.tres")
const DAY := preload("res://assets/env/day.tres")
const MINE := preload("res://assets/env/mine.tres")

@onready var surface: Node3D = $Surface
@onready var mine: Node3D = $Mine
@onready var booth: Booth = $Surface/Booth
@onready var transformer: TransformerBox = $Surface/Transformer
@onready var tower: Tower = $Surface/Tower
@onready var tree: FallenTree = $Surface/FallenTree
@onready var sun: DirectionalLight3D = $Sun

var rails := Rails.new()
var levers: Array[SwitchLever] = []
var cabinets: Array[Cabinet] = []
var weather: Weather
var is_day := false
## Солнце или луна при ясном небе: буря их прячет (Weather).
var sun_energy := 0.16
var sun_color := Color(0.58, 0.70, 1.0)

## Окружение камеры игрока и камеры на тележке. Второе — без объёмного тумана: он дорогой.
var view_env: Environment
var feed_env: Environment

var _blades: Array = []


func _ready() -> void:
	add_to_group("world")
	for i in rails.junctions.size():
		var l: SwitchLever = get_node("Mine/Levers/Lever%d" % i)
		levers.append(l)
		l.setup(rails.junctions[i].names, i + 1)
		if rails.junctions[i].node == "J6":
			(l.get_node("Exit") as Label3D).text = "ГНЕЗДО"
		_blades.append([_blade(i, "L"), _blade(i, "R")])
		set_junction(i, false, true)
	for i in 6:
		var c: Cabinet = get_node("Surface/Cabinet%d" % i)
		c.setup(i)
		cabinets.append(c)
	view_env = NIGHT.duplicate(true)
	feed_env = NIGHT.duplicate(true)
	feed_env.volumetric_fog_enabled = false
	feed_env.glow_enabled = false
	Settings.changed.connect(_apply_quality)
	_apply_quality()
	weather = Weather.new()
	weather.name = "Weather"
	weather.world = self
	add_child(weather)
	set_day(false)
	# Луна и солнце не просвечивают сквозь землю: у шахты свой слой света.
	for n in mine.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers = LAYER_MINE
	sun.light_cull_mask = LAYER_SURFACE | LAYER_HANDS
	for spec: Array in [["nav_surface", 2], ["nav_mine", 1]]:
		var path := "res://assets/meshes/%s.res" % spec[0]
		if ResourceLoader.exists(path):
			var r := NavigationRegion3D.new()
			r.navigation_mesh = load(path)
			r.navigation_layers = spec[1]
			r.name = str(spec[0]).to_pascal_case()
			add_child(r)
	tree.moved.connect(_on_tree_moved)


## Существо обходит ель так, как она лежит сейчас.
func _on_tree_moved() -> void:
	var kind := ""
	match tree.state:
		FallenTree.State.LYING, FallenTree.State.OPENING:
			kind = "_lying"
		FallenTree.State.CLEARED:
			kind = "_cut"
	(get_node("NavSurface") as NavigationRegion3D).navigation_mesh = load("res://assets/meshes/nav_surface%s.res" % kind)


func set_day(day: bool) -> void:
	is_day = day
	for e: Environment in [view_env, feed_env]:
		(e.sky.sky_material as ShaderMaterial).set_shader_parameter("day", 1.0 if day else 0.0)
	if day:
		sun_color = Color(1.0, 0.90, 0.76)
		sun_energy = 1.25
		sun.rotation_degrees = Vector3(-34, 118, 0)
	else:
		sun_color = Color(0.58, 0.70, 1.0)
		sun_energy = 0.16
		sun.rotation_degrees = Vector3(-38, 148, 0)
	weather.light()


## Убрать следы бури: новая смена начинается с целым хозяйством.
func reset_storm() -> void:
	weather.set_storm(0, true)
	tree.reset()
	tower.show_state(false, false, false, 0.0)
	for c in cabinets:
		c.set_state(Cabinet.State.IDLE)


func set_junction(i: int, to_right: bool, instant := false) -> void:
	rails.junctions[i].to_right = to_right
	levers[i].set_direction(to_right, instant)
	# Остряки неактивной ветки отведены в сторону и чуть опущены.
	for side in 2:
		var m: MeshInstance3D = _blades[i][side]
		var active := (side == 1) == to_right
		var away: Vector3 = m.get_meta("away")
		var target := Vector3.ZERO if active else away
		if instant:
			m.position = target
		else:
			create_tween().tween_property(m, "position", target, 0.25)


## Переводит игрока, тележку или существо на нужный слой света.
static func set_light_layer(node: Node, underground: bool) -> void:
	var l := LAYER_MINE if underground else LAYER_SURFACE
	for n in node.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers = l


## Плавно меняет окружение от поверхности к шахте: p — где стоит камера.
func tune_environment(env: Environment, p: Vector3) -> void:
	var top := DAY if is_day else NIGHT
	var t := smoothstep(-33.0, -52.0, p.z) if p.y < 4.2 else 0.0
	var boost := 2.2 if env == feed_env else 1.0
	env.ambient_light_color = top.ambient_light_color.lerp(MINE.ambient_light_color, t)
	env.ambient_light_energy = lerpf(top.ambient_light_energy, MINE.ambient_light_energy, t) * boost
	env.fog_light_color = top.fog_light_color.lerp(MINE.fog_light_color, t)
	env.fog_density = lerpf(top.fog_density, MINE.fog_density, t)
	env.fog_height_density = lerpf(top.fog_height_density, 0.0, minf(t * 3.0, 1.0))
	env.volumetric_fog_density = lerpf(top.volumetric_fog_density, MINE.volumetric_fog_density, t)
	env.volumetric_fog_albedo = top.volumetric_fog_albedo.lerp(MINE.volumetric_fog_albedo, t)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if t > 0.5 else Environment.REFLECTION_SOURCE_BG
	# Буря: темнеет, дождь съедает даль, а молния на миг заливает всё белым.
	var storm := weather.clouds * (1.0 - t)
	var bolt := weather.flash * (1.0 - t)
	if storm > 0.0 or bolt > 0.0:
		var dim := lerpf(1.0, 0.66 if is_day else 0.8, storm)
		env.ambient_light_energy = env.ambient_light_energy * dim + bolt * 0.55 * boost
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.52, 0.62, 0.74), storm * 0.7)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.225, 0.255, 0.28) if is_day else Color(0.03, 0.04, 0.05), storm) + Color(0.30, 0.36, 0.46) * bolt * 0.6
		env.fog_density = lerpf(env.fog_density, 0.017, storm * (0.45 + 0.55 * weather.rain))


## Прячет то, чего не видно ни одной из включённых камер.
func update_visibility(cameras: Array[Vector3]) -> void:
	var need_surface := false
	var need_mine := false
	for p in cameras:
		# У входа видно и лес, и туннель.
		need_surface = need_surface or p.z > -62.0 and p.y > -9.0
		need_mine = need_mine or Layout.underground(p) or p.z < 25.0 and absf(p.x) < 40.0
	surface.visible = need_surface
	mine.visible = need_mine
	sun.visible = need_surface


func _blade(i: int, side: String) -> MeshInstance3D:
	var m: MeshInstance3D = get_node("Mine/Tracks/Blade%d%s" % [i, side])
	var j := rails.junctions[i]
	var e := j.left if side == "L" else j.right
	var dir := rails.direction(e, 0.0) if rails.edges[e].from == j.node else -rails.direction(e, rails.length(e))
	var right := dir.cross(Vector3.UP).normalized()
	m.set_meta("away", right * (-0.09 if side == "L" else 0.09) + Vector3.DOWN * 0.035)
	return m


func _apply_quality() -> void:
	view_env.volumetric_fog_enabled = Settings.volumetric_fog_enabled()
	sun.shadow_enabled = Settings.quality >= Settings.Quality.MEDIUM
	RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
