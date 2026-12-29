extends Node
## Снимки мира с заданных точек: tests/world_view.tscn -- out=C:/папка/имя day=1 cams=x,y,z,tx,ty,tz;... storm=0.8
## Окно в стороне и без фокуса. storm — уровень бури 0..2, bolt — яркость молнии, wait — сколько кадров ждать.
## do — вызовы узлов: Surface/FallenTree:fall:true;Surface/Tower:show_state:[true,true,true,0.4]


func _ready() -> void:
	var o := {"out": "", "day": "1", "cams": "", "size": "1600x900", "fov": "70", "do": "", "storm": "0", "bolt": "0", "wait": "12"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.test_mode = true
	(load("res://tests/session.gd") as GDScript).hide_window(o["size"])
	var w: World = (load("res://scenes/world/world.tscn") as PackedScene).instantiate()
	add_child(w)
	w.set_day(o["day"] == "1")
	w.weather.set_storm(int(o["storm"]), true)
	if o["do"] != "":
		for step: String in str(o["do"]).split(";"):
			# узел:метод:число
			var p := step.split(":")
			var v: Variant = str_to_var(p[2])
			w.get_node(p[0]).callv(p[1], v if v is Array else [v])
	var cam := Camera3D.new()
	cam.fov = float(o["fov"])
	cam.environment = w.view_env
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	var n := 0
	for c: String in str(o["cams"]).split(";"):
		var v := c.split_floats(",")
		cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3.UP if absf(v[1] - v[4]) < 25.0 else Vector3.FORWARD)
		w.update_visibility([cam.global_position])
		for i in int(o["wait"]):
			w.weather._next_bolt = 99.0
			w.weather.flash = float(o["bolt"])
			w.tune_environment(w.view_env, cam.global_position)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		n += 1
		get_viewport().get_texture().get_image().save_png("%s%d.png" % [o["out"], n])
	print("снимков: ", n)
	get_tree().quit()
