extends Node
## Сеть. Автозагрузка «Net».
##
## Подключается к RelayServer по WebSocket, входит в лобби по коду и передаёт
## игровые сообщения. Сообщение — это вызов функции по имени у другого игрока:
##
##   Net.to_host("sv_buy", ["trap"])       -> у хоста:   sv_buy(from, "trap")
##   Net.to_all("cl_money", [100])         -> у остальных: cl_money(100)
##   Net.everyone("cl_money", [100])       -> то же самое плюс вызов у себя
##
## Префикс имени говорит, кто имеет право вызывать функцию:
##   sv_*  — выполняется у хоста, просить может любой игрок (первый аргумент — кто просит);
##   cl_*  — выполняется у клиентов, прислать может только хост;
##   any_* — может прислать любой игрок (первый аргумент — кто прислал).
##
## Чтобы объект принимал сообщения, его регистрируют: Net.register(self).

signal lobby_entered
signal connection_failed(reason: String)
signal lobby_closed(reason: String)
signal players_changed
signal player_joined(id: int)
signal player_left(id: int)
signal voice_received(from: int, data: PackedByteArray)

enum State { OFFLINE, SEARCHING, CONNECTING, IN_LOBBY }

const DEFAULT_PORT := RelayServer.DEFAULT_PORT
const CONNECT_TIMEOUT := 8.0
const SEARCH_TIME := 2.5
const SERVER_LINGER := 1.5
const HOST_ID := 1

const _KIND_MESSAGE := 0
const _KIND_VOICE := 1

var state := State.OFFLINE
var my_id := 0
var code := ""
var server_url := ""
var players: Dictionary[int, String] = {}
var game_started := false
## Байты в секунду, для отладки.
var traffic_in := 0
var traffic_out := 0
## Адрес, на котором слушает встроенный сервер. Тесты ставят "127.0.0.1".
var bind_address := "*"
var port := DEFAULT_PORT

var _ws: WebSocketPeer = null
var _hello := {}
var _timer := 0.0
var _server: RelayServer = null
var _server_linger := 0.0
var _handlers: Dictionary[StringName, Object] = {}
var _udp: PacketPeerUDP = null
var _udp_resend := 0.0
var _closing_reason := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100


# ---------------------------------------------------------------- лобби

## Создать лобби с придуманным кодом. Пустой адрес — сервер запускается на этом компьютере.
func create_lobby(p_code: String, player_name: String, address := "") -> void:
	leave()
	var c := RelayServer.normalize_code(p_code)
	if c.length() < 3:
		_fail.call_deferred("Придумайте код лобби: от 3 до 16 символов.")
		return
	_hello = {"t": "create", "v": RelayServer.PROTOCOL, "code": c, "name": player_name}
	if address.strip_edges().is_empty():
		_start_local_server()
		_open("ws://127.0.0.1:%d" % port)
	else:
		_open(make_url(address))


## Войти в лобби по коду. Пустой адрес — поиск лобби в локальной сети.
func join_lobby(p_code: String, player_name: String, address := "") -> void:
	leave()
	var c := RelayServer.normalize_code(p_code)
	if c.length() < 3:
		_fail.call_deferred("Введите код лобби, который придумал его создатель.")
		return
	_hello = {"t": "join", "v": RelayServer.PROTOCOL, "code": c, "name": player_name}
	if address.strip_edges().is_empty():
		_start_search()
	else:
		_open(make_url(address))


func leave() -> void:
	if _ws:
		_ws.close(1000, "bye")
		_ws.poll()
		_ws = null
	if _udp:
		_udp.close()
		_udp = null
	# Встроенный сервер живёт ещё немного, чтобы остальные узнали, почему лобби закрылось.
	_server_linger = SERVER_LINGER
	state = State.OFFLINE
	my_id = 0
	code = ""
	players.clear()
	game_started = false
	_closing_reason = ""


func is_host() -> bool:
	return my_id == HOST_ID


func is_online() -> bool:
	return state == State.IN_LOBBY


func runs_local_server() -> bool:
	return _server != null


func player_name(id: int) -> String:
	return players.get(id, "?")


