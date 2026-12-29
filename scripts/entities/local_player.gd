class_name LocalPlayer
extends CharacterBody3D
## Игрок за этим компьютером: ходьба, взгляд, вещи в руках, толкание тележки, наблюдение после смерти.

const WALK := 3.2
const RUN := 5.3
const CROUCH := 1.7
const GRAVITY := 16.0
const JUMP := 4.7
const EYE_STAND := 1.64
const EYE_LOW := 1.0
const REACH := 2.6
const STAMINA_SECONDS := 6.5
const SEND_RATE := 18.0
## Скример: сколько он длится и сколько из этого игрок не управляет взглядом.
const SCARE_SECONDS := 1.6
const SCARE_FREE := 0.55

var game: Game
var info: PlayerInfo

var yaw := 0.0
var pitch := 0.0
var crouching := false
var running := false
var stamina := 1.0
var tired := false
## Открыт компьютер, меню или итоги: ходить и смотреть нельзя.
var busy := false
## Сидит за компьютером: камера придвинута к монитору.
var at_desk := false
## 0..1 — насколько камера уже у монитора.
var desk_blend := 0.0
## 0 — тележка отпущена, 1 — толкаем сзади, -1 — спереди.
var pushing := 0
var light_on := false
var held := PlayerInfo.HAND_EMPTY
var target: Interactable = null
var reload_left := 0.0
var hold_progress := 0.0
var spectating := 0

## Управление для автоматических проверок: {move, run, crouch, jump, use}.
var autopilot := {}

var camera: Camera3D
var hands: PlayerHands
var flashlight: SpotLight3D

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _eye := EYE_STAND
var _prev := Vector3.ZERO
var _curr := Vector3.ZERO
var _bob := 0.0
var _bob_k := 0.0
var _stride := 0.0
var _air_time := 0.0
var _send := 0.0
var _shake := 0.0
var _kick := 0.0
var _roll := 0.0
var _death_t := -1.0
var _light_basis := Basis()
var _use_latch := false
var _spectate_yaw := 0.0
var _mouse_ms := 0
var _spectate_pitch := -0.2
var _scare_t := 0.0
## Чем занят руками у места ремонта: &"panel", &"antenna", &"saw" или пусто.
var task := &""
## Насколько корпус подался вслед за пилой.
var lean := Vector3.ZERO
var _lean := Vector3.ZERO
## Плавный переход к рабочему месту: откуда ещё едет камера и куда поворачивается взгляд.
var _slide := Vector3.ZERO
var _turn_t := 0.0
var _turn := Vector2.ZERO
var _flicker := 0.0
## Правая кнопка зажата у фонаря тележки: мышь крутит его, а не голову.
var turning_lamp := false
var _scare_by: Creature = null
## Во время скримера морду существа видно даже в полной темноте.
var _scare_light: SpotLight3D
var _sway := Vector2.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.32
	_capsule.height = 1.76
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.88
	add_child(_shape)
	camera = Camera3D.new()
	camera.near = 0.04
	camera.far = 260.0
	camera.top_level = true
	add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.95, 0.84)
	flashlight.light_energy = 16.0
	flashlight.spot_range = 36.0
	flashlight.spot_angle = 33.0
	flashlight.spot_attenuation = 0.8
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.03
	flashlight.light_projector = load("res://assets/textures/cookie.png")
	flashlight.light_volumetric_fog_energy = 0.28
	# Свои руки у самой лампы: их освещает отдельный слабый свет, иначе они выгорают добела.
	flashlight.light_cull_mask = 0xFFFFF & ~(World.LAYER_HANDS | World.LAYER_HANDS_MINE)
	flashlight.top_level = true
	flashlight.visible = false
	add_child(flashlight)
	_scare_light = SpotLight3D.new()
	_scare_light.light_color = Color(0.78, 0.92, 1.0)
	_scare_light.spot_range = 9.0
	_scare_light.spot_angle = 34.0
	_scare_light.spot_attenuation = 0.6
	_scare_light.light_volumetric_fog_energy = 0.0
	_scare_light.light_cull_mask = 0xFFFFF & ~(World.LAYER_HANDS | World.LAYER_HANDS_MINE)
	_scare_light.visible = false
	# Чуть выше и правее глаз: иначе морда выглядит плоской.
	_scare_light.position = Vector3(0.28, 0.34, 0.05)
	_scare_light.rotation = Vector3(-0.12, 0.09, 0.0)
	camera.add_child(_scare_light)
	hands = PlayerHands.new()
	hands.player = self
	camera.add_child(hands)
	teleport(global_position, yaw)


