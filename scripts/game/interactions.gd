class_name Interactions
extends Node
## Что можно сделать клавишей E и как это подписать.

var game: Game


## Ответ: {text, ok, hold, why}. ok = false — действие сейчас недоступно, why — почему.
## Днём надписи не выдают, что сломала буря: об этом игра рассказывает в начале ночи.
func describe(t: Interactable) -> Dictionary:
	var sh := game.shared
	var me := game.me.info
	match t.action:
		&"computer":
			if not sh[&"power"]:
				if not game.is_night():
					return {"text": "Компьютер", "why": "Компьютер не включается."}
				return {"text": "Компьютер не работает", "why": "Нет электричества: идите к трансформатору."}
			if sh[&"operator"] != 0 and sh[&"operator"] != me.id:
				return {"text": "За компьютером: " + game.name_of(sh[&"operator"]), "why": "Компьютер занят."}
			return {"text": "Сесть за компьютер", "ok": true}
		&"light_switch":
			if not sh[&"power"]:
				return {"text": "Выключатель", "why": "Электричества нет." if game.is_night() else "Свет не включается."}
			return {"text": "Выключить свет" if sh[&"light"] else "Включить свет", "ok": true}
		&"vote":
			var voted: bool = sh[&"votes"].has(me.id)
			if voted:
				return {"text": "Отменить голос", "ok": true}
			return {"text": "Голосовать: закончить ночь" if game.is_night() else "Голосовать: начать ночь", "ok": true}
		&"lever":
			var j := game.world.rails.junctions[t.index]
			var to_right: bool = sh[&"switches"][t.index]
			return {"text": "Перевести стрелку: «%s»" % j.names[0 if to_right else 1], "ok": true}
		&"cart_grab":
			if sh[&"pusher"] != 0:
				return {"text": "Тележку толкает " + game.name_of(sh[&"pusher"]), "why": "Тележка занята."}
			return {"text": "Взяться за тележку", "ok": true}
		&"cart_lamp":
			return {"text": "Выключить фонарь тележки" if sh[&"cart_lamp"] else "Включить фонарь тележки", "ok": true, "more": ",  ПКМ — повернуть"}
		&"transformer":
			if not game.is_night():
				return {"text": "Трансформатор", "why": "Днём перезапускать его не нужно."}
			if game.broken("power"):
				return {"text": "Трансформатор сгорел", "why": "Сначала почините щитки по бокам от него: для этого нужен набор инструментов."}
			if sh[&"power"] and game.power.charge() > Power.RESTART_BELOW:
				return {"text": "Трансформатор: заряд %d %%" % roundi(game.power.charge()), "why": "Запас почти полный, перезапускать рано."}
			return {"text": "Перезапустить трансформатор: заряд %d %%" % roundi(game.power.charge()), "ok": true, "hold": Rules.REPAIR_SECONDS}
		&"pickup":
			return game.items.describe_pickup(t.index)
		&"trap":
			return {"text": "Забрать капкан", "ok": true, "hold": 0.6}
		&"panel":
			return game.panels.describe(t.index)
		&"hold", &"weld":
			return game.antenna.describe(t.action)
		&"saw":
			return game.sawing.describe(t.index)
	return {"text": ""}


func begin(t: Interactable) -> void:
	if t.action == &"transformer":
		Net.everyone("any_repair_sound")


func perform(t: Interactable) -> void:
	match t.action:
		&"computer":
			Net.to_host("sv_computer", [true])
		&"light_switch":
			Net.to_host("sv_light")
		&"vote":
			game.world.booth.press_vote()
			Net.to_host("sv_vote")
		&"lever":
			Net.to_host("sv_lever", [t.index])
		&"cart_grab":
			Net.to_host("sv_grab", [t.index])
		&"cart_lamp":
			Net.to_host("sv_cart_lamp")
		&"transformer":
			Net.to_host("sv_repair")
		&"pickup":
			Net.to_host("sv_pick", [t.index])
		&"trap":
			Net.to_host("sv_take_trap", [t.index])
		&"panel":
			Net.to_host("sv_panel_open", [t.index])
		&"hold", &"weld":
			Net.to_host("sv_antenna", [t.action])
		&"saw":
			Net.to_host("sv_saw", [t.index])
