shader_type spatial;
// Стоячая вода в затопленном забое.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(noise, w.xz * 0.11 + TIME * 0.007).rg;
	vec2 b = texture(noise, w.zx * 0.19 - TIME * 0.009).rg;
	vec3 n = normalize(vec3((a.x + b.x - 1.0) * 0.16, 1.0, (a.y + b.y - 1.0) * 0.16));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.012, 0.018, 0.016);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = mix(0.72, 0.96, f);
}
