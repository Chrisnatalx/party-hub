// Criaturas: dragones con escamas, tortuga, guardián de piedra con musgo y personajes de
// felpa. Todo en el espacio del cuerpo, así el dibujo no resbala al moverse.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "detalle.gdshaderinc"
#include "flexion.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float scales = 0.0;
uniform float stone = 0.0;
uniform float plush = 0.0;
uniform vec3 rim_tint = vec3(1.0, 0.86, 0.66);
varying vec3 opos;
varying vec3 onor;
varying vec3 bent;

void vertex() {
	opos = VERTEX;
	onor = NORMAL;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	bent = NORMAL - onor; // el relieve se calcula sin doblar y después acompaña
}

// Hileras de escamas en "teja": x = borde, y = altura dentro de la escama.
vec2 scale_at(vec2 p) {
	float row = floor(p.y);
	vec2 best = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float r = row + float(i);
		vec2 c = vec2(floor(p.x + 0.5 * mod(r, 2.0)) + 0.5 - 0.5 * mod(r, 2.0), r);
		vec2 d = (p - c) * vec2(1.0, 0.78);
		float m = 1.0 - length(d) / 0.80;
		if (m > 0.0) {
			best = vec2(smoothstep(0.0, 0.16, m), clamp(0.5 - d.y, 0.0, 1.0));
			break;
		}
	}
	return best;
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	vec3 n = normalize(onor);
	vec3 w = tri_weights(n);
	float quiet = 1.0 - clamp(COLOR.a * 3.0, 0.0, 1.0);
	float skin = quiet * smoothstep(0.30, 0.38, UV2.x) * (1.0 - UV2.y);
	float rough = clamp(UV2.x, 0.05, 1.0);
	float mid = tri_noise(noise_tex, opos * 0.23, w);
	float fine = tri_noise(noise_tex, opos * 1.1, w);
	vec3 nn = n;
	if (scales > 0.0) {
		vec2 s = scale_at(vec2(atan(opos.x, opos.y - 0.1) * 5.4, -opos.z * 4.2));
		float near = scales * skin * smoothstep(26.0, 9.0, -VERTEX.z);
		col *= mix(1.0, mix(0.42, 1.28, s.x * (0.45 + 0.55 * s.y)), near);
		col *= mix(0.78, 1.22, mid);
		col = mix(col, col * vec3(0.62, 0.66, 0.95), smoothstep(-0.2, 1.0, n.y) * 0.35 * skin); // lomo más profundo
		nn = normalize(n + vec3(0.0, 0.0, -1.0) * (s.y - 0.5) * 0.55 * near * s.x);
		rough = mix(rough, 0.34, skin * scales * 0.8);
	}
	if (stone > 0.0) {
		float body = stone * smoothstep(0.84, 0.9, UV2.x) * quiet;
		float vein = smoothstep(0.045, 0.0, abs(tri_noise(noise_tex, opos * 0.055 + 0.2, w) - 0.5));
		vec3 rock = col * mix(0.42, 1.45, mid * 0.5 + fine * 0.5) * mix(vec3(1.12, 1.0, 0.86), vec3(0.88, 0.98, 1.12), tri_noise(noise_tex, opos * 0.04, w));
		rock *= 1.0 - 0.6 * vein;
		float moss = smoothstep(0.42, 0.82, n.y * 0.8 + (mid - 0.5) * 1.3);
		rock = mix(rock, mix(vec3(0.045, 0.115, 0.022), vec3(0.18, 0.30, 0.05), fine), moss);
		col = mix(col, rock, body);
		nn = tri_normal(opos * 0.30, n, body * 1.1);
		nn = tri_normal(opos * 1.0, nn, body * 0.7);
		rough = mix(rough, mix(0.72, 0.98, moss), body);
	}
	if (plush > 0.0) {
		float soft = plush * quiet * smoothstep(0.55, 0.7, UV2.x);
		col *= mix(1.0, mix(0.74, 1.22, tri_noise(noise_tex, opos * 0.9, w) * 0.5 + tri_noise(noise_tex, opos * 3.1, w) * 0.5), soft);
		nn = tri_normal(opos * 1.7, n, soft * 0.35);
		// capa tejida: hilos cruzados que se ven de cerca, y sombra en los pliegues
		float cloth = plush * quiet * smoothstep(0.71, 0.74, UV2.x) * smoothstep(0.87, 0.84, UV2.x) * step(opos.y, 1.2);
		vec2 q = vec2(atan(opos.x, opos.z) * 11.0, opos.y * 19.0);
		float knit = sin(q.x * 3.1416 + sin(q.y * 6.2832) * 0.9) * cos(q.y * 6.2832);
		float close = smoothstep(20.0, 7.0, -VERTEX.z);
		col *= mix(1.0, 0.86 + 0.24 * knit, cloth * close);
		col *= mix(1.0, 0.74 + 0.36 * (0.5 + 0.5 * sin(atan(opos.x, opos.z) * 9.0)), cloth * smoothstep(1.0, 0.3, opos.y));
		rough = mix(rough, 0.92, cloth);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * normalize(nn + bent), 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = UV2.y;
	SPECULAR = mix(0.5, 0.25, plush);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * 1.7 + (col * 0.75 + 0.05) * rim_tint * rim * 0.55 * (1.0 - stone * 0.6);
}
