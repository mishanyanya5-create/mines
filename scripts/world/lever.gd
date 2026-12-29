class_name SwitchLever
extends Node3D
## Рычаг стрелки. Табличка смотрит на того, кто едет от выхода вглубь:
## зелёным горит ветка, на которую сейчас переведены рельсы.

const ON := Color(0.35, 1.0, 0.45)
const OFF := Color(0.34, 0.22, 0.20)

@export var junction := 0

@onready var arm: MeshInstance3D = $Arm
@onready var left: Label3D = $TextLeft
@onready var right: Label3D = $TextRight

var to_right := false


func setup(names: Array, number: int) -> void:
	($Number as Label3D).text = "СТРЕЛКА %d" % number
	# Номер ставим здесь: в сохранённой сцене шахты он у вложенного узла теряется.
	var use := $UseLever as Interactable
	use.index = number - 1
	# Область больше самой стойки, чтобы рычаг нажимался с любой стороны и по табличке.
	var zone := BoxShape3D.new()
	zone.size = Vector3(1.1, 2.2, 0.8)
	var shape := use.get_node("Shape") as CollisionShape3D
	shape.shape = zone
	shape.position = Vector3(0, 1.1, -0.08) - use.position
	left.text = "◄ " + str(names[0])
	right.text = str(names[1]) + " ►"
	_apply(true)


func set_direction(value: bool, instant := false) -> void:
	var changed := value != to_right
	to_right = value
	_apply(instant)
	if changed and not instant:
		Sfx.play_at("lever", global_position + Vector3.UP * 0.5, 2.0, 30.0)


func _apply(instant: bool) -> void:
	var angle := -36.0 if to_right else 36.0
	left.modulate = OFF if to_right else ON
	right.modulate = ON if to_right else OFF
	if instant:
		arm.rotation_degrees.z = angle
	else:
		create_tween().tween_property(arm, "rotation_degrees:z", angle, 0.28).set_trans(Tween.TRANS_BACK)
