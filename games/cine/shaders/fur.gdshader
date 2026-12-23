// Pelaje: muchas capas finas sobre la piel. Cada mechón sale de una lámina con niveles de
// detalle, así de cerca se ven los pelos y de lejos queda una felpa pareja, sin granos.
// Se usa de dos maneras: una pasada por capa (`shell`), o un MultiMesh con todas (`layers` > 0).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, alpha_to_coverage;
#include "res://games/aventura/shaders/flexion.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D strand_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float shell = 0.5;
uniform float layers = 0.0;
uniform float length_ = 0.105;
uniform vec3 dye = vec3(1.0);
varying vec3 root;
varying vec3 rest;
varying float hairy;
varying float up;

void vertex() {
	root = VERTEX;
	rest = NORMAL;
	up = layers > 0.5 ? (float(INSTANCE_ID) + 1.0) / layers : shell;
	hairy = step(0.88, UV2.x) * step(COLOR.a, 0.01);
	float face = smoothstep(0.30, 0.52, VERTEX.z) * smoothstep(1.2, 1.4, VERTEX.y); // corto en la cara
	float tail = step(0.93, UV2.x);
	float long_ = UV.x > 0.01 ? UV.x : mix(1.0, 0.42, face) * mix(1.0, 1.35, tail);
	vec3 comb = vec3(0.0, -0.60, -0.38) + vec3(sin(TIME * 1.9 + VERTEX.y * 3.0), 0.0, cos(TIME * 1.5 + VERTEX.x * 3.0)) * 0.10;
	float tuft = textureLod(noise_tex, VERTEX.xy * 0.33 + VERTEX.z * 0.21, 0.0).r;
	comb += (vec3(tuft, textureLod(noise_tex, VERTEX.zy * 0.37, 0.0).r, 0.5) - 0.5) * 1.5;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	comb += hang * 3.2;
	VERTEX += (NORMAL * up + comb * up * up * 0.85) * length_ * long_ * mix(0.78, 1.2, tuft) * hairy;
	if (IN_SHADOW_PASS) {
		VERTEX = vec3(0.0); // la sombra la da el cuerpo: las capas no agregan nada y salían carísimas
	}
}

void fragment() {
	vec3 a = abs(rest);
	vec2 uv = (a.x > a.y && a.x > a.z ? root.zy : a.y > a.z ? root.xz : root.xy) * 2.7;
	float px = max(length(dFdx(root)), length(dFdy(root))) * 2.7 * 256.0;
	float lod = clamp(log2(max(px, 1.0)) - 0.35, 0.0, 6.0);
	vec3 s = textureLod(strand_tex, uv, lod).rgb;
	float far = smoothstep(1.6, 4.0, lod);
	float tall = mix(s.r, 0.40 + 0.55 * s.b, far);
	if (hairy < 0.5) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * dye;
	float patchy = texture(noise_tex, root.xy * 0.45 + root.z * 0.3).r;
	col *= mix(0.80, 1.16, patchy) * mix(mix(0.80, 1.20, s.g), 1.0, far);
	vec3 deep = col * col * 0.9 + col * 0.16; // entre los pelos el color se junta, no se agrisa
	vec3 tip = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.12, 1.0, 0.84), 0.10) * 1.18;
	ALBEDO = mix(deep, tip, smoothstep(0.0, 0.85, up));
	ALPHA = clamp((tall - up * 0.93) / max(fwidth(tall), 0.045) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = uv * 256.0;
	ROUGHNESS = 1.0;
	AO = mix(0.42, 1.0, up);
	AO_LIGHT_AFFECT = 0.5;
}

// Felpa: la luz da la vuelta por los costados y las puntas prenden a contraluz.
void light() {
	float d = dot(NORMAL, LIGHT);
	float wrap = clamp((d + 0.40) / 1.40, 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) * clamp(0.55 - 0.65 * dot(LIGHT, VIEW), 0.0, 1.0);
	DIFFUSE_LIGHT += (wrap * wrap + edge * up * 1.7 * vec3(1.0, 0.86, 0.64)) * ATTENUATION * LIGHT_COLOR / PI;
}
