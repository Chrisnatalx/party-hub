// Velo de tinta: cortina que chorrea hacia arriba y hacia abajo y tapa el paso. UV 0..1.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform vec4 veil : instance_index(3) = vec4(1.0, 0.0, 0.0, 0.0); // cuánto hay, fase, chispas

void vertex() {
	VERTEX.z += sin(UV.x * 7.0 + TIME * 1.1 + veil.y) * 0.5 + sin(UV.y * 5.0 - TIME * 1.7 + veil.y) * 0.3;
}
void fragment() {
	float a = texture(noise_tex, vec2(UV.x * 0.9 + veil.y, UV.y * 0.22 - TIME * 0.050)).r;
	float b = texture(noise_tex, vec2(UV.x * 2.3 - veil.y, UV.y * 0.5 - TIME * 0.110)).r;
	float n = smoothstep(0.24, 0.76, a * 0.62 + b * 0.38);
	float frame = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.45, UV.y);
	float d = smoothstep(0.0, 0.35, frame * 1.35 * veil.x - (1.0 - n) * 0.72);
	float rim = pow(4.0 * d * (1.0 - d), 2.0);
	ALBEDO = mix(vec3(0.012, 0.010, 0.030), vec3(0.42, 0.20, 1.0), rim * 0.40) + vec3(0.05, 0.03, 0.12) * b;
	ALPHA = d * 0.97;
}
