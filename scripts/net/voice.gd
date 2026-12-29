extends Node
## Голосовой чат. Автозагрузка «Voice».
##
## Микрофон -> 16 кГц моно -> кадры по 40 мс -> сжатие ADPCM (4 бита на отсчёт, около 8 КБ/с)
## -> Net -> буфер против рывков -> динамики.
##
## Каждый говорящий может звучать тремя путями одновременно:
##   flat   — «в ухо», без расстояния: лобби и разговоры погибших между собой;
##   direct — из головы персонажа: слышно только вблизи;
##   radio  — рация тележки: из динамика тележки или из компьютера в будке.
## Какой путь включить, каждый кадр решает игра (см. scripts/game/voice_router.gd).

signal speaking_changed(id: int, speaking: bool)

const RATE := 16000
const FRAME := 640
## Дальше этого расстояния (в метрах) голос не слышен совсем.
const HEAR_DISTANCE := 22.0
const RADIO_DISTANCE := 12.0
## Сколько речи накопить перед воспроизведением, чтобы сеть не «заикалась».
const PREBUFFER := FRAME * 3
const MAX_LAG := RATE * 4 / 10
const HANG_FRAMES := 10
## Громкость, к которой подтягивается голос каждого игрока, и предел усиления.
const LOUD_TARGET := 0.30
const LOUD_MAX_GAIN := 14.0
## Тише этого — шум, а не речь: по нему усиление не подбираем.
const LOUD_FLOOR := 0.004

const _STEP := [
	7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
	73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449,
	494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272,
	2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442,
	11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767,
]
const _INDEX := [-1, -1, -1, -1, 2, 4, 6, 8, -1, -1, -1, -1, 2, 4, 6, 8]

class Speaker:
	var id := 0
	var queue := PackedVector2Array()
	var playing := false
	var ended := false
	var level := 0.0
	## Огибающая речи и текущее усиление: тихие микрофоны делаются громче, громкие — тише.
	var loud := 0.0
	var gain := 4.0
	var last_ms := 0
	var received := 0
	var flat: AudioStreamPlayer
	var direct: AudioStreamPlayer3D
	var radio: AudioStreamPlayer3D
	var use_flat := true
	var use_direct := false
	var use_radio := false

var muted := false
## Громкость своего микрофона 0..1, для индикатора.
var mic_level := 0.0
var transmitting := false
var mic_error := ""
## Включается в настройках, чтобы проверить микрофон вне лобби.
var mic_test := false

var _mic_on := false
var _speakers: Dictionary[int, Speaker] = {}
var _acc := 0.0
var _acc_n := 0
var _phase := 0.0
var _hp := 0.0
var _pcm := PackedFloat32Array()
var _prev_frame := PackedFloat32Array()
var _hang := 0
var _enc_pred := 0
var _enc_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.voice_received.connect(_on_packet)
	Net.player_left.connect(_remove_speaker)
	Net.lobby_closed.connect(func(_r: String) -> void: reset())
	Settings.changed.connect(_apply_device)


func reset() -> void:
	for id: int in _speakers.keys():
		_remove_speaker(id)


func is_speaking(id: int) -> bool:
	if id == Net.my_id:
		return transmitting
	var s: Speaker = _speakers.get(id)
	return s != null and Time.get_ticks_msec() - s.last_ms < 250


func level(id: int) -> float:
	if id == Net.my_id:
		return mic_level if transmitting else 0.0
	var s: Speaker = _speakers.get(id)
	return s.level if s and is_speaking(id) else 0.0


## Слышен ли игрок тому, кто стоит в точке ears.
func audible(id: int, ears: Vector3) -> bool:
	var s: Speaker = _speakers.get(id)
	if s == null:
		return false
	return s.use_flat or s.use_direct and s.direct.global_position.distance_to(ears) < HEAR_DISTANCE \
		or s.use_radio and s.radio.global_position.distance_to(ears) < RADIO_DISTANCE


## Каким путём звучит игрок. Вызывается игрой каждый кадр.
func route(id: int, flat: bool, direct: bool, head: Vector3, radio: bool, radio_pos: Vector3) -> void:
	var s: Speaker = _speakers.get(id)
	if s == null:
		return
	s.use_flat = flat
	s.use_direct = direct
	s.use_radio = radio
	s.direct.global_position = head
	s.radio.global_position = radio_pos


## В лобби все слышат всех.
func route_everyone_flat() -> void:
	for s: Speaker in _speakers.values():
		s.use_flat = true
		s.use_direct = false
		s.use_radio = false


func _process(delta: float) -> void:
	_update_mic()
	if _mic_on:
		_capture()
	else:
		mic_level = move_toward(mic_level, 0.0, delta * 2.0)
	for s: Speaker in _speakers.values():
		_play(s)


