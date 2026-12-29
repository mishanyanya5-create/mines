extends Node
## Настройки игрока. Автозагрузка «Settings». Хранятся в user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

enum Quality { LOW, MEDIUM, HIGH }

var player_name := ""
var server_address := ""
var lobby_code := ""

var mouse_sensitivity := 1.0
## Вертикальный угол обзора.
var fov := 68.0
var quality: int = Quality.MEDIUM
var fullscreen := false
var show_hints := true

var master_volume := 0.9
var sound_volume := 1.0
var voice_volume := 1.0

var mic_device := "Default"
var mic_gain := 1.5
## Громкость, с которой игра считает, что вы говорите.
var mic_threshold := 0.02
var push_to_talk := false

const _FIELDS := [
	"player_name", "server_address", "lobby_code", "mouse_sensitivity", "fov", "quality",
	"fullscreen", "show_hints", "master_volume", "sound_volume", "voice_volume",
	"mic_device", "mic_gain", "mic_threshold", "push_to_talk",
]

## Проверки: настройки не пишутся на диск, мышь не захватывается, микрофон не включается.
var test_mode := false


## Сколько точек 3D-картинки рисовать при каждом качестве. На большом экране она
## считается мельче и растягивается, чтобы игра шла плавно.
const PIXELS := [0.9e6, 1.75e6, 4.2e6]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_fit_resolution)
	load_file()
	if player_name.is_empty():
		player_name = "Шахтёр %d" % randi_range(10, 99)
	apply()


func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for f: String in _FIELDS:
		var v: Variant = cfg.get_value("settings", f, get(f))
		if typeof(v) == typeof(get(f)):
			set(f, v)


func save_file() -> void:
	if test_mode:
		return
	var cfg := ConfigFile.new()
	for f: String in _FIELDS:
		cfg.set_value("settings", f, get(f))
	cfg.save(PATH)


## Применить и сохранить.
func commit() -> void:
	apply()
	save_file()
	changed.emit()


func apply() -> void:
	_set_bus("Master", master_volume)
	_set_bus("Sound", sound_volume)
	_set_bus("Voice", voice_volume)
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED
	var now := DisplayServer.window_get_mode()
	if fullscreen and now != want:
		DisplayServer.window_set_mode(want)
	elif not fullscreen and now == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(want)
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	match quality:
		Quality.LOW:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			vp.positional_shadow_atlas_size = 1024
		Quality.MEDIUM:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			vp.positional_shadow_atlas_size = 2048
		_:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			vp.positional_shadow_atlas_size = 4096
	_fit_resolution()


func _fit_resolution() -> void:
	var vp := get_viewport()
	var win := Vector2(get_window().size)
	var most: float = [0.8, 0.95, 1.0][quality]
	vp.scaling_3d_scale = clampf(sqrt(float(PIXELS[quality]) / maxf(win.x * win.y, 1.0)), 0.4, most)


## F11 — во весь экран и обратно.
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		fullscreen = not fullscreen
		commit()


func volumetric_fog_enabled() -> bool:
	return quality >= Quality.MEDIUM


func _set_bus(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(i, linear <= 0.001)
