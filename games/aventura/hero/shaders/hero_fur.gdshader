// Pelo por capas, todas en un solo dibujo. Los mechones salen de una lámina que se proyecta desde
// tres lados y se funde donde se juntan: no se ve la grilla. El pelo se peina hacia atrás, se
// abre en mechones y se atrasa con el movimiento.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, alpha_to_coverage, shadows_disabled;
#include "hero.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D strand_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float length_ = 0.092;
instance uniform float layers : instance_index(2) = 12.0;
varying vec3 root;
varying vec3 rest;
varying float up;
varying float long_;

void vertex() {
	root = VERTEX;
	rest = NORMAL;
	up = (float(INSTANCE_ID) + 1.0) / layers;
	long_ = UV.x;
	mat3 m;
	vec3 o;
	pose_of(CUSTOM0, CUSTOM1, m, o);
	vec3 comb = vec3(0.0, -0.55, -0.45) + vec3(sin(TIME * 1.9 + VERTEX.y * 3.0), 0.0, cos(TIME * 1.5 + VERTEX.x * 3.0)) * 0.10;
	float tuft = textureLod(noise_tex, VERTEX.xy * 0.33 + VERTEX.z * 0.21, 0.0).r;
	comb += (vec3(tuft, textureLod(noise_tex, VERTEX.zy * 0.37, 0.0).r, 0.5) - 0.5) * 1.6;
	vec3 n = normalize(m * NORMAL);
	vec3 lean = m * comb + info(3) * 3.0;
	VERTEX = m * VERTEX + o + (n * up + lean * up * up * 0.8) * length_ * long_ * mix(0.78, 1.22, tuft);
	NORMAL = normalize(n + lean * up * 0.25);
}

void fragment() {
	// el muestreo se tuerce un poco con el ruido: rompe las hileras de la lámina
	vec3 warp = texture(noise_tex, root.xy * 1.3 + root.zz * 0.9).rgb - 0.5;
	vec3 q = (root + warp * 0.015) * 2.7;
	vec3 b = pow(abs(rest), vec3(9.0));
	b /= b.x + b.y + b.z;
	float px = max(length(dFdx(root)), length(dFdy(root))) * 2.7 * 256.0;
	float lod = clamp(log2(max(px, 1.0)) - 0.35, 0.0, 6.0);
	vec3 s = vec3(0.0);
	if (b.x > 0.08) { s += textureLod(strand_tex, q.zy, lod).rgb * b.x; }
	if (b.y > 0.08) { s += textureLod(strand_tex, q.xz + 0.37, lod).rgb * b.y; }
	if (b.z > 0.08) { s += textureLod(strand_tex, q.xy + 0.71, lod).rgb * b.z; }
	float far = smoothstep(1.6, 4.0, lod);
	float tall = mix(s.r * (1.0 + 0.55 * (1.0 - max(b.x, max(b.y, b.z)))), 0.40 + 0.55 * s.b, far);
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float patchy = texture(noise_tex, root.xy * 0.45 + root.z * 0.3).r;
	col *= mix(0.82, 1.16, patchy) * mix(mix(0.82, 1.20, s.g), 1.0, far);
	vec3 deep = col * col * 0.9 + col * 0.20; // entre los pelos el color se junta, no se agrisa
	vec3 tip = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.12, 1.0, 0.84), 0.08) * 1.20;
	col = mix(deep, tip, max(smoothstep(0.0, 0.85, up), smoothstep(0.5, 0.15, long_) * 0.7));
	ALBEDO = mix(col, vec3(0.70, 0.86, 1.0), info(2).x * smoothstep(0.35, 1.0, up) * 0.75);
	ALPHA = clamp((tall - up * 0.93) / max(fwidth(tall), 0.045) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = q.xy * 256.0;
	ROUGHNESS = 1.0;
	AO = mix(mix(0.9, 0.45, smoothstep(0.15, 0.55, long_)), 1.0, up);
	AO_LIGHT_AFFECT = 0.5;
	EMISSION = ALBEDO * fill * AO;
}

// Felpa: la luz da la vuelta por los costados y las puntas prenden a contraluz.
void light() {
	float d = dot(NORMAL, LIGHT);
	float wrap = clamp((d + 0.40) / 1.40, 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) * clamp(0.55 - 0.65 * dot(LIGHT, VIEW), 0.0, 1.0);
	vec3 l = ATTENUATION * LIGHT_COLOR / PI;
	float peak = max(l.r, max(l.g, l.b)); // un farol pegado o un sol muy fuerte no queman el color del pelo
	float knee = LIGHT_IS_DIRECTIONAL ? 1.3 : 0.6;
	if (peak > knee) { l *= (knee + (peak - knee) / (1.0 + (peak - knee) * 0.9)) / peak; }
	DIFFUSE_LIGHT += (wrap * wrap + edge * up * 1.1 * vec3(1.0, 0.86, 0.64)) * l;
}
