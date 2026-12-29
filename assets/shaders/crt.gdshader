shader_type canvas_item;
// Экран компьютера вблизи: лёгкие строки, затемнение по краям и мерцание.

uniform float power : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 q = UV - 0.5;
	vec3 c = texture(TEXTURE, UV).rgb;
	c += texture(TEXTURE, UV + vec2(0.0012, 0.0)).rgb * vec3(0.10, 0.02, 0.0);
	c += texture(TEXTURE, UV - vec2(0.0012, 0.0)).rgb * vec3(0.0, 0.02, 0.10);
	c += vec3(0.012, 0.015, 0.014);
	c *= 0.965 + 0.035 * sin(UV.y * 768.0 * PI);
	c *= 1.0 - pow(abs(q.x) * 2.0, 6.0) * 0.18 - pow(abs(q.y) * 2.0, 6.0) * 0.18;
	c *= 0.985 + 0.015 * sin(TIME * 47.0);
	COLOR = vec4(c, power);
}
