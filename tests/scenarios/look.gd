extends Node
## Снимает экран в разных местах игры. Запускается с окном:
##   godot --path . --audio-driver Dummy res://tests/session.tscn -- scenario=look shots=C:/папка parts=a,b,c
var t: Node
var game: Game


func fps(sec: float) -> String:
	var n := 0
	var time := 0.0
	var worst := 0.0
	while time < sec:
		await get_tree().process_frame
		var d := get_process_delta_time()
		time += d
		worst = maxf(worst, d)
		n += 1
	var vp := get_viewport()
	return "%d к/с, худший кадр %d мс (окно %s, 3D %d%%)" % [n / time, worst * 1000.0, get_window().size, vp.scaling_3d_scale * 100.0]


func quiet() -> void:
	(game.creatures.brain(1) as YardBrain).calm = 9999.0
	game.creatures.brain(1).set_state(&"lurk")
	var b := game.creatures.brain(0) as MineBrain
	b.set_state(&"hide"); b._hide = 9999.0


func aim_cart(at: Vector3) -> void:
	var c := game.cart
	var to := c.global_basis.inverse() * (at - c.pan.global_position)
	game.computer.aim(-(atan2(-to.x, -to.z) - c.cam_yaw) * c.zoom, 0.0)


func face(at: Vector3) -> void:
	var d := at - game.me.camera.global_position
	game.me.yaw = atan2(-d.x, -d.z)
	game.me.pitch = asin(d.normalized().y)


