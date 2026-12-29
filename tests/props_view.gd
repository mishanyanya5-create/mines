extends SceneTree
## Витрина предметов: -s tests/props_view.gd -- out=C:/a.png items=cart:1.9,... (имя:расстояние[:поворот[:высота]])
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var out := ""
	var items: PackedStringArray = []
	var cols := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("items="): items = a.substr(6).split(",")
		elif a.begins_with("cols="): cols = int(a.substr(5))
	var S := Vector2i(480, 420)
	var sheet := Image.create(S.x * cols, S.y * ceili(items.size() / float(cols)), false, Image.FORMAT_RGBA8)
	for i in items.size():
		var p := items[i].split(":")
		var vp := SubViewport.new()
		vp.size = S
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var path := p[0] if p[0].begins_with("res://") else "res://scenes/props/%s.tscn" % p[0]
		var n: Node3D = (load(path) as PackedScene).instantiate()
		vp.add_child(n)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.20, 0.22, 0.25)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.6, 0.68, 0.8)
		env.ambient_light_energy = 0.55
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38, 40, 0)
		sun.shadow_enabled = true
		sun.light_energy = 2.0
		vp.add_child(sun)
		var cam := Camera3D.new()
		cam.environment = env
		cam.fov = 40
		vp.add_child(cam)
		var d := float(p[1])
		var yaw := deg_to_rad(float(p[2]) if p.size() > 2 else 35.0)
		var h := float(p[3]) if p.size() > 3 else 0.0
		var lift := float(p[4]) if p.size() > 4 else 0.35
		var target := Vector3(0, h, 0)
		cam.look_at_from_position(target + Vector3(sin(yaw), lift, cos(yaw)).normalized() * d, target)
		cam.make_current()
		for k in 5: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, S), Vector2i((i % cols) * S.x, (i / cols) * S.y))
		vp.queue_free()
	sheet.save_png(out)
	quit()
