// Suelo a escala de bicho: tierra con piedritas y musgo escaneados, leídos a tres tamaños para
// que haya detalle pegado a la cámara y no se note la repetición.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform sampler2D b_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // musgo
uniform sampler2D b_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D p_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // tierra
uniform sampler2D p_n : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void two(sampler2D ct, sampler2D nt, float s, float k, out vec4 c, out vec4 n) {
	vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * w.xz;
	vec4 c1 = texture(ct, w.xz * s);
	vec4 c2 = texture(ct, q * s * 2.7 + 0.37);
	float t = smoothstep(-0.2, 0.2, k - 0.5 + (c2.a - c1.a) * 0.5);
	c = mix(c1, c2, t);
	n = mix(texture(nt, w.xz * s), texture(nt, q * s * 2.7 + 0.37), t);
	c.rgb *= mix(0.75, 1.25, texture(ct, q * s * 7.0).a); // grano fino
}

void fragment() {
	float big = texture(noise_tex, w.xz * 0.011).r;
	float mid = texture(noise_tex, w.zx * 0.06).r;
	vec4 bc, bn, pc, pn;
	two(b_c, b_n, 0.10, mid, bc, bn);
	two(p_c, p_n, 0.075, big, pc, pn);
	bc.rgb = mix(vec3(dot(bc.rgb, vec3(0.33))), bc.rgb, 1.35) * vec3(0.42, 0.62, 0.20);
	pc.rgb *= vec3(0.70, 0.52, 0.38);
	float way = smoothstep(-0.18, 0.18, COLOR.r * 1.3 - 0.5 + (mid - 0.5) * 0.8 + (pc.a - bc.a) * 0.4);
	vec4 c = mix(bc, pc, way);
	vec4 n = mix(bn, pn, way);
	float wet = max(smoothstep(0.55, 0.32, big) * 0.6 * way, COLOR.g);
	float life = life_at(w);
	vec3 a = c.rgb * mix(0.66, 1.12, smoothstep(0.1, 0.8, c.a)) * mix(1.0, 0.45, wet);
	a = mix(a, vec3(0.42, 0.30, 0.15) * (0.6 + 0.7 * c.a), COLOR.b * 0.8); // musgo seco
	ALBEDO = mood_of(a, life);
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.4;
	ROUGHNESS = mix(clamp(n.b, 0.5, 1.0), 0.18, wet * (1.0 - c.a * 0.7));
	AO = mix(0.5, 1.0, smoothstep(0.0, 0.5, c.a));
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = 0.4;
	EMISSION = wave_light(life) * a * 1.4;
}
