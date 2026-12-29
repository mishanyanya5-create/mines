extends SceneTree
## Кадры поз персонажа: -s tests/pose_view.gd -- out=C:/a.png who=stalker poses=0:1.2,1:4.5 dist=4 yaw=40
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var o := {"out": "", "who": "miner", "poses": "0:0", "dist": "3.6", "yaw": "40", "cols": "4", "size": "480x560", "h": "1.0", "light": "1"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var S := Vector2i(int(o["size"].get_slice("x", 0)), int(o["size"].get_slice("x", 1)))
	var list: PackedStringArray = o["poses"].split(",")
	var cols := mini(int(o["cols"]), list.size())
	var sheet := Image.create(S.x * cols, S.y * ceili(list.size() / float(cols)), false, Image.FORMAT_RGBA8)
	for i in list.size():
		var p := list[i].split(":")
		var vp := SubViewport.new()
		vp.size = S
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var n: Node3D = (load("res://scenes/characters/%s.tscn" % o["who"]) as PackedScene).instantiate()
		vp.add_child(n)
		var floor_m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(12, 12)
		floor_m.mesh = pm
		vp.add_child(floor_m)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.13, 0.14, 0.16)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.6, 0.68, 0.8)
		env.ambient_light_energy = 0.35
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 160, 0)
		sun.shadow_enabled = true
		sun.light_energy = 2.4 * float(o["light"])
		vp.add_child(sun)
		var cam := Camera3D.new()
		cam.environment = env
		cam.fov = 42
		vp.add_child(cam)
		var yaw := deg_to_rad(180.0 + float(p[2] if p.size() > 2 else o["yaw"]))
		var target := Vector3(0, float(o["h"]), 0)
		cam.look_at_from_position(target + Vector3(sin(yaw), 0.18, cos(yaw)).normalized() * float(o["dist"]), target)
		cam.make_current()
		var speed := float(p[1])
		for f in 70:
			if n is MinerRig:
				var held := int(p[0]) % 10
				(n as MinerRig).set_tint(i)
				if int(p[0]) >= 90: (n as MinerRig).fall(1.0 / 30.0)
				else: (n as MinerRig).animate(1.0 / 30.0, Vector2(0, speed), 0.0, (int(p[0]) / 10) * 1 | (4 if held == 1 else 0), held)
			else:
				if int(p[0]) == 2 and f == 58: (n as CreatureRig).swipe()
				(n as CreatureRig).animate(1.0 / 30.0, speed, int(p[0]))
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, S), Vector2i((i % cols) * S.x, (i / cols) * S.y))
		vp.queue_free()
	sheet.save_png(o["out"])
	quit()
