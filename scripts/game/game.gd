class_name Game
extends Node3D
## Одна игра от начала смены до выхода из лобби.
##
## Правила считает хост. Общие значения (деньги, свет, стрелки, время суток...) лежат в shared:
## хост меняет их через share(), остальные получают cl_share и сигнал shared_changed.

signal shared_changed(key: StringName)
signal player_updated(id: int)
signal said(text: String)
signal left_requested

enum Phase { NIGHT, RESULTS, DAY }

static var current: Game = null

var world: World
var cart: Cart
var me: LocalPlayer
var items: Items
var power: Power
var computer: Computer
var hallucinations: Hallucinations
var storm: Storm
var panels: Panels
var antenna: Antenna
var sawing: Sawing
var creatures: Creatures
var interactions: Interactions
var voice: VoiceRouter
var hud: Hud

var players: Dictionary[int, PlayerInfo] = {}
var time_left := 0.0
var shared: Dictionary[StringName, Variant] = {
	&"phase": Phase.NIGHT,
	&"night": 1,
	&"money": Rules.START_MONEY,
	&"power": true,
	&"charge": 100.0,
	&"light": true,
	&"broken": {},
	&"storm": 0,
	&"panels": [],
	&"antenna": Antenna.fresh(),
	&"saw": Sawing.fresh(),
	&"guise": 0,
	&"jammed": false,
	&"cart_lamp": true,
	&"pusher": 0,
	&"push_side": 1,
	&"operator": 0,
	&"tab": 0,
	&"switches": [false, false, false, false, false, false],
	&"memory_up": false,
	&"zoom": false,
	&"orders": {},
	&"votes": {},
	&"photos": [],
	&"summary": {},
	&"stats": {},
}

var _spawned := false
## Идёт первая расстановка: всё показываем сразу, без плавности и грохота.
var _applying := false
var _check := 0.0
var _clock_sync := 0.0
var _cart_send := 0.0
var _all_dead := 0.0
var _said_at: Dictionary[String, int] = {}
var _night_ending := false


func _init() -> void:
	name = "Game"


func setup(p_world: World) -> void:
	current = self
	world = p_world
	cart = (load("res://scenes/props/cart.tscn") as PackedScene).instantiate()
	cart.rails = world.rails
	add_child(cart)
	interactions = _part(Interactions.new(), "Interactions")
	items = _part(Items.new(), "Items")
	power = _part(Power.new(), "Power")
	computer = _part(Computer.new(), "Computer")
	creatures = _part(Creatures.new(), "Creatures")
	hallucinations = _part(Hallucinations.new(), "Hallucinations")
	storm = _part(Storm.new(), "Storm")
	panels = _part(Panels.new(), "Panels")
	antenna = _part(Antenna.new(), "Antenna")
	sawing = _part(Sawing.new(), "Sawing")
	voice = _part(VoiceRouter.new(), "VoiceRouter")
	var info := _add_player(Net.my_id, Net.player_name(Net.my_id))
	me = LocalPlayer.new()
	me.name = "Me"
	me.game = self
	me.info = info
	me.position = _spawn_point(Net.my_id)
	add_child(me)
	me.teleport(_spawn_point(Net.my_id), PI)
	me.camera.environment = world.view_env
	me.camera.make_current()
	hud = Hud.new()
	hud.name = "Hud"
	hud.game = self
	add_child(hud)
	Net.register(self)
	Net.player_left.connect(_on_left)
	Net.player_joined.connect(_on_joined)
	shared_changed.connect(_on_shared)
	cart.place([Cart.Mode.FREE, 0, 0.0, 1, Layout.CART_START, 0.0, 0.0])
	_apply_all()
	if Net.is_host():
		info.ready = true
		items.host_start()
		_begin_night(true)
	else:
		Net.to_host("sv_ready")


func _part(node: Variant, node_name: String) -> Variant:
	node.name = node_name
	node.game = self
	add_child(node)
	return node


func _exit_tree() -> void:
	Net.unregister(self)
	for p: Object in [items, power, computer, creatures, storm, panels, antenna, sawing]:
		if p:
			Net.unregister(p)
	if current == self:
		current = null


func is_host() -> bool:
	return Net.is_host()


func phase() -> int:
	return shared[&"phase"]


func is_night() -> bool:
	return shared[&"phase"] == Phase.NIGHT


