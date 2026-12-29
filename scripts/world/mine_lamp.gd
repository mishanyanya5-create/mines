extends Node3D
## Лампа в шахте. Некоторые мигают, некоторые перегорели.

@export_enum("горит", "мигает", "перегорела") var mode := 0

const OFF := preload("res://assets/materials/glow_off.tres")

var _energy := 0.0
var _t := 0.0
var _on := true


func _ready() -> void:
	_energy = $Light.light_energy
	_t = randf() * 3.0
	if mode == 2:
		$Light.visible = false
		$Bulb.material_override = OFF
	set_process(mode == 1)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_on = not _on
	_t = randf_range(0.03, 0.16) if randf() < 0.75 else randf_range(0.5, 3.5)
	$Light.light_energy = _energy * (1.0 if _on else 0.08)
	$Bulb.material_override = null if _on else OFF
