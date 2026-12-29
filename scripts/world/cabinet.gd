class_name Cabinet
extends Node3D
## Электрощиток у трансформатора: цел, сгорел, его чинят или уже починили.

enum State { IDLE, BROKEN, BUSY, FIXED }

const GREEN := preload("res://assets/materials/glow_green.tres")
const RED := preload("res://assets/materials/glow_red.tres")
const WARM := preload("res://assets/materials/glow_warm.tres")
const OFF := preload("res://assets/materials/glow_off.tres")
## Насколько приоткрыта дверца в каждом состоянии (градусы).
const DOOR: Array[float] = [0.0, -34.0, -118.0, 0.0]

@onready var door: Node3D = $Door
@onready var status: MeshInstance3D = $Status
@onready var light: OmniLight3D = $StatusLight
@onready var use: Interactable = $UsePanel

var state := State.IDLE
var _spark := 0.0


func _ready() -> void:
	_show()


func setup(i: int) -> void:
	use.index = i
	(door.get_node("Number") as Label3D).text = "Щ-%d" % (i + 1)


func set_state(s: State) -> void:
	if s == state:
		return
	state = s
	_spark = randf_range(0.2, 2.0)
	_show()


func _show() -> void:
	status.material_override = [OFF, RED, WARM, GREEN][state]
	light.visible = state != State.IDLE
	light.light_color = [Color.BLACK, Color(1.0, 0.15, 0.08), Color(1.0, 0.72, 0.36), Color(0.25, 1.0, 0.4)][state]
	light.light_energy = 0.55


func _process(delta: float) -> void:
	var want := deg_to_rad(DOOR[state])
	if absf(door.rotation.y - want) > 0.002:
		door.rotation.y = lerpf(door.rotation.y, want, 1.0 - exp(-7.0 * delta))
	if state != State.BROKEN:
		return
	light.light_energy = 0.7 if fmod(Time.get_ticks_msec() / 1000.0 + use.index * 0.23, 1.1) < 0.55 else 0.1
	_spark -= delta
	if _spark <= 0.0:
		_spark = randf_range(2.0, 8.0)
		var at := global_transform * Vector3(randf_range(-0.2, 0.2), 1.25 + randf_range(-0.2, 0.2), 0.16)
		Fx.sparks(self, at, global_basis.z, 14)
		Sfx.play_at("spark", at, -6.0, 26.0, 0.2)
