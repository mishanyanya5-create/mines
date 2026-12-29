extends Node
## Скорость игры в самых тяжёлых местах. Нужна картинка:
##   godot --path . --windowed --audio-driver Dummy res://tests/session.tscn -- scenario=perf size=1920x1200
var t: Node
var game: Game


func fps(what: String, sec := 1.6) -> void:
	await t.wait(0.7)
	var times := PackedFloat32Array()
	var time := 0.0
	var last := Time.get_ticks_usec()
	while time < sec:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		time += (now - last) / 1000000.0
		last = now
	times.sort()
	t.say("%-34s %4d к/с, худшие кадры %5.1f мс" % [what, int(times.size() / time), times[int(times.size() * 0.98)]])


func stand(p: Vector3, yaw: float, pitch := 0.0) -> void:
	game.me.teleport(p, yaw)
	game.me.pitch = pitch


func run_host() -> void:
	Rules.storm_chance = 1.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var y: YardBrain = game.creatures.brain(Rules.Mob.YARD)
	y.calm = 9999.0; y.visit_in = 9999.0
	var b: MineBrain = game.creatures.brain(Rules.Mob.MINE)
	b.set_state(&"hide"); b._hide = 9999.0; b.guise_in = 9999.0
	t.give_light()
	await t.wait(2.0)
	t.say("окно %s, 3D %d%%" % [get_window().size, int(get_viewport().scaling_3d_scale * 100.0)])
	await fps("ночь, будка со светом")
	stand(Vector3(1.0, 0.3, 4.0), 0.0)
	await fps("ночь, лес у будки, фонарик")
	stand(game.world.tower.at(Vector3(2.0, 7.4, 1.5)), -PI * 0.5, -0.15)
	await fps("ночь, вид с вышки")
	stand(Vector3(0, -23.4, -250), 0.0)
	await fps("шахта, фонарик")
	game.storm.host_break("tree")
	stand(FallenTree.stand_at(1) + Vector3(0.5, 0.6, 0.6), PI * 0.5, -0.2)
	await t.wait(2.0)
	await fps("ночь, упавшая ель")
	game.storm.host_fix("tree", "")
	Net.to_host("sv_computer", [true])
	stand(Layout.OPERATOR_SPOT, PI)
	await t.wait(0.3)
	Net.to_host("sv_computer", [true])
	await t.wait(1.0)
	await fps("за компьютером")
	Net.to_host("sv_computer", [false])
	game._end_night("Проверка")
	await t.wait(0.5)
	game._begin_day()
	stand(Vector3(1.0, 0.3, 4.0), 0.0)
	await t.wait(1.0)
	await fps("день, лес у будки")
	game.storm._left = 0.0
	await t.wait(1.0)
	game.storm._left = 0.0
	await t.wait(4.0)
	await fps("буря с дождём, лес у будки", 3.0)
	stand(game.world.tower.at(Vector3(2.0, 7.4, 1.5)), -PI * 0.5, -0.15)
	await fps("буря, вид с вышки")