## Хост сообщает серверу, что игра началась: вошедшие позже сразу попадут в неё.
func mark_started(on := true) -> void:
	game_started = on
	if _ws and state == State.IN_LOBBY:
		_ws.send_text(JSON.stringify({"t": "started", "on": on}))


## Адреса этого компьютера в локальных сетях — их диктуют друзьям, если поиск не сработал.
func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		out.append(a)
	return out


static func make_url(address: String) -> String:
	var a := address.strip_edges()
	if a.begins_with("ws://") or a.begins_with("wss://"):
		return a
	if a.begins_with("https://"):
		return "wss://" + a.substr(8)
	if a.begins_with("http://"):
		a = a.substr(7)
	if not a.contains(":"):
		a += ":%d" % DEFAULT_PORT
	return "ws://" + a


# ---------------------------------------------------------------- сообщения

func register(obj: Object) -> void:
	for m in obj.get_method_list():
		var n: String = m["name"]
		if n.begins_with("sv_") or n.begins_with("cl_") or n.begins_with("any_"):
			_handlers[StringName(n)] = obj


func unregister(obj: Object) -> void:
	for k: StringName in _handlers.keys():
		if _handlers[k] == obj:
			_handlers.erase(k)


func to_host(method: StringName, args := []) -> void:
	if my_id == HOST_ID or state == State.OFFLINE:
		_call_local(method, args)
	else:
		_send_message(HOST_ID, method, args)


func to_all(method: StringName, args := []) -> void:
	if players.size() > 1:
		_send_message(0, method, args)


func to_peer(id: int, method: StringName, args := []) -> void:
	if id == my_id:
		_call_local(method, args)
	else:
		_send_message(id, method, args)


func everyone(method: StringName, args := []) -> void:
	to_all(method, args)
	_call_local(method, args)


func send_voice(data: PackedByteArray) -> void:
	if state != State.IN_LOBBY or players.size() < 2:
		return
	var frame := PackedByteArray()
	frame.resize(5)
	frame.encode_s32(0, 0)
	frame[4] = _KIND_VOICE
	frame.append_array(data)
	traffic_out += frame.size()
	_ws.send(frame)


func _call_local(method: StringName, args: Array) -> void:
	_dispatch(my_id if my_id != 0 else HOST_ID, method, args)


func _send_message(target: int, method: StringName, args: Array) -> void:
	if state != State.IN_LOBBY:
		return
	var body := var_to_bytes([String(method), args])
	var frame := PackedByteArray()
	frame.resize(5)
	frame.encode_s32(0, target)
	frame[4] = _KIND_MESSAGE
	frame.append_array(body)
	traffic_out += frame.size()
	var err := _ws.send(frame)
	if err != OK:
		push_warning("Net: не отправлено %s: %s" % [method, error_string(err)])


func _dispatch(from: int, method: StringName, args: Array) -> void:
	var obj: Object = _handlers.get(method)
	if obj == null or not is_instance_valid(obj):
		return
	if method.begins_with("cl_"):
		if from == HOST_ID:
			obj.callv(method, args)
	elif method.begins_with("sv_"):
		if is_host() or state == State.OFFLINE:
			obj.callv(method, [from] + args)
	else:
		obj.callv(method, [from] + args)


# ---------------------------------------------------------------- соединение

func _start_local_server() -> void:
	if _server:
		return
	_server = RelayServer.new()
	_server.name = "RelayServer"
	add_child(_server)
	if _server.start(port, bind_address) != OK:
		# Порт занят: скорее всего, на этом компьютере сервер уже запущен. Подключимся к нему.
		_server.queue_free()
		_server = null


func _start_search() -> void:
	state = State.SEARCHING
	_timer = 0.0
	_udp_resend = 0.0
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)


func _poll_search(delta: float) -> void:
	_timer += delta
	_udp_resend -= delta
	if _udp_resend <= 0.0:
		_udp_resend = 0.5
		var question := ("MINES?" + str(_hello["code"])).to_utf8_buffer()
		for addr in _search_targets():
			_udp.set_dest_address(addr, port)
			_udp.put_packet(question)
	while _udp.get_available_packet_count() > 0:
		var text := _udp.get_packet().get_string_from_utf8()
		if text.begins_with("MINES!"):
			var found_port := int(text.get_slice(";", 1))
			var ip := _udp.get_packet_ip()
			_udp.close()
			_udp = null
			_open("ws://%s:%d" % [ip, found_port])
			return
	if _timer > SEARCH_TIME:
		_fail("Лобби «%s» не найдено в локальной сети. Проверьте код или укажите адрес сервера." % _hello["code"])


