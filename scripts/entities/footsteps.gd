class_name Footsteps
## Шаги звучат по-разному: доски, гравий, лес, вода.

static func surface(p: Vector3) -> StringName:
	if Layout.in_booth(p):
		return &"step_wood"
	if Layout.underground(p):
		if p.y < -23.33 and p.distance_to(Vector3(-96, -23.2, -206.7)) < 12.0:
			return &"step_water"
		return &"step_gravel"
	return &"step_gravel" if Terrain.path_mask(p.x, p.z) > 0.4 or Terrain.flat_mask(p.x, p.z) > 0.6 else &"step_leaves"


static func play(p: Vector3, db: float, own := false) -> void:
	Sfx.play_at(surface(p), p + Vector3.UP * 0.1, db - (3.0 if own else 0.0), 26.0, 0.09)
