extends SceneTree
## Записывает раскладку клавиш в project.godot и создаёт звуковые шины. Нужен один раз.

const KEYS := {
	"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"jump": KEY_SPACE, "run": KEY_SHIFT, "crouch": KEY_CTRL, "interact": KEY_E, "flashlight": KEY_F,
	"slot_1": KEY_1, "slot_2": KEY_2, "slot_3": KEY_3, "slot_4": KEY_4, "reload": KEY_R, "drop": KEY_G,
	"voice": KEY_V, "mute": KEY_M, "info": KEY_TAB, "pause": KEY_ESCAPE,
}
const MOUSE := {"fire": MOUSE_BUTTON_LEFT, "alt_fire": MOUSE_BUTTON_RIGHT}

func _init() -> void:
	for action: String in KEYS:
		var e := InputEventKey.new()
		# Физическая клавиша не зависит от раскладки: WASD работает и на русской.
		e.device = -1
		e.physical_keycode = KEYS[action]
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": [e]})
	for action: String in MOUSE:
		var m := InputEventMouseButton.new()
		m.device = -1
		m.button_index = MOUSE[action]
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": [m]})
	print("project: ", error_string(ProjectSettings.save()))
	_buses()
	quit()

func _buses() -> void:
	while AudioServer.bus_count > 1:
		AudioServer.remove_bus(1)
	_bus("Sound", "Master")
	_bus("World", "Sound")
	_bus("Voice", "Master")
	_bus("Radio", "Voice")
	# Рация теряет громкость на своих фильтрах.
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Radio"), 8.0)
	while AudioServer.get_bus_effect_count(0) > 0:
		AudioServer.remove_bus_effect(0, 0)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, limit)
	var world := AudioServer.get_bus_index("World")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.75
	rv.damping = 0.55
	rv.wet = 0.22
	rv.dry = 0.9
	rv.hipass = 0.15
	AudioServer.add_bus_effect(world, rv)
	AudioServer.set_bus_effect_enabled(world, 0, false)
	var voice := AudioServer.get_bus_index("Voice")
	var rv2: AudioEffectReverb = rv.duplicate()
	rv2.wet = 0.12
	AudioServer.add_bus_effect(voice, rv2)
	AudioServer.set_bus_effect_enabled(voice, 0, false)
	var radio := AudioServer.get_bus_index("Radio")
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 480.0
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	dist.drive = 0.22
	dist.post_gain = -3.0
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 3000.0
	AudioServer.add_bus_effect(radio, hp)
	AudioServer.add_bus_effect(radio, dist)
	AudioServer.add_bus_effect(radio, lp)
	print("buses: ", error_string(ResourceSaver.save(AudioServer.generate_bus_layout(), "res://assets/bus_layout.tres")))

func _bus(n: String, send: String) -> void:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, n)
	AudioServer.set_bus_send(i, send)