## Сломал ли шторм: "power" — трансформатор, "link" — антенну на вышке, "tree" — завалил вход.
func broken(what: String) -> bool:
	return shared[&"broken"].has(what)


func any_broken() -> bool:
	return not (shared[&"broken"] as Dictionary).is_empty()


func name_of(id: int) -> String:
	var p: PlayerInfo = players.get(id)
	return p.name if p else "кто-то"


## Сколько человек нужно на вышке и на пиле: двое, но последний выживший справится и сам.
func repair_crew() -> int:
	return clampi(living().size(), 1, 2)


## Сколько игроков сейчас в игре вместе с погибшими.
func headcount() -> int:
	var n := 0
	for p: PlayerInfo in players.values():
		n += int(p.ready)
	return maxi(n, 1)


## Сообщение только для этого игрока. Одинаковые подсказки не сыплются подряд.
func say(text: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_said_at.get(text, -9999)) < 2500:
		return
	_said_at[text] = now
	said.emit(text)


## Сообщение всем.
func announce(text: String) -> void:
	Net.everyone("cl_say", [text])


func cl_say(text: String) -> void:
	said.emit(text)


# ---------------------------------------------------------------- общие значения

func share(key: StringName, value: Variant) -> void:
	assert(is_host())
	Net.to_all("cl_share", [key, value])
	cl_share(key, value)


func cl_share(key: StringName, value: Variant) -> void:
	shared[key] = value
	shared_changed.emit(key)


func _apply_all() -> void:
	_applying = true
	for k: StringName in shared:
		shared_changed.emit(k)
	_applying = false


func _on_shared(key: StringName) -> void:
	var v: Variant = shared[key]
	match key:
		&"phase":
			world.set_day(v == Phase.DAY)
			_night_ending = false
			storm.on_phase(_applying)
			hud.on_phase()
		&"power", &"light":
			world.booth.set_state(shared[&"power"], shared[&"light"])
			world.transformer.set_working(shared[&"power"])
		&"cart_lamp":
			cart.set_lamp(v)
		&"storm":
			world.weather.set_storm(v, _applying)
		&"broken":
			storm.sync_tree(_applying)
			panels.refresh()
			antenna.refresh()
			sawing.refresh()
		&"panels":
			panels.refresh()
		&"antenna":
			antenna.refresh()
		&"saw":
			sawing.refresh()
			storm.sync_tree(_applying)
		&"guise":
			creatures.mobs[Rules.Mob.MINE].set_guise(players.get(v))
		&"jammed":
			# Рация захлёбывается шипением и так же внезапно оживает.
			if v or _spawned:
				for at: Vector3 in [cart.speaker.global_position, Layout.COMPUTER_SPEAKER]:
					Sfx.play_at("static", at, -2.0 if v else -9.0, 14.0)
		&"switches":
			for i in (v as Array).size():
				if world.rails.junctions[i].to_right != v[i] or not _spawned:
					world.set_junction(i, v[i], not _spawned)
			_spawned = true
		&"pusher":
			if me.pushing != 0 and v != me.info.id:
				me.let_go()
			elif v == me.info.id and me.pushing == 0:
				me.grab(shared[&"push_side"])
		&"operator":
			me.sit(v == me.info.id)
		&"votes":
			_show_votes()


# ---------------------------------------------------------------- игроки

func _add_player(id: int, player_name: String) -> PlayerInfo:
	var p := PlayerInfo.new()
	p.id = id
	p.name = player_name
	p.pos = _spawn_point(id)
	players[id] = p
	return p


func _spawn_point(id: int) -> Vector3:
	return Layout.SPAWNS[posmod(id - 1, Layout.SPAWNS.size())]


func living() -> Array[PlayerInfo]:
	var out: Array[PlayerInfo] = []
	for p: PlayerInfo in players.values():
		if p.alive and (p.ready or not is_host()):
			out.append(p)
	return out


func sv_ready(from: int) -> void:
	if not Net.players.has(from):
		return
	var p: PlayerInfo = players.get(from)
	if p == null:
		p = _add_player(from, Net.player_name(from))
		# Кто вошёл посреди ночи после смерти — ждёт утра вместе с погибшими.
	p.ready = true
	var list := {}
	for q: PlayerInfo in players.values():
		if q.ready:
			list[q.id] = [q.pack(), q.pos]
	Net.to_peer(from, "cl_welcome", [shared, time_left, cart.pack(), list, items.pack()])
	Net.to_peer(from, "cl_aim", [cart.cam_yaw, cart.cam_pitch, cart.zoom, cart.lamp_yaw, cart.lamp_pitch])
	computer.send_images(from)
	Net.everyone("cl_player", [from, p.pack(), p.pos])
	if is_night() and any_broken():
		items.host_put_toolkits(headcount())