# ---------------------------------------------------------------- микрофон

func _update_mic() -> void:
	var want := (Net.is_online() or mic_test) and not Settings.test_mode and DisplayServer.get_name() != "headless"
	if want == _mic_on:
		return
	if want:
		_select_device()
		var err := AudioServer.set_input_device_active(true)
		mic_error = "" if err == OK else "Микрофон недоступен"
		_mic_on = err == OK
		if err != OK:
			# Не пытаемся включить его снова каждый кадр.
			mic_test = false
			set_process(true)
	else:
		AudioServer.set_input_device_active(false)
		_mic_on = false
		transmitting = false


func _select_device() -> void:
	if Settings.mic_device in AudioServer.get_input_device_list():
		AudioServer.input_device = Settings.mic_device
	else:
		AudioServer.input_device = "Default"


func _apply_device() -> void:
	if _mic_on and AudioServer.input_device != Settings.mic_device:
		AudioServer.set_input_device_active(false)
		_mic_on = false


func _capture() -> void:
	var n := AudioServer.get_input_frames_available()
	if n <= 0:
		return
	feed(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate())


## Принимает звук микрофона (или тестовый сигнал), режет на кадры и отправляет речь.
func feed(frames: PackedVector2Array, in_rate: float) -> void:
	var ratio := in_rate / RATE
	var gain := Settings.mic_gain
	for f in frames:
		_acc += (f.x + f.y) * 0.5
		_acc_n += 1
		_phase += 1.0
		if _phase >= ratio:
			_phase -= ratio
			var v := _acc / _acc_n
			_acc = 0.0
			_acc_n = 0
			_hp += (v - _hp) * 0.03
			_pcm.append(clampf((v - _hp) * gain, -1.0, 1.0))
	while _pcm.size() >= FRAME:
		_on_frame(_pcm.slice(0, FRAME))
		_pcm = _pcm.slice(FRAME)


func _on_frame(pcm: PackedFloat32Array) -> void:
	var sum := 0.0
	for v in pcm:
		sum += v * v
	var rms := sqrt(sum / FRAME)
	mic_level = maxf(rms, mic_level * 0.75)
	var talk: bool
	if muted:
		talk = false
	elif Settings.push_to_talk:
		talk = Input.is_action_pressed("voice")
	else:
		if rms > Settings.mic_threshold:
			_hang = HANG_FRAMES
		else:
			_hang -= 1
		talk = _hang > 0
	if talk:
		if not transmitting:
			transmitting = true
			speaking_changed.emit(Net.my_id, true)
			# Первый слог тихий и не проходит порог, поэтому досылаем предыдущий кадр.
			if _prev_frame.size() == FRAME:
				_send(_prev_frame, false)
		_send(pcm, false)
	elif transmitting:
		transmitting = false
		speaking_changed.emit(Net.my_id, false)
		_send(pcm, true)
	_prev_frame = pcm


func _send(pcm: PackedFloat32Array, last: bool) -> void:
	Net.send_voice(encode(pcm, last))


# ---------------------------------------------------------------- сжатие (IMA ADPCM)

func encode(pcm: PackedFloat32Array, last: bool) -> PackedByteArray:
	var n := pcm.size()
	var out := PackedByteArray()
	out.resize(4 + n / 2)
	out.encode_s16(0, _enc_pred)
	out[2] = _enc_index
	out[3] = 1 if last else 0
	var pred := _enc_pred
	var index := _enc_index
	var pos := 4
	var low := 0
	for i in n:
		var step: int = _STEP[index]
		var diff := int(pcm[i] * 32767.0) - pred
		var nib := 0
		if diff < 0:
			nib = 8
			diff = -diff
		var dq := step >> 3
		if diff >= step:
			nib |= 4
			diff -= step
			dq += step
		if diff >= step >> 1:
			nib |= 2
			diff -= step >> 1
			dq += step >> 1
		if diff >= step >> 2:
			nib |= 1
			dq += step >> 2
		pred = clampi(pred - dq if nib & 8 else pred + dq, -32768, 32767)
		index = clampi(index + _INDEX[nib], 0, 88)
		if i & 1:
			out[pos] = low | (nib << 4)
			pos += 1
		else:
			low = nib
	_enc_pred = pred
	_enc_index = index
	return out


