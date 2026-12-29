class_name RelayServer
extends Node
## Сервер игры на WebSocket.
##
## Хранит лобби (код -> игроки) и пересылает сообщения между игроками одного лобби.
## Саму игру не считает: её ведёт создатель лобби (у него всегда id = 1).
##
## Работает двумя способами:
##  1. Внутри игры — когда лобби создают «на этом компьютере».
##  2. Отдельно, без окна (например, на VPS):
##     godot --headless --path <папка игры> -- --server --port=9080
##
## Протокол:
##  * текстовые кадры — JSON, служебный разговор с сервером (создать/войти/кто вышел);
##  * двоичные кадры — игровые данные и голос. Первые 4 байта от клиента — кому
##    (0 = всем остальным), первые 4 байта к клиенту — от кого.

## Поднимается с каждой версией, где поменялись сообщения или общее состояние игры: старый
## Mines.exe не должен попасть в новое лобби, а новый — в старое.
const PROTOCOL := 3
const DEFAULT_PORT := 9080
const MAX_PLAYERS := 6
const MAX_LOBBIES := 200
const HELLO_TIMEOUT := 10.0
const MAX_PACKET := 512 * 1024

class Client:
	var ws: WebSocketPeer
	var lobby: Lobby = null
	var id := 0
	var name := ""
	var age := 0.0
	## Сколько секунд осталось до закрытия: даём клиенту время прочитать причину.
	var closing := -1.0

class Lobby:
	var code := ""
	var clients: Dictionary[int, Client] = {}
	var next_id := 1
	var started := false

var port := DEFAULT_PORT
var verbose := false

var _tcp := TCPServer.new()
var _udp: PacketPeerUDP = null
var _clients: Array[Client] = []
var _lobbies: Dictionary[String, Lobby] = {}


## Запускает сервер. bind = "*" — слушать все сети, "127.0.0.1" — только этот компьютер.
func start(p_port := DEFAULT_PORT, bind := "*") -> Error:
	port = p_port
	var err := _tcp.listen(port, bind)
	if err != OK:
		return err
	# UDP нужен только для того, чтобы игра в той же сети нашла сервер по коду лобби.
	_udp = PacketPeerUDP.new()
	if _udp.bind(port, "0.0.0.0" if bind == "*" else bind) != OK:
		_udp = null
	_log("Сервер запущен, порт %d" % port)
	return OK


func stop() -> void:
	for c in _clients:
		c.ws.close(1001, "server stopped")
		c.ws.poll()
	_clients.clear()
	_lobbies.clear()
	_tcp.stop()
	if _udp:
		_udp.close()
		_udp = null


func is_running() -> bool:
	return _tcp.is_listening()


func lobby_count() -> int:
	return _lobbies.size()


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	poll(delta)


func poll(delta: float) -> void:
	if not _tcp.is_listening():
		return
	while _tcp.is_connection_available():
		_accept(_tcp.take_connection())
	_poll_discovery()
	for c: Client in _clients.duplicate():
		c.ws.poll()
		if c.closing >= 0.0:
			c.closing -= delta
			if c.closing < 0.0:
				c.ws.close(1000, "bye")
		match c.ws.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				while c.ws.get_available_packet_count() > 0:
					var data := c.ws.get_packet()
					if c.closing >= 0.0:
						continue
					if c.ws.was_string_packet():
						_on_control(c, data.get_string_from_utf8())
					else:
						_on_data(c, data)
				if c.lobby == null:
					c.age += delta
					if c.age > HELLO_TIMEOUT:
						c.ws.close(4000, "no hello")
			WebSocketPeer.STATE_CLOSED:
				_drop(c)
			WebSocketPeer.STATE_CONNECTING:
				c.age += delta
				if c.age > HELLO_TIMEOUT:
					_drop(c)


func _accept(stream: StreamPeerTCP) -> void:
	stream.set_no_delay(true)
	var c := Client.new()
	c.ws = WebSocketPeer.new()
	c.ws.inbound_buffer_size = 1 << 20
	c.ws.outbound_buffer_size = 1 << 22
	c.ws.max_queued_packets = 4096
	c.ws.heartbeat_interval = 5
	if c.ws.accept_stream(stream) == OK:
		_clients.append(c)


