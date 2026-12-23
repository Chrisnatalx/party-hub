// Nieve: volados del viento, huellas que se hunden, escarcha que destella y roca donde la
// ladera es muy parada. COLOR: r = sendero pisado, g = hielo, b = adentro de la cueva.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "aurora.gdshaderinc"
uniform sampler2D s_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D s_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D r_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D r_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D trail : repeat_enable, filter_linear; // hondura de las pisadas alrededor del grupo
uniform vec2 trail_at = vec2(0.0);
uniform float trail_span = 51.2;
uniform float drift = 0.0; // 0..1: nieve que corre a ras del piso
uniform float cliff = 0.70; // por debajo de esta inclinación asoma la roca
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
float deep(vec2 p) {
	return textureLod(trail, p / trail_span, 0.0).r;
}
void fragment() {
	vec3 view = normalize(CAMERA_POSITION_WORLD - w);
	float dist = distance(CAMERA_POSITION_WORLD, w);
	float big = tri(noise_tex, w, wn, 0.017).r;
	float mid = tri(noise_tex, w + 3.3, wn, 0.09).r;
	vec4 sc = tri(s_c, w, wn, 0.21);
	vec4 sn = tri(s_n, w, wn, 0.21);
	vec4 sn2 = tri(s_n, w + 0.5, wn, 0.67);
	vec2 bump = (sn.rg * 2.0 - 1.0) * 0.9 + (sn2.rg * 2.0 - 1.0) * 0.6;
	// ondas que deja el viento
	vec2 along = normalize(vec2(1.0, 0.35));
	float rip = dot(w.xz, along) * 3.4 + mid * 13.0 + big * 8.0;
	float calm = smoothstep(0.42, 0.62, texture(noise_tex, w.xz * 0.031 + 0.7).r) * smoothstep(60.0, 15.0, dist);
	bump += along * cos(rip) * 0.34 * calm * (1.0 - COLOR.r);
	// huellas
	float near = smoothstep(trail_span * 0.48, trail_span * 0.36, max(abs(w.x - trail_at.x), abs(w.z - trail_at.y)));
	float e = trail_span / 1024.0;
	float d0 = deep(w.xz) * near;
	vec2 slope = vec2(deep(w.xz + vec2(e, 0.0)) - deep(w.xz - vec2(e, 0.0)), deep(w.xz + vec2(0.0, e)) - deep(w.xz - vec2(0.0, e))) * near;
	bump += slope * 2.6 * (1.0 - COLOR.g);
	bump += (texture(noise_tex, w.xz * 1.9).rg - 0.5) * 1.1 * COLOR.r;
	vec3 n = normalize(wn + vec3(bump.x, 0.0, bump.y) * 0.42);
	float life = wake_at(w);
	vec3 a = mix(vec3(0.80, 0.86, 0.95), vec3(0.96, 0.97, 1.0), sc.a) * mix(0.90, 1.02, mid);
	a = mix(a, a * mix(vec3(0.66, 0.77, 0.93), vec3(0.24, 0.38, 0.62), clamp(d0, 0.0, 1.0)), clamp(d0 * 1.2 + COLOR.r * 0.35, 0.0, 1.0));
	float rough = mix(0.72, 0.55, COLOR.r);
	// roca en lo empinado
	// (el borde lo dibuja el grano fino y la propia piedra: con ruido grueso solo, eran manchones)
	float fine = tri(noise_tex, w + 7.1, wn, 0.42).r;
	float steep = smoothstep(cliff + 0.13, cliff - 0.15, wn.y + (mid - 0.5) * 0.26 + (big - 0.5) * 0.2 + (fine - 0.5) * 0.34);
	vec3 far_n = wn;
	if (steep > 0.01) {
		vec3 rc = tri(r_c, w, wn, 0.11).rgb;
		float bulk = dot(tri(r_c, w + 9.0, wn, 0.035).rgb, vec3(0.33));
		float grey = dot(rc, vec3(0.33));
		steep = smoothstep(0.30, 0.62, steep + (0.24 - grey) * 0.9); // la nieve queda en las repisas claras
		rc = mix(vec3(grey), rc, 0.15) * vec3(0.72, 0.82, 1.0) * mix(0.65, 1.7, smoothstep(0.10, 0.40, bulk));
		a = mix(a, rc, steep);
		rough = mix(rough, 0.85, steep);
		vec2 rn = tri(r_n, w, wn, 0.11).rg * 2.0 - 1.0;
		n = normalize(mix(n, normalize(wn + vec3(rn.x, rn.y * 0.6, -rn.x) * 0.8), steep));
	}
	float shine = glint(w, view, dist, 0.16) * (1.0 - steep) * smoothstep(90.0, 20.0, dist);
	vec3 glow = vec3(0.0);
	float spec = 0.35;
	// hielo: una sola lámina honda y pareja. Lo que varía es la profundidad, no el claro-oscuro:
	// con manchas de nieve encima no se distinguía dónde estaba parado cada uno.
	float bank = COLOR.g + ((mid - 0.5) * 0.30 + (big - 0.5) * 0.22) * smoothstep(0.0, 0.25, COLOR.g);
	float icy = smoothstep(0.10, 0.34, bank); // COLOR.g va de 0 en la orilla a 1 adentro
	if (icy > 0.01) {
		vec3 v = view / max(0.30, view.y);
		vec3 lines = vec3(0.0);
		float murk = 0.0;
		for (int i = 0; i < 4; i++) {
			float k = float(i);
			vec2 p = w.xz - v.xz * (0.03 + 0.30 * k);
			vec2 bend = texture(noise_tex, p * 0.11 + k * 0.3).rg * 0.9;
			float q = abs(texture(noise_tex, (p + bend) * (0.034 + 0.013 * k) + k * 0.37).r - 0.5);
			float q2 = abs(texture(noise_tex, (p.yx + bend.yx) * (0.083 + 0.02 * k) + k * 0.19).r - 0.5);
			float thin = 0.0016 + 0.0022 * k; // más hondo, más borrosa
			float line = smoothstep(thin * 2.2, thin * 0.4, q) + 0.45 * smoothstep(thin * 2.6, thin * 0.5, q2);
			lines += line * mix(vec3(0.80, 0.94, 1.0), vec3(0.10, 0.42, 0.62), k / 3.0) * (0.55 - 0.12 * k);
			murk += texture(noise_tex, p * 0.040 + k * 0.23).r * 0.25;
		}
		lines *= mix(1.0, 0.35, smoothstep(18.0, 55.0, dist));
		vec3 deep_c = mix(vec3(0.030, 0.110, 0.170), vec3(0.065, 0.200, 0.275), smoothstep(0.35, 0.65, murk));
		vec3 ice = deep_c + lines * 0.30;
		float frost = smoothstep(0.95, 0.35, bank) * 0.55 + 0.35 * d0; // se escarcha hacia la orilla
		ice = mix(ice, vec3(0.50, 0.66, 0.78), frost * 0.6);
		a = mix(a, ice, icy);
		rough = mix(rough, mix(0.13, 0.55, clamp(frost + lines.r * 0.3, 0.0, 1.0)), icy);
		n = normalize(mix(n, normalize(vec3((mid - 0.5) * 0.04 + slope.x * 0.2, 1.0, (big - 0.5) * 0.04 + slope.y * 0.2)), icy));
		spec = mix(spec, 0.8, icy);
		shine *= 1.0 - icy * 0.9;
		glow += (deep_c * vec3(0.35, 0.75, 0.95) * 0.30 + lines * vec3(0.03, 0.10, 0.14)) * icy * mix(0.45, 1.0, life);
	}
	a = mix(a, a * vec3(0.55, 0.82, 1.0), COLOR.b * 0.55);
	// nieve que corre pegada al piso
	float run = texture(noise_tex, vec2(dot(w.xz, normalize(breeze)) * 0.035 - TIME * 0.42, dot(w.xz, vec2(-breeze.y, breeze.x)) * 0.16) ).r;
	// sólo sobre lo llano: en las laderas y en la roca este dibujo, visto de arriba, se estira en rayas
	run *= smoothstep(0.90, 0.975, wn.y) * smoothstep(75.0, 35.0, dist);
	a = mix(a, vec3(0.93, 0.96, 1.0), smoothstep(0.56, 0.74, run) * drift * 0.5 * (1.0 - COLOR.b) * (1.0 - icy * 0.6));
	ALBEDO = mood_of(a, life);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = mix(1.0, 0.62, clamp(d0, 0.0, 1.0)) * mix(1.0, 0.75, COLOR.r * mid);
	AO_LIGHT_AFFECT = 0.45;
	vec3 sky = aurora_on(w, n, life);
	// la nieve devuelve luz desde adentro: nunca queda negra
	glow += a * (vec3(0.010, 0.020, 0.044) + sky * 0.11) * (1.0 - icy * 0.8);
	glow += shine * (vec3(0.75, 0.88, 1.0) + sky * 2.0) * mix(0.8, 2.6, life);
	EMISSION = glow + wave_light(life) * a * vec3(0.35, 1.2, 2.6);
}