func teleport(p: Vector3, face := 0.0) -> void:
	global_position = p
	_prev = p
	_curr = p
	velocity = Vector3.ZERO
	yaw = face
	reset_physics_interpolation()


func head() -> Vector3:
	return camera.global_position


func can_act() -> bool:
	return info.alive and not busy and task == &"" and _scare_t <= SCARE_FREE


## Встать к месту ремонта. spot — куда встать (INF — остаться), face и tilt — куда смотреть.
func begin_task(kind: StringName, spot := Vector3.INF, face := 0.0, tilt := 0.0) -> void:
	task = kind
	held = PlayerInfo.HAND_EMPTY
	crouching = false
	lean = Vector3.ZERO
	_use_latch = true
	if not spot.is_finite():
		return
	var from := global_position
	var at := Vector3(spot.x, _ground_y(spot + Vector3.UP * 0.5), spot.z)
	teleport(at, yaw)
	_slide = from - at
	_turn_t = 0.5
	_turn = Vector2(tilt, face)


## Работа кончилась или её пришлось бросить.
func end_task() -> void:
	task = &""
	lean = Vector3.ZERO
	_use_latch = true


## Бросить работу: сам отошёл, ударили или погиб.
func leave_task() -> void:
	match task:
		&"panel": game.panels.leave()
		&"antenna": game.antenna.leave()
		&"saw": game.sawing.leave()


## Сесть за компьютер или встать.
func sit(on: bool) -> void:
	if on == at_desk:
		return
	at_desk = on
	if on:
		held = PlayerInfo.HAND_EMPTY
		light_on = false
		teleport(Layout.OPERATOR_SPOT, PI)
		pitch = -0.25


## Взгляд строго вдоль камеры.
func look_dir() -> Vector3:
	return -camera.global_basis.z


# ---------------------------------------------------------------- ввод

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		UiStyle.recapture_mouse.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	# Мышь давно молчит, а кнопку нажали: на всякий случай захватываем её заново.
	if event is InputEventMouseButton and event.pressed and Time.get_ticks_msec() - _mouse_ms > 1500:
		_mouse_ms = Time.get_ticks_msec()
		UiStyle.recapture_mouse()
	if event is InputEventMouseMotion and UiStyle.mouse_captured:
		_mouse_ms = Time.get_ticks_msec()
		var k := 0.0022 * Settings.mouse_sensitivity
		var d: Vector2 = event.screen_relative * k
		if not info.alive:
			_spectate_yaw -= d.x
			_spectate_pitch = clampf(_spectate_pitch - d.y, -1.2, 0.9)
		elif not busy and _scare_t <= SCARE_FREE:
			if task == &"saw":
				game.sawing.on_mouse(d)
			elif turning_lamp:
				game.power.turn_lamp(d.x, d.y)
			else:
				yaw = wrapf(yaw - d.x, -PI, PI)
				pitch = clampf(pitch - d.y, -1.5, 1.5)
				_sway += Vector2(d.x, d.y)
		return
	if busy:
		return
	if not info.alive:
		if event.is_action_pressed("fire"):
			game.spectate_next(1)
		elif event.is_action_pressed("alt_fire"):
			game.spectate_next(-1)
		return
	if event.is_action_pressed("flashlight"):
		toggle_light()
	elif task != &"":
		if event.is_action_pressed("fire"):
			if task == &"antenna":
				game.antenna.press()
			elif task == &"saw":
				game.sawing.press()
	elif event.is_action_pressed("slot_1"):
		select(PlayerInfo.HAND_LIGHT)
	elif event.is_action_pressed("slot_2"):
		select(PlayerInfo.HAND_GUN)
	elif event.is_action_pressed("slot_3"):
		select(PlayerInfo.HAND_TRAP)
	elif event.is_action_pressed("slot_4"):
		select(PlayerInfo.HAND_TOOLS)
	elif event.is_action_pressed("reload"):
		start_reload()
	elif event.is_action_pressed("drop"):
		drop_held()
	elif event.is_action_pressed("fire"):
		use_held()
	elif event is InputEventMouseButton and event.pressed and pushing == 0:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(1)