func _drop(c: Client) -> void:
	_clients.erase(c)
	var lobby := c.lobby
	if lobby == null:
		return
	c.lobby = null
	lobby.clients.erase(c.id)
	_log("[%s] вышел %s (id %d)" % [lobby.code, c.name, c.id])
	if c.id == 1:
		# Игру считает создатель лобби, без него продолжать нельзя.
		for other: Client in lobby.clients.values():
			other.lobby = null
			other.age = 0.0
			_send(other, {"t": "closed", "msg": "Создатель лобби вышел из игры."})
			other.closing = 1.0
		lobby.clients.clear()
		_lobbies.erase(lobby.code)
		_log("[%s] лобби закрыто" % lobby.code)
	else:
		for other: Client in lobby.clients.values():
			_send(other, {"t": "leave", "id": c.id})


func _on_control(c: Client, text: String) -> void:
	var msg: Variant = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	match str(msg.get("t", "")):
		"create":
			_enter(c, msg, true)
		"join":
			_enter(c, msg, false)
		"started":
			if c.lobby and c.id == 1:
				c.lobby.started = bool(msg.get("on", true))


func _enter(c: Client, msg: Dictionary, create: bool) -> void:
	if c.lobby != null:
		return
	if int(msg.get("v", 0)) != PROTOCOL:
		return _refuse(c, "Версии игры не совпадают: здесь нужна %s. Файл Mines.exe у всех должен быть один и тот же." % ProjectSettings.get_setting("application/config/version", "другая"))
	var code := normalize_code(str(msg.get("code", "")))
	if code.length() < 3:
		return _refuse(c, "Код лобби должен быть не короче 3 символов.")
	var lobby: Lobby
	if create:
		if _lobbies.has(code):
			return _refuse(c, "Лобби с кодом «%s» уже существует, придумайте другой." % code)
		if _lobbies.size() >= MAX_LOBBIES:
			return _refuse(c, "Сервер переполнен.")
		lobby = Lobby.new()
		lobby.code = code
		_lobbies[code] = lobby
	else:
		if not _lobbies.has(code):
			return _refuse(c, "Лобби с кодом «%s» не найдено." % code)
		lobby = _lobbies[code]
		if lobby.clients.size() >= MAX_PLAYERS:
			return _refuse(c, "В лобби уже %d игроков, мест нет." % MAX_PLAYERS)
	c.id = lobby.next_id
	lobby.next_id += 1
	c.lobby = lobby
	c.name = _unique_name(lobby, str(msg.get("name", "")))
	var players := {}
	for other: Client in lobby.clients.values():
		players[str(other.id)] = other.name
		_send(other, {"t": "join", "id": c.id, "name": c.name})
	players[str(c.id)] = c.name
	lobby.clients[c.id] = c
	_send(c, {"t": "welcome", "id": c.id, "code": code, "players": players, "started": lobby.started})
	_log("[%s] вошёл %s (id %d)" % [code, c.name, c.id])


func _on_data(c: Client, data: PackedByteArray) -> void:
	if c.lobby == null or data.size() < 5 or data.size() > MAX_PACKET:
		return
	var target := data.decode_s32(0)
	data.encode_s32(0, c.id)
	if target == 0:
		for other: Client in c.lobby.clients.values():
			if other != c:
				_send_raw(other, data)
	elif c.lobby.clients.has(target):
		_send_raw(c.lobby.clients[target], data)


## Игрок мог закрыть игру, а сервер об этом ещё не знает.
func _send_raw(c: Client, data: PackedByteArray) -> void:
	if c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		c.ws.send(data)


func _refuse(c: Client, why: String) -> void:
	_send(c, {"t": "error", "msg": why})
	c.closing = 1.0


func _send(c: Client, msg: Dictionary) -> void:
	if c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		c.ws.send_text(JSON.stringify(msg))


## Игра рассылает по локальной сети «MINES?КОД», а сервер, у которого есть такое лобби, отвечает.
func _poll_discovery() -> void:
	if _udp == null:
		return
	while _udp.get_available_packet_count() > 0:
		var text := _udp.get_packet().get_string_from_utf8()
		if not text.begins_with("MINES?"):
			continue
		var code := normalize_code(text.substr(6))
		if _lobbies.has(code):
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			_udp.put_packet(("MINES!%s;%d" % [code, port]).to_utf8_buffer())


static func normalize_code(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges().to_upper():
		if ch != " " and ch != "\t" and ch.unicode_at(0) >= 33:
			out += ch
	return out.left(16)


static func _unique_name(lobby: Lobby, raw: String) -> String:
	var base := raw.strip_edges().replace("\n", " ").left(18)
	if base.is_empty():
		base = "Шахтёр"
	var taken := {}
	for other: Client in lobby.clients.values():
		taken[other.name] = true
	var result := base
	var n := 2
	while taken.has(result):
		result = "%s %d" % [base, n]
		n += 1
	return result


func _log(text: String) -> void:
	if verbose:
		print(Time.get_time_string_from_system(), "  ", text)
