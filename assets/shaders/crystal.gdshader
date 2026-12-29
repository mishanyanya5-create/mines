shader_type spatial;
// Кристаллы: тёмное стекло с плоскими гранями. Свет идёт изнутри, от основания,
// а края граней и прожилки ярче остального.
uniform vec3 deep : source_color = vec3(0.010, 0.060, 0.085);
uniform vec3 glow : source_color = vec3(0.10, 0.62, 0.78);
uniform float power = 1.0;
varying vec3 local;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float lump(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n *= dot(n, VIEW) < 0.0 ? -1.0 : 1.0;
	NORMAL = n;
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	// Прожилки лежат в глубине: сдвигаем точку вдоль взгляда внутрь камня.
	vec3 into = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float veins = 1.0 - abs(lump((local + into * 0.07) * vec3(13.0, 5.0, 13.0)) * 2.0 - 1.0);
	veins = pow(veins, 6.0);
	float base = smoothstep(0.95, -0.1, local.y);
	ALBEDO = deep;
	ROUGHNESS = 0.10;
	SPECULAR = 0.8;
	EMISSION = glow * (0.015 + base * base * 0.16 + veins * (0.05 + base * 0.22) + rim * 0.22) * power;
}