func cl_welcome(p_shared: Dictionary, p_time: float, p_cart: Array, list: Dictionary, p_items: Array) -> void:
	time_left = p_time
	for k: StringName in p_shared:
		shared[k] = p_shared[k]
	cart.place(p_cart)
	for id: int in list:
		cl_player(id, list[id][0], list[id][1])
	items.unpack(p_items)
	_spawned = false
	_apply_all()


## Куда уже повёрнуты камера и фонарь тележки: для тех, кто вошёл посреди игры.
func cl_aim(cam_yaw: float, cam_pitch: float, zoom: float, lamp_yaw: float, lamp_pitch: float) -> void:
	cart.cam_yaw = cam_yaw
	cart.cam_pitch = cam_pitch
	cart.zoom = zoom
	cart.aim_lamp(lamp_yaw, lamp_pitch)


## Хост прислал здоровье и вещи игрока. pos — где он стоит (важно для появившихся).
func cl_player(id: int, data: Array, pos: Vector3) -> void:
	var p: PlayerInfo = players.get(id)
	var fresh := p == null
	if fresh:
		p = _add_player(id, str(data[0]))
	var was_alive := p.alive
	p.unpack(data)
	p.ready = true
	if id != Net.my_id:
		if p.avatar == null:
			p.pos = pos
			p.avatar = Avatar.new()
			p.avatar.info = p
			p.avatar.name = "Avatar%d" % id
			add_child(p.avatar)
		if was_alive != p.alive or fresh:
			p.avatar.set_dead(not p.alive)
	player_updated.emit(id)
	_show_votes()


func push_player(p: PlayerInfo) -> void:
	Net.everyone("cl_player", [p.id, p.pack(), p.pos])


func any_move(from: int, pos: Vector3, yaw: float, pitch: float, flags: int, held: int) -> void:
	var p: PlayerInfo = players.get(from)
	if p == null or not p.alive:
		return
	p.pos = pos
	p.yaw = yaw
	p.pitch = pitch
	p.flags = flags
	p.held = held


func _on_joined(id: int) -> void:
	said.emit("%s подключается..." % Net.player_name(id))


func _on_left(id: int) -> void:
	var p: PlayerInfo = players.get(id)
	if p == null:
		return
	said.emit("%s вышел из игры." % p.name)
	if is_host():
		if p.alive:
			items.drop_everything(p)
		if shared[&"pusher"] == id:
			share(&"pusher", 0)
		if shared[&"operator"] == id:
			share(&"operator", 0)
		var votes: Dictionary = shared[&"votes"]
		if votes.has(id):
			votes = votes.duplicate()
			votes.erase(id)
			share(&"votes", votes)
	if p.avatar:
		p.avatar.queue_free()
	players.erase(id)
	_show_votes()
	if me.spectating == id:
		spectate_next(1)


# ---------------------------------------------------------------- урон и смерть

## Только у хоста. who — кто ударил, для сообщения о смерти.
func hurt(p: PlayerInfo, amount: float, from_pos: Vector3, who: String) -> void:
	if not p.alive or not is_night():
		return
	p.hp = maxf(0.0, p.hp - amount)
	p.last_hurt = Time.get_ticks_msec() / 1000.0
	Net.everyone("cl_hurt", [p.id, p.hp, from_pos])
	if p.hp <= 0.0:
		_kill(p, who)


func cl_hurt(id: int, hp: float, from_pos: Vector3) -> void:
	var p: PlayerInfo = players.get(id)
	if p == null:
		return
	p.hp = hp
	Sfx.play_at("hit", p.chest(), 2.0, 40.0)
	Sfx.play_at("pain", p.head(), 0.0, 45.0)
	if id == Net.my_id:
		me.leave_task()
		me.shake(1.0)
		hud.show_damage(from_pos)
	player_updated.emit(id)


