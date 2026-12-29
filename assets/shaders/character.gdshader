shader_type spatial;
// Кожа, ткань и кора персонажей. Положение в позе покоя лежит в UV и UV2.x, поэтому узор
// не «плывёт» при движении. COLOR.a — где ткань красится в цвет игрока.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float scale = 2.2;
uniform float bump = 0.012;
uniform float contrast = 0.55;
uniform float rough : hint_range(0.0, 1.0) = 0.85;
uniform float gloss : hint_range(0.0, 1.0) = 0.25;
uniform vec3 rim_color : source_color = vec3(0.0);
instance uniform vec3 tint : source_color = vec3(1.0);
// Призраки рассыпаются в пыль: 0 — целый, 1 — исчез.
instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

varying vec3 rest;
varying vec3 onrm;

void vertex() {
	rest = vec3(UV, UV2.x);
	onrm = NORMAL;
}

float field(vec3 p, vec3 w) {
	return texture(noise, p.zy).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(onrm)), vec3(3.0));
	w /= w.x + w.y + w.z;
	float a = field(rest * scale, w);
	float b = field(rest * scale * 3.7 + 0.31, w);
	float h = a * 0.65 + b * 0.35;
	if (dissolve > 0.0 && smoothstep(0.25, 0.75, h) < dissolve * 1.04) {
		discard;
	}
	vec3 own = pow(COLOR.rgb, vec3(2.2));
	vec3 base = mix(own, own * tint * 1.7, COLOR.a);
	ALBEDO = base * mix(1.0 - contrast, 1.0 + contrast, h);
	ROUGHNESS = clamp(rough + (h - 0.5) * 0.4, 0.05, 1.0);
	SPECULAR = gloss;
	AO = UV2.y;
	AO_LIGHT_AFFECT = 0.6;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g * bump);
	EMISSION = rim_color * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