func _cycle(dir: int) -> void:
	var slot := held
	for i in 5:
		slot = wrapi(slot + dir, 0, 5)
		if slot == 0 or owns(slot):
			break
	select(slot, true)


func owns(slot: int) -> bool:
	match slot:
		PlayerInfo.HAND_LIGHT: return info.flashlight
		PlayerInfo.HAND_GUN: return info.shotgun
		PlayerInfo.HAND_TRAP: return info.traps > 0
		PlayerInfo.HAND_TOOLS: return info.tools
	return true


func select(slot: int, exact := false) -> void:
	if pushing != 0 or reload_left > 0.0:
		return
	if not exact and slot == held:
		slot = PlayerInfo.HAND_EMPTY
	if not owns(slot):
		return
	if slot != held:
		Sfx.play("equip", -10.0, 0.08)
	held = slot


func toggle_light() -> void:
	if not info.flashlight:
		game.say("Нет фонарика: возьмите его в будке на стене.")
		return
	light_on = not light_on
	Sfx.play("click", -6.0, 0.04)


func start_reload() -> void:
	if held != PlayerInfo.HAND_GUN or reload_left > 0.0 or info.loaded >= 2:
		return
	if info.shells <= 0:
		game.say("Патроны кончились.")
		return
	reload_left = Rules.RELOAD_SECONDS
	hands.reload()
	Sfx.play("gun_open", -4.0)


func use_held() -> void:
	if pushing != 0:
		return
	match held:
		PlayerInfo.HAND_GUN:
			if reload_left > 0.0:
				return
			if info.loaded <= 0:
				Sfx.play("gun_empty", -4.0)
				start_reload()
				return
			game.items.shoot(camera.global_position, look_dir())
			hands.recoil()
			_kick = 0.075
			shake(0.35)
		PlayerInfo.HAND_TRAP:
			var spot := hands.trap_spot()
			if spot.is_empty():
				game.say("Капкан ставится на ровное место перед собой.")
			else:
				Net.to_host("sv_place_trap", [spot["pos"], yaw])
		PlayerInfo.HAND_TOOLS:
			game.say("Подойдите с набором к поломке и нажмите E.")


func drop_held() -> void:
	if held == PlayerInfo.HAND_EMPTY or pushing != 0:
		return
	Net.to_host("sv_drop", [held, _curr + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.7])


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Скример: взгляд рывком поворачивается к существу, камера трясётся, кровь стынет.
func scare(by: Creature) -> void:
	_scare_by = by
	_scare_t = SCARE_SECONDS
	desk_blend = minf(desk_blend, 0.5)
	shake(2.2)
	Sfx.play("scare", 3.0)


## Фонарик мигает столько секунд.
func flicker(sec: float) -> void:
	_flicker = maxf(_flicker, sec)


func is_scared() -> bool:
	return _scare_t > SCARE_FREE


func _look_at_scare(delta: float) -> void:
	_scare_light.visible = _scare_t > 0.0
	if _scare_t <= 0.0:
		return
	_scare_t -= delta
	# Свет бьётся, как неисправная лампа, и гаснет вместе с испугом.
	_scare_light.light_energy = 4.6 * smoothstep(0.0, SCARE_FREE, _scare_t) * (1.0 if fmod(_scare_t, 0.13) > 0.035 else 0.25)
	if _scare_t <= SCARE_FREE or _scare_by == null or not _scare_by.active:
		return
	_scare_by.rig.open_jaw(1.0)
	var d := _scare_by.head() - (global_position + Vector3.UP * _eye)
	var k := 1.0 - exp(-19.0 * delta)
	yaw = lerp_angle(yaw, atan2(-d.x, -d.z), k)
	pitch = lerpf(pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, 1.2), k)


# ---------------------------------------------------------------- тележка

func grab(side: int) -> void:
	pushing = side
	held = PlayerInfo.HAND_EMPTY
	crouching = false
	var c := game.cart
	yaw = c.global_rotation.y + (0.0 if side > 0 else PI)


func let_go() -> void:
	if pushing == 0:
		return
	pushing = 0
	game.cart.release()
	_curr = global_position
	_prev = _curr


