// Suelo del bosque: hojarasca, musgo y sendero de tierra, mezclados por altura para que las
// piedritas asomen entre las hojas; manchones grandes que rompen la repetición, y charcos que
// reflejan el cielo. COLOR: r = sendero, g = charco (0,5 = orilla), b = sombra de raíces y troncos.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "cine.gdshaderinc"
uniform sampler2D a_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // hojarasca
uniform sampler2D a_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D b_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic; // musgo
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
	float fine = texture(noise_tex, w.xz * 0.47 + 0.2).r;
	vec4 ac, an, bc, bn, pc, pn;
	both(a_c, a_n, w.xz * 0.36, mid, ac, an);
	both(b_c, b_n, w.xz * 0.40, mid, bc, bn);
	both(p_c, p_n, w.xz * 0.38, big, pc, pn);
	ac.rgb = mix(vec3(dot(ac.rgb, vec3(0.33))), ac.rgb, 0.95) * mix(vec3(0.50, 0.46, 0.38), vec3(0.80, 0.62, 0.42), smoothstep(0.35, 0.65, fine));
	bc.rgb = mix(vec3(dot(bc.rgb, vec3(0.33))), bc.rgb, 1.30) * mix(vec3(0.28, 0.48, 0.20), vec3(0.58, 0.70, 0.26), smoothstep(0.34, 0.66, mid));
	pc.rgb *= mix(vec3(0.62, 0.52, 0.42), vec3(1.0, 0.84, 0.66), smoothstep(0.36, 0.64, fine * 0.5 + big * 0.5));
	float green = smoothstep(-0.12, 0.12, big + (mid - 0.5) * 0.5 - 0.50 + (bc.a - ac.a) * 0.25);
	vec4 c = mix(ac, bc, green);
	vec4 n = mix(an, bn, green);
	float path = COLOR.r * 1.25 - 0.55 + (mid - 0.5) * 0.8 + (fine - 0.5) * 0.35;
	float way = smoothstep(-0.16, 0.16, path + (pc.a - c.a) * 0.45);
	c = mix(c, pc, way);
	n = mix(n, pn, way);
	float lip = smoothstep(0.34, 0.10, abs(path + 0.10)) * (1.0 - way); // el musgo se trepa a la orilla del sendero
	c.rgb = mix(c.rgb, c.rgb * vec3(0.80, 1.10, 0.55), lip * 0.6);
	float level = COLOR.g + (mid - 0.5) * 0.30 + (fine - 0.5) * 0.10 - (c.a - 0.5) * 0.16;
	float water = smoothstep(0.485, 0.525, level);
	float still = smoothstep(0.43, 0.485, level); // se aplana antes de brillar: si no, la orilla centelleaba
	float mud = smoothstep(0.24, 0.50, level);
	float damp = max(smoothstep(0.55, 0.30, big) * (0.4 + 0.6 * way) * 0.7, mud);
	float life = life_at(w);
	vec3 a = c.rgb * mix(0.62, 1.10, smoothstep(0.1, 0.8, c.a)) * mix(1.0, 0.50, damp) * mix(0.78, 1.16, big) * (1.0 - 0.65 * COLOR.b);
	a = mix(a, a * 0.36 + vec3(0.006, 0.008, 0.007), water);
	ALBEDO = mood_of(a, life);
	vec3 nm = vec3(n.rg, 1.0);
	vec2 rip = vec2(texture(noise_tex, w.xz * 0.55 + TIME * 0.035).r, texture(noise_tex, w.zx * 0.60 - TIME * 0.03).r) - 0.5;
	for (int i = 0; i < 4; i++) { // ondas donde alguien pisa
		if (feet[i].w > 0.5) {
			vec2 d = w.xz - feet[i].xy;
			float r = length(d);
			rip += d / max(r, 0.05) * sin(r * 16.0 - TIME * 11.0) * exp(-r * 1.5) * 1.2;
		}
	}
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, still)); // el agua está a nivel
	NORMAL_MAP = mix(nm, vec3(0.5 + rip * 0.022, 1.0), still);
	NORMAL_MAP_DEPTH = mix(1.45, 1.0, still);
	ROUGHNESS = mix(mix(clamp(n.b, 0.5, 1.0), 0.45, damp * (1.0 - c.a * 0.7)), 0.06, water);
	AO = mix(mix(0.45, 1.0, smoothstep(0.0, 0.5, c.a)), 1.0, water);
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = mix(0.35, 0.40, water);
	EMISSION = wave_light(life) * a * 1.4;
}
