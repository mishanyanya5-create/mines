class_name Computer
extends Node
## Компьютер в будке: картинка с камеры, снимки, продажа и магазин.
##
## Снимает и покупает только тот, кто сидит за компьютером (operator). Интернет есть, пока
## тележка с роутером стоит в будке.

signal image_ready(id: int)
signal photo_result(photo: Dictionary)

const FEED_SIZE := Vector2i(640, 480)
const FEED_FOV := 50.0
const MONITOR_FOV := 50.0
## Какую часть высоты окна занимает экран, когда за ним сидят.
const MONITOR_FILL := 0.88

var game: Game
var feed: SubViewport
var feed_camera: Camera3D
var screen: ComputerScreen
## Снимки, пришедшие картинками: номер -> текстура.
var images: Dictionary[int, ImageTexture] = {}

var _jpg: Dictionary[int, PackedByteArray] = {}
var _next_photo := 1
var _last_photo := -100.0
var _feed_timer := 0.0
var _active := false
var _cam_send := 0.0
var _cam_dirty := false
var _capture_id := 0
var _capture_wait := 0
var _local_cooldown := 0.0


func _ready() -> void:
	Net.register(self)
	feed = SubViewport.new()
	feed.name = "Feed"
	feed.size = FEED_SIZE
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	feed.positional_shadow_atlas_size = 1024
	feed.audio_listener_enable_3d = false
	add_child(feed)
	feed_camera = Camera3D.new()
	feed_camera.near = 0.06
	feed_camera.far = 160.0
	feed_camera.fov = FEED_FOV
	feed_camera.environment = game.world.feed_env
	feed_camera.cull_mask = 0xFFFFF & ~World.LAYER_HANDS & ~World.LAYER_HANDS_MINE
	feed.add_child(feed_camera)
	feed_camera.make_current()
	screen = ComputerScreen.new()
	screen.name = "Screen"
	screen.computer = self
	screen.game = game
	add_child(screen)
	game.world.booth.show_screen(screen.get_texture())


func capacity() -> int:
	return Rules.MEMORY_BASE + (Rules.MEMORY_BONUS if game.shared[&"memory_up"] else 0)


func photos() -> Array:
	return game.shared[&"photos"]


## Интернет: роутер лежит в тележке, поэтому она должна стоять в будке.
func online() -> bool:
	return game.shared[&"power"] and game.cart.in_booth()


## Видит ли компьютер камеру: без антенны на вышке нет ни картинки, ни управления.
func linked() -> bool:
	return not game.broken("link")


func operating() -> bool:
	return game.shared[&"operator"] == Net.my_id and Net.my_id != 0


func feed_active() -> bool:
	return _active


# ---------------------------------------------------------------- кто за компьютером

func sv_computer(from: int, on: bool) -> void:
	var p: PlayerInfo = game.players.get(from)
	var now: int = game.shared[&"operator"]
	if on:
		if p and p.alive and now == 0 and game.shared[&"power"] and p.pos.distance_to(Layout.OPERATOR_SPOT) < 4.0:
			game.share(&"operator", from)
	elif now == from:
		game.share(&"operator", 0)


func sv_tab(from: int, tab: int) -> void:
	if game.shared[&"operator"] == from:
		game.share(&"tab", clampi(tab, 0, 2))


## Откуда смотрит сидящий за компьютером: экран занимает почти всё окно.
func monitor_view() -> Transform3D:
	var s := game.world.booth.screen
	var size: Vector2 = (s.mesh as QuadMesh).size
	var dist := size.y / (2.0 * monitor_fill() * tan(deg_to_rad(MONITOR_FOV) * 0.5))
	return Transform3D(Basis(Vector3.UP, PI), s.global_position + Vector3(0, 0, -dist))


func monitor_fill() -> float:
	var win := game.get_viewport().get_visible_rect().size
	return minf(MONITOR_FILL, 0.97 * win.x / (win.y * 4.0 / 3.0))


# ---------------------------------------------------------------- камера

## Поворот камеры оператором: dx, dy — радианы.
func aim(dx: float, dy: float) -> void:
	if not linked():
		return
	var c := game.cart
	c.cam_yaw = clampf(c.cam_yaw - dx / c.zoom, -Cart.PAN_LIMIT, Cart.PAN_LIMIT)
	c.cam_pitch = clampf(c.cam_pitch - dy / c.zoom, Cart.TILT_MIN, Cart.TILT_MAX)
	_cam_dirty = true


func set_zoom(z: float) -> void:
	if not game.shared[&"zoom"] or not linked():
		return
	game.cart.zoom = clampf(z, 1.0, Rules.ZOOM_MAX)
	_cam_dirty = true


