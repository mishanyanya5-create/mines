class_name LurkerRig
extends CreatureRig
## Обитатель кустов: олений череп, рога-ветки, крадётся на четырёх, на свет не выходит.


func _ready() -> void:
	limb_scale = 0.85
	poses = [
		# CALM
		{"drop": 0.22, "fwd": 0.12, "spine": -0.60, "chest": -0.45, "neck": 0.60, "head": 0.30, "ground": 1.0, "reach": -0.12, "spread": 0.06, "height": 0.6, "cycle": 1.3, "lift": 0.16},
		# HUNT
		{"drop": 0.26, "fwd": 0.16, "spine": -0.70, "chest": -0.50, "neck": 0.62, "head": 0.25, "ground": 1.0, "reach": -0.18, "spread": 0.10, "height": 0.5, "cycle": 2.4, "lift": 0.24},
		# ATTACK
		{"drop": 0.02, "fwd": 0.02, "spine": -0.12, "chest": -0.20, "neck": 0.05, "head": 0.10, "ground": 0.0, "reach": -0.50, "spread": 0.22, "height": 1.35, "cycle": 1.5, "lift": 0.18},
		# STUN
		{"drop": 0.45, "fwd": 0.10, "spine": -0.60, "chest": -0.60, "neck": -0.30, "head": -0.35, "ground": 0.0, "reach": -0.30, "spread": -0.05, "height": 1.20, "cycle": 1.5, "lift": 0.1},
		# FLEE
		{"drop": 0.26, "fwd": 0.16, "spine": -0.72, "chest": -0.50, "neck": 0.50, "head": 0.15, "ground": 1.0, "reach": -0.20, "spread": 0.10, "height": 0.5, "cycle": 2.7, "lift": 0.26},
		# HIDE
		{"drop": 0.52, "fwd": 0.14, "spine": -0.62, "chest": -0.45, "neck": 0.62, "head": 0.30, "ground": 1.0, "reach": -0.05, "spread": 0.02, "height": 0.5, "cycle": 1.3, "lift": 0.1},
		# SCARED
		{"drop": 0.20, "fwd": 0.20, "spine": 0.05, "chest": 0.05, "neck": -0.10, "head": 0.30, "ground": 0.0, "reach": -0.30, "spread": 0.0, "height": 1.50, "cycle": 1.5, "lift": 0.1},
	]
	super()
