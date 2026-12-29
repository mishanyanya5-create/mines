class_name Rig
extends Node3D
## Скелет, которым управляет код: сначала корпус задаётся поворотами, потом руки и ноги
## дотягиваются до заданных точек. Все координаты — в пространстве модели, перёд — -Z.

@onready var skel: Skeleton3D = $Skeleton
@onready var skin_mesh: MeshInstance3D = $Skeleton/Body

var _id: Dictionary[StringName, int] = {}
var _parent: PackedInt32Array = []
var _rest: PackedVector3Array = []
var _local: Array[Quaternion] = []
var _grot: Array[Quaternion] = []
var _gpos: PackedVector3Array = []
var _shift := Vector3.ZERO


func _ready() -> void:
	for i in skel.get_bone_count():
		_id[StringName(skel.get_bone_name(i))] = i
		_parent.append(skel.get_bone_parent(i))
		var p := skel.get_bone_rest(i).origin
		_rest.append(p + (_rest[_parent[i]] if _parent[i] >= 0 else Vector3.ZERO))
		_local.append(Quaternion.IDENTITY)
		_grot.append(Quaternion.IDENTITY)
		_gpos.append(_rest[i])


## Начать новую позу: корпус сдвинут на shift, все суставы прямые.
func begin(shift := Vector3.ZERO) -> void:
	_shift = shift
	for i in _local.size():
		_local[i] = Quaternion.IDENTITY


func bend(bone: StringName, x: float, y := 0.0, z := 0.0) -> void:
	_local[_id[bone]] = Quaternion.from_euler(Vector3(x, y, z))


func solve() -> void:
	for i in _local.size():
		var p := _parent[i]
		if p < 0:
			_grot[i] = _local[i]
			_gpos[i] = _rest[i] + _shift
		else:
			_grot[i] = _grot[p] * _local[i]
			_gpos[i] = _gpos[p] + _grot[p] * (_rest[i] - _rest[p])


func joint(bone: StringName) -> Vector3:
	return _gpos[_id[bone]]


func turn(bone: StringName) -> Quaternion:
	return _grot[_id[bone]]


func rest_joint(bone: StringName) -> Vector3:
	return _rest[_id[bone]]


## Согнуть конечность (плечо, локоть, кисть) так, чтобы кисть попала в target.
## pole — куда смотрит локоть или колено; tip — поворот кисти или стопы.
func reach(upper: StringName, lower: StringName, tip: StringName, target: Vector3, pole: Vector3, tip_rot := Quaternion.IDENTITY) -> void:
	var u := _id[upper]
	var l := _id[lower]
	var t := _id[tip]
	var a := _gpos[u]
	var ru := _rest[l] - _rest[u]
	var rl := _rest[t] - _rest[l]
	var lu := ru.length()
	var ll := rl.length()
	var d := target - a
	var dist := clampf(d.length(), absf(lu - ll) + 0.01, (lu + ll) * 0.999)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var side := pole - dir * pole.dot(dir)
	side = side.normalized() if side.length() > 0.001 else dir.cross(Vector3.RIGHT).normalized()
	var c := clampf((lu * lu + dist * dist - ll * ll) / (2.0 * lu * dist), -1.0, 1.0)
	var mid := a + (dir * c + side * sqrt(1.0 - c * c)) * lu
	var end := a + dir * dist
	_grot[u] = _aim(ru, mid - a, side)
	_grot[l] = _aim(rl, end - mid, side)
	_gpos[l] = mid
	_gpos[t] = end
	_grot[t] = tip_rot
	for i: int in [u, l, t]:
		_local[i] = _grot[_parent[i]].inverse() * _grot[i]
	# Пальцы идут за кистью.
	for i in range(t + 1, _parent.size()):
		var p := _parent[i]
		if p >= t and _is_under(i, t):
			_grot[i] = _grot[p] * _local[i]
			_gpos[i] = _gpos[p] + _grot[p] * (_rest[i] - _rest[p])


func _is_under(i: int, top: int) -> bool:
	while i >= 0:
		if i == top:
			return true
		i = _parent[i]
	return false


static func _aim(from: Vector3, to: Vector3, side: Vector3) -> Quaternion:
	# Поворачиваем кость кратчайшим путём, скручивание почти незаметно.
	return Quaternion(from.normalized(), to.normalized())


func commit() -> void:
	for i in _local.size():
		skel.set_bone_pose_rotation(i, _local[i].normalized())
	skel.set_bone_pose_position(0, _rest[0] + _shift)


## Точка опоры ноги на шаге: phase 0..1, первая доля stance стоит на земле и уходит назад.
static func footfall(phase: float, stride: float, lift: float, stance := 0.6) -> Vector3:
	phase = fposmod(phase, 1.0)
	if phase < stance:
		var t := phase / stance
		return Vector3(0, 0, lerpf(-0.5, 0.5, t) * stride)
	var t := (phase - stance) / (1.0 - stance)
	return Vector3(0, sin(t * PI) * lift, lerpf(0.5, -0.5, t * t * (3.0 - 2.0 * t)) * stride)
