extends SceneTree
## Создаёт материалы и шрифты в assets/. Их можно править в редакторе.
const T := "res://assets/textures/"
const M := "res://assets/materials/"

func tex(n: String) -> Texture2D: return load(T + n + ".png")

## Цвет детали хранится в вершинах, поэтому один материал годится для разных предметов.
func std(name: String, t: String, scale := 1.0, extra := {}) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if t != "":
		m.albedo_texture = tex(t + "_a")
		m.normal_enabled = true
		m.normal_texture = tex(t + "_n")
		m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.85
	m.metallic_specular = 0.35
	for k: String in extra: m.set(k, extra[k])
	save(m, name)

func save(m: Material, name: String) -> void:
	var err := ResourceSaver.save(m, M + name + ".tres")
	if err != OK: print(name, " ", error_string(err))

func glow(name: String, c: Color, energy: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.4)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	save(m, name)

func foliage(name: String, t: String, sway: float, tint := Color.WHITE) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/foliage.gdshader")
	m.set_shader_parameter("tex", tex(t))
	m.set_shader_parameter("noise", tex("noise"))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("tint", tint)
	save(m, name)

func font(name: String, names: PackedStringArray, weight := 400) -> void:
	var f := SystemFont.new()
	f.font_names = names
	f.font_weight = weight
	f.multichannel_signed_distance_field = false
	f.generate_mipmaps = true
	ResourceSaver.save(f, "res://assets/fonts/" + name + ".tres")

func _init() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/rock.gdshader")
	for p: Array in [["wall_a", "rock_a"], ["wall_n", "rock_n"], ["floor_a", "gravel_a"], ["floor_n", "gravel_n"], ["forest_a", "forest_a"], ["forest_n", "forest_n"], ["noise", "noise"]]:
		m.set_shader_parameter(p[0], tex(p[1]))
	save(m, "ground")
	std("wood", "wood", 0.8)
	std("metal", "rust", 0.7, {"metallic": 0.25, "roughness": 0.62})
	std("steel", "rust", 1.5, {"metallic": 0.35, "roughness": 0.42, "metallic_specular": 0.5, "normal_scale": 0.5})
	std("concrete", "concrete", 0.5, {"roughness": 0.95})
	std("bark", "bark", 0.7, {"roughness": 1.0})
	std("rockprop", "rock", 0.6, {"roughness": 0.95, "uv1_triplanar": true})
	std("plain", "", 1.0, {"roughness": 0.7})
	std("rubber", "", 1.0, {"roughness": 0.95, "metallic_specular": 0.2})
	std("bone", "concrete", 1.2, {"roughness": 0.7, "normal_scale": 0.5})
	std("glass", "", 1.0, {"roughness": 0.08, "metallic_specular": 0.6, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	glow("glow_warm", Color(1.0, 0.72, 0.38), 5.0)
	glow("glow_red", Color(1.0, 0.10, 0.05), 3.0)
	glow("glow_green", Color(0.15, 1.0, 0.35), 2.5)
	glow("glow_eye", Color(1.0, 0.60, 0.10), 5.0)
	glow("glow_off", Color(0.05, 0.05, 0.05), 0.0)
	var cr := ShaderMaterial.new()
	cr.shader = load("res://assets/shaders/crystal.gdshader")
	cr.set_shader_parameter("deep", Color(0.010, 0.060, 0.085))
	cr.set_shader_parameter("glow", Color(0.10, 0.62, 0.78))
	cr.set_shader_parameter("power", 1.0)
	save(cr, "crystal")
	foliage("fir", "fir_branch", 0.05)
	foliage("leaves", "leaves", 0.10)
	foliage("grass", "grass", 0.16)
	var w := ShaderMaterial.new()
	w.shader = load("res://assets/shaders/water.gdshader")
	w.set_shader_parameter("noise", tex("noise"))
	save(w, "water")
	font("title", ["Impact", "Haettenschweiler", "Oswald", "Arial Black", "sans-serif"])
	font("mono", ["Consolas", "Lucida Console", "DejaVu Sans Mono", "Courier New", "monospace"], 500)
	print("материалы готовы")
	quit()
