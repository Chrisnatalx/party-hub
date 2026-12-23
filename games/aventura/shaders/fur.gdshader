// Pelo: capas finas por fuera del cuerpo, cada una con menos mechones. Sólo donde el modelo
// es muy áspero (UV2.x >= 0.88), o sea pelaje; la ropa, los ojos y el hocico quedan lisos.
shader_type spatial;
render_mode diffuse_burley, specular_disabled, shadows_disabled;
#include "flexion.gdshaderinc"
uniform float shell = 0.5; // 0 = piel, 1 = punta
uniform float length_ = 0.085;
varying vec3 root;
varying float hairy;

void vertex() {
	root = VERTEX;
	hairy = step(0.88, UV2.x) * step(COLOR.a, 0.01);
	vec3 fall = vec3(0.0, -0.45, -0.25) + vec3(sin(TIME * 2.1 + VERTEX.y * 3.0), 0.0, cos(TIME * 1.7 + VERTEX.x * 3.0)) * 0.18;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	fall += hang * 2.6; // el pelo también se atrasa
	VERTEX += (NORMAL * shell + fall * shell * shell) * length_ * hairy;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 q = root * 32.0;
	vec3 cell = floor(q);
	float tall = 0.35 + 0.65 * hash(cell);
	float fat = length(fract(q) - 0.5);
	if (hairy < 0.5 || shell > tall || fat > 0.72 * (1.0 - shell / tall * 0.75)) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	ALBEDO = col * mix(0.42, 1.55, shell) * mix(0.85, 1.15, hash(cell + 7.0));
	ROUGHNESS = 1.0;
	BACKLIGHT = col * 0.5;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = (col + 0.05) * rim * shell * 0.45;
}
