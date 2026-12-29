shader_type spatial;
// Стены шахты и скалы. Текстура накладывается по трём осям мира, поэтому развёртка не нужна.
// COLOR.r — затенение в углах, COLOR.g — сырость, COLOR.b — «здесь грунт, а не камень»,
// COLOR.a — лесная подстилка вместо гравия (только на поверхности).
uniform sampler2D wall_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float wall_scale = 0.27;
uniform float floor_scale = 0.42;
uniform float bump = 1.35;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 unpack(vec3 t) { return vec3((t.xy * 2.0 - 1.0) * bump, 1.0); }

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	float big = texture(noise, wpos.xz * 0.045 + wpos.y * 0.03).r;
	float ground = smoothstep(0.62, 0.80, n.y + (big - 0.5) * 0.35) * smoothstep(0.0, 0.25, COLOR.b + 0.15);
	vec3 col = vec3(0.0);
	vec3 nrm = vec3(0.0);
	if (ground < 0.99) {
		if (w.x > 0.03) {
			vec2 uv = vec2(wpos.z, -wpos.y) * wall_scale;
			vec3 t = unpack(texture(wall_n, uv).rgb);
			col += texture(wall_a, uv).rgb * mix(0.62, 1.32, texture(noise, uv * 0.31).r) * w.x;
			nrm += vec3(n.x, n.y - t.y, n.z + t.x) * w.x;
		}
		if (w.z > 0.03) {
			vec2 uv = vec2(wpos.x, -wpos.y) * wall_scale + 0.37;
			vec3 t = unpack(texture(wall_n, uv).rgb);
			col += texture(wall_a, uv).rgb * mix(0.62, 1.32, texture(noise, uv * 0.31).r) * w.z;
			nrm += vec3(n.x + t.x, n.y - t.y, n.z) * w.z;
		}
		if (w.y > 0.03) {
			vec2 uv = wpos.xz * wall_scale + 0.71;
			vec3 t = unpack(texture(wall_n, uv).rgb);
			col += texture(wall_a, uv).rgb * mix(0.62, 1.32, texture(noise, uv * 0.31).r) * w.y;
			nrm += vec3(n.x + t.x, n.y, n.z - t.y) * w.y;
		}
	}
	if (ground > 0.01) {
		vec2 uv = wpos.xz * floor_scale;
		vec3 gc = vec3(0.0);
		vec3 gn = vec3(0.0);
		float forest = smoothstep(0.35, 0.65, COLOR.a + (big - 0.5) * 0.7 * step(0.02, COLOR.a));
		if (forest < 0.99) {
			gc = texture(floor_a, uv).rgb * mix(0.75, 1.15, texture(floor_a, uv * 0.23).g * 3.0) * (1.0 - forest);
			gn = unpack(texture(floor_n, uv).rgb) * (1.0 - forest);
		}
		if (forest > 0.01) {
			uv = wpos.xz * 0.33;
			gc += texture(forest_a, uv).rgb * mix(0.7, 1.5, texture(forest_a, uv * 0.17).g * 4.0) * forest;
			gn += unpack(texture(forest_n, uv).rgb) * forest;
		}
		col = mix(col, gc, ground);
		nrm = mix(nrm, vec3(n.x + gn.x, n.y, n.z - gn.y), ground);
	}
	float wet = COLOR.g * smoothstep(0.35, 0.65, big + COLOR.g * 0.3);
	col *= mix(1.0, 0.55, wet) * mix(0.8, 1.15, big);
	ALBEDO = col * tint * mix(0.45, 1.0, COLOR.r);
	ROUGHNESS = mix(0.93, 0.42, wet);
	SPECULAR = mix(0.25, 0.38, wet);
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nrm), 0.0)).xyz);
}
