extends SceneTree
## Проверка сервера, лобби, сообщений и голоса:
##   godot --headless --path . -s tests/test_net.gd

const NetScript := preload("res://scripts/net/net.gd")

var passed := 0
var failed := 0

class Probe extends RefCounted:
	var log: Array = []
	func cl_hello(x: int) -> void: log.append(["cl_hello", x])
	func sv_ask(from: int, x: String) -> void: log.append(["sv_ask", from, x])
	func any_say(from: int, v: Vector3) -> void: log.append(["any_say", from, v])

func _init() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("  ", "ok   " if ok else "FAIL ", what)

func client(port: int) -> Node:
	var n: Node = NetScript.new()
	n.bind_address = "127.0.0.1"
	n.port = port
	root.add_child(n)
	n.set_meta("err", "")
	n.set_meta("closed", "")
	n.connection_failed.connect(func(r: String) -> void: n.set_meta("err", r))
	n.lobby_closed.connect(func(r: String) -> void: n.set_meta("closed", r))
	var p := Probe.new()
	n.set_meta("probe", p)
	n.register(p)
	return n

func until(cond: Callable, sec := 5.0) -> bool:
	var t := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t > sec * 1000.0:
			return false
		await process_frame
	return true

func _run() -> void:
	Engine.max_fps = 120
	var port := 19080 + randi() % 500
	print("Лобби")
	var a := client(port)
	a.create_lobby(" шахта 7 ", "Миша")
	check(await until(func() -> bool: return a.is_online()), "создатель вошёл в своё лобби")
	check(a.my_id == 1 and a.is_host() and a.code == "ШАХТА7", "он хост, код «%s»" % a.code)
	var b := client(port)
	b.join_lobby("шахта7", "Миша")
	check(await until(func() -> bool: return b.is_online()), "второй нашёл лобби по одному коду, без адреса")
	check(b.my_id == 2 and b.players.size() == 2 and b.players[2] == "Миша 2", "одинаковые имена различаются: %s" % str(b.players))
	check(await until(func() -> bool: return a.players.size() == 2), "создатель видит второго")
	var x := client(port)
	x.join_lobby("НЕТТАКОГО", "Икс", "127.0.0.1:%d" % port)
	check(await until(func() -> bool: return x.get_meta("err") != ""), "неверный код: «%s»" % x.get_meta("err"))
	x.set_meta("err", "")
	x.create_lobby("шахта7", "Икс", "127.0.0.1:%d" % port)
	check(await until(func() -> bool: return x.get_meta("err") != ""), "занятый код: «%s»" % x.get_meta("err"))

	# Старый Mines.exe присылает прежний номер протокола.
	x.set_meta("err", "")
	x.join_lobby("шахта7", "Старый", "127.0.0.1:%d" % port)
	x._hello["v"] = 1
	check(await until(func() -> bool: return x.get_meta("err") != "") and not x.is_online(), "старая версия: «%s»" % x.get_meta("err"))

	print("Сообщения")
	a.to_all("cl_hello", [5])
	b.to_host("sv_ask", ["trap"])
	b.to_all("cl_hello", [666]) # не хост — должно быть отброшено
	b.to_all("any_say", [Vector3(1, 2, 3)])
	var pa: Probe = a.get_meta("probe")
	var pb: Probe = b.get_meta("probe")
	await until(func() -> bool: return pa.log.size() >= 2 and pb.log.size() >= 1)
	check(pb.log == [["cl_hello", 5]], "клиент получил команду хоста")
	check(pa.log == [["sv_ask", 2, "trap"], ["any_say", 2, Vector3(1, 2, 3)]], "хост получил просьбу, а подделка команды отброшена: %s" % str(pa.log))
	a.to_host("sv_ask", ["self"])
	check(pa.log[-1] == ["sv_ask", 1, "self"], "хост обращается к себе напрямую")

	print("Вместимость")
	a.mark_started()
	var more: Array[Node] = []
	for i in 5:
		var c := client(port)
		c.join_lobby("ШАХТА7", "Гость", "127.0.0.1:%d" % port)
		more.append(c)
	await until(func() -> bool: return more.all(func(c: Node) -> bool: return c.is_online() or c.get_meta("err") != ""))
	var inside := more.filter(func(c: Node) -> bool: return c.is_online())
	check(inside.size() == 4, "вошли 4 из 5 — всего 6 мест")
	check(inside.all(func(c: Node) -> bool: return c.game_started), "опоздавшие знают, что игра уже идёт")

	print("Голос")
	var voice: Node = root.get_node("Voice")
	var got := [0]
	b.voice_received.connect(func(from: int, data: PackedByteArray) -> void: got[0] += data.size() if from == 1 else 0)
	a.send_voice(voice.encode(tone(440.0, 640), false))
	await until(func() -> bool: return got[0] > 0)
	check(got[0] == 324, "кадр 40 мс дошёл, %d байт (%.1f КБ/с)" % [got[0], got[0] * 25 / 1024.0])
	var snr := codec_snr(voice)
	check(snr > 18.0, "сжатие речи: сигнал/шум %.1f дБ" % snr)

	print("Выход")
	inside[0].leave()
	check(await until(func() -> bool: return a.players.size() == 5), "выход игрока виден остальным")
	a.leave()
	check(await until(func() -> bool: return b.get_meta("closed") != ""), "хост вышел: «%s»" % b.get_meta("closed"))
	check(not b.is_online() and b.players.is_empty(), "клиент вернулся в исходное состояние")
	print("\nИтог: %d ok, %d FAIL" % [passed, failed])
	quit(1 if failed else 0)

func tone(freq: float, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n: out.append(0.4 * sin(TAU * freq * i / 16000.0))
	return out

func codec_snr(voice: Node) -> float:
	# Похоже на гласную: основной тон 130 Гц с гармониками и огибающей.
	var src := PackedFloat32Array()
	for i in 16000:
		var t := i / 16000.0
		var v := 0.0
		for h in range(1, 16): v += sin(TAU * 130.0 * h * t) / h * (1.0 if h < 6 else 0.4)
		src.append(v * 0.2 * (0.6 + 0.4 * sin(TAU * 3.0 * t)))
	var sig := 0.0
	var noise := 0.0
	for f in 25:
		var part := src.slice(f * 640, (f + 1) * 640)
		var dec: PackedVector2Array = voice.decode(voice.encode(part, false))
		for i in 640:
			sig += part[i] * part[i]
			noise += (part[i] - dec[i].x) ** 2
	return 10.0 * log(sig / noise) / log(10.0)
