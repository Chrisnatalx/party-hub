// Pelaje de cerca: muchas capas finas, mechones que se juntan, raíz oscura y puntas claras.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;
#include "res://games/aventura/shaders/flexion.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float shell = 0.5;
uniform float length_ = 0.115;
varying vec3 root;
varying float hairy;

void vertex() {
	root = VERTEX;
	hairy = step(0.88, UV2.x) * step(COLOR.a, 0.01);
	float face = smoothstep(0.30, 0.52, VERTEX.z) * smoothstep(1.2, 1.4, VERTEX.y); // corto en la cara
	float tail = step(0.93, UV2.x);
	vec3 comb = vec3(0.0, -0.55, -0.40) + vec3(sin(TIME * 1.9 + VERTEX.y * 3.0), 0.0, cos(TIME * 1.5 + VERTEX.x * 3.0)) * 0.10;
	float tuft = textureLod(noise_tex, VERTEX.xy * 0.33 + VERTEX.z * 0.21, 0.0).r;
	comb += (vec3(tuft, textureLod(noise_tex, VERTEX.zy * 0.37, 0.0).r, 0.5) - 0.5) * 1.3;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	comb += hang * 2.6;
	VERTEX += (NORMAL * shell + comb * shell * shell * 0.8) * length_ * mix(1.0, 0.42, face) * mix(1.0, 1.35, tail) * mix(0.75, 1.2, tuft) * hairy;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 q = root * 78.0;
	float detail = smoothstep(0.75, 0.22, length(fwidth(root)) * 78.0 * 0.6); // 0 = de lejos: pelo parejo, sin chispas
	vec3 cell = floor(q);
	float h = hash(cell);
	vec3 jit = vec3(h, hash(cell + 3.1), hash(cell + 9.7)) * 0.4 - 0.2;
	float tall = mix(0.80, 0.45 + 0.55 * h, detail);
	float fat = length(fract(q) - 0.5 - jit);
	if (hairy < 0.5 || shell > tall || fat > mix(1.2, 0.80, detail) * (1.0 - shell / tall * 0.72)) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	col = mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))), col, 0.92); // color de animal, no de plástico
	float patchy = texture(noise_tex, root.xy * 0.45 + root.z * 0.3).r;
	col *= mix(0.72, 1.22, patchy) * mix(1.0, mix(0.84, 1.16, hash(cell + 7.0)), detail);
	col = mix(col * vec3(0.30, 0.25, 0.24), mix(col, vec3(1.0, 0.93, 0.82), 0.14) * 1.12, mix(0.62, 1.0, 1.0 - detail) * smoothstep(0.0, 0.9, shell) + 0.38 * detail * shell);
	ALBEDO = col * 0.80;
	ROUGHNESS = 1.0;
	AO = mix(0.45, 1.0, shell);
	AO_LIGHT_AFFECT = 0.55;
	BACKLIGHT = col * vec3(1.0, 0.85, 0.65) * shell * 0.30;
}
