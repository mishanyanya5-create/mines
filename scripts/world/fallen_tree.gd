class_name FallenTree
extends Node3D
## Ель у входа в шахту. Буря валит её поперёк рельсов, а двое с пилой освобождают проход.

signal landed
## Ель встала, легла или убрана: проходы вокруг неё теперь другие.
signal moved

enum State { STANDING, FALLING, LYING, OPENING, CLEARED }

const FALL_SECONDS := 1.7
const OPEN_SECONDS := 2.6
const BLADE_REACH := 0.34

@onready var low: MeshInstance3D = $Low
@onready var top: MeshInstance3D = $Top
@onready var stand: MeshInstance3D = $Stand
@onready var notch: MeshInstance3D = $Notch
@onready var saw: Node3D = $Saw
@onready var block: StaticBody3D = $Block
@onready var rest: StaticBody3D = $Rest
@onready var trunk: StaticBody3D = $Trunk

var state := State.STANDING
## Глубина пропила 0..1 и положение полотна: 1 — вытянуто на восток, -1 — на запад.
var cut := 0.0
var blade := 0.0

var _t := 0.0
var _shown_blade := 0.0
var _last_blade := 0.0
var _drawn_cut := -1.0
var _tremble := 0.0
var _saw_sound: AudioStreamPlayer3D
var _dust: CPUParticles3D
var _bounced := false


func _ready() -> void:
	for i in 2:
		(get_node("UseEast" if i == 0 else "UseWest") as Interactable).index = i
	_saw_sound = Sfx.loop_on("saw_loop", self, -80.0, 34.0)
	_saw_sound.position = Layout.tree_point(Layout.TREE_CUT)
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.amount = 46
	_dust.lifetime = 0.7
	_dust.direction = Vector3.DOWN
	_dust.spread = 40.0
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 1.3
	_dust.gravity = Vector3(0, -7.0, 0)
	_dust.scale_amount_min = 0.4
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.014)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.68, 0.42)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	_dust.mesh = q
	add_child(_dust)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.045, 0.030, 0.018)
	dark.roughness = 1.0
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	notch.material_override = dark
	reset()


# ---------------------------------------------------------------- состояния

## Утро: на этом месте снова стоит целая ель.
func reset() -> void:
	state = State.STANDING
	set_cut(0.0)
	_refresh()


func fall(instant := false) -> void:
	if state in [State.FALLING, State.LYING]:
		return
	set_cut(0.0)
	state = State.LYING if instant else State.FALLING
	_t = 0.0
	_bounced = false
	low.transform = _tilted(0.0)
	top.transform = low.transform
	_refresh()
	if not instant:
		Sfx.play_at("tree_fall", Layout.TREE_ROOT + Vector3.UP * 3.0, 6.0, 110.0, 0.0)


func open(instant := false) -> void:
	if state in [State.OPENING, State.CLEARED, State.STANDING]:
		return
	state = State.CLEARED if instant else State.OPENING
	_t = 0.0
	_bounced = false
	_refresh()
	if not instant:
		Sfx.play_at("tree_crack", Layout.tree_point(Layout.TREE_CUT), 6.0, 80.0, 0.0)


func _refresh() -> void:
	var lies := state == State.LYING
	stand.visible = state == State.STANDING
	low.visible = not stand.visible
	top.visible = not stand.visible
	notch.visible = lies
	if not lies:
		saw.visible = false
	for cs in block.get_children():
		(cs as CollisionShape3D).disabled = not lies
	for cs in rest.get_children():
		(cs as CollisionShape3D).disabled = state != State.CLEARED
	(trunk.get_child(0) as CollisionShape3D).disabled = state != State.STANDING
	for n: String in ["UseEast", "UseWest"]:
		(get_node(n).get_child(0) as CollisionShape3D).disabled = not lies
	if lies:
		low.transform = Layout.tree_lying()
		top.transform = Layout.tree_lying()
	elif state == State.CLEARED:
		low.transform = _sprung(1.0)
		top.transform = _rolled(1.0)
	moved.emit()


## Ствол, упавший на долю k: 0 — стоит, 1 — лежит.
func _tilted(k: float) -> Transform3D:
	var end := Layout.tree_lying()
	var axis := Vector3.UP.cross(Layout.TREE_DIR).normalized()
	var full := Vector3.UP.angle_to(Layout.TREE_DIR)
	return Transform3D(Basis(axis, -full * (1.0 - k)) * end.basis, end.origin + Vector3.DOWN * 0.55 * (1.0 - k))


## Без кроны корневой ком перевешивает: обрубок встаёт обратно.
func _sprung(k: float) -> Transform3D:
	return _tilted(1.0 - 0.74 * k)


## Отпиленная крона скатывается по склону на запад и открывает вход.
func _rolled(k: float) -> Transform3D:
	var end := Layout.tree_lying()
	var axis := Layout.TREE_DIR.normalized()
	var side := Layout.tree_side()
	var move := -side * 3.3 * k - axis * 5.4 * k + Vector3.DOWN * 0.42 * k
	return Transform3D(Basis(axis, -1.15 * k) * end.basis, end.origin + move)