func _kill(p: PlayerInfo, who: String) -> void:
	p.alive = false
	items.drop_everything(p)
	if shared[&"pusher"] == p.id:
		share(&"pusher", 0)
	if shared[&"operator"] == p.id:
		share(&"operator", 0)
	var st: Dictionary = shared[&"stats"].duplicate(true)
	st["deaths"].append(p.name)
	share(&"stats", st)
	push_player(p)
	Net.everyone("cl_died", [p.id, who])


func cl_died(id: int, who: String) -> void:
	var p: PlayerInfo = players.get(id)
	if p == null:
		return
	p.alive = false
	Sfx.play_at("death", p.head(), 3.0, 60.0)
	if id == Net.my_id:
		me.die()
		hud.on_death(who)
	else:
		said.emit("%s погибает. %s" % [p.name, who])


func _respawn_dead() -> void:
	for p: PlayerInfo in players.values():
		p.hp = Rules.HP_MAX
		if not p.alive:
			p.alive = true
			p.pos = _spawn_point(p.id)
			Net.everyone("cl_revive", [p.id, p.pos])
		push_player(p)


func cl_revive(id: int, pos: Vector3) -> void:
	var p: PlayerInfo = players.get(id)
	if p == null:
		return
	p.alive = true
	p.hp = Rules.HP_MAX
	p.pos = pos
	if id == Net.my_id:
		me.revive(pos)
	elif p.avatar:
		p.avatar.set_dead(false)
		p.avatar.snap()


func spectate_next(dir: int) -> void:
	var ids: Array[int] = []
	for p: PlayerInfo in players.values():
		if p.alive and p.id != Net.my_id:
			ids.append(p.id)
	if ids.is_empty():
		me.spectating = 0
		return
	ids.sort()
	var i := ids.find(me.spectating)
	me.spectating = ids[posmod(i + dir, ids.size())] if i >= 0 else ids[0]


# ---------------------------------------------------------------- ночь и день

func _begin_night(first := false) -> void:
	time_left = Rules.night_seconds
	share(&"stats", {"taken": 0, "sold": 0, "earned": 0, "spent": 0, "deaths": [], "best": 0, "best_id": 0, "meets": 0})
	share(&"votes", {})
	if not first:
		share(&"night", shared[&"night"] + 1)
		items.deliver()
	share(&"phase", Phase.NIGHT)
	Net.to_all("cl_time", [time_left])
	storm.host_begin_night()
	power.host_begin_night()
	creatures.host_begin_night()


## why — почему ночь закончилась.
func _end_night(why: String) -> void:
	if _night_ending:
		return
	_night_ending = true
	creatures.host_end_night()
	power.host_end_night()
	if shared[&"operator"] != 0:
		share(&"operator", 0)
	var st: Dictionary = shared[&"stats"].duplicate(true)
	st["why"] = why
	st["night"] = shared[&"night"]
	st["money"] = shared[&"money"]
	st["left"] = (shared[&"photos"] as Array).size()
	st["survivors"] = living().map(func(p: PlayerInfo) -> String: return p.name)
	share(&"summary", st)
	share(&"votes", {})
	time_left = Rules.results_seconds
	share(&"phase", Phase.RESULTS)
	Net.to_all("cl_time", [time_left])


func _begin_day() -> void:
	time_left = Rules.day_seconds
	share(&"votes", {})
	items.deliver()
	items.refill_rack()
	_respawn_dead()
	share(&"phase", Phase.DAY)
	Net.to_all("cl_time", [time_left])
	storm.host_begin_day()


func cl_time(t: float) -> void:
	time_left = t


## Время на часах в будке.
func clock_text() -> String:
	match phase():
		Phase.NIGHT:
			var k := clampf(1.0 - time_left / Rules.night_seconds, 0.0, 1.0)
			var m := int(22 * 60 + k * 8 * 60) % 1440
			return "%02d:%02d" % [m / 60, m % 60]
		Phase.DAY:
			var k := clampf(1.0 - time_left / Rules.day_seconds, 0.0, 1.0)
			var m := int(8 * 60 + k * 14 * 60)
			return "%02d:%02d" % [m / 60, m % 60]
	return "06:00"


func sv_vote(from: int) -> void:
	var p: PlayerInfo = players.get(from)
	if p == null:
		return
	var votes: Dictionary = shared[&"votes"].duplicate()
	if votes.has(from):
		votes.erase(from)
	elif p.alive or phase() == Phase.RESULTS:
		votes[from] = true
	share(&"votes", votes)


