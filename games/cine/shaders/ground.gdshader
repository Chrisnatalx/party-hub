// Suelo del bosque: hojarasca, pasto ralo y sendero de tierra, mezclados por altura para que
// las piedritas del sendero asomen entre las hojas. Se lee dos veces, girado, para no repetir.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "cine.gdshaderinc"
uniform sampler2D a_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // hojarasca
uniform sampler2D a_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D b_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // pasto
uniform sampler2D b_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D p_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // sendero
uniform sampler2D p_n : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL)) ;
}

void both(sampler2D ct, sampler2D nt, vec2 p, float k, out vec4 c, out vec4 n) {
	vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 0.83 + 0.37;
	vec4 c2 = texture(ct, q);
	vec4 c1 = texture(ct, p);
	float t = smoothstep(-0.14, 0.14, (k - 0.5) * 1.6 + (c2.a - c1.a) * 0.6);
	vec4 n1 = texture(nt, p);
	vec4 n2 = texture(nt, q);
	n2.rg = (mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * (n2.rg * 2.0 - 1.0)) * 0.5 + 0.5;
	c = mix(c1, c2, t);
	n = mix(n1, n2, t);
}

void fragment() {
	float big = texture(noise_tex, w.xz * 0.021).r;
	float mid = texture(noise_tex, w.zx * 0.11).r;
	vec4 ac, an, bc, bn, pc, pn;
	both(a_c, a_n, w.xz * 0.36, mid, ac, an);
	both(b_c, b_n, w.xz * 0.40, mid, bc, bn);
	both(p_c, p_n, w.xz * 0.38, big, pc, pn);
	ac.rgb = mix(vec3(dot(ac.rgb, vec3(0.33))), ac.rgb, 0.80) * vec3(0.62, 0.60, 0.52);
	bc.rgb = mix(vec3(dot(bc.rgb, vec3(0.33))), bc.rgb, 1.25) * vec3(0.44, 0.60, 0.26);
	pc.rgb *= vec3(0.86, 0.74, 0.60);
	float green = smoothstep(-0.12, 0.12, big + (mid - 0.5) * 0.5 - 0.50 + (bc.a - ac.a) * 0.25);
	vec4 c = mix(ac, bc, green);
	vec4 n = mix(an, bn, green);
	float way = smoothstep(-0.16, 0.16, COLOR.r * 1.25 - 0.55 + (mid - 0.5) * 0.7 + (pc.a - c.a) * 0.45);
	c = mix(c, pc, way);
	n = mix(n, pn, way);
	float damp = smoothstep(0.55, 0.30, big) * (0.4 + 0.6 * way);
	float life = life_at(w);
	vec3 a = c.rgb * mix(0.72, 1.08, smoothstep(0.1, 0.8, c.a)) * mix(1.0, 0.62, damp);
	ALBEDO = mood_of(a, life);
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.25;
	ROUGHNESS = mix(clamp(n.b, 0.5, 1.0), 0.42, damp * (1.0 - c.a) * 0.8);
	AO = mix(0.55, 1.0, smoothstep(0.0, 0.5, c.a));
	AO_LIGHT_AFFECT = 0.35;
	SPECULAR = 0.35;
	EMISSION = wave_light(life) * a * 1.4;
}
