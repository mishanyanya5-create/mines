class_name StalkerRig
extends CreatureRig
## Слепой обитатель шахты: ходит сгорбившись, гонится на четвереньках.


func _ready() -> void:
	poses = [
		# CALM
		{"drop": 0.10, "fwd": 0.06, "spine": -0.45, "chest": -0.42, "neck": 0.45, "head": 0.25, "ground": 0.0, "reach": -0.18, "spread": 0.10, "height": 0.62, "cycle": 1.25, "lift": 0.14},
		# HUNT
		{"drop": 0.34, "fwd": 0.20, "spine": -0.70, "chest": -0.62, "neck": 0.75, "head": 0.45, "ground": 1.0, "reach": -0.16, "spread": 0.14, "height": 0.5, "cycle": 2.5, "lift": 0.26},
		# ATTACK
		{"drop": 0.16, "fwd": 0.05, "spine": -0.30, "chest": -0.25, "neck": 0.25, "head": 0.20, "ground": 0.0, "reach": -0.55, "spread": 0.20, "height": 1.15, "cycle": 1.6, "lift": 0.18},
		# STUN
		{"drop": 0.48, "fwd": 0.12, "spine": -0.75, "chest": -0.70, "neck": -0.35, "head": -0.30, "ground": 0.0, "reach": -0.35, "spread": -0.08, "height": 1.45, "cycle": 1.5, "lift": 0.1},
		# FLEE
		{"drop": 0.34, "fwd": 0.20, "spine": -0.75, "chest": -0.62, "neck": 0.60, "head": 0.30, "ground": 1.0, "reach": -0.20, "spread": 0.14, "height": 0.5, "cycle": 2.9, "lift": 0.28},
		# HIDE
		{"drop": 0.55, "fwd": 0.15, "spine": -0.70, "chest": -0.60, "neck": 0.30, "head": 0.10, "ground": 1.0, "reach": -0.10, "spread": 0.05, "height": 0.5, "cycle": 1.5, "lift": 0.1},
		# SCARED
		{"drop": 0.20, "fwd": 0.25, "spine": 0.20, "chest": 0.15, "neck": -0.30, "head": 0.55, "ground": 0.0, "reach": -0.34, "spread": -0.12, "height": 1.85, "cycle": 1.5, "lift": 0.1},
	]
	super()
