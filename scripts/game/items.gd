class_name Items
extends Node3D
## Вещи: что лежит на земле, капканы, дробовик, доставка заказов.

const SIZE := {
	"flashlight": Vector3(0.22, 0.34, 0.24), "shotgun": Vector3(0.30, 0.25, 1.2),
	"shells": Vector3(0.30, 0.26, 0.30), "trap": Vector3(0.75, 0.25, 0.60),
	"toolkit": Vector3(0.30, 0.36, 0.52),
}
const LABEL := {
	"flashlight": "фонарик", "shotgun": "двуствольный дробовик", "shells": "патроны", "trap": "капкан",
	"toolkit": "набор инструментов",
}

var game: Game
## Лежащие вещи: номер -> [вид, место, поворот, сколько].
var pickups: Dictionary[int, Array] = {}
## Поставленные капканы: номер -> [место, поворот, взведён].
var traps: Dictionary[int, Array] = {}

var _nodes: Dictionary[int, Node3D] = {}
var _trap_nodes: Dictionary[int, Node3D] = {}
var _next := 1


func _ready() -> void:
	Net.register(self)


func pack() -> Array:
	return [pickups, traps]


func unpack(a: Array) -> void:
	for id: int in a[0]:
		cl_pickup(id, a[0][id])
	for id: int in a[1]:
		cl_trap(id, a[1][id])


# ---------------------------------------------------------------- лежащие вещи

func host_start() -> void:
	refill_rack()


func rack_transform(i: int) -> Vector3:
	return Layout.BOOTH + Vector3(-Layout.BOOTH_HALF.x + 0.13, 1.47, -0.8 + (i - 2.5) * 0.27)


## Возвращает на стену недостающие фонарики.
func refill_rack() -> void:
	for i in 6:
		var spot := rack_transform(i)
		var taken := false
		for p: Array in pickups.values():
			if p[0] == "flashlight" and (p[1] as Vector3).distance_to(spot) < 0.05:
				taken = true
		if not taken:
			spawn("flashlight", spot, 0.0)


func spawn(kind: String, pos: Vector3, yaw: float, count := 1) -> int:
	var id := _next
	_next += 1
	Net.everyone("cl_pickup", [id, [kind, pos, yaw, count]])
	return id


func cl_pickup(id: int, data: Array) -> void:
	_next = maxi(_next, id + 1)
	pickups[id] = data
	var kind: String = data[0]
	var n: Node3D = (load("res://scenes/props/%s.tscn" % kind) as PackedScene).instantiate()
	var root := Node3D.new()
	root.name = "Pickup%d" % id
	add_child(root)
	root.global_position = data[1]
	root.rotation.y = data[2]
	root.add_child(n)
	if kind == "flashlight" and Layout.in_booth(data[1]) and (data[1] as Vector3).y > 1.0:
		n.rotation_degrees = Vector3(-90, 0, 0)
	elif kind == "shotgun":
		n.rotation_degrees = Vector3(0, 0, 90)
		n.position.y = 0.05
	elif kind == "flashlight":
		n.position.y = 0.03
	var use := Interactable.new()
	use.action = &"pickup"
	use.index = id
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE[kind]
	cs.shape = box
	cs.position.y = 0.0 if (data[1] as Vector3).y > 1.0 and Layout.in_booth(data[1]) else box.size.y * 0.35
	use.add_child(cs)
	root.add_child(use)
	_nodes[id] = root
	if Layout.underground(data[1]):
		World.set_light_layer(root, true)


func cl_pickup_gone(id: int) -> void:
	pickups.erase(id)
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)


func describe_pickup(id: int) -> Dictionary:
	if not pickups.has(id):
		return {"text": ""}
	var d: Array = pickups[id]
	var kind: String = d[0]
	var me := game.me.info
	if kind == "flashlight" and me.flashlight:
		return {"text": "Фонарик", "why": "Фонарик у вас уже есть."}
	if kind == "shotgun" and me.shotgun:
		return {"text": "Дробовик", "why": "Второй дробовик не унести."}
	if kind == "toolkit" and me.tools:
		return {"text": "Набор инструментов", "why": "Набор у вас уже есть, этот — для напарника."}
	var text := "Взять " + str(LABEL[kind])
	if kind == "shells" and int(d[3]) != 1:
		text += " (%d шт.)" % d[3]
	return {"text": text, "ok": true}