func any_cam(from: int, yaw: float, pitch: float, zoom: float) -> void:
	if game.shared[&"operator"] != from:
		return
	game.cart.cam_yaw = clampf(yaw, -Cart.PAN_LIMIT, Cart.PAN_LIMIT)
	game.cart.cam_pitch = clampf(pitch, Cart.TILT_MIN, Cart.TILT_MAX)
	game.cart.zoom = clampf(zoom, 1.0, Rules.ZOOM_MAX if game.shared[&"zoom"] else 1.0)


## Где камера окажется, когда довернётся до заданного угла.
func camera_transform() -> Transform3D:
	var c := game.cart
	return c.global_transform \
		* Transform3D(Basis(Vector3.UP, c.cam_yaw), c.pan.position) \
		* Transform3D(Basis(Vector3.RIGHT, c.cam_pitch), c.tilt.position) \
		* Transform3D(Basis.IDENTITY, c.eye.position)


## Помехи на экране растут, когда существо рядом с тележкой: 0..1.
func interference() -> float:
	return game.creatures.interference(game.cart.global_position)


# ---------------------------------------------------------------- снимок

func cooldown() -> float:
	return clampf(_local_cooldown / Rules.PHOTO_COOLDOWN, 0.0, 1.0)


func request_photo() -> void:
	if _local_cooldown > 0.0:
		return
	if not linked():
		Sfx.play("error", -6.0)
		if game.is_night():
			game.say("Нет связи с камерой.")
		return
	if photos().size() >= capacity():
		Sfx.play("error", -6.0)
		game.say("Память заполнена: продайте или удалите снимки.")
		return
	_local_cooldown = Rules.PHOTO_COOLDOWN
	Net.to_host("sv_photo", [game.cart.cam_yaw, game.cart.cam_pitch, game.cart.zoom])


func sv_photo(from: int, yaw: float, pitch: float, zoom: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if game.shared[&"operator"] != from or not game.shared[&"power"] or not linked() or now - _last_photo < Rules.PHOTO_COOLDOWN * 0.9:
		return
	if photos().size() >= capacity():
		return
	_last_photo = now
	any_cam(from, yaw, pitch, zoom)
	var cam := camera_transform()
	var best := {"value": 0, "dist": 0.0, "kind": -1}
	var close := INF
	for m: Creature in game.creatures.present():
		var seen := m.seen_from(cam, FEED_FOV / game.cart.zoom, float(FEED_SIZE.x) / FEED_SIZE.y)
		if seen <= 0.0:
			continue
		var dist := cam.origin.distance_to(m.chest())
		var eff := dist / (1.0 + (game.cart.zoom - 1.0) * 0.75)
		if m.guise:
			# На снимке — обычный человек.
			continue
		var v := Rules.photo_value(eff, seen, m.kind)
		# Ценнее всего самый дорогой в кадре, а если платить не за что — самый близкий.
		if v > best["value"] or v == best["value"] and v == 0 and eff < close and eff < Rules.PHOTO_RANGE:
			best = {"value": v, "dist": dist, "kind": m.kind}
			close = eff
	var id := _next_photo
	_next_photo += 1
	var photo := {"id": id, "value": best["value"], "dist": best["dist"], "kind": best["kind"], "night": game.shared[&"night"]}
	var list := photos().duplicate()
	list.append(photo)
	game.share(&"photos", list)
	var st: Dictionary = game.shared[&"stats"].duplicate(true)
	st["taken"] = int(st["taken"]) + 1
	if int(photo["value"]) > int(st["best"]):
		st["best"] = photo["value"]
		st["best_id"] = id
	game.share(&"stats", st)
	Net.everyone("cl_flash", [photo])
	game.creatures.host_flash(cam, FEED_FOV / game.cart.zoom, float(FEED_SIZE.x) / FEED_SIZE.y)


func cl_flash(photo: Dictionary) -> void:
	game.cart.fire_flash(photo["dist"] if int(photo["kind"]) >= 0 else game.cart.distance_ahead())
	photo_result.emit(photo)
	if operating() and DisplayServer.get_name() != "headless":
		_capture_id = photo["id"]
		_capture_wait = 3
		game.cart.flash_hold = true
		_active = true
		feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _capture() -> void:
	game.cart.flash_hold = false
	var img := feed.get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)
	var data := img.save_jpg_to_buffer(0.82)
	Net.everyone("any_photo_image", [_capture_id, data])


func any_photo_image(from: int, id: int, data: PackedByteArray) -> void:
	if data.size() > 400_000 or images.size() > 200:
		return
	# Чужой снимок принимаем только от того, кто сидит за компьютером, или от хоста.
	if from != Net.HOST_ID and from != Net.my_id and from != int(game.shared[&"operator"]):
		return
	var img := Image.new()
	if img.load_jpg_from_buffer(data) != OK or img.get_width() > 2048:
		return
	images[id] = ImageTexture.create_from_image(img)
	_jpg[id] = data
	image_ready.emit(id)


