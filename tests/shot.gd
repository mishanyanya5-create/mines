extends SceneTree
## Снимки сцены с заданных точек (окно выносится за экран):
##   godot --path . --position 6000,100 -s tests/shot.gd -- scene=res://... out=C:/a.png env=mine cam=x,y,z,yaw,pitch cam=...
var vp: SubViewport

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var cams: Array[PackedStringArray] = []
	var opt := {"out": "user://shot.png", "env": "mine", "fov": "75", "lamp": "30", "cols": "2", "size": "960x540", "amb": "0.25"}
	var scenes: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0)
		var v := a.substr(k.length() + 1)
		if k == "cam": cams.append(v.split(","))
		elif k == "scene": scenes.append(v)
		else: opt[k] = v
	vp = SubViewport.new()
	vp.size = Vector2i(int(opt["size"].get_slice("x", 0)), int(opt["size"].get_slice("x", 1)))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 4096
	vp.msaa_3d = Viewport.MSAA_2X
	root.add_child(vp)
	for s in scenes:
		vp.add_child((load(s) as PackedScene).instantiate())
	var cam := Camera3D.new()
	cam.fov = float(opt["fov"])
	vp.add_child(cam)
	cam.make_current()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if ResourceLoader.exists("res://assets/env/%s.tres" % str(opt["env"]).trim_prefix("real_")) and str(opt["env"]).begins_with("real_"):
		env = load("res://assets/env/%s.tres" % str(opt["env"]).trim_prefix("real_"))
	elif opt["env"] == "mine":
		env.background_color = Color.BLACK
		env.ambient_light_color = Color(0.5, 0.55, 0.65)
		env.ambient_light_energy = float(opt["amb"])
	else:
		env.background_color = Color(0.55, 0.62, 0.70)
		env.ambient_light_color = Color(0.7, 0.75, 0.85)
		env.ambient_light_energy = 0.7
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42, 35, 0)
		sun.shadow_enabled = true
		sun.light_energy = 1.3
		vp.add_child(sun)
	cam.environment = env
	if float(opt["lamp"]) > 0.0:
		var spot := SpotLight3D.new()
		spot.spot_range = 45
		spot.spot_angle = 48
		spot.light_energy = float(opt["lamp"])
		spot.shadow_enabled = true
		spot.light_projector = load("res://assets/textures/cookie.png")
		spot.position = Vector3(0.25, -0.2, 0)
		cam.add_child(spot)
	var imgs: Array[Image] = []
	for c in cams:
		cam.global_position = Vector3(float(c[0]), float(c[1]), float(c[2]))
		cam.rotation_degrees = Vector3(float(c[4]) if c.size() > 4 else 0.0, float(c[3]) if c.size() > 3 else 0.0, 0)
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		imgs.append(vp.get_texture().get_image())
	var cols := mini(int(opt["cols"]), imgs.size())
	var w := imgs[0].get_width()
	var h := imgs[0].get_height()
	var sheet := Image.create(w * cols, h * ceili(imgs.size() / float(cols)), false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(opt["out"])
	quit()