func _push_cart(delta: float) -> void:
	var c := game.cart
	var throttle := clampf(_move_input().y, -1.0, 1.0) if can_act() else 0.0
	var fast := _pressed("run") and stamina > 0.0 and not tired and absf(throttle) > 0.1
	running = fast
	_spend_stamina(delta, fast and throttle != 0.0)
	var before := c.global_position
	c.push(throttle * pushing, yaw + (0.0 if pushing > 0 else PI), fast, delta)
	var want := c.handle(pushing)
	want.y = _ground_y(want)
	var from := global_position
	# Сами мы сквозь стены не проходим, даже держась за тележку.
	from.y = want.y
	global_position = from
	var step := want - from
	if step.length() > 0.001 and test_move(global_transform.translated(Vector3.UP * 0.25), step):
		var hit := move_and_collide(step, false, 0.01)
		if hit:
			move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	else:
		global_position = want
	_prev = global_position
	_curr = global_position
	velocity = Vector3.ZERO
	var moved := before.distance_to(c.global_position)
	_steps(moved, 0.75)
	_bob_k = move_toward(_bob_k, 0.6 if moved > 0.001 else 0.0, delta * 5.0)
	if global_position.distance_to(want) > 1.1:
		Net.to_host("sv_release")
		game.cart_released(true)
	if c.blocked_by_rails:
		game.say("В шахту тележка едет только по рельсам: заведите её на начало пути.")


func _ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.6, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"].y + 0.01 if hit else p.y


# ---------------------------------------------------------------- движение

func _pressed(action: String) -> bool:
	if not autopilot.is_empty():
		return bool(autopilot.get(action, false))
	return Input.is_action_pressed(action)


func _move_input() -> Vector2:
	if not autopilot.is_empty():
		return autopilot.get("move", Vector2.ZERO)
	return Input.get_vector("move_left", "move_right", "move_back", "move_forward")


func _spend_stamina(delta: float, spend: bool) -> void:
	if spend:
		stamina -= delta / STAMINA_SECONDS
		if stamina <= 0.0:
			stamina = 0.0
			tired = true
			Sfx.play("breath", -8.0, 0.05)
	else:
		stamina = minf(1.0, stamina + delta / (STAMINA_SECONDS * 1.5))
		if stamina > 0.35:
			tired = false