func run_host() -> void:
	var part: String = t.o.get("part", "a")
	var me := game.me
	quiet()
	await t.wait(1.2)
	if part == "a":
		me.yaw = 2.6; me.pitch = -0.05
		await t.wait(5.0)
		await t.shot("a1_booth")
		t.say("в будке: " + await fps(1.5))
		Net.to_host("sv_pick", [game.items.pickups.keys()[0]])
		Net.to_host("sv_computer", [true])
		await t.wait(1.3)
		await t.shot("a2_camera")
		t.say("за компьютером: " + await fps(1.5))
		# Несколько снимков: пустой и с существом у рельсов.
		game.computer.request_photo()
		await t.wait(2.7)
		var b := game.creatures.brain(0) as MineBrain
		game.cart.place([Cart.Mode.RAIL, 11, 22.0, 1, Vector3.ZERO, 0.0, 0.0])
		for i in 4:
			b.pos = game.world.rails.position(11, 22.0 + 4.0 + i * 3.4) + Vector3((i % 2) * 1.2 - 0.6, 0, 0)
			b.pos.y = b.ground(b.pos)
			b.yaw = PI + (i - 1.5) * 0.5; b.pose = [1, 0, 2, 3][i]; b.speed = [4.4, 1.2, 0.0, 0.0][i]
			b.set_state(&"hide"); b.mob.apply(b.pos, b.yaw, b.pose, b.speed); b.mob.snap()
			game.creatures.set_physics_process(false)
			await t.wait(0.5)
			aim_cart(b.mob.chest())
			await t.wait(0.7)
			if i == 1: await t.shot("a3_creature")
			game.computer.request_photo()
			await t.wait(0.06)
			if i == 0: await t.shot("a4_flash")
			await t.wait(2.2)
			game.creatures.set_physics_process(true)
		game.computer.screen.set_tab(1)
		await t.wait(0.5)
		await t.shot("a5_photos")
		game.computer.screen.set_tab(2)
		await t.wait(0.4)
		await t.shot("a6_shop_offline")
		game.cart.place([Cart.Mode.FREE, 0, 0.0, 1, Layout.CART_START, 0.0, 0.0])
		game.share(&"money", 4200)
		await t.wait(0.4)
		Net.to_host("sv_order", ["memory"])
		Net.to_host("sv_order", ["shells"])
		Net.to_host("sv_order", ["shells"])
		await t.wait(0.4)
		await t.shot("a7_shop_online")
		game.computer.screen.set_tab(1)
		await t.wait(0.4)
		await t.shot("a8_photos_online")
		Net.to_host("sv_sell")
		Net.to_host("sv_computer", [false])
		await t.wait(0.8)
		Net.to_host("sv_vote")
		await t.wait(1.2)
		await t.shot("a9_results")
	elif part == "b":
		me.info.flashlight = true
		me.info.shotgun = true; me.info.loaded = 2; me.info.shells = 4; me.info.traps = 1
		me.toggle_light()
		me.teleport(game.cart.handle(1))
		await t.wait(0.2)
		Net.to_host("sv_grab", [1])
		await t.push_to([Vector3(1.7, 0, 7.6), Vector3(1.4, 0, 2.0)], 0.8, 25.0)
		await t.shot("b1_push")
		t.say("на поверхности: " + await fps(1.5))
		Net.to_host("sv_release")
		await t.wait(0.3)
		me.teleport(Vector3(1.2, 0.2, -13)); face(Vector3(0, 1.5, -40))
		me.held = 0
		await t.wait(6.0)
		await t.shot("b2_portal")
		t.say("у входа: " + await fps(1.5))
		me.teleport(Vector3(5, 0.2, 2.5)); face(Vector3(0.0, 1.4, 12))
		await t.wait(0.5)
		await t.shot("b3_booth")
		# Развилка с рычагом.
		var lever := game.world.levers[0]
		me.teleport(lever.global_position + lever.global_basis.z * 1.7 + Vector3.UP * 0.1)
		await t.wait(0.4)
		face(lever.global_position + Vector3.UP * 1.0)
		await t.wait(0.6)
		await t.shot("b4_lever")
		t.say("у развилки: " + await fps(1.5))
		# Существо гонится по туннелю.
		var b := game.creatures.brain(0) as MineBrain
		me.teleport(game.world.rails.position(11, 14.0) + Vector3.UP * 0.2)
		b.pos = game.world.rails.position(11, 32.0); b.target_id = 1
		me.held = PlayerInfo.HAND_GUN
		await t.wait(0.4)
		b.set_state(&"hunt")
		face(b.pos + Vector3.UP)
		await t.wait(1.5)
		face(b.mob.chest())
		await t.wait(0.15)
		await t.shot("b5_hunt")
		await t.until(func() -> bool: return b.state == &"attack", 6.0)
		face(b.mob.chest())
		await t.wait(0.42)
		await t.shot("b6_hit")
		t.say("погоня: " + await fps(1.0))
	elif part == "c":
		me.info.flashlight = true
		me.toggle_light()
		me.info.traps = 1; me.held = PlayerInfo.HAND_TRAP
		me.teleport(game.world.rails.position(6, 30.0) + Vector3(0.6, 0.2, 0)); face(Vector3(82, -14.0, -118))
		me.pitch = -0.35
		await t.wait(5.0)
		await t.shot("c1_trap")
		me.held = 0
		me.teleport(Vector3(-86, -18.0, -122)); face(Vector3(-79, -17.5, -116))
		await t.wait(0.5)
		await t.shot("c2_hall")
		t.say("в зале: " + await fps(1.5))
		me.teleport(Vector3(90, -19.3, -204)); face(Vector3(96, -19.0, -212))
		await t.wait(0.5)
		await t.shot("c3_crystals")
		me.teleport(Vector3(24, 0.4, 13)); face(Layout.TRANSFORMER + Vector3.UP)
		game.power.host_break()
		var y := game.creatures.brain(1) as YardBrain
		game.creatures.set_physics_process(false)
		y.pos = Vector3(28.6, 0, 14.6); y.pos.y = y.ground(y.pos)
		y.mob.apply(y.pos, atan2(-(24.0 - y.pos.x), -(13.0 - y.pos.z)), 2, 0.0); y.mob.snap()
		# Камера переезжает на новое место не сразу, поэтому сначала ждём, потом поворачиваемся.
		await t.wait(0.6)
		face(y.mob.chest())
		await t.wait(1.0)
		await t.shot("c4_lurker")
		game.creatures.set_physics_process(true)
		y.set_state(&"lurk")
		Net.to_host("sv_repair")
		game.share(&"power", true)
		game.time_left = 0.1
		await t.wait(0.8)
		Net.to_host("sv_vote")
		await t.wait(6.5)
		me.held = 0; me.light_on = false
		me.teleport(Vector3(5, 0.2, 2.5)); face(Vector3(0.0, 1.4, 12))
		await t.wait(0.5)
		await t.shot("c5_day")
		t.say("днём: " + await fps(1.5))
		game.hud.toggle_pause()
		await t.wait(0.3)
		await t.shot("c6_pause")
	elif part == "d":
		# Предметы в руках и руки на тележке.
		me.info.flashlight = true; me.info.shotgun = true; me.info.loaded = 2; me.info.shells = 4; me.info.traps = 1
		me.toggle_light()
		me.teleport(Vector3(1.2, 0.2, 1.0)); face(Vector3(0, 1.5, 12))
		await t.wait(4.5)
		for spec: Array in [[PlayerInfo.HAND_LIGHT, "d1_light"], [PlayerInfo.HAND_GUN, "d2_gun"], [PlayerInfo.HAND_TRAP, "d3_trap"]]:
			me.held = spec[0]
			await t.wait(0.9)
			await t.shot(spec[1])
		me.held = 0
		me.teleport(game.cart.handle(1))
		await t.wait(0.2)
		Net.to_host("sv_grab", [1])
		await t.wait(0.4)
		me.pitch = -0.75
		await t.wait(0.8)
		await t.shot("d4_push")
		Input.action_press("info")
		await t.wait(0.4)
		await t.shot("d5_info")
		Input.action_release("info")
	elif part == "p":
		# Частота кадров: запускать отдельно от всего остального.
		me.info.flashlight = true
		await t.wait(5.0)
		t.say("в будке: " + await fps(2.0))
		Net.to_host("sv_computer", [true])
		game.cart.place([Cart.Mode.RAIL, 11, 22.0, 1, Vector3.ZERO, 0.0, 0.0])
		await t.wait(1.5)
		t.say("за компьютером, тележка в шахте: " + await fps(2.0))
		game.cart.place([Cart.Mode.FREE, 0, 0.0, 1, Vector3(1.5, 0, 0.0), 0.0, 0.0])
		await t.wait(1.0)
		t.say("за компьютером, тележка на улице: " + await fps(2.0))
		Net.to_host("sv_computer", [false])
		await t.wait(1.0)
		me.toggle_light()
		me.teleport(Vector3(1.2, 0.2, -13)); face(Vector3(0, 1.5, -40))
		await t.wait(1.5)
		t.say("на улице с фонариком: " + await fps(2.0))
		me.teleport(Vector3(5, 0.2, 2.5)); face(Vector3(30, 1.5, 12))
		await t.wait(1.5)
		t.say("лес у будки: " + await fps(2.0))
		me.teleport(game.world.rails.position(11, 14.0) + Vector3.UP * 0.2); face(game.world.rails.position(11, 40.0))
		await t.wait(1.5)
		t.say("в туннеле: " + await fps(2.0))