## Кто сейчас учитывается в голосовании.
func voters() -> Array[PlayerInfo]:
	if phase() == Phase.NIGHT:
		return living()
	var out: Array[PlayerInfo] = []
	for p: PlayerInfo in players.values():
		if p.ready:
			out.append(p)
	return out


func _show_votes() -> void:
	var need := voters()
	var votes: Dictionary = shared[&"votes"]
	var yes := 0
	for p in need:
		if votes.has(p.id):
			yes += 1
	world.booth.set_votes("%d / %d" % [yes, need.size()], "ЗАВЕРШИТЬ НОЧЬ" if is_night() else "НАЧАТЬ НОЧЬ")


func _host_check() -> void:
	var votes: Dictionary = shared[&"votes"]
	match phase():
		Phase.NIGHT:
			var alive := living()
			if alive.is_empty():
				_all_dead += 0.25
				if _all_dead > 5.0:
					_end_night("Погибла вся группа")
				return
			_all_dead = 0.0
			var changed := false
			var all_in := true
			var kept := votes.duplicate()
			for p in alive:
				if not Layout.in_booth(p.pos):
					all_in = false
					# Голос действует, пока игрок в будке.
					if kept.erase(p.id):
						changed = true
			if changed:
				share(&"votes", kept)
			if all_in and alive.all(func(p: PlayerInfo) -> bool: return kept.has(p.id)):
				_end_night("Группа вернулась и закончила смену")
			elif time_left <= 0.0:
				_end_night("Наступило утро")
		Phase.RESULTS:
			if time_left <= 0.0 or voters().all(func(p: PlayerInfo) -> bool: return votes.has(p.id)):
				_begin_day()
		Phase.DAY:
			if time_left <= 0.0 or voters().all(func(p: PlayerInfo) -> bool: return votes.has(p.id)):
				_begin_night()


# ---------------------------------------------------------------- тележка

func sv_grab(from: int, side: int) -> void:
	var p: PlayerInfo = players.get(from)
	if p == null or not p.alive or shared[&"pusher"] != 0:
		return
	if p.pos.distance_to(cart.handle(side)) > 3.5:
		return
	share(&"push_side", side)
	share(&"pusher", from)


func sv_release(from: int) -> void:
	if shared[&"pusher"] == from:
		share(&"pusher", 0)


## Отпустили тележку у себя, не дожидаясь ответа хоста.
func cart_released(_instant: bool) -> void:
	me.let_go()
	Net.to_all("any_cart", [cart.pack()])


func any_cart(from: int, state: Array) -> void:
	if me.pushing != 0 or state.size() != 7:
		return
	if shared[&"pusher"] == from or shared[&"pusher"] == 0:
		cart.apply_state(state)


# ---------------------------------------------------------------- каждый кадр

func _process(delta: float) -> void:
	time_left = maxf(0.0, time_left - delta)
	if me.pushing != 0:
		_cart_send -= delta
		if _cart_send <= 0.0:
			_cart_send = 0.05
			Net.to_all("any_cart", [cart.pack()])
	if is_host():
		_check -= delta
		if _check <= 0.0:
			_check = 0.25
			_host_check()
			_host_heal(0.25)
		_clock_sync -= delta
		if _clock_sync <= 0.0:
			_clock_sync = 5.0
			Net.to_all("cl_time", [time_left])
	world.booth.clock.text = clock_text()
	var eye := me.camera.global_position
	world.tune_environment(world.view_env, eye)
	var cams: Array[Vector3] = [eye]
	if computer.feed_active():
		cams.append(cart.eye.global_position)
	world.update_visibility(cams)
	_mix_sound(eye)


func _host_heal(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for p: PlayerInfo in players.values():
		if p.alive and p.hp < Rules.HP_MAX and now - p.last_hurt > Rules.HP_REGEN_DELAY:
			var before := int(p.hp / 5.0)
			p.hp = minf(Rules.HP_MAX, p.hp + Rules.HP_REGEN * delta)
			if int(p.hp / 5.0) != before:
				push_player(p)


## Под землёй звук гулкий, и фон там свой.
func _mix_sound(eye: Vector3) -> void:
	var under := Layout.underground(eye)
	Sfx.set_ambience(&"mine" if under else (&"day" if phase() == Phase.DAY else &"night"))
	for bus: String in ["World", "Voice"]:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0 and AudioServer.is_bus_effect_enabled(i, 0) != under:
			AudioServer.set_bus_effect_enabled(i, 0, under)
