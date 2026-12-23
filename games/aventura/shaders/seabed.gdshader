// Fondo del mar (capítulo 2): arena con ondas, roca viva donde es empinado y, en la ciudad
// hundida, losas de mármol con un mosaico. COLOR.r = sendero claro · COLOR.g = losas.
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

void fragment() {
	vec2 p = wpos.xz;
	vec3 n = normalize(wnor);
	float near = smoothstep(70.0, 14.0, -VERTEX.z);
	float big = texture(noise_tex, p * 0.012).r;
	float mid = texture(noise_tex, p * 0.06).r;
	float fine = grit(p * 0.8);
	// arena: ondas torcidas por la corriente
	float bend = texture(noise_tex, p * 0.021).r * 9.0 + mid * 2.2;
	bend += texture(noise_tex, p * 0.16).r * 0.9;
	float phase = p.x * 1.9 + p.y * 0.55 + bend * 2.4;
	float wave = 1.0 - abs(sin(phase * 0.5)); // cresta filosa y valle ancho, como las de verdad
	wave = wave * wave * 0.6 + wave * 0.4;
	float flat_ = smoothstep(0.86, 0.97, n.y);
	vec3 sand = mix(vec3(0.24, 0.20, 0.15), vec3(0.56, 0.49, 0.36), fine * 0.45 + mid * 0.55);
	sand *= mix(1.0, mix(0.66, 1.20, wave), flat_ * near);
	sand = mix(sand, vec3(0.66, 0.60, 0.47), COLOR.r * 0.45);
	float peb = smoothstep(0.60, 0.66, grit(p * 1.7 + 5.0)) * (1.0 - COLOR.r);
	sand = mix(sand, mix(vec3(0.55, 0.30, 0.34), vec3(0.80, 0.78, 0.74), grit(p * 0.5 + 2.0)), peb * 0.7);
	// manchones de alga corta
	float weed = smoothstep(0.50, 0.66, big * 0.6 + mid * 0.4) * (1.0 - COLOR.r) * (1.0 - COLOR.g);
	sand = mix(sand, mix(vec3(0.030, 0.150, 0.120), vec3(0.14, 0.36, 0.20), fine), weed * 0.8);
	// roca viva con costras de color
	float steep = smoothstep(0.84, 0.66, n.y + (mid - 0.5) * 0.25);
	vec3 w = tri_weights(n);
	float r1 = tri_noise(noise_tex, wpos * 0.10, w);
	float r2 = mix(tri_noise(noise_tex, wpos * 0.07, w), tri_noise(noise_tex, wpos * 0.45, w), smoothstep(120.0, 35.0, -VERTEX.z));
	vec3 rock = mix(vec3(0.10, 0.10, 0.15), vec3(0.36, 0.32, 0.38), r2);
	rock = mix(rock, mix(vec3(0.30, 0.06, 0.18), vec3(0.62, 0.22, 0.34), r2), smoothstep(0.56, 0.68, r1) * 0.8);
	rock = mix(rock, mix(vec3(0.03, 0.18, 0.20), vec3(0.12, 0.42, 0.38), r2), smoothstep(0.44, 0.34, r1) * 0.8);
	vec3 col = mix(sand, rock, steep);
	// losas: mármol cortado, juntas con arena y dibujo dorado
	vec2 cell = p / 2.4;
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	vec2 inside = abs(fract(cell) - 0.5);
	float joint = smoothstep(0.455, 0.485, max(inside.x, inside.y));
	float tone = fract(sin(dot(floor(cell), vec2(12.98, 78.23))) * 43758.5);
	vec3 slab = mix(vec3(0.17, 0.18, 0.17), vec3(0.44, 0.41, 0.33), tone * 0.5 + r2 * 0.5);
	slab *= 1.0 - 0.45 * smoothstep(0.05, 0.0, abs(texture(noise_tex, p * 0.05 + tone).r - 0.5));
	float ring = smoothstep(0.10, 0.04, abs(fract(length(p - vec2(210.0, -1.0)) / 7.0) - 0.5) * 2.0);
	slab = mix(slab, mix(vec3(0.05, 0.36, 0.42), vec3(0.80, 0.58, 0.22), step(0.5, fract(atan(p.y + 1.0, p.x - 210.0) * 7.0))), ring * 0.8 * step(p.x, 500.0));
	float worn = smoothstep(0.40, 0.455, max(inside.x, inside.y) + (mid - 0.5) * 0.05); // canto redondeado
	slab *= mix(1.0, 1.22, worn * (1.0 - joint));
	slab = mix(slab, vec3(0.06, 0.20, 0.13) * (0.6 + 0.8 * fine), smoothstep(0.52, 0.62, r1 * 0.6 + fine * 0.4) * 0.55); // verdín
	slab = mix(slab, sand * 0.35, joint * 0.9);
	float dust = smoothstep(0.52, 0.68, big * 0.5 + mid * 0.5);  // arena que tapa partes
	float paved = COLOR.g * (1.0 - dust * 0.85) * flat_;
	col = mix(col, slab, paved);
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life);
	vec3 nn = tri_normal(wpos * 0.24, n, 0.25 + steep * 1.2);
	nn = tri_normal(wpos * 0.9, nn, (0.18 + steep * 0.7) * near);
	nn = normalize(nn + vec3(-1.9, 0.0, -0.55) * -sign(sin(phase * 0.5)) * cos(phase * 0.5) * 0.24 * flat_ * near * (1.0 - paved) * (1.0 - weed));
	vec2 edge = sign(fract(cell) - 0.5) * smoothstep(0.38, 0.49, inside);
	nn = normalize(nn + vec3(edge.x, 0.0, edge.y) * 0.75 * paved * near + vec3(fract(tone * 7.0) - 0.5, 0.0, fract(tone * 13.0) - 0.5) * 0.12 * paved);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(0.92, 0.42, paved * (1.0 - joint));
	SPECULAR = 0.3;
	AO = 1.0 - paved * joint * 0.6;
	EMISSION = ALBEDO * sun_net(wpos, n) * mix(0.25, 1.0, smoothstep(95.0, 30.0, -VERTEX.z)) * mix(0.45, 0.95, life) + wave_light(life) + frost(wpos, n, vec3(0.0), life);
}