func sv_pick(from: int, id: int) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or not pickups.has(id):
		return
	var d: Array = pickups[id]
	if p.pos.distance_to(d[1]) > 4.5:
		return
	match str(d[0]):
		"flashlight":
			if p.flashlight:
				return
			p.flashlight = true
		"shotgun":
			if p.shotgun:
				return
			p.shotgun = true
			p.loaded = d[3]
		"shells":
			p.shells += int(d[3])
		"trap":
			p.traps += 1
		"toolkit":
			if p.tools:
				return
			p.tools = true
	Net.everyone("cl_pickup_gone", [id])
	Net.everyone("cl_pick_sound", [p.pos])
	game.push_player(p)


func cl_pick_sound(pos: Vector3) -> void:
	Sfx.play_at("pickup", pos + Vector3.UP, -4.0, 14.0)


func ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if hit else p


func sv_drop(from: int, held: int, pos: Vector3) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or p.pos.distance_to(pos) > 3.0:
		return
	var yaw := p.yaw
	match held:
		PlayerInfo.HAND_LIGHT:
			if p.flashlight:
				p.flashlight = false
				spawn("flashlight", ground(pos), yaw)
		PlayerInfo.HAND_GUN:
			if p.shotgun:
				p.shotgun = false
				spawn("shotgun", ground(pos), yaw, p.loaded)
				p.loaded = 0
				if p.shells > 0:
					spawn("shells", ground(pos + Vector3(0.35, 0, 0.1)), yaw, p.shells)
					p.shells = 0
		PlayerInfo.HAND_TRAP:
			if p.traps > 0:
				p.traps -= 1
				spawn("trap", ground(pos), yaw)
		PlayerInfo.HAND_TOOLS:
			if p.tools:
				p.tools = false
				spawn("toolkit", ground(pos), yaw)
	game.push_player(p)


## Погибший или вышедший игрок оставляет вещи на месте.
func drop_everything(p: PlayerInfo) -> void:
	var at := p.pos
	if p.shotgun:
		spawn("shotgun", ground(at + Vector3(0.3, 0, 0)), p.yaw, p.loaded)
	if p.shells > 0:
		spawn("shells", ground(at + Vector3(-0.35, 0, 0.2)), 0.4, p.shells)
	for i in p.traps:
		spawn("trap", ground(at + Vector3(0.25 * i - 0.2, 0, -0.5)), i * 0.7)
	if p.flashlight:
		spawn("flashlight", ground(at + Vector3(0.1, 0, 0.4)), p.yaw)
	if p.tools:
		spawn("toolkit", ground(at + Vector3(-0.5, 0, -0.1)), p.yaw)
	p.tools = false
	p.shotgun = false
	p.loaded = 0
	p.shells = 0
	p.traps = 0
	p.flashlight = false


# ---------------------------------------------------------------- наборы инструментов

## Ставит в будку столько наборов, чтобы всего их было n: по одному на игрока.
func host_put_toolkits(n: int) -> void:
	var have := 0
	var taken: Array[Vector3] = []
	for d: Array in pickups.values():
		if d[0] == "toolkit":
			have += 1
			taken.append(d[1])
	for p: PlayerInfo in game.players.values():
		have += int(p.tools)
	var i := 0
	while have < n and i < 12:
		var spot := Layout.toolkit_spot(i)
		i += 1
		if i <= 6 and taken.any(func(q: Vector3) -> bool: return q.distance_to(spot) < 0.3):
			continue
		spawn("toolkit", spot, 0.0)
		have += 1


## Утром наборы убирают: и те, что лежат, и те, что на руках.
func host_take_toolkits() -> void:
	for id: int in pickups.keys():
		if pickups[id][0] == "toolkit":
			Net.everyone("cl_pickup_gone", [id])
	for p: PlayerInfo in game.players.values():
		if p.tools:
			p.tools = false
			game.push_player(p)


# ---------------------------------------------------------------- доставка

## Привозит всё, что заказали в прошлое время суток.
func deliver() -> void:
	var orders: Dictionary = game.shared[&"orders"]
	if orders.is_empty():
		return
	var n := 0
	for id: String in orders:
		for i in int(orders[id]):
			match id:
				"memory":
					game.share(&"memory_up", true)
				"zoom":
					game.share(&"zoom", true)
				_:
					var spot := Layout.DELIVERY + Vector3(-0.55 + (n % 3) * 0.55, 0.17 + (n / 9) * 0.25, -0.42 + (n / 3 % 3) * 0.42)
					spawn(id, spot, PI / 2.0 if id == "shotgun" else 0.0, 2 if id in ["shells", "shotgun"] else 1)
					n += 1
	var names: Array[String] = []
	for id: String in orders:
		names.append(str(Rules.shop_item(id)["name"]) + (" ×%d" % orders[id] if int(orders[id]) > 1 else ""))
	game.share(&"orders", {})
	game.announce("Заказ привезли: %s.%s" % [", ".join(names), " Коробки у входа в будку." if n > 0 else ""])


