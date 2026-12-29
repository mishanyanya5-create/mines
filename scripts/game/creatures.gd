class_name Creatures
extends Node3D
## Оба существа: у хоста — с «мозгами», у остальных — только картинка и звук.

const SEND_RATE := 13.0

var game: Game
var mobs: Array[Creature] = []
var brains: Array[Brain] = []

var _send := 0.0


func _ready() -> void:
	Net.register(self)
	for kind: int in [Rules.Mob.MINE, Rules.Mob.YARD]:
		var m := Creature.new()
		m.kind = kind
		m.name = "Stalker" if kind == Rules.Mob.MINE else "Lurker"
		add_child(m)
		mobs.append(m)


func present() -> Array[Creature]:
	return mobs.filter(func(m: Creature) -> bool: return m.active)


func brain(kind: int) -> Brain:
	return brains[kind] if kind < brains.size() else null


# ---------------------------------------------------------------- хост

func host_begin_night() -> void:
	brains.clear()
	for m in mobs:
		var b: Brain = MineBrain.new() if m.kind == Rules.Mob.MINE else YardBrain.new()
		b.game = game
		b.mob = m
		b.layers = 1 if m.kind == Rules.Mob.MINE else 2
		brains.append(b)
	Net.everyone("cl_mobs", [true])
	brains[Rules.Mob.MINE].start(Vector3(0, -24, -262))
	var yard := brains[Rules.Mob.YARD] as YardBrain
	yard.bush = [18, 19, 20, 21, 22, 27].pick_random()
	yard.start(yard.bush_pos(yard.bush))


func host_end_night() -> void:
	brains.clear()
	host_guise(0)
	Net.everyone("cl_mobs", [false])


func _physics_process(delta: float) -> void:
	if brains.is_empty():
		return
	for b in brains:
		b.update(delta)
	_send -= delta
	if _send <= 0.0:
		_send = 1.0 / SEND_RATE
		for b in brains:
			Net.to_all("cl_mob", [b.mob.kind, b.pos, snappedf(b.yaw, 0.01), b.pose, snappedf(b.speed, 0.01)])


## Шахтное существо принимает вид игрока id, 0 — сбрасывает обличье, и рация снова работает.
func host_guise(id: int) -> void:
	if game.shared[&"guise"] != id:
		game.share(&"guise", id)
	if id == 0 and game.shared[&"jammed"]:
		game.share(&"jammed", false)


## Вспышка камеры: шахтное существо, попавшее в кадр, убегает. Ночному она не страшна.
func host_flash(cam: Transform3D, fov: float, aspect: float) -> void:
	var b := brain(Rules.Mob.MINE)
	if b == null or b.mob.guise != null:
		return
	if b.pos.distance_to(cam.origin) < Rules.FLASH_RANGE and b.mob.seen_from(cam, fov, aspect) > 0.0:
		b.on_flash()


## Выстрел: true, если попали хоть в кого-то.
func host_shot(origin: Vector3, dir: Vector3) -> bool:
	var hit := false
	for b in brains:
		for at: Vector3 in [b.mob.chest(), b.mob.head(), b.pos + Vector3.UP * 0.6]:
			var to := at - origin
			var along := to.dot(dir)
			if along < 0.0 or along > Rules.SHOTGUN_RANGE:
				continue
			# Дробь разлетается: чем дальше, тем шире пятно.
			if (to - dir * along).length() > 0.45 + along * 0.028:
				continue
			var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, at, 1))
			if wall.is_empty() or (wall["position"] as Vector3).distance_to(at) < 0.3:
				b.on_shot()
				hit = true
				break
	return hit


## Существо вошло в тёмную будку, а кто-то сидит за компьютером спиной к двери.
func host_scare() -> void:
	var id: int = game.shared[&"operator"]
	if id == 0:
		return
	game.share(&"operator", 0)
	Net.everyone("cl_scare", [id])


# ---------------------------------------------------------------- у всех

func cl_scare(id: int) -> void:
	if id == Net.my_id:
		game.me.scare(mobs[Rules.Mob.YARD])
		game.hud.on_scare()


func cl_mobs(on: bool) -> void:
	for m in mobs:
		m.set_active(on)


func cl_mob(kind: int, pos: Vector3, yaw: float, pose: int, speed: float) -> void:
	var m := mobs[kind]
	if not m.active:
		# Вошли посреди ночи: существо уже бродит.
		m.set_active(true)
		m.apply(pos, yaw, pose, speed)
		m.snap()
	m.apply(pos, yaw, pose, speed)


func cl_mob_event(kind: int, what: StringName) -> void:
	mobs[kind].event(what)
	if what == &"scratch" and Layout.in_booth(game.me.global_position):
		game.hud.on_scratch()


## Помехи на экране компьютера, пока шахтное существо рядом с тележкой.
func interference(at: Vector3) -> float:
	var m := mobs[Rules.Mob.MINE]
	if not m.active or not Layout.underground(at):
		return 0.0
	var k := clampf(1.0 - (m.global_position.distance_to(at) - 5.0) / 20.0, 0.0, 1.0)
	# Двойника выдаёт только слабая рябь: оператор её увидит, а предупредить не сможет.
	return k * 0.3 if m.guise else k


## Насколько близко опасность к точке: для сердцебиения.
func dread(at: Vector3) -> float:
	var best := 0.0
	for m in present():
		var hot := 1.0 if m.pose == CreatureRig.Pose.HUNT or m.pose == CreatureRig.Pose.ATTACK else 0.55
		best = maxf(best, clampf(1.0 - m.global_position.distance_to(at) / 22.0, 0.0, 1.0) * hot)
	return best
