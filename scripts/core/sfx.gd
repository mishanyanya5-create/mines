extends Node
## Звуки. Автозагрузка «Sfx».
##
## Имя звука — имя файла из assets/sounds без номера: step_stone_1.wav, step_stone_2.wav
## вызываются как «step_stone», вариант выбирается случайно.

const DIR := "res://assets/sounds/"

var _bank: Dictionary[StringName, Array] = {}
var _pool: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _beds: Dictionary[StringName, AudioStreamPlayer] = {}
var _ambience := &""
var _missing := {}
var _event := 6.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for file in ResourceLoader.list_directory(DIR):
		if not file.ends_with(".wav"):
			continue
		var base := file.get_basename()
		var tail := base.get_slice("_", base.get_slice_count("_") - 1)
		if tail.is_valid_int():
			base = base.left(base.length() - tail.length() - 1)
		var stream: AudioStreamWAV = load(DIR + file)
		if base.ends_with("_loop"):
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		if not _bank.has(StringName(base)):
			_bank[StringName(base)] = []
		_bank[StringName(base)].append(stream)


func has(sound: StringName) -> bool:
	return _bank.has(sound)


func stream(sound: StringName) -> AudioStream:
	var list: Array = _bank.get(sound, [])
	if list.is_empty():
		if not _missing.has(sound):
			_missing[sound] = true
			push_warning("Sfx: нет звука «%s»" % sound)
		return null
	return list.pick_random()


## Звук интерфейса — без положения в мире.
func play(sound: StringName, volume_db := 0.0, pitch_spread := 0.0) -> void:
	var s := stream(sound)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for c in _flat:
		if not c.playing:
			p = c
			break
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = &"Sound"
		add_child(p)
		_flat.append(p)
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.play()


## Одиночный звук в точке мира.
func play_at(sound: StringName, pos: Vector3, volume_db := 0.0, max_distance := 40.0, pitch_spread := 0.06) -> void:
	var s := stream(sound)
	if s == null:
		return
	var p: AudioStreamPlayer3D = null
	for c in _pool:
		if not c.playing:
			p = c
			break
	if p == null:
		if _pool.size() >= 48:
			return
		p = AudioStreamPlayer3D.new()
		p.bus = &"World"
		add_child(p)
		_pool.append(p)
	p.stream = s
	p.global_position = pos
	p.volume_db = volume_db
	p.unit_size = maxf(2.0, max_distance * 0.16)
	p.max_distance = max_distance
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.play()


## Постоянный звук, привязанный к узлу. Громкостью управляет тот, кто создал.
func loop_on(sound: StringName, parent: Node3D, volume_db := 0.0, max_distance := 30.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.bus = &"World"
	p.volume_db = volume_db
	p.unit_size = maxf(1.5, max_distance * 0.16)
	p.max_distance = max_distance
	parent.add_child(p)
	return p


## Фон местности: menu, night, day, mine. Переход плавный.
func set_ambience(kind: StringName) -> void:
	_ambience = kind


## Редкие одиночные звуки вокруг слушателя: капли, камешки, скрип крепи, ветка в лесу.
func _random_event() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(8.0, 20.0)
	var at := cam.global_position + side + Vector3.UP * randf_range(-0.5, 2.0)
	match _ambience:
		&"mine":
			_event = randf_range(3.0, 11.0)
			play_at([&"drip", &"drip", &"drip", &"stones", &"creak"].pick_random(), at, randf_range(-14.0, -5.0), 34.0, 0.12)
		&"night", &"menu":
			_event = randf_range(12.0, 34.0)
			play_at([&"branch", &"branch", &"owl", &"rustle"].pick_random(), at + side, randf_range(-15.0, -6.0), 60.0, 0.10)
		_:
			_event = 10.0


func _process(delta: float) -> void:
	_event -= delta
	if _event <= 0.0:
		_random_event()
	for spec: Array in [[&"wind_loop", [&"menu", &"night"], -9.0], [&"day_loop", [&"day"], -14.0], [&"mine_loop", [&"mine"], -7.0]]:
		var p: AudioStreamPlayer = _beds.get(spec[0])
		var want: bool = _ambience in spec[1]
		if p == null:
			if not want or not has(spec[0]):
				continue
			p = loop_flat(spec[0], self, -60.0)
			_beds[spec[0]] = p
		if want and not p.playing:
			p.play(randf() * 5.0)
		p.volume_db = move_toward(p.volume_db, spec[2] if want else -60.0, delta * (22.0 if want else 30.0))
		if not want and p.playing and p.volume_db <= -59.0:
			p.stop()


func loop_flat(sound: StringName, parent: Node, volume_db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.bus = &"Sound"
	p.volume_db = volume_db
	parent.add_child(p)
	return p
