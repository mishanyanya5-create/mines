class_name Interactable
extends StaticBody3D
## Предмет, с которым можно взаимодействовать клавишей E.
## Что именно произойдёт, решает scripts/game/interactions.gd по полю action.

@export var action: StringName
@export var index := 0


func _init() -> void:
	# Слой «interact»: луч взгляда его видит, а ходить он не мешает.
	collision_layer = 8
	collision_mask = 0
