class_name Power
extends Node
## Электричество: запас подстанции, свет в будке, фонарь тележки, стрелки на рельсах.
##
## Запас тратится всю ночь: понемногу — компьютером, в пять раз быстрее — со светом. Кончился —
## всё гаснет, пока трансформатор не перезапустят. Если его сломал шторм, чинят щитки (Storm).

## Перезапускать почти полную подстанцию незачем.
const RESTART_BELOW := 90.0
const LAMP_SEND := 1.0 / 14.0

var game: Game

## Точный остаток знает только хост. Остальным раз в секунду приходит shared.charge.
var _charge := 100.0
var _send := 0.0
var _warned := 100
var _flicker := 4.0
var _lamp_dirty := false
var _lamp_send := 0.0


func _ready() -> void:
	Net.register(self)


## Остаток в процентах.
func charge() -> float:
	return game.shared[&"charge"]


## Сколько процентов уходит за секунду прямо сейчас.
func drain() -> float:
	if not game.shared[&"power"] or not game.is_night():
		return 0.0
	return Rules.computer_drain + (Rules.light_drain if game.shared[&"light"] else 0.0)


## На сколько секунд хватит остатка при нынешнем расходе. -1 — сейчас не тратится.
func seconds_left() -> float:
	var d := drain()
	return charge() / d if d > 0.0 else -1.0


# ---------------------------------------------------------------- запас

func host_begin_night() -> void:
	if not game.broken("power"):
		host_restore()


## К утру пустую подстанцию запускают без нас. То, что сломал шторм, ждёт ночи.
func host_end_night() -> void:
	if not game.shared[&"power"] and not game.broken("power"):
		_charge = maxf(_charge, 5.0)
		_share()
		game.share(&"power", true)


func host_restore() -> void:
	set_charge(100.0)
	if not game.shared[&"power"]:
		game.share(&"power", true)


func set_charge(v: float) -> void:
	_charge = clampf(v, 0.0, 100.0)
	_warned = 100
	_share()


## Всё гаснет. storm — сломал шторм, иначе просто кончился запас.
func host_break(storm := false) -> void:
	_charge = 0.0
	_share()
	game.share(&"power", false)
	if game.shared[&"operator"] != 0:
		game.share(&"operator", 0)
	Net.everyone("cl_power_down", [storm])


func _share() -> void:
	_send = 1.0
	game.share(&"charge", snappedf(_charge, 0.1))


func _process(delta: float) -> void:
	_flicker_when_low(delta)
	_lamp_send -= delta
	if _lamp_dirty and _lamp_send <= 0.0:
		_lamp_dirty = false
		_lamp_send = LAMP_SEND
		Net.to_all("any_lamp", [snappedf(game.cart.lamp_yaw, 0.001), snappedf(game.cart.lamp_pitch, 0.001)])
	if not game.is_host() or not game.shared[&"power"]:
		return
	if game.is_night():
		_charge = maxf(0.0, _charge - drain() * delta)
		for level in Rules.LOW_CHARGE:
			if _charge <= level and _warned > level:
				_warned = level
				Net.everyone("cl_low_charge", [level])
		if _charge <= 0.0:
			host_break()
			return
	else:
		_charge = minf(100.0, _charge + Rules.DAY_CHARGE * delta)
	_send -= delta
	if _send <= 0.0 and absf(_charge - charge()) >= 0.05:
		_share()


## На последних процентах лампа мигает.
func _flicker_when_low(delta: float) -> void:
	if not game.is_night() or not game.world.booth.is_lit() or charge() > 12.0:
		return
	_flicker -= delta
	if _flicker <= 0.0:
		_flicker = randf_range(1.5, 5.0)
		game.world.booth.flicker(randf_range(0.2, 0.6))


func cl_low_charge(level: int) -> void:
	Sfx.play_at("error", Layout.COMPUTER_SPEAKER, -4.0, 12.0)
	if Layout.in_booth(game.me.global_position):
		game.said.emit("Осталось %d %% электричества." % level)


func cl_power_down(storm: bool) -> void:
	Sfx.play_at("power_down", Layout.BOOTH + Vector3.UP * 2.0, 4.0, 60.0)
	if not storm:
		game.said.emit("Электричество кончилось: свет и компьютер погасли.")


func sv_repair(from: int) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive or not game.is_night() or game.broken("power"):
		return
	if p.pos.distance_to(Layout.TRANSFORMER) > 5.0 or game.shared[&"power"] and _charge > RESTART_BELOW:
		return
	host_restore()
	Net.everyone("cl_power_up", [p.name])


func cl_power_up(who: String) -> void:
	Sfx.play_at("power_up", Layout.TRANSFORMER + Vector3.UP, 3.0, 60.0)
	Sfx.play_at("power_up", Layout.BOOTH + Vector3.UP * 2.0, -2.0, 40.0)
	game.said.emit("%s перезапускает трансформатор: электричества снова 100 %%." % who)


func any_repair_sound(from: int) -> void:
	Sfx.play_at("repair", Layout.TRANSFORMER + Vector3(-0.9, 1.2, 0), 0.0, 35.0, 0.0)


# ---------------------------------------------------------------- выключатели и стрелки

func sv_light(from: int) -> void:
	if not game.shared[&"power"]:
		return
	var on: bool = not game.shared[&"light"]
	game.share(&"light", on)
	if on and game.is_night():
		_charge = maxf(0.0, _charge - Rules.LIGHT_START)
		_share()
	Net.everyone("cl_click", [Layout.LIGHT_SWITCH])


func cl_click(pos: Vector3) -> void:
	Sfx.play_at("switch", pos, -2.0, 18.0)


func sv_cart_lamp(from: int) -> void:
	game.share(&"cart_lamp", not game.shared[&"cart_lamp"])
	Net.everyone("cl_click", [game.cart.global_position + Vector3.UP * 0.7])


## Поворот фонаря тележки: dx, dy — радианы, как у взгляда.
func turn_lamp(dx: float, dy: float) -> void:
	game.cart.aim_lamp(game.cart.lamp_yaw - dx, game.cart.lamp_pitch - dy)
	_lamp_dirty = true


## Крутят тот, кто рядом с тележкой, и тот, кто сидит за компьютером.
func any_lamp(from: int, yaw: float, pitch: float) -> void:
	var p: PlayerInfo = game.players.get(from)
	if p == null or not p.alive:
		return
	if game.shared[&"operator"] == from or p.pos.distance_to(game.cart.global_position) < 5.0:
		game.cart.aim_lamp(yaw, pitch)


func sv_lever(from: int, index: int) -> void:
	var list: Array = game.shared[&"switches"].duplicate()
	if index < 0 or index >= list.size():
		return
	var j := game.world.rails.junctions[index]
	var at: Vector3 = Layout.NODES[j.node]["pos"]
	# Под колёсами стрелку не перевести. Тележка, остановленная у рычага, не мешает.
	if game.cart.global_position.distance_to(at) < 0.8:
		Net.to_peer(from, "cl_say", ["На стрелке стоит тележка: сдвиньте её."])
		return
	list[index] = not list[index]
	game.share(&"switches", list)
