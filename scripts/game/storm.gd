class_name Storm
extends Node
## Дневная буря: приходит не каждый день, а как повезёт. Собираются тучи, бьёт молния — и ломается
## что-то одно: трансформатор, антенна на вышке или ель падает на вход в шахту. Днём игра о поломке
## молчит и рассказывает о ней в начале ночи. Ночью её и чинят, с наборами инструментов из будки.

const KINDS: Array[String] = ["power", "link", "tree"]
const NEWS := {
	"power": "Буря сожгла щитки трансформатора: электричества нет.",
	"link": "Буря сорвала антенну с вышки: компьютер не видит камеру.",
	"tree": "Буря повалила ель на вход в шахту.",
}

enum Stage { DONE, WAITING, CLOUDS, RAGE, FADING }

var game: Game

var _stage := Stage.DONE
var _left := 0.0
var _struck := false
var _bag: Array[String] = []


func _ready() -> void:
	Net.register(self)
	game.world.tree.landed.connect(_on_tree_landed)


# ---------------------------------------------------------------- хост

func host_begin_day() -> void:
	_stage = Stage.WAITING if randf() < Rules.storm_chance else Stage.DONE
	_left = randf_range(Rules.storm_clouds.x, Rules.storm_clouds.y)
	game.items.host_take_toolkits()
	if not game.broken("tree"):
		game.sawing.host_reset()


## Если буря сегодня должна была прийти, а день пропустили раньше, она всё равно своё взяла.
func host_begin_night() -> void:
	if _stage in [Stage.WAITING, Stage.CLOUDS]:
		_strike(true)
	_stage = Stage.DONE
	_level(0)
	game.panels.host_begin_night()
	if game.any_broken():
		var n := game.headcount()
		game.items.host_put_toolkits(n)
		game.announce("В будке лежат наборы инструментов: %d шт., у стены слева от компьютера." % n)


func _process(delta: float) -> void:
	if not game.is_host() or _stage == Stage.DONE or game.phase() != Game.Phase.DAY:
		return
	_left -= delta
	if _left > 0.0:
		return
	match _stage:
		Stage.WAITING:
			_stage = Stage.CLOUDS
			_left = randf_range(Rules.storm_strike.x, Rules.storm_strike.y)
			_level(1)
			game.announce("Надвигается буря. Успейте продать снимки и сделать заказ.")
		Stage.CLOUDS:
			_stage = Stage.RAGE
			_left = randf_range(Rules.storm_rest.x, Rules.storm_rest.y)
			_level(2)
			_strike(false)
		Stage.RAGE:
			_stage = Stage.FADING
			_left = 12.0
			_level(1)
		Stage.FADING:
			_stage = Stage.DONE
			_level(0)


func _level(v: int) -> void:
	if game.shared[&"storm"] != v:
		game.share(&"storm", v)


## Ударила ли уже молния сегодня.
func struck() -> bool:
	return _struck


## Что сломано к этой ночи, по строке на поломку.
func news() -> String:
	var lines: Array[String] = []
	for what in KINDS:
		if game.broken(what):
			lines.append(NEWS[what])
	return "\n".join(lines)


## Время ли рассказывать о поломках: только в начале ночи. Позже о них говорят лишь сами вещи.
func telling() -> bool:
	return game.is_night() and game.any_broken() and Rules.night_seconds - game.time_left < Rules.STORM_NEWS_SECONDS


func _strike(quiet: bool) -> void:
	var what := _pick()
	Net.everyone("cl_strike", [what, quiet])
	if what != "":
		host_break(what)


## Поломки идут вперемешку: пока не случились все три, ни одна не повторится.
func _pick() -> String:
	for attempt in 2:
		if _bag.is_empty():
			_bag = KINDS.duplicate()
			_bag.shuffle()
		for what in _bag:
			if _possible(what):
				_bag.erase(what)
				return what
		_bag.clear()
	return ""


func _possible(what: String) -> bool:
	if game.broken(what):
		return false
	if what != "tree":
		return true
	# Дерево не должно запереть тележку в шахте или рухнуть на неё.
	var c := game.cart
	if c.underground() or c.mode == Cart.Mode.RAIL and (c.edge != 0 or c.s > Layout.TREE_RAIL_LIMIT - 1.5):
		return false
	return game.living().all(func(p: PlayerInfo) -> bool: return not Layout.underground(p.pos))


func host_break(what: String) -> void:
	if game.broken(what):
		return
	var b: Dictionary = game.shared[&"broken"].duplicate()
	b[what] = true
	match what:
		"power":
			game.panels.host_reset()
		"link":
			game.antenna.host_reset()
		"tree":
			game.sawing.host_reset()
	game.share(&"broken", b)
	if what == "power":
		game.power.host_break(true)


## Одну из поломок устранили.
func host_fix(what: String, text: String) -> void:
	if not game.broken(what):
		return
	var b: Dictionary = game.shared[&"broken"].duplicate()
	b.erase(what)
	game.share(&"broken", b)
	if what == "power":
		game.power.host_restore()
	Net.everyone("cl_fixed", [what, text])


# ---------------------------------------------------------------- у всех

## Удар молнии. Грохот и искры — единственный дневной намёк на то, что сломалось: ни слова об
## этом до начала ночи.
func cl_strike(what: String, quiet: bool) -> void:
	_struck = true
	if quiet:
		return
	game.world.weather.strike()
	game.me.shake(1.0)
	if what == "power":
		Fx.sparks(game.world, Layout.TRANSFORMER + Vector3(0.2, 2.2, 0), Vector3.UP, 90)
		Sfx.play_at("blast", Layout.TRANSFORMER + Vector3.UP, 8.0, 120.0)
	elif what == "link":
		Sfx.play_at("antenna_snap", Layout.TOWER + Vector3.UP * 8.0, 9.0, 140.0, 0.02)


func on_phase(instant: bool) -> void:
	_struck = false
	sync_tree(instant)


## Ставит ель так, как велят общие значения: стоит, лежит на входе или уже распилена.
func sync_tree(instant: bool) -> void:
	var tree := game.world.tree
	if game.broken("tree"):
		tree.fall(instant)
	elif tree.state in [FallenTree.State.FALLING, FallenTree.State.LYING]:
		tree.open(instant)
	elif game.phase() == Game.Phase.DAY:
		if tree.state != FallenTree.State.STANDING:
			tree.reset()
	elif tree.state == FallenTree.State.STANDING and game.sawing.cut() >= 1.0:
		# Вошедший после распила видит уже свободный вход.
		tree.fall(true)
		tree.open(true)
	game.cart.gate = Layout.TREE_RAIL_LIMIT if game.broken("tree") else INF


## Кого ель накрыла бы собой, тот успевает отскочить.
func _on_tree_landed() -> void:
	var me := game.me
	if me.info.alive and FallenTree.under(me.global_position):
		me.teleport(game.items.ground(Vector3(1.6, 1.0, -21.5)), 0.0)
		game.say("Вы едва успели отскочить.")
	if me.global_position.distance_to(Layout.TREE_ROOT) < 40.0:
		me.shake(0.9)


func cl_fixed(what: String, text: String) -> void:
	game.said.emit(text)
	if what == "power":
		Sfx.play_at("power_up", Layout.TRANSFORMER + Vector3.UP, 4.0, 80.0)
		Sfx.play_at("power_up", Layout.BOOTH + Vector3.UP * 2.0, -2.0, 40.0)
	elif what == "link":
		Sfx.play_at("power_up", Layout.TOWER + Vector3.UP * 8.0, 0.0, 60.0)
