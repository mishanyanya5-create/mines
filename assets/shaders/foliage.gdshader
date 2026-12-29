shader_type spatial;
// Ветки, листья и трава: вырезаны по прозрачности, качаются от ветра.
// COLOR.r — затенение, COLOR.g — насколько сильно качается вершина.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float sway = 0.1;
uniform vec3 tint : source_color = vec3(1.0);
// Задаёт игра: место, где в кустах кто-то шевелится (xyz) и сила (w).
global uniform vec4 rustle;
// Сила ветра: 1 — обычная ночь, больше — буря.
global uniform float wind;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 n = texture(noise, w.xz * 0.03 + TIME * vec2(0.035, 0.02)).rg - 0.5;
	float gust = 0.4 + texture(noise, w.xz * 0.004 + TIME * 0.006).r;
	vec3 push = vec3(n.x, 0.0, n.y) * sway * gust * 3.0 * wind;
	push += vec3(sin(TIME * 5.3 + w.x * 0.7 + w.y), 0.0, cos(TIME * 4.7 + w.z * 0.8 + w.y)) * sway * (wind - 1.0) * 0.16;
	float shake = rustle.w * smoothstep(2.4, 0.6, distance(w, rustle.xyz));
	push += vec3(sin(TIME * 23.0 + w.y * 9.0), sin(TIME * 31.0 + w.x * 7.0) * 0.4, cos(TIME * 27.0 + w.z * 8.0)) * 0.05 * shake;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push * COLOR.g, 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = t.rgb * tint * mix(0.35, 1.25, COLOR.r) * COLOR.b * 2.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = t.rgb * 0.35;
	// Немного поворачиваем нормаль к зрителю: иначе хвоя в луче фонарика остаётся чёрной.
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3(0.0, 0.25, 0.0) + VIEW * 0.75);
}
