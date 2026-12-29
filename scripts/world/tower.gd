class_name Tower
extends Node3D
## Вышка с антенной, которая связывает камеру тележки с компьютером. Старую антенну срывает
## буря; новую один игрок держит, а другой приваривает.

const RED := preload("res://assets/materials/glow_red.tres")
const OFF := preload("res://assets/materials/glow_off.tres")

@onready var antenna: Node3D = $Antenna
@onready var torn: Node3D = $Broken
@onready var beacon: MeshInstance3D = $Beacon
@onready var beacon_light: OmniLight3D = $BeaconLight
@onready var sparks: GPUParticles3D = $Sparks
@onready var arc: OmniLight3D = $Arc

var broken := false
var _held := false
var _welding := false
var _done := 0.0
var _sag := 0.0
var _swing := 0.0
var _t := 0.0
var _hum: AudioStreamPlayer3D
var _torn_base := Transform3D()


func _ready() -> void:
	_torn_base = torn.transform
	_hum = Sfx.loop_on("weld_loop", self, -80.0, 42.0)
	_hum.position = Layout.antenna_mount().origin
	show_state(false, false, false, 0.0)


## Точка вышки в мире.
func at(p: Vector3) -> Vector3:
	return global_transform * p


## Куда смотрит работающий: на мачту.
func face_yaw() -> float:
	var d := global_basis * Vector3(-1, 0, 0)
	return atan2(-d.x, -d.z)


## done — какая часть работы сделана, 0..1.
func show_state(is_broken: bool, held: bool, welding: bool, done: float) -> void:
	if is_broken and not broken:
		_swing = 1.0
	broken = is_broken
	_held = held
	_welding = welding
	_done = done
	antenna.visible = not broken or held or done > 0.0
	torn.visible = broken and not antenna.visible
	sparks.emitting = welding
	arc.visible = welding
	if welding and not _hum.playing:
		_hum.play()


func _process(delta: float) -> void:
	_t += delta
	# Маячок работает, пока есть связь.
	var lit := not broken and fmod(_t, 1.6) < 0.9
	beacon.material_override = RED if lit else OFF
	beacon_light.visible = lit
	_hum.volume_db = move_toward(_hum.volume_db, -3.0 if _welding else -80.0, delta * (240.0 if _welding else 160.0))
	if _hum.playing and _hum.volume_db < -70.0 and not _welding:
		_hum.stop()
	if _welding:
		arc.light_energy = randf_range(3.0, 8.5) if randf() < 0.86 else 0.6
	if antenna.visible:
		# Пока антенна не приварена, без рук она провисает, а в руках чуть дрожит.
		var want := 0.0 if not broken or _held else 0.22 * (1.0 - _done)
		_sag = lerpf(_sag, want, 1.0 - exp(-5.0 * delta))
		var m := Layout.antenna_mount()
		var jitter := (1.0 - _done) * 0.004 if broken and _held else 0.0
		m.basis = Basis(Vector3.RIGHT, _sag + sin(_t * 21.0) * jitter) * Basis(Vector3.BACK, sin(_t * 17.0) * jitter)
		antenna.transform = m
	if torn.visible:
		_swing = maxf(0.25, _swing - delta * 0.15)
		torn.transform = _torn_base * Transform3D(Basis(Vector3.RIGHT, sin(_t * 1.7) * 0.10 * _swing) * Basis(Vector3.BACK, sin(_t * 1.1 + 0.7) * 0.07 * _swing), Vector3.ZERO)


## Короткий сноп искр: при ошибке или когда шов лёг удачно.
func burst(big: bool) -> void:
	Fx.sparks(self, at(Layout.antenna_mount().origin), global_basis * Vector3(1.0, 0.7, 0.0), 60 if big else 22)
