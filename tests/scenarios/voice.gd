extends Node
## Голос: вблизи — напрямую, издалека не слышно, у тележки и в будке — по рации.
## Вместо микрофона подаётся тестовый тон.
var t: Node
var game: Game
var talking := false
var _ph := 0.0


func _process(delta: float) -> void:
	if not talking:
		return
	var n := int(delta * 48000.0)
	var f := PackedVector2Array()
	f.resize(n)
	for i in n:
		_ph += TAU * 300.0 / 48000.0
		var v := sin(_ph) * 0.4
		f[i] = Vector2(v, v)
	Voice.feed(f, 48000.0)


func heard(id: int) -> String:
	var s: Voice.Speaker = Voice._speakers.get(id)
	if s == null: return "нет звука"
	var ears := game.me.camera.global_position
	var out: Array[String] = []
	if s.use_flat: out.append("в ухо")
	if s.use_direct and s.direct.global_position.distance_to(ears) < Voice.HEAR_DISTANCE: out.append("напрямую")
	if s.use_radio and s.radio.global_position.distance_to(ears) < Voice.RADIO_DISTANCE: out.append("рация")
	return ", ".join(out) if not out.is_empty() else "не слышно"


func expect(n: int, id: int, want: String, what: String) -> void:
	game.share(&"step", n)
	await t.wait(1.3)
	var s: Voice.Speaker = Voice._speakers.get(id)
	var got := heard(id)
	t.check(got == want and Voice.is_speaking(id), "%s: %s (принято %.1f с речи)" % [what, got, (s.received / 16000.0) if s else 0.0])


func run_host() -> void:
	var me := game.me
	await t.until(func() -> bool: return game.living().size() == 2, 20.0)
	(game.creatures.brain(1) as YardBrain).calm = 9999.0
	(game.creatures.brain(0) as MineBrain).set_state(&"hide")
	(game.creatures.brain(0) as MineBrain)._hide = 9999.0
	await t.wait(0.4)
	await expect(1, 2, "напрямую", "оба в будке, тележка тоже: рация не нужна")
	# Тележка в шахте, гость рядом с ней, хост в будке.
	game.cart.place([Cart.Mode.RAIL, 1, 20.0, 1, Vector3.ZERO, 0.0, 0.0])
	Net.to_all("any_cart", [game.cart.pack()])
	await expect(2, 2, "рация", "гость у тележки в шахте, хост в будке")
	t.check(game.voice.on_air(), "значок связи горит")
	await expect(3, 2, "не слышно", "гость отошёл от тележки на 12 м")
	await expect(4, 2, "напрямую", "хост подошёл к гостю на 8 м")
	await expect(5, 2, "не слышно", "разошлись по разным концам шахты")
	# Без электричества рация молчит.
	me.teleport(Layout.SPAWNS[0])
	game.power.host_break()
	await expect(6, 2, "не слышно", "гость у тележки, но в будке нет тока")
	game.share(&"power", true)
	game.hurt(game.players[2], 500.0, Vector3.ZERO, "Проверка.")
	await expect(7, 2, "не слышно", "погибшего живые не слышат")
	game.hurt(me.info, 500.0, Vector3.ZERO, "Проверка.")
	await expect(8, 2, "в ухо", "погибшие слышат друг друга")
	t.check(game.voice.loudness(2) > 0.3, "громкость речи для чуткого существа: %.2f" % game.voice.loudness(2))
	game.share(&"step", 9)
	await t.wait(0.5)


func run_client() -> void:
	var me := game.me
	talking = true
	var spots := {
		1: Layout.SPAWNS[1],
		2: Vector3.ZERO, 3: Vector3.ZERO, 4: Vector3.ZERO, 5: Vector3.ZERO, 6: Vector3.ZERO,
	}
	var last := 0
	while last < 9:
		await get_tree().process_frame
		var n := int(game.shared.get(&"step", 0))
		if n == last:
			continue
		last = n
		var c := game.cart._target.origin
		match n:
			1: me.teleport(spots[1])
			2, 6: me.teleport(c + Vector3(0, 0.2, 2.0))
			3: me.teleport(game.world.rails.position(1, 8.0) + Vector3.UP * 0.2)
			4:
				me.teleport(Layout.SPAWNS[0] + Vector3(0, 0, -9.0))
			5: me.teleport(Vector3(-82, -18.0, -119))
	t.check(true, "говорил всё время, отправлено %.0f КБ" % (Net.traffic_out / 1024.0))
