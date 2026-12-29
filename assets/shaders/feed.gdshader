shader_type canvas_item;
// Картинка с камеры тележки: зерно, строки и помехи, которые растут рядом с существом.

uniform float noise : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float t = floor(TIME * 25.0);
	float row = floor(uv.y * 90.0);
	float torn = step(1.0 - noise * 0.30, hash(vec2(row * 0.137 + 3.1, fract(t * 0.0713) * 91.0)));
	uv.x += (hash(vec2(row * 0.71, fract(t * 0.131) * 53.0)) - 0.5) * 0.16 * torn * noise;
	float roll = step(0.965, fract(uv.y * 0.5 + TIME * 0.21)) * noise;
	uv.x += roll * 0.03;
	float ca = 0.0008 + noise * 0.0030;
	vec3 c = vec3(texture(TEXTURE, uv + vec2(ca, 0.0)).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - vec2(ca, 0.0)).b);
	// Матрица камеры вытягивает тени: в темноте видно больше, чем глазом.
	c = pow(c, vec3(0.80)) * 1.25;
	float g = hash(floor(uv * vec2(640.0, 480.0)) * 0.017 + fract(t * 0.317) * 7.0);
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(vec3(l), c, 0.62) * vec3(0.96, 1.02, 0.93);
	c = mix(c, vec3(g), 0.035 + 0.15 * noise * noise + 0.30 * roll);
	c *= 0.93 + 0.07 * sin(uv.y * 480.0 * PI);
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.75;
	COLOR = vec4(mix(c, vec3(0.96, 0.98, 1.0), flash), 1.0);
}
