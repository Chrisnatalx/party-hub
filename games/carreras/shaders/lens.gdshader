// Lente de cada pantalla: viñeta, escarcha en los bordes y estela radial con el turbo.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float frost_amount = 1.0;
uniform float rush : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float r = length(c * vec2(1.0, 0.9));
	vec3 col = texture(screen, SCREEN_UV).rgb;
	if (rush > 0.01) {
		float amt = rush * smoothstep(0.12, 0.7, r) * 0.085;
		for (int i = 1; i < 7; i++) {
			col += texture(screen, SCREEN_UV - c * amt * float(i) / 6.0).rgb;
		}
		col /= 7.0;
	}
	col *= 1.0 - 0.42 * smoothstep(0.38, 0.85, r);
	float ice = texture(noise_tex, SCREEN_UV * vec2(2.4, 1.4)).r;
	float frost = smoothstep(0.52, 0.80, r + (ice - 0.5) * 0.35) * 0.20 * frost_amount;
	COLOR = vec4(mix(col, vec3(0.62, 0.78, 1.0), frost), 1.0);
}
