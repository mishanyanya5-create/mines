class_name TransformerBox
extends Node3D
## Трансформатор: гудит, пока исправен, искрит, когда сломан.

const GREEN := preload("res://assets/materials/glow_green.tres")
const RED := preload("res://assets/materials/glow_red.tres")

@onready var breaker: MeshInstance3D = $Breaker
@onready var status: MeshInstance3D = $Status
@onready var light: OmniLight3D = $StatusLight
@onready var sparks: GPUParticles3D = $Sparks

var working := true
var _next_spark := 0.0
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	sparks.one_shot = true
	_hum = Sfx.loop_on("hum_loop", self, -8.0, 22.0)
	_hum.position = Vector3(0, 1.2, 0)
	_hum.play()
	_show()


func set_working(on: bool) -> void:
	working = on
	_show()


func _show() -> void:
	breaker.rotation_degrees.z = 0.0 if working else 118.0
	status.material_override = GREEN if working else RED
	light.light_color = Color(0.25, 1.0, 0.4) if working else Color(1.0, 0.15, 0.08)
	light.light_energy = 0.7
	_hum.stream_paused = not working


func _process(delta: float) -> void:
	if working:
		return
	light.light_energy = 0.9 if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5 else 0.15
	_next_spark -= delta
	if _next_spark <= 0.0:
		_next_spark = randf_range(1.2, 4.5)
		sparks.restart()
		Sfx.play_at("spark", sparks.global_position, 0.0, 35.0, 0.15)
