// Piel de lobo y de coloso: color por vértice bajo el pelo; nariz y ojos lisos.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "beast.gdshaderinc"
uniform vec3 eyes = vec3(1.0); // el coloso los entibia al despertar
void vertex() {
	run_pose(VERTEX, NORMAL, UV);
}
void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float bare = max(step(7.5, UV.x) * step(UV.x, 8.5), step(1.5, UV.y));
	ALBEDO = col * mix(0.60, 1.0, bare);
	ROUGHNESS = mix(0.95, clamp(UV2.x, 0.05, 1.0), bare);
	SPECULAR = mix(0.15, 0.6, bare);
	EMISSION = col * COLOR.a * 2.4 * eyes;
}
