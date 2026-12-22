// Fondo del inicio y de la votación: foto con paneo lento, oscurecida para que se lea lo
// de adelante, y luces desenfocadas que suben.
shader_type canvas_item;
uniform sampler2D photo_a : filter_linear, repeat_disable;
uniform sampler2D photo_b : filter_linear, repeat_disable;
uniform float mix_ab = 1.0;
uniform float soft = 0.0; // desenfoque, en fracción del ancho
uniform float aspect = 1.777;

vec3 pick(sampler2D t, vec2 uv) {
	if (soft <= 0.0) {
		return texture(t, uv).rgb;
	}
	vec3 s = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float a = float(i) * 2.39996;
		float r = soft * sqrt((float(i) + 0.5) / 24.0);
		s += texture(t, uv + vec2(cos(a), sin(a) * 1.777) * r).rgb;
	}
	return s / 24.0;
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.21);
}

void fragment() {
	vec2 uv = (UV - 0.5) * vec2(min(1.0, aspect / 1.777), min(1.0, 1.777 / aspect));
	uv = uv * (0.90 - 0.03 * sin(TIME * 0.11)) + 0.5 + vec2(sin(TIME * 0.07), cos(TIME * 0.09)) * 0.018;
	vec3 col = mix(pick(photo_a, uv), pick(photo_b, uv), mix_ab);
	float shade = 0.40 + 0.35 * smoothstep(0.0, 0.5, 0.5 - abs(UV.y - 0.45));
	col = mix(vec3(0.012, 0.018, 0.06), col, shade * 0.75);
	for (int i = 0; i < 16; i++) {
		float f = float(i);
		vec2 c = vec2(hash(f + 1.0) + 0.03 * sin(TIME * 0.3 + f), fract(hash(f + 7.0) - TIME * (0.010 + 0.014 * hash(f + 3.0))));
		c.y = c.y * 1.3 - 0.15;
		float r = 0.012 + 0.035 * hash(f + 5.0);
		float d = length((UV - c) * vec2(aspect, 1.0));
		vec3 tint = 0.6 + 0.4 * cos(6.283 * (hash(f + 9.0) + vec3(0.0, 0.33, 0.67)));
		col += tint * smoothstep(r, r * 0.55, d) * 0.055;
	}
	COLOR = vec4(col, 1.0);
}
