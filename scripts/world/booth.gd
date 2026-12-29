class_name Booth
extends Node3D
## Будка: свет, экран монитора, часы и табло голосования.

const WARM := preload("res://assets/materials/glow_warm.tres")
const OFF := preload("res://assets/materials/glow_off.tres")

@onready var lamp: OmniLight3D = $Lamp
@onready var porch: SpotLight3D = $PorchLamp
@onready var screen: MeshInstance3D = $Screen
@onready var screen_light: OmniLight3D = $ScreenLight
@onready var clock: Label3D = $Clock
@onready var vote_count: Label3D = $VoteCount
@onready var vote_text: Label3D = $VoteText
@onready var vote_button: MeshInstance3D = $VoteButton

var light_on := true
var power_on := true
var _flicker := 0.0
var _lamp_energy := 0.0
var _porch_energy := 0.0
var _screen_energy := 0.0


func _ready() -> void:
	_lamp_energy = lamp.light_energy
	_porch_energy = porch.light_energy
	_screen_energy = screen_light.light_energy
	_refresh()


## Картинка на мониторе.
func show_screen(tex: Texture2D) -> void:
	if tex == null:
		screen.material_override = null
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(0.85, 0.85, 0.85)
	screen.material_override = m


## Горит ли свет внутри: только он не пускает ночное существо.
func is_lit() -> bool:
	return power_on and light_on


func set_state(power: bool, light: bool) -> void:
	if power != power_on and power:
		_flicker = 0.7
	power_on = power
	light_on = light
	_refresh()


func flicker(seconds: float) -> void:
	_flicker = maxf(_flicker, seconds)


func set_votes(text: String, title: String) -> void:
	vote_count.text = text
	vote_text.text = title


func press_vote() -> void:
	Sfx.play_at("button", vote_button.global_position, -4.0, 15.0)
	var x := Layout.BOOTH_HALF.x - 0.145
	var tw := create_tween()
	tw.tween_property(vote_button, "position:x", x + 0.03, 0.06)
	tw.tween_property(vote_button, "position:x", x, 0.15)


func _process(delta: float) -> void:
	if _flicker > 0.0:
		_flicker -= delta
		if _flicker <= 0.0:
			_refresh()
		else:
			var k := 1.0 if sin(Time.get_ticks_msec() * 0.05) + randf_range(-0.7, 0.7) > -0.2 else 0.12
			lamp.light_energy = _lamp_energy * k
			porch.light_energy = _porch_energy * k


func _refresh() -> void:
	var inside := is_lit()
	lamp.visible = inside
	porch.visible = inside
	lamp.light_energy = _lamp_energy
	porch.light_energy = _porch_energy
	screen_light.visible = power_on
	screen.visible = power_on
	$Bulb.material_override = WARM if inside else OFF
	$PorchBulb.material_override = WARM if inside else OFF
	clock.visible = power_on
