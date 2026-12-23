// Pelo por capas de lobos y coloso, peinado hacia atrás y con escarcha en las puntas del lomo.
shader_type spatial;
render_mode diffuse_burley, specular_disabled, alpha_to_coverage;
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
	hairy = max(step(UV.x, 7.5), step(8.5, UV.x)) * step(UV.y, 1.5);
	float part = UV.x;
	float len = part > 0.5 && part < 4.5 ? mix(0.75, 0.22, UV.y) : (part > 6.5 ? 0.30 : (part > 4.5 && part < 5.5 ? mix(1.15, 0.28, smoothstep(0.35, 0.8, UV.y)) : (part > 5.5 ? 1.25 : 0.9)));
	if (giant > 0.5) { // melena y puños largos, cara casi pelada
		len = part < 0.5 ? 1.0 : (part < 4.5 ? mix(0.5, 1.7, smoothstep(0.0, 0.62, UV.y)) * mix(1.0, 0.25, smoothstep(0.66, 0.92, UV.y)) : (part < 5.5 ? mix(1.7, 0.10, smoothstep(0.55, 0.85, UV.y)) : (part > 8.5 ? mix(1.3, 0.12, step(0.85, UV.y) * step(UV.y, 0.95)) : 0.4)));
	}
	run_pose(VERTEX, NORMAL, UV);
	up = NORMAL.y;
	float tuft = textureLod(noise_tex, root.xy * 0.55 / hip + root.z * 0.31 / hip, 0.0).r;
	vec3 comb = vec3(0.0, -0.55, -0.85) + (vec3(tuft, textureLod(noise_tex, root.zy * 0.6 / hip, 0.0).r, 0.5) - 0.5) * 1.6;
	comb += vec3(sin(TIME * 2.2 + root.z * 4.0), 0.0, 0.0) * 0.12 + hang * 2.0 + vec3(0.0, 0.10, -0.5) * gait.y;
	VERTEX += (NORMAL * shell + comb * shell * shell * 0.85) * long_ * len * mix(0.7, 1.25, tuft) * hairy * hip;
}
vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
// Un pelo por celda. Las celdas van giradas respecto del cuerpo: si no, se ven en hileras,
// como un tejido. Devuelve (qué tan adentro del pelo, alto, tono).
vec3 strand(vec3 q, float shell_, float detail) {
	vec3 cell = floor(q);
	vec3 h = hash3(cell);
	float tall = mix(0.86, 0.42 + 0.58 * h.x, detail);
	float fat = length(fract(q) - 0.5 - (h.yzx - 0.5) * 0.62);
	return vec3(mix(1.2, 0.66, detail) * (1.0 - 0.72 * shell_ / tall) - fat, tall, h.y);
}
const mat3 TURN_A = mat3(vec3(0.36, 0.48, -0.80), vec3(-0.80, 0.60, 0.0), vec3(0.48, 0.64, 0.60));
const mat3 TURN_B = mat3(vec3(0.61, -0.66, 0.44), vec3(0.75, 0.65, -0.07), vec3(-0.24, 0.37, 0.90));
void fragment() {
	float f = fine / hip;
	float wide = length(fwidth(root)) * f;
	float detail = smoothstep(0.85, 0.25, wide * 0.6);
	// mechones: los pelos de una misma zona se juntan hacia la punta
	vec3 g = TURN_B * root * f * 0.17 + texture(noise_tex, root.xz * 0.9 / hip).rgb * 1.2;
	vec3 lump = fract(g) - 0.5 - (hash3(floor(g)) - 0.5) * 0.5;
	vec3 pull = (transpose(TURN_B) * lump) / 0.17 * shell * shell * 0.55 * detail;
	vec3 a = strand(TURN_A * (root * f + pull), shell, detail);
	vec3 b = strand(TURN_B * (root * f * 1.17 + pull) + 11.3, shell, detail);
	vec3 best = a.x * step(shell, a.y) > b.x * step(shell, b.y) ? a : b;
	float in_ = best.x;
	if (hairy < 0.5 || shell > best.y || in_ < -0.02) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float patchy = texture(noise_tex, root.xy * 0.6 / hip + root.z * 0.4 / hip).r;
	col *= mix(0.62, 1.28, patchy) * mix(1.0, mix(0.74, 1.24, best.z), detail);
	vec3 tip = mix(col * 1.25, vec3(0.80, 0.89, 1.0), 0.10 + 0.45 * smoothstep(0.3, 0.9, up + patchy * 0.4 - 0.2));
	float core = smoothstep(0.75, 0.15, length(lump)); // entre mechón y mechón queda sombra
	ALBEDO = mix(col * 0.30, tip, smoothstep(0.0, 0.95, shell)) * mix(0.62, 1.0, mix(1.0, core, detail * 0.8)) * 0.88;
	ALPHA = clamp(in_ / max(fwidth(in_), 0.001) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.4;
	ALPHA_TEXTURE_COORDINATE = root.xy * f * 40.0;
	ROUGHNESS = 1.0;
	AO = mix(0.35, 1.0, shell);
	AO_LIGHT_AFFECT = 0.6;
	BACKLIGHT = tip * shell * 0.35;
}
