// Lo que hay detrás del menú de pausa: desenfocado, oscuro y con los bordes cerrados.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount = 1.0;

void fragment() {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.39996;
		float r = 0.012 * amount * sqrt((float(i) + 0.5) / 12.0);
		s += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a) * 1.777) * r, 2.5 * amount).rgb;
	}
	vec3 c = s / 12.0;
	float edge = smoothstep(0.15, 0.85, length(UV - 0.5) * 1.3);
	COLOR = vec4(mix(c, c * mix(0.42, 0.14, edge) + vec3(0.012, 0.016, 0.045), amount), 1.0);
}