func _physics_process(delta: float) -> void:
	if game == null or not info.alive or pushing != 0:
		return
	_prev = _curr
	var move := _move_input() if can_act() else Vector2.ZERO
	var want_crouch := can_act() and _pressed("crouch")
	if want_crouch:
		crouching = true
	elif crouching and not _blocked_above():
		crouching = false
	running = can_act() and _pressed("run") and move.y > 0.1 and not crouching and not tired
	_spend_stamina(delta, running and velocity.length() > 1.0)
	var top := CROUCH if crouching else (RUN if running else WALK)
	if global_position.y < _water_level():
		top *= 0.7
	var dir := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, -move.y).limit_length(1.0)
	var flat := Vector2(velocity.x, velocity.z)
	flat = flat.move_toward(Vector2(dir.x, dir.z) * top, (26.0 if is_on_floor() else 5.0) * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	if is_on_floor():
		if _air_time > 0.35:
			_land(_air_time)
		_air_time = 0.0
		if can_act() and _pressed("jump") and not crouching:
			velocity.y = JUMP
			Sfx.play("jump", -12.0, 0.08)
	else:
		_air_time += delta
		velocity.y -= GRAVITY * delta
	_capsule.height = move_toward(_capsule.height, 1.05 if crouching else 1.76, delta * 4.5)
	_shape.position.y = _capsule.height * 0.5
	move_and_slide()
	# Страховка: если провалились сквозь мир, возвращаемся в будку.
	if global_position.y < -60.0:
		teleport(Layout.SPAWNS[0])
	_curr = global_position
	var v := Vector2(velocity.x, velocity.z).length()
	_bob_k = move_toward(_bob_k, clampf(v / WALK, 0.0, 1.5) if is_on_floor() else 0.0, delta * 6.0)
	if is_on_floor():
		_steps(v * delta, 0.62 if crouching else 1.0)


func _water_level() -> float:
	var c := Vector3(-96, -23.24, -206.7)
	return c.y - 0.12 if Vector2(global_position.x - c.x, global_position.z - c.z).length() < 12.0 else -999.0


func _blocked_above() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 1.82, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _land(t: float) -> void:
	Footsteps.play(global_position, 2.0)
	_kick = -minf(t * 0.06, 0.06)


func _steps(dist: float, loud: float) -> void:
	_stride += dist
	_bob += dist
	if _stride > (2.1 if running else 1.55):
		_stride = 0.0
		Footsteps.play(global_position, linear_to_db(loud) - (0.0 if running else 6.0), self == game.me)


func _flags() -> int:
	var f := 0
	if crouching: f |= PlayerInfo.CROUCH
	if running: f |= PlayerInfo.RUN
	if light_on: f |= PlayerInfo.LIGHT
	if _air_time > 0.1: f |= PlayerInfo.AIR
	if pushing != 0: f |= PlayerInfo.PUSH
	if game.shared["operator"] == info.id: f |= PlayerInfo.DESK
	if task != &"": f |= PlayerInfo.BUSY
	return f


# ---------------------------------------------------------------- каждый кадр

func _process(delta: float) -> void:
	if game == null:
		return
	if not info.alive:
		_spectate(delta)
		return
	_death_t = -1.0
	if pushing != 0:
		_push_cart(delta)
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			Net.to_host("sv_reload")
			Sfx.play("gun_close", -3.0)
	if not owns(held):
		held = PlayerInfo.HAND_EMPTY
	if not info.flashlight:
		light_on = false
	_look_at_scare(delta)
	if _turn_t > 0.0:
		_turn_t -= delta
		pitch = lerpf(pitch, _turn.x, 1.0 - exp(-11.0 * delta))
		yaw = lerp_angle(yaw, _turn.y, 1.0 - exp(-11.0 * delta))
	_update_camera(delta)
	_update_target(delta)
	info.pos = global_position
	info.yaw = yaw
	info.pitch = pitch
	info.held = held
	info.flags = _flags()
	info.speed = Vector2(velocity.x, velocity.z).length() if pushing == 0 else absf(game.cart.speed)
	_send -= delta
	if _send <= 0.0:
		_send = 1.0 / SEND_RATE
		Net.to_all("any_move", [global_position, snappedf(yaw, 0.001), snappedf(pitch, 0.001), info.flags, held])


## Угол обзора из настроек. На очень широком окне уменьшается, чтобы края не растягивало.
func view_fov() -> float:
	var win := camera.get_viewport().get_visible_rect().size
	var limit := rad_to_deg(2.0 * atan(tan(deg_to_rad(122.0) * 0.5) * win.y / maxf(win.x, 1.0)))
	return minf(Settings.fov, limit)


func _update_camera(delta: float) -> void:
	_eye = move_toward(_eye, EYE_LOW if crouching else EYE_STAND, delta * 3.2)
	_slide = _slide.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
	_lean = _lean.lerp(lean, 1.0 - exp(-12.0 * delta))
	var pos := _prev.lerp(_curr, Engine.get_physics_interpolation_fraction()) if pushing == 0 else global_position
	pos += _slide + _lean
	var step := _bob * TAU / (4.2 if running else 3.1)
	var up := absf(sin(step)) * 0.045 * _bob_k - 0.02 * _bob_k
	var side := cos(step) * 0.022 * _bob_k
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * delta))
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 0.05
	_roll = lerpf(_roll, -_move_input().x * 0.012 if can_act() else 0.0, 1.0 - exp(-8.0 * delta))
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(pitch + _kick, -1.54, 1.54))
	camera.global_transform = Transform3D(b * Basis(Vector3.BACK, _roll + side * 0.25 + jitter.z), pos + Vector3.UP * (_eye + up) + b.x * side + jitter)
	var fov := view_fov() + (5.0 if running and _bob_k > 0.9 else 0.0)
	if is_scared():
		fov *= 0.55
	camera.fov = lerpf(camera.fov, fov, 1.0 - exp(-7.0 * delta))
	desk_blend = move_toward(desk_blend, 1.0 if at_desk else 0.0, delta * (2.6 if _scare_t <= 0.0 else 7.0))
	if desk_blend > 0.0:
		var e := smoothstep(0.0, 1.0, desk_blend)
		var look := game.computer.monitor_view()
		camera.global_transform = Transform3D(Basis(camera.global_basis.get_rotation_quaternion().slerp(look.basis.get_rotation_quaternion(), e)), camera.global_position.lerp(look.origin, e))
		camera.fov = lerpf(view_fov(), Computer.MONITOR_FOV, e)
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	hands.sway = _sway
	hands.bob = Vector2(cos(step) * _bob_k, absf(sin(step)) * _bob_k)
	# Луч фонарика чуть отстаёт от взгляда.
	_flicker -= delta
	flashlight.visible = light_on and (_flicker <= 0.0 or fmod(_flicker, 0.12) > 0.075)
	if light_on:
		_light_basis = Basis(_light_basis.get_rotation_quaternion().slerp(camera.global_basis.get_rotation_quaternion(), 1.0 - exp(-16.0 * delta)))
		flashlight.global_transform = Transform3D(_light_basis, camera.global_transform * Vector3(0.20, -0.22, -0.15))
	else:
		_light_basis = camera.global_basis