func _search_targets() -> PackedStringArray:
	var out := PackedStringArray(["127.0.0.1"])
	if bind_address == "127.0.0.1":
		return out
	out.append("255.255.255.255")
	for a in local_addresses():
		var p := a.split(".")
		if p.size() == 4:
			out.append("%s.%s.%s.255" % [p[0], p[1], p[2]])
			# Radmin VPN, Hamachi и похожие программы раздают адреса из больших сетей.
			if p[0] in ["25", "26"]:
				out.append("%s.255.255.255" % p[0])
	return out


func _open(url: String) -> void:
	server_url = url
	state = State.CONNECTING
	_timer = 0.0
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 22
	_ws.outbound_buffer_size = 1 << 22
	_ws.max_queued_packets = 8192
	_ws.heartbeat_interval = 5
	var err := _ws.connect_to_url(url)
	if err != OK:
		_fail("Неверный адрес сервера: %s" % url)


func _fail(reason: String) -> void:
	leave()
	connection_failed.emit(reason)


func _process(delta: float) -> void:
	if state == State.SEARCHING:
		_poll_search(delta)
		return
	if _ws == null:
		if _server:
			_server_linger -= delta
			if _server_linger <= 0.0:
				_server.queue_free()
				_server = null
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			_timer += delta
			if _timer > CONNECT_TIMEOUT:
				_fail("Сервер %s не отвечает." % server_url)
		WebSocketPeer.STATE_OPEN:
			if not _hello.is_empty():
				_ws.set_no_delay(true)
				_ws.send_text(JSON.stringify(_hello))
				_hello = {}
				_timer = 0.0
			elif state == State.CONNECTING:
				_timer += delta
				if _timer > CONNECT_TIMEOUT:
					_fail("Сервер %s не ответил на вход в лобби." % server_url)
					return
			_read_packets()
		WebSocketPeer.STATE_CLOSING, WebSocketPeer.STATE_CLOSED:
			_read_packets()
			if _ws == null:
				return
			if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				_on_closed()


func _read_packets() -> void:
	while _ws != null and _ws.get_available_packet_count() > 0:
		var data := _ws.get_packet()
		traffic_in += data.size()
		if _ws.was_string_packet():
			_on_control(data.get_string_from_utf8())
		elif data.size() >= 5:
			var from := data.decode_s32(0)
			if data[4] == _KIND_VOICE:
				voice_received.emit(from, data.slice(5))
			else:
				var msg: Variant = bytes_to_var(data.slice(5))
				if msg is Array and msg.size() == 2 and msg[0] is String and msg[1] is Array:
					_dispatch(from, StringName(msg[0]), msg[1])


func _on_closed() -> void:
	var was := state
	var reason := _closing_reason
	leave()
	if was == State.IN_LOBBY:
		lobby_closed.emit(reason if reason != "" else "Соединение с сервером потеряно.")
	else:
		connection_failed.emit(reason if reason != "" else "Не удалось подключиться к серверу.")


func _on_control(text: String) -> void:
	var msg: Variant = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	match str(msg.get("t", "")):
		"welcome":
			my_id = int(msg["id"])
			code = str(msg["code"])
			players.clear()
			for k: String in msg["players"]:
				players[int(k)] = str(msg["players"][k])
			game_started = bool(msg.get("started", false))
			state = State.IN_LOBBY
			lobby_entered.emit()
			players_changed.emit()
		"join":
			var id := int(msg["id"])
			players[id] = str(msg["name"])
			player_joined.emit(id)
			players_changed.emit()
		"leave":
			var id := int(msg["id"])
			players.erase(id)
			player_left.emit(id)
			players_changed.emit()
		"error", "closed":
			_closing_reason = str(msg.get("msg", ""))
			_on_closed()