static func decode(data: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	if data.size() < 5 or data[2] > 88:
		return out
	out.resize((data.size() - 4) * 2)
	var pred := data.decode_s16(0)
	var index := int(data[2])
	var w := 0
	for i in range(4, data.size()):
		var b := data[i]
		for nib: int in [b & 15, b >> 4]:
			var step: int = _STEP[index]
			var dq := step >> 3
			if nib & 4:
				dq += step
			if nib & 2:
				dq += step >> 1
			if nib & 1:
				dq += step >> 2
			pred = clampi(pred - dq if nib & 8 else pred + dq, -32768, 32767)
			index = clampi(index + _INDEX[nib], 0, 88)
			var v := pred / 32768.0
			out[w] = Vector2(v, v)
			w += 1
	return out


# ---------------------------------------------------------------- воспроизведение

func _on_packet(from: int, data: PackedByteArray) -> void:
	if data.size() < 5 or data.size() > 2048:
		return
	var s := _speaker(from)
	var pcm := decode(data)
	var sum := 0.0
	for i in range(0, pcm.size(), 4):
		sum += pcm[i].x * pcm[i].x
	s.level = maxf(sqrt(sum * 4.0 / maxi(pcm.size(), 1)), s.level * 0.8)
	_even_out(s, pcm)
	s.queue.append_array(pcm)
	s.received += pcm.size()
	s.ended = data[3] & 1 == 1
	s.last_ms = Time.get_ticks_msec()
	# Накопилось слишком много — догоняем настоящее время, иначе разговор «отстаёт».
	if s.queue.size() > MAX_LAG:
		s.queue = s.queue.slice(s.queue.size() - PREBUFFER)


## Выравнивает громкость: у всех разные микрофоны, а слышно должно быть одинаково хорошо.
func _even_out(s: Speaker, pcm: PackedVector2Array) -> void:
	var n := pcm.size()
	if n == 0:
		return
	var sum := 0.0
	for v in pcm:
		sum += v.x * v.x
	var rms := sqrt(sum / n)
	var from := s.gain
	if rms > LOUD_FLOOR:
		s.loud = maxf(rms, s.loud * 0.97)
		var want := clampf(LOUD_TARGET / s.loud, 0.5, LOUD_MAX_GAIN)
		# Громкое приглушаем сразу, тихое поднимаем плавно.
		s.gain = lerpf(s.gain, want, 0.7 if want < s.gain else 0.12)
	for i in n:
		var x := pcm[i].x * lerpf(from, s.gain, float(i) / n)
		# Мягкое ограничение вместо хрипа на пиках.
		var a := absf(x)
		if a > 0.6:
			x = signf(x) * (0.6 + 0.38 * tanh((a - 0.6) / 0.38))
		pcm[i] = Vector2(x, x)


func _speaker(id: int) -> Speaker:
	if _speakers.has(id):
		return _speakers[id]
	var s := Speaker.new()
	s.id = id
	s.flat = AudioStreamPlayer.new()
	s.flat.bus = &"Voice"
	s.direct = AudioStreamPlayer3D.new()
	s.direct.bus = &"Voice"
	s.direct.unit_size = 9.0
	s.direct.max_distance = HEAR_DISTANCE
	s.direct.attenuation_filter_cutoff_hz = 6000.0
	s.radio = AudioStreamPlayer3D.new()
	s.radio.bus = &"Radio"
	s.radio.unit_size = 4.0
	s.radio.max_distance = RADIO_DISTANCE
	for p: Node in [s.flat, s.direct, s.radio]:
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = RATE
		gen.buffer_length = 0.6
		p.set("stream", gen)
		add_child(p)
	_speakers[id] = s
	return s


func _remove_speaker(id: int) -> void:
	var s: Speaker = _speakers.get(id)
	if s:
		s.flat.queue_free()
		s.direct.queue_free()
		s.radio.queue_free()
		_speakers.erase(id)


func _play(s: Speaker) -> void:
	if not s.playing:
		var ready_to_play := s.queue.size() >= PREBUFFER or (s.ended and not s.queue.is_empty())
		if not ready_to_play:
			return
		s.playing = true
		for p: Node in [s.flat, s.direct, s.radio]:
			p.call("play")
	if not s.queue.is_empty():
		var room := s.queue.size()
		for p: Node in [s.flat, s.direct, s.radio]:
			var pb: AudioStreamGeneratorPlayback = p.call("get_stream_playback")
			if pb:
				room = mini(room, pb.get_frames_available())
		if room > 0:
			var part := s.queue.slice(0, room)
			var silence := PackedVector2Array()
			silence.resize(room)
			_push(s.flat, part if s.use_flat else silence)
			_push(s.direct, part if s.use_direct else silence)
			_push(s.radio, part if s.use_radio else silence)
			s.queue = s.queue.slice(room)
	elif Time.get_ticks_msec() - s.last_ms > 700:
		s.playing = false
		s.level = 0.0
		for p: Node in [s.flat, s.direct, s.radio]:
			p.call("stop")


func _push(p: Node, data: PackedVector2Array) -> void:
	var pb: AudioStreamGeneratorPlayback = p.call("get_stream_playback")
	if pb:
		pb.push_buffer(data)