func _update_target(delta: float) -> void:
	target = null
	if can_act() and pushing == 0:
		var from := camera.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + look_dir() * REACH, 1 | 8)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit["collider"] is Interactable:
			target = hit["collider"]
	turning_lamp = can_act() and _pressed("alt_fire") and (pushing != 0 or target != null and target.action == &"cart_lamp"
		or turning_lamp and global_position.distance_to(game.cart.global_position) < 2.8)
	var down := _pressed("interact")
	if task != &"" and not busy:
		# У антенны и пилы та же клавиша — отойти.
		hold_progress = 0.0
		if down and not _use_latch:
			leave_task()
		_use_latch = down
		return
	if not down or not can_act():
		# Клавишу, нажатую ещё в меню или за компьютером, надо сначала отпустить.
		_use_latch = down
		hold_progress = 0.0
		return
	if pushing != 0:
		if not _use_latch:
			_use_latch = true
			Net.to_host("sv_release")
			game.cart_released(true)
		return
	if target == null or _use_latch:
		hold_progress = 0.0
		return
	var a := game.interactions.describe(target)
	if not a.get("ok", false):
		if not _use_latch and a.has("why"):
			game.say(a["why"])
		_use_latch = true
		return
	var hold: float = a.get("hold", 0.0)
	if hold > 0.0:
		if hold_progress == 0.0:
			game.interactions.begin(target)
		hold_progress += delta / hold
		if hold_progress < 1.0:
			return
	hold_progress = 0.0
	_use_latch = true
	game.interactions.perform(target)


# ---------------------------------------------------------------- смерть

func die() -> void:
	leave_task()
	let_go()
	at_desk = false
	desk_blend = 0.0
	_death_t = 0.0
	light_on = false
	flashlight.visible = false
	held = PlayerInfo.HAND_EMPTY
	reload_left = 0.0
	_shape.disabled = true
	shake(0.8)


func revive(p: Vector3) -> void:
	_shape.disabled = false
	_death_t = -1.0
	pitch = 0.0
	stamina = 1.0
	tired = false
	hands.visible = true
	teleport(p, PI)


func _spectate(delta: float) -> void:
	hands.visible = false
	flashlight.visible = false
	if _death_t >= 0.0 and _death_t < 3.2:
		# Падаем на бок и смотрим, что происходит.
		_death_t += delta
		var k := 1.0 - pow(1.0 - minf(_death_t / 0.55, 1.0), 2.0)
		_shake = move_toward(_shake, 0.0, delta)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lerpf(pitch, 0.12, k)) * Basis(Vector3.BACK, 1.25 * k)
		camera.global_transform = Transform3D(b, _curr + Vector3.UP * lerpf(_eye, 0.22, k))
		return
	_death_t = 99.0
	var p: PlayerInfo = game.players.get(spectating)
	if p == null or not p.alive:
		game.spectate_next(1)
		p = game.players.get(spectating)
	if p == null or not p.alive:
		return
	var center := p.avatar.head_position() if p.avatar else p.head()
	var b := Basis(Vector3.UP, _spectate_yaw) * Basis(Vector3.RIGHT, _spectate_pitch)
	var back := b.z
	var dist := 2.3
	var q := PhysicsRayQueryParameters3D.create(center, center + back * (dist + 0.25), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		dist = maxf(0.25, center.distance_to(hit["position"]) - 0.25)
	var want := center + back * dist + Vector3.UP * 0.12
	var from := camera.global_position
	camera.global_position = want if from.distance_to(want) > 8.0 else from.lerp(want, 1.0 - exp(-14.0 * delta))
	camera.global_basis = b
	camera.fov = view_fov()
