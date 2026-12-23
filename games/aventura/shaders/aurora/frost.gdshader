// Escarcha que crece sobre quien tiene frío: capa encima del personaje, con su misma deformación.
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;
#include "res://games/aventura/shaders/flexion.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float cold = 0.0;
varying vec3 root;
void vertex() {
	root = VERTEX;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	VERTEX += NORMAL * (0.030 + 0.075 * step(0.88, UV2.x));
}
void fragment() {
	float n = texture(noise_tex, root.xy * 0.75 + root.z * 0.4).r * 0.65 + texture(noise_tex, root.zy * 2.3).r * 0.35;
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, -0.3, 1.0);
	float a = smoothstep(0.62, 0.40, n - up * 0.12 + 0.36 - cold * 0.52);
	ALBEDO = vec3(0.80, 0.91, 1.0);
	ROUGHNESS = 0.35;
	SPECULAR = 0.7;
	EMISSION = vec3(0.03, 0.10, 0.16) * a;
	ALPHA = a * 0.85 * smoothstep(0.02, 0.15, cold);
}
