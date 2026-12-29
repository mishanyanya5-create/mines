class_name VoiceRouter
extends Node
## Решает, кого и как слышно: вблизи — напрямую, у тележки и в будке — по рации,
## погибшие говорят только между собой.

var game: Game


func _process(_delta: float) -> void:
	var me := game.me.info
	var ears := game.me.camera.global_position
	var mine := side(ears)
	for p: PlayerInfo in game.players.values():
		if p.id == Net.my_id:
			continue
		var head := p.avatar.head_position() if p.avatar else p.head()
		if not p.alive or game.phase() == Game.Phase.RESULTS:
			# Мёртвых слышат мёртвые, а на итогах ночи — все.
			var hear := not me.alive or game.phase() == Game.Phase.RESULTS
			Voice.route(p.id, hear, false, head, false, head)
			continue
		var other := side(head)
		var radio := linked() and mine != 0 and other != 0 and mine != other
		var at := game.cart.speaker.global_position if mine == 1 else Layout.COMPUTER_SPEAKER
		Voice.route(p.id, false, true, head, radio, at)


## 1 — рядом с тележкой, 2 — в будке, 0 — ни там, ни там.
func side(p: Vector3) -> int:
	if Layout.in_booth(p):
		return 2
	if p.distance_to(game.cart.global_position + Vector3.UP) < Rules.RADIO_REACH:
		return 1
	return 0


## Рация работает, когда в будке есть ток, а тележка не стоит в самой будке.
## Пока рядом с людьми ходит двойник, её глушат помехи.
func linked() -> bool:
	return game.shared[&"power"] and not game.cart.in_booth() and not game.shared[&"jammed"]


## Рация была бы, если бы её не глушили.
func jammed_here() -> bool:
	return game.shared[&"jammed"] and game.shared[&"power"] and not game.cart.in_booth() \
		and side(game.me.camera.global_position) != 0 and game.me.info.alive


## Есть ли сейчас у игрока связь с другой стороной — для значка на экране.
func on_air() -> bool:
	return linked() and side(game.me.camera.global_position) != 0 and game.me.info.alive


## Насколько громко игрок говорит, для чуткого существа: 0 — молчит.
func loudness(id: int) -> float:
	return clampf(Voice.level(id) * 8.0, 0.0, 1.0) if Voice.is_speaking(id) else 0.0
