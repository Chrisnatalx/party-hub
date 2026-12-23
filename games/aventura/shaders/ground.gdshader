// Suelo del valle. COLOR.r = sendero. Pasto, arena junto al agua, roca donde es empinado.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
#include "detalle.gdshaderinc"
varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = NORMAL;
}

// Adoquines: x = distancia a la junta, y = número al azar de la piedra.
vec2 cobble(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 h = fract(sin(vec2(dot(c + g, vec2(127.1, 311.7)), dot(c + g, vec2(269.5, 183.3)))) * 43758.5453);
			float d = length(g + 0.2 + h * 0.6 - f);
			if (d < a) {
				b = a;
				a = d;
				id = h.x;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return vec2(b - a, id);
}

void fragment() {
	vec2 p = wpos.xz;
	float big = texture(noise_tex, p * 0.012).r;
	float mid = texture(noise_tex, p * 0.07).r;
	float fine = grit(p * 0.55);
	vec3 grass = mix(vec3(0.060, 0.190, 0.040), vec3(0.200, 0.380, 0.070), smoothstep(0.3, 0.7, mid * 0.65 + fine * 0.35));
	grass = mix(grass, vec3(0.050, 0.240, 0.140), smoothstep(0.42, 0.68, big));
	float wood = smoothstep(82.0, 96.0, p.x) * smoothstep(206.0, 190.0, p.x) * smoothstep(12.0, 2.0, p.y);
	grass = mix(grass, mix(vec3(0.035, 0.100, 0.070), vec3(0.070, 0.190, 0.100), mid), wood * 0.85);
	vec3 dirt = mix(vec3(0.260, 0.170, 0.095), vec3(0.480, 0.350, 0.210), fine);
	vec3 col = mix(grass, dirt, smoothstep(0.35, 0.62, COLOR.r + (mid - 0.5) * 0.7));
	float shore = smoothstep(0.85, 0.35, wpos.y + (mid - 0.5) * 0.7);
	col = mix(col, mix(vec3(0.62, 0.50, 0.32), vec3(0.82, 0.70, 0.48), fine), shore);
	float steep = smoothstep(0.80, 0.62, normalize(wnor).y + (mid - 0.5) * 0.22);
	vec3 rock = mix(vec3(0.17, 0.17, 0.21), vec3(0.42, 0.39, 0.40), texture(noise_tex, vec2(p.x * 0.08, wpos.y * 0.16)).r * 0.6 + fine * 0.4);
	col = mix(col, rock, steep);
	col = mix(col, vec3(0.82, 0.88, 0.97), smoothstep(27.0, 33.0, wpos.y + mid * 6.0) * smoothstep(0.45, 0.7, normalize(wnor).y) * step(p.x, 500.0));
	float sunk = smoothstep(-0.2, -4.5, wpos.y);
	col = mix(col, vec3(0.055, 0.21, 0.19) * (0.6 + 0.8 * mid), sunk * 0.8);
	float life = life_at(wpos);
	// detalle de cerca: matas, piedritas en el sendero, estratos en la roca
	vec3 n = normalize(wnor);
	vec3 w = tri_weights(n);
	float blades = grit(p);
	float close = grit(p * 1.6 + wpos.y);
	float path = smoothstep(0.35, 0.62, COLOR.r + (mid - 0.5) * 0.7) * (1.0 - steep);
	float peb = smoothstep(0.56, 0.62, grit(p * 1.3 + 3.0)) * path;
	col = mix(col, vec3(0.42, 0.39, 0.38) * (0.6 + 0.8 * close), peb * 0.35);
	float layer_ = smoothstep(0.35, 0.65, texture(noise_tex, vec2(p.x * 0.015 + p.y * 0.015, wpos.y * 0.13)).r);
	col *= mix(1.0, mix(0.72, 1.15, layer_), steep * smoothstep(140.0, 40.0, -VERTEX.z));
	col *= mix(mix(0.72, 1.22, smoothstep(0.25, 0.75, blades * 0.6 + big * 0.4)), 1.0, path);
	// piedras del sendero, gastadas y con musgo en las juntas
	float lay = 0.0;
	vec2 slope = vec2(0.0);
	float pave = smoothstep(0.55, 0.80, COLOR.r + (mid - 0.5) * 0.55) * (1.0 - steep) * smoothstep(75.0, 45.0, -VERTEX.z);
	if (pave > 0.01) {
		vec2 g = p * vec2(1.15, 1.35) + (mid - 0.5) * 0.8;
		vec2 s = cobble(g);
		float keep = pave * step(s.y, 0.90); // faltan algunas
		lay = smoothstep(0.05, 0.16, s.x) * keep;
		slope = (vec2(smoothstep(0.03, 0.34, cobble(g + vec2(0.05, 0.0)).x), smoothstep(0.03, 0.34, cobble(g + vec2(0.0, 0.05)).x)) - smoothstep(0.03, 0.34, s.x)) * keep;
		vec3 slab = mix(vec3(0.30, 0.26, 0.25), vec3(0.56, 0.48, 0.41), s.y) * mix(0.78, 1.18, close);
		col = mix(col, mix(vec3(0.075, 0.115, 0.045), dirt * 0.55, big), keep * 0.75);
		col = mix(col, slab, lay);
	}
	ALBEDO = mix(asleep(col), col, life);
	float wet = smoothstep(0.75, 0.15, wpos.y) * smoothstep(-0.3, 0.1, wpos.y);
	ALBEDO *= 1.0 - wet * 0.45;
	ROUGHNESS = mix(0.95, 0.35, wet);
	SPECULAR = mix(0.25, 0.5, wet);
	vec3 nn = tri_normal(wpos * 0.21, n, 0.30 + steep * 1.1);
	vec3 turned = vec3(wpos.x * 0.8 - wpos.z * 0.6, wpos.y, wpos.x * 0.6 + wpos.z * 0.8);
	nn = tri_normal(turned * 0.47, nn, (0.25 + steep * 0.6 + path * 0.35) * smoothstep(60.0, 12.0, -VERTEX.z));
	nn = normalize(nn - vec3(slope.x, 0.0, slope.y) * 2.2);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(ROUGHNESS, 0.62, lay);
	// Reflejos de luz que bailan en el fondo
	float ca = texture(noise_tex, p * 0.09 + TIME * 0.012).r - texture(noise_tex, p * 0.10 - TIME * 0.010 + 0.4).r;
	float caustic = pow(1.0 - min(1.0, abs(ca) * 7.0), 4.0) * smoothstep(-0.1, -1.2, wpos.y);
	EMISSION = vec3(0.35, 0.85, 0.75) * caustic * 0.28 * mix(0.25, 1.0, life) + wave_light(life) + frost(wpos, n, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, life);
}
