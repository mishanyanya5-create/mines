shader_type sky;
// Ночное небо со звёздами и луной, днём — бледное, с низким солнцем. day: 0 — ночь, 1 — день.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float day : hint_range(0.0, 1.0) = 0.0;
// Буря: сколько туч и насколько ярка молния.
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float lightning = 0.0;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	vec3 night = mix(vec3(0.017, 0.026, 0.042), vec3(0.0035, 0.006, 0.013), pow(h, 0.45));
	vec3 p = d * 95.0;
	vec3 c = floor(p);
	float r = hash(c);
	if (r > 0.985) {
		float s = smoothstep(0.32, 0.0, length(fract(p) - 0.5));
		night += vec3(0.8, 0.88, 1.0) * s * pow((r - 0.985) / 0.015, 3.0) * 0.55 * smoothstep(0.02, 0.25, h);
	}
	vec2 uv = d.xz / (h + 0.25);
	float cl = texture(noise, uv * 0.11).r * 0.65 + texture(noise, uv * 0.31 + 0.3).r * 0.35;
	float clouds = smoothstep(0.47, 0.72, cl) * smoothstep(0.03, 0.30, h);
	vec3 day_c = mix(vec3(0.60, 0.63, 0.63), vec3(0.24, 0.36, 0.50), pow(h, 0.55));
	day_c = mix(day_c, vec3(0.70, 0.71, 0.70), clouds * 0.85);
	if (LIGHT0_ENABLED) {
		float a = dot(d, LIGHT0_DIRECTION);
		float disc = smoothstep(0.99935, 0.99955, a);
		float sea = texture(noise, d.xy * 2.2).r;
		vec3 moon = vec3(0.92, 0.94, 0.88) * mix(0.55, 1.0, smoothstep(0.38, 0.62, sea)) * disc * 1.6;
		moon += vec3(0.30, 0.38, 0.52) * pow(max(a, 0.0), 220.0) * 0.30 + vec3(0.10, 0.14, 0.22) * pow(max(a, 0.0), 14.0) * 0.12;
		night = mix(night, vec3(0.030, 0.038, 0.052) * (0.4 + 1.6 * pow(max(a, 0.0), 6.0)), clouds * 0.75) + moon * (1.0 - clouds * 0.7);
		day_c += vec3(1.0, 0.86, 0.62) * (pow(max(a, 0.0), 900.0) * 6.0 + pow(max(a, 0.0), 10.0) * 0.25) * (1.0 - clouds * 0.5);
	}
	vec3 c0 = mix(night, day_c, day);
	if (storm > 0.0 || lightning > 0.0) {
		float heavy = texture(noise, uv * 0.07 + 0.17).r * 0.6 + texture(noise, uv * 0.23 + 0.5).r * 0.4;
		float cover = smoothstep(0.02, 0.55, storm * 1.25 - (1.0 - heavy) * 0.45);
		vec3 dark = mix(vec3(0.215, 0.24, 0.26), vec3(0.075, 0.09, 0.105), smoothstep(0.35, 0.72, heavy) * smoothstep(0.0, 0.25, h)) * mix(0.10, 1.0, day);
		c0 = mix(c0, dark, cover);
		// Тучи светятся изнутри пятнами.
		c0 += vec3(0.62, 0.72, 0.95) * lightning * (0.10 + 0.90 * smoothstep(0.40, 0.75, heavy)) * mix(0.35, 1.0, h);
	}
	COLOR = c0;
}
