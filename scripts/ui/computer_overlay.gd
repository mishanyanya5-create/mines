class_name ComputerOverlay
extends Control
## Экран компьютера во весь рост у того, кто за ним сидит: рисует его чётко поверх монитора
## и передаёт туда мышь и клавиши.

var game: Game
var _pic: TextureRect
var _mat: ShaderMaterial


func _ready() -> void:
	# Узел уже в дереве: одни якоря сохранили бы нулевой размер, нужны и отступы.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_pic = TextureRect.new()
	_pic.texture = game.computer.screen.get_texture()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/crt.gdshader")
	_pic.material = _mat
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)


func _process(delta: float) -> void:
	var on := game.computer.operating() and game.me.desk_blend > 0.95
	if on != visible:
		visible = on
	if not on:
		return
	var h := size.y * game.computer.monitor_fill()
	_pic.size = Vector2(h * 4.0 / 3.0, h)
	_pic.position = (size - _pic.size) * 0.5
	if int(game.shared[&"tab"]) == 0:
		var turn := Vector2.ZERO
		turn.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		turn.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		if turn != Vector2.ZERO:
			game.computer.aim(turn.x * 1.5 * delta, turn.y * 1.0 * delta)
		# Стрелки крутят фонарь тележки.
		turn.x = float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
		turn.y = float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
		if turn != Vector2.ZERO and game.computer.linked():
			game.power.turn_lamp(turn.x * 1.7 * delta, turn.y * 1.1 * delta)


## Где на экране лежит картинка монитора.
func area() -> Rect2:
	return Rect2(_pic.position, _pic.size)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var k := _pic.size.x / ComputerScreen.W
		var t := Transform2D(0.0, Vector2(k, k), 0.0, _pic.position).affine_inverse()
		game.computer.screen.push_input(event.xformed_by(t), true)
		accept_event()


func _input(event: InputEvent) -> void:
	if not visible or not game.computer.operating():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		leave()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				game.computer.screen.shoot()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3:
				game.computer.screen.set_tab(event.physical_keycode - KEY_1)
				get_viewport().set_input_as_handled()


func leave() -> void:
	Net.to_host("sv_computer", [false])
