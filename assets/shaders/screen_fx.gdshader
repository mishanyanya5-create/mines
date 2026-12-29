shader_type canvas_item;
// Поверх картинки игрока: удар, слабость, страх, вспышка камеры, затемнение.

uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform vec2 hurt_dir = vec2(0.0);
uniform float weak : hint_range(0.0, 1.0) = 0.0;
uniform float dread : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float black : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float edge = length(q * vec2(0.88, 1.0));
	float side = clamp(dot(normalize(q + vec2(0.0001)), hurt_dir), 0.0, 1.0);
	float red = hurt * smoothstep(0.35, 1.35, edge + side * 0.5) + weak * smoothstep(0.62, 1.45, edge) * 0.75;
	float dark = dread * smoothstep(0.45, 1.5, edge) * 0.85;
	float grain = (hash(floor(UV * vec2(960.0, 540.0)) * 0.013 + fract(TIME * 3.17) * 11.0) - 0.5) * (0.035 + dread * 0.06);
	vec3 c = vec3(0.30, 0.012, 0.008);
	float a = clamp(red, 0.0, 0.92);
	c = mix(c, vec3(0.0), clamp(dark / max(a + dark, 0.001), 0.0, 1.0));
	a = max(a, dark);
	c += vec3(max(grain, 0.0));
	a = max(a, abs(grain));
	c = mix(c, vec3(0.95, 0.97, 1.0), flash);
	a = max(a, flash);
	c = mix(c, vec3(0.0), black);
	a = max(a, black);
	COLOR = vec4(c, a);
}