# ---------------------------------------------------------------- капканы

func sv_place_trap(from: int, pos: Vector3, yaw: float) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or p.traps <= 0 or p.pos.distance_to(pos) > 4.0:
		return
	p.traps -= 1
	game.push_player(p)
	var id := _next
	_next += 1
	Net.everyone("cl_trap", [id, [pos, yaw, true]])


func sv_take_trap(from: int, id: int) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or not traps.has(id) or p.pos.distance_to(traps[id][0]) > 4.0:
		return
	p.traps += 1
	game.push_player(p)
	Net.everyone("cl_trap_gone", [id])
	Net.everyone("cl_pick_sound", [p.pos])


## Капкан рядом с точкой, готовый сработать, или -1.
func armed_trap_near(pos: Vector3, radius := 0.62) -> int:
	for id: int in traps:
		var t: Array = traps[id]
		if t[2] and Vector2(t[0].x - pos.x, t[0].z - pos.z).length() < radius and absf(t[0].y - pos.y) < 1.2:
			return id
	return -1


func spring_trap(id: int) -> void:
	var t: Array = traps[id].duplicate()
	t[2] = false
	Net.everyone("cl_trap", [id, t])


func cl_trap(id: int, data: Array) -> void:
	_next = maxi(_next, id + 1)
	var fresh := not traps.has(id)
	traps[id] = data
	var n: Node3D
	if fresh:
		n = (load("res://scenes/props/trap.tscn") as PackedScene).instantiate()
		n.name = "Trap%d" % id
		add_child(n)
		n.global_position = data[0]
		n.rotation.y = data[1]
		var use := Interactable.new()
		use.action = &"trap"
		use.index = id
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.75, 0.3, 0.6)
		cs.shape = box
		cs.position.y = 0.12
		use.add_child(cs)
		n.add_child(use)
		_trap_nodes[id] = n
		if Layout.underground(data[0]):
			World.set_light_layer(n, true)
		Sfx.play_at("trap_set", data[0], -2.0, 20.0)
	else:
		n = _trap_nodes[id]
		if not data[2]:
			Sfx.play_at("trap_snap", data[0], 5.0, 60.0)
	var angle := 0.0 if data[2] else 74.0
	for jaw: String in ["JawA", "JawB"]:
		var j: Node3D = n.get_node(jaw)
		if fresh:
			j.rotation_degrees.x = angle
		else:
			create_tween().tween_property(j, "rotation_degrees:x", angle, 0.05)


func cl_trap_gone(id: int) -> void:
	traps.erase(id)
	if _trap_nodes.has(id):
		_trap_nodes[id].queue_free()
		_trap_nodes.erase(id)


# ---------------------------------------------------------------- дробовик

## Выстрел за этим компьютером: вспышку и звук показываем сразу, попадание решает хост.
func shoot(origin: Vector3, dir: Vector3) -> void:
	game.me.info.loaded -= 1
	Sfx.play_at("shot", origin + dir * 0.6, 8.0, 140.0, 0.03)
	game.hallucinations.on_shot(origin, dir)
	Net.to_host("sv_shoot", [origin, dir])


func sv_shoot(from: int, origin: Vector3, dir: Vector3) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or not p.shotgun:
		return
	# У себя хост уже отнял патрон в shoot().
	if from != Net.my_id:
		if p.loaded <= 0:
			return
		p.loaded -= 1
	if p.head().distance_to(origin) > 2.5:
		return
	dir = dir.normalized()
	var hit := game.creatures.host_shot(origin, dir)
	Net.everyone("cl_shot", [from, origin, dir, hit])
	game.push_player(p)


func cl_shot(from: int, origin: Vector3, dir: Vector3, _hit: bool) -> void:
	if from != Net.my_id:
		Sfx.play_at("shot", origin + dir * 0.6, 9.0, 140.0, 0.03)
		Fx.muzzle(self, origin + dir * 0.8)
	var space := get_world_3d().direct_space_state
	for i in 7:
		var d := (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.045).normalized()
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + d * Rules.SHOTGUN_RANGE, 1))
		if h:
			Fx.dust(self, h["position"], h["normal"])


func sv_reload(from: int) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or not p.shotgun:
		return
	var n := mini(2 - p.loaded, p.shells)
	p.loaded += n
	p.shells -= n
	game.push_player(p)
