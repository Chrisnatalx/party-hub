// Peces, mantas, alas y medusas: color por vértice como `prop`, con cuerpo blando, piel con
// dibujo propio (no resbala al moverse), luz que atraviesa lo fino y filo nacarado.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "flexion.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float coat = 0.0;
uniform float glow_power = 2.6;
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	flex(VERTEX, NORMAL, UV2.x, float(INSTANCE_ID));
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float grain = texture(noise_tex, (opos.xz + opos.yx) * 0.55).r;
	float spots = texture(noise_tex, opos.xz * 0.16 + opos.y * 0.1).r;
	col *= mix(0.74, 1.22, grain) * mix(0.82, 1.15, smoothstep(0.38, 0.62, spots));
	ALBEDO = col;
	ROUGHNESS = clamp(UV2.x + (grain - 0.5) * 0.18, 0.05, 1.0);
	METALLIC = clamp(UV2.y, 0.0, 1.0);
	CLEARCOAT = coat * (1.0 - smoothstep(0.35, 0.5, UV2.x));
	CLEARCOAT_ROUGHNESS = 0.12;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 pearl = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + rim * 5.0 + opos.z * 0.6);
	BACKLIGHT = col * (limb == 3 || limb == 6 ? 0.8 : 0.3);
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * glow_power + (col * 0.8 + pearl * 0.12) * rim * 0.45;
}
