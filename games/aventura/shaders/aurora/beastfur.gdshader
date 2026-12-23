// Pelo por capas de lobos y coloso, peinado hacia atrás y con escarcha en las puntas del lomo.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;
#include "beast.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float shell = 0.5;
uniform float long_ = 0.16;
uniform float fine = 46.0;
varying vec3 root;
varying float hairy;
varying float up;
void vertex() {
	root = VERTEX;
	hairy = step(UV.x, 7.5);
	float part = UV.x;
	float len = part > 0.5 && part < 4.5 ? mix(0.75, 0.22, UV.y) : (part > 6.5 ? 0.30 : (part > 4.5 && part < 5.5 ? mix(1.15, 0.28, smoothstep(0.35, 0.8, UV.y)) : (part > 5.5 ? 1.25 : 0.9)));
	vec3 n0 = NORMAL;
	run_pose(VERTEX, NORMAL, UV);
	up = NORMAL.y;
	float tuft = textureLod(noise_tex, root.xy * 0.55 / hip + root.z * 0.31 / hip, 0.0).r;
	vec3 comb = vec3(0.0, -0.55, -0.85) + (vec3(tuft, textureLod(noise_tex, root.zy * 0.6 / hip, 0.0).r, 0.5) - 0.5) * 1.6;
	comb += vec3(sin(TIME * 2.2 + root.z * 4.0), 0.0, 0.0) * 0.12 + hang * 2.0 + vec3(0.0, 0.10, -0.5) * gait.y;
	VERTEX += (NORMAL * shell + comb * shell * shell * 0.85) * long_ * len * mix(0.7, 1.25, tuft) * hairy * hip;
}
float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
void fragment() {
	float f = fine / hip;
	vec3 q = root * f;
	float detail = smoothstep(0.80, 0.25, length(fwidth(root)) * f * 0.6);
	vec3 cell = floor(q);
	float h = hash(cell);
	vec3 jit = vec3(h, hash(cell + 3.1), hash(cell + 9.7)) * 0.4 - 0.2;
	float tall = mix(0.80, 0.45 + 0.55 * h, detail);
	float fat = length(fract(q) - 0.5 - jit);
	if (hairy < 0.5 || shell > tall || fat > mix(1.2, 0.82, detail) * (1.0 - shell / tall * 0.70)) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float patchy = texture(noise_tex, root.xy * 0.6 / hip + root.z * 0.4 / hip).r;
	col *= mix(0.62, 1.28, patchy) * mix(1.0, mix(0.82, 1.18, hash(cell + 7.0)), detail);
	vec3 tip = mix(col * 1.25, vec3(0.85, 0.92, 1.0), 0.18 + 0.45 * smoothstep(0.3, 0.9, up + patchy * 0.4 - 0.2));
	ALBEDO = mix(col * 0.35, tip, smoothstep(0.0, 0.95, shell)) * 0.85;
	ROUGHNESS = 1.0;
	AO = mix(0.4, 1.0, shell);
	AO_LIGHT_AFFECT = 0.6;
	BACKLIGHT = tip * shell * 0.30;
}