## Вошедшему посреди игры — уже сделанные снимки.
func send_images(to: int) -> void:
	for p: Dictionary in photos():
		if _jpg.has(p["id"]):
			Net.to_peer(to, "any_photo_image", [p["id"], _jpg[p["id"]]])


func sv_delete(from: int, id: int) -> void:
	if game.shared[&"operator"] != from:
		return
	game.share(&"photos", photos().filter(func(p: Dictionary) -> bool: return p["id"] != id))


# ---------------------------------------------------------------- деньги

func total() -> int:
	var sum := 0
	for p: Dictionary in photos():
		sum += int(p["value"])
	return sum


func sv_sell(from: int) -> void:
	if game.shared[&"operator"] != from or not online() or photos().is_empty():
		return
	var sum := total()
	var count := photos().size()
	game.share(&"money", int(game.shared[&"money"]) + sum)
	game.share(&"photos", [])
	var st: Dictionary = game.shared[&"stats"].duplicate(true)
	st["sold"] = int(st["sold"]) + count
	st["earned"] = int(st["earned"]) + sum
	game.share(&"stats", st)
	Net.everyone("cl_sold", [count, sum])


func cl_sold(count: int, sum: int) -> void:
	Sfx.play_at("cash", Layout.COMPUTER_SPEAKER, 2.0, 18.0)
	game.said.emit("Снимки проданы: %d шт. за %s. Память очищена." % [count, Rules.money(sum)])


## Почему нельзя заказать, или пустая строка.
func refusal(id: String) -> String:
	var it := Rules.shop_item(id)
	if it.is_empty():
		return "Нет такого товара"
	if it["once"]:
		if id == "memory" and game.shared[&"memory_up"] or id == "zoom" and game.shared[&"zoom"]:
			return "Куплено"
		if game.shared[&"orders"].has(id):
			return "Уже в пути"
	if int(game.shared[&"money"]) < int(it["price"]):
		return "Не хватает денег"
	return ""


func sv_order(from: int, id: String) -> void:
	if game.shared[&"operator"] != from or not online() or refusal(id) != "":
		return
	var price := int(Rules.shop_item(id)["price"])
	game.share(&"money", int(game.shared[&"money"]) - price)
	var orders: Dictionary = game.shared[&"orders"].duplicate()
	orders[id] = int(orders.get(id, 0)) + 1
	game.share(&"orders", orders)
	var st: Dictionary = game.shared[&"stats"].duplicate(true)
	st["spent"] = int(st.get("spent", 0)) + price
	game.share(&"stats", st)
	Net.everyone("cl_ordered", [id])


func cl_ordered(id: String) -> void:
	Sfx.play_at("order", Layout.COMPUTER_SPEAKER, 0.0, 14.0)
	game.said.emit("Заказано: %s. Привезут %s." % [Rules.shop_item(id)["name"], "утром" if game.is_night() else "к началу ночи"])


# ---------------------------------------------------------------- каждый кадр

func _process(delta: float) -> void:
	_local_cooldown = maxf(0.0, _local_cooldown - delta)
	if _cam_dirty and operating():
		_cam_send -= delta
		if _cam_send <= 0.0:
			_cam_send = 0.07
			_cam_dirty = false
			Net.to_all("any_cam", [game.cart.cam_yaw, game.cart.cam_pitch, game.cart.zoom])
	feed_camera.global_transform = game.cart.eye.global_transform
	feed_camera.fov = lerpf(feed_camera.fov, FEED_FOV / game.cart.zoom, 1.0 - exp(-10.0 * delta))
	_update_feed(delta)
	if _capture_wait > 0:
		_capture_wait -= 1
		if _capture_wait == 0:
			_capture()


## Картинку рисуем не чаще, чем нужно: оператору — 30 кадров, тем, кто рядом, — 8.
func _update_feed(delta: float) -> void:
	if _capture_wait > 0:
		return
	var near := game.me.camera.global_position.distance_to(Layout.DESK + Vector3.UP) < 7.0
	var wanted: bool = game.shared[&"power"] and linked() and game.shared[&"tab"] == 0 and (operating() or near)
	if not wanted or DisplayServer.get_name() == "headless":
		_active = false
		feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_active = true
	game.world.tune_environment(game.world.feed_env, feed_camera.global_position)
	_feed_timer -= delta
	if _feed_timer <= 0.0:
		_feed_timer = 1.0 / (30.0 if operating() else 8.0)
		feed.render_target_update_mode = SubViewport.UPDATE_ONCE
