class_name RepairWork
extends Node
## Общее для починки щитков, антенны и дерева: кто, когда и сколько человек может взяться.

## Дальше этого от рабочего места работа бросается сама.
const REACH := 4.2

var game: Game
var _patrol := 0.0


func _ready() -> void:
	Net.register(self)


## Почему игрок не может взяться за работу, или пустая строка.
func refusal(p: PlayerInfo) -> String:
	if not game.is_night():
		return "Починить это можно будет только ночью."
	if not p.tools:
		return "Нужен набор инструментов: он в будке, у стены слева от компьютера."
	return ""


func crew() -> int:
	return game.repair_crew()


## Раз в четверть секунды хост проверяет, на месте ли работающие.
func _process(delta: float) -> void:
	if not game.is_host():
		return
	_patrol -= delta
	if _patrol <= 0.0:
		_patrol = 0.25
		host_patrol()


func host_patrol() -> void:
	pass


func _at_work(id: int, spot: Vector3) -> bool:
	var p: PlayerInfo = game.players.get(id)
	return p != null and p.alive and p.tools and game.is_night() and p.pos.distance_to(spot) < REACH
