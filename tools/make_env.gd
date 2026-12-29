extends SceneTree
## Окружения: ночь, день и шахта -> assets/env/*.tres. Их удобно подкручивать в редакторе.
func _init() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/sky.gdshader")
	mat.set_shader_parameter("noise", load("res://assets/textures/noise.png"))
	var night := base()
	night.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	night.sky = sky
	night.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	night.ambient_light_color = Color(0.36, 0.48, 0.72)
	night.ambient_light_energy = 0.16
	night.fog_enabled = true
	night.fog_light_color = Color(0.045, 0.062, 0.088)
	night.fog_density = 0.016
	night.fog_sky_affect = 0.35
	night.fog_height = 2.0
	night.fog_height_density = 0.06
	night.volumetric_fog_enabled = true
	night.volumetric_fog_density = 0.011
	night.volumetric_fog_albedo = Color(0.72, 0.80, 0.90)
	night.volumetric_fog_length = 55.0
	night.volumetric_fog_ambient_inject = 0.0
	night.volumetric_fog_sky_affect = 0.0
	save(night, "night")
	var day: Environment = night.duplicate(true)
	(day.sky.sky_material as ShaderMaterial).set_shader_parameter("day", 1.0)
	day.ambient_light_color = Color(0.68, 0.74, 0.82)
	day.ambient_light_energy = 0.75
	day.fog_light_color = Color(0.56, 0.60, 0.62)
	day.fog_density = 0.007
	day.fog_sky_affect = 0.25
	day.fog_height_density = 0.02
	day.volumetric_fog_density = 0.007
	day.volumetric_fog_albedo = Color(0.9, 0.92, 0.95)
	save(day, "day")
	var mine := base()
	mine.background_mode = Environment.BG_COLOR
	mine.background_color = Color.BLACK
	mine.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	mine.ambient_light_color = Color(0.50, 0.54, 0.60)
	mine.ambient_light_energy = 0.022
	mine.fog_enabled = true
	mine.fog_light_color = Color(0.010, 0.011, 0.012)
	mine.fog_density = 0.022
	mine.volumetric_fog_enabled = true
	mine.volumetric_fog_density = 0.0085
	mine.volumetric_fog_albedo = Color(0.80, 0.76, 0.70)
	mine.volumetric_fog_length = 40.0
	mine.volumetric_fog_ambient_inject = 0.0
	save(mine, "mine")
	quit()

func base() -> Environment:
	var e := Environment.new()
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_strength = 0.95
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 0.92
	return e

func save(e: Environment, n: String) -> void:
	print(n, " ", error_string(ResourceSaver.save(e, "res://assets/env/%s.tres" % n)))
