// Arena del capítulo 3: ondas del viento, granos de cristal que brillan al mover la cámara y,
// en el templo, losas con dibujos. COLOR.r = sendero pisado · COLOR.g = losas.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
#include "detalle.gdshaderinc"
uniform float lift = 1.0; // en Ultra la luz que rebota se come parte del brillo
uniform float blow = 0.0; // tormenta: arena que corre por el piso
varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = NORMAL;
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 n = normalize(wnor);
	float near = smoothstep(75.0, 12.0, -VERTEX.z);
	float big = texture(noise_tex, p * 0.010).r;
	float mid = texture(noise_tex, p * 0.055).r;
	float fine = grit(p * 0.9);
	// ondas: finitas, torcidas, más marcadas del lado del viento
	float bend = texture(noise_tex, p * 0.006).r * 9.0 + mid * 0.55;
	float phase = p.x * 6.6 + p.y * 2.0 + bend * 3.0;
	float wave = 0.5 + 0.5 * sin(phase);
	wave = 1.0 - abs(sin(phase * 0.5)); // cresta filosa
	wave = mix(wave, wave * wave, 0.5);
	float lee = smoothstep(0.93, 0.80, n.y); // cara empinada: arena que resbaló, lisa
	float ripple = near * (1.0 - lee) * (1.0 - COLOR.r * 0.7) * smoothstep(0.25, 0.45, big + 0.1);
	vec3 col = mix(vec3(0.40, 0.215, 0.125), vec3(0.62, 0.40, 0.245), fine * 0.35 + mid * 0.65);
	col = mix(col, vec3(0.60, 0.30, 0.235), smoothstep(0.42, 0.66, big) * 0.45);      // manchones rosados
	col = mix(col, vec3(0.76, 0.56, 0.36), smoothstep(3.0, 6.5, wpos.y) * 0.35);   // crestas doradas
	col *= mix(1.0, mix(0.80, 1.12, wave), ripple);
	col = mix(col, col * vec3(1.05, 0.86, 0.80), lee * 0.7);
	col = mix(col, vec3(0.72, 0.46, 0.27) * (0.8 + 0.4 * fine), COLOR.r * 0.6);
	// arena que corre con el viento
	vec2 q = vec2(dot(p, vec2(0.95, 0.30)), dot(p, vec2(-0.30, 0.95)));
	float veil = texture(noise_tex, vec2(q.x * 0.016 + TIME * 0.045, q.y * 0.10 + mid * 0.15)).r * texture(noise_tex, vec2(q.x * 0.034 + TIME * 0.075, q.y * 0.21)).r;
	veil = smoothstep(0.24, 0.40, veil) * near * (1.0 - blow); // velos finos que siempre corren sobre las dunas
	col = mix(col, vec3(0.86, 0.63, 0.42), veil * 0.42);
	float run = texture(noise_tex, vec2(p.x * 0.05 + TIME * 0.55, p.y * 0.22)).r * texture(noise_tex, vec2(p.x * 0.11 + TIME * 0.8, p.y * 0.30)).r;
	col = mix(col, vec3(0.78, 0.56, 0.36), smoothstep(0.24, 0.42, run) * blow * 0.7);
	// losas del templo
	vec2 cell = p / 3.0;
	vec2 id = floor(cell);
	vec2 in_ = abs(fract(cell) - 0.5);
	float joint = smoothstep(0.462, 0.487, max(in_.x, in_.y));
	float tone = fract(sin(dot(id, vec2(12.98, 78.23))) * 43758.5);
	vec3 slab = mix(vec3(0.42, 0.24, 0.14), vec3(0.62, 0.40, 0.24), tone * 0.6 + mid * 0.4) * (0.72 + 0.5 * fine);
	float inlay = step(0.72, tone) * smoothstep(0.03, 0.0, abs(length(fract(cell) - 0.5) - 0.30)); // aros de turquesa
	inlay += step(tone, 0.10) * smoothstep(0.03, 0.0, abs(in_.x + in_.y - 0.32));
	slab = mix(slab, vec3(0.03, 0.42, 0.42), clamp(inlay, 0.0, 1.0));
	float worn = smoothstep(0.415, 0.465, max(in_.x, in_.y) + (mid - 0.5) * 0.04);
	slab *= mix(1.0, 1.22, worn);
	slab *= 1.0 - 0.40 * smoothstep(0.035, 0.0, abs(texture(noise_tex, p * 0.045 + tone).r - 0.5)); // rajaduras
	slab *= 1.0 - joint * 0.65;
	float dust = smoothstep(0.50, 0.66, big * 0.55 + mid * 0.45);
	float paved = COLOR.g * (1.0 - dust * 0.9);
	col = mix(col, slab, paved);
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life) * lift;
	vec3 nn = tri_normal(wpos * 0.22, n, 0.16);
	nn = tri_normal(wpos * 1.1, nn, 0.22 * near);
	nn = normalize(nn + vec3(-2.6, 0.0, -0.7) * -sign(sin(phase * 0.5)) * cos(phase * 0.5) * 0.12 * ripple * (1.0 - paved));
	vec2 edge = sign(fract(cell) - 0.5) * smoothstep(0.40, 0.492, in_);
	nn = normalize(nn + vec3(edge.x, 0.0, edge.y) * 0.8 * paved * near + vec3(fract(tone * 7.0) - 0.5, 0.0, fract(tone * 13.0) - 0.5) * 0.10 * paved);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(0.90, 0.40, paved * (1.0 - joint));
	SPECULAR = 0.3;
	// granitos de cristal: cada uno brilla sólo desde un ángulo
	vec2 g = p * 7.0;
	vec2 gi = floor(g);
	float seed = fract(sin(dot(gi, vec2(41.3, 289.1))) * 43758.5);
	float dot_ = smoothstep(0.30, 0.05, length(fract(g) - 0.5));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - wpos);
	float flash = pow(abs(sin(seed * 91.0 + dot(eye, vec3(23.0, 9.0, 17.0)) * 2.5 + TIME * 0.35)), 14.0);
	float glint = step(0.88, seed) * dot_ * flash * smoothstep(34.0, 8.0, -VERTEX.z) * (1.0 - paved);
	EMISSION = mix(vec3(0.6, 0.9, 1.0), vec3(1.0, 0.8, 0.5), fract(seed * 17.0)) * glint * 1.6 * life + wave_light(life) + vec3(0.03, 0.6, 0.55) * inlay * paved * 0.35 * life + frost(wpos, n, vec3(0.0), life);
	EMISSION += moon_fill(ALBEDO, life);
}
