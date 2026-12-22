// Borde de la luz: velo dorado que sube desde el piso y titila.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void fragment() {
	float low = clamp(UV.y * 2.0, 0.0, 1.0); // el costado del cilindro usa media textura
	float n = texture(noise_tex, vec2(UV.x * 5.0 + TIME * 0.02, low * 0.35 - TIME * 0.10)).r;
	float ray = texture(noise_tex, vec2(UV.x * 14.0 - TIME * 0.03, 0.3)).r;
	float a = pow(low, 3.0) * smoothstep(0.30, 0.75, n * 0.6 + ray * 0.5);
	ALBEDO = vec3(1.0, 0.68, 0.28) * a * 0.55;
}