## Попадает ли точка под упавший ствол или крону.
static func under(p: Vector3) -> bool:
	var d := p - Layout.TREE_ROOT
	var along := Vector2(d.x, d.z).dot(Vector2(Layout.TREE_DIR.x, Layout.TREE_DIR.z).normalized())
	var off := absf(d.dot(Layout.tree_side()))
	if absf(p.x) < 2.4 and p.z < -33.4 and p.z > -36.2:
		return true
	return along > -0.9 and along < 10.6 and off < (2.0 if along > 6.0 else 1.0)


# ---------------------------------------------------------------- пила

func set_cut(v: float) -> void:
	cut = clampf(v, 0.0, 1.0)
	if absf(cut - _drawn_cut) > 0.004:
		_drawn_cut = cut
		_draw_notch()


func show_saw(on: bool) -> void:
	saw.visible = on and state == State.LYING


func tremble(k: float) -> void:
	_tremble = maxf(_tremble, k)


## Верх полотна в пропиле.
func _saw_at() -> Vector3:
	var r := Layout.TREE_RADIUS
	return Layout.tree_point(Layout.TREE_CUT) + Vector3.UP * (r * 1.02 - cut * r * 1.86)


## Ручка пилы: side = 1 — восточная, -1 — западная. Ось X — вдоль ручки, -Z — к стволу.
func handle(side: int) -> Transform3D:
	var z := Layout.tree_side() * side
	return Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z), saw.global_transform * Vector3(0.95 * side, 0.075, 0))


## Где стоит пильщик и куда смотрит.
static func stand_at(side: int) -> Vector3:
	return Layout.tree_point(Layout.TREE_CUT) + Layout.tree_side() * side * 1.62


static func face_yaw(side: int) -> float:
	var d := -Layout.tree_side() * side
	return atan2(-d.x, -d.z)


func _draw_notch() -> void:
	if cut <= 0.0:
		notch.mesh = null
		return
	var r := Layout.TREE_RADIUS + 0.004
	var half := acos(clampf(1.0 - 1.86 * cut, -1.0, 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(3, int(half * 8.0))
	for i in n:
		for q: Array in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
			var a := lerpf(-half, half, float(i + q[0]) / n)
			var dir := Vector3(sin(a), 0, cos(a))
			st.set_normal(dir)
			st.add_vertex(dir * r + Vector3.UP * (Layout.TREE_CUT + (float(q[1]) - 0.5) * 0.020))
	notch.mesh = st.commit()
	notch.transform = Layout.tree_lying()


# ---------------------------------------------------------------- каждый кадр

func _process(delta: float) -> void:
	match state:
		State.FALLING:
			_t += delta
			var k := pow(clampf(_t / FALL_SECONDS, 0.0, 1.0), 2.3)
			low.transform = _tilted(k)
			top.transform = low.transform
			if k >= 1.0:
				state = State.LYING
				_refresh()
				for i in 7:
					Fx.dust(self, Layout.tree_point(1.5 + i * 1.5) + Vector3.DOWN * 0.4, Vector3.UP)
				landed.emit()
		State.OPENING:
			_t += delta
			var k := clampf(_t / OPEN_SECONDS, 0.0, 1.0)
			# Обрубок сначала срывается рывком, крона трогается чуть позже.
			var up := 1.0 - pow(1.0 - minf(k * 1.5, 1.0), 3.0)
			low.transform = _sprung(up + sin(minf(k * 1.5, 1.0) * PI) * 0.06)
			var roll := smoothstep(0.16, 1.0, k)
			top.transform = _rolled(roll)
			if k > 0.5 and not _bounced:
				_bounced = true
				for i in 5:
					Fx.dust(self, top.transform * Vector3(0, Layout.TREE_CUT + 1.0 + i * 1.4, 0), Vector3.UP)
			if k >= 1.0:
				state = State.CLEARED
				_refresh()
		State.LYING:
			_tremble = move_toward(_tremble, 0.0, delta * 1.5)
			if _tremble > 0.0:
				var t := Layout.tree_lying()
				t.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012 * _tremble
				top.transform = t
	_move_saw(delta)


func _move_saw(delta: float) -> void:
	_shown_blade = lerpf(_shown_blade, blade, 1.0 - exp(-18.0 * delta))
	var speed := absf(_shown_blade - _last_blade) / maxf(delta, 0.0001) if saw.visible else 0.0
	_last_blade = _shown_blade
	if saw.visible:
		var x := Layout.tree_side()
		var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.004 * minf(_tremble, 1.0)
		saw.global_transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), _saw_at() + x * _shown_blade * BLADE_REACH + shake)
	var loud := clampf(speed / 3.0, 0.0, 1.0)
	if loud > 0.03 and not _saw_sound.playing:
		_saw_sound.play(randf() * 0.5)
	_saw_sound.volume_db = lerpf(_saw_sound.volume_db, lerpf(-24.0, 1.0, loud) if loud > 0.03 else -80.0, 1.0 - exp(-(22.0 if loud > 0.03 else 9.0) * delta))
	_saw_sound.pitch_scale = clampf(0.78 + speed * 0.10, 0.7, 1.35)
	if _saw_sound.playing and _saw_sound.volume_db < -72.0:
		_saw_sound.stop()
	_dust.emitting = loud > 0.12
	if saw.visible:
		_dust.global_position = _saw_at() + Layout.tree_side() * signf(_shown_blade) * 0.30 + Vector3.DOWN * 0.02
