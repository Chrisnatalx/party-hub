// La magia que vuelve: lo que queda a la izquierda de `bloom_x` tiene color; el resto está
// dormido, gris azulado y con niebla. En el borde pasa una ola de luz dorada.
uniform float bloom_x = -40.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;

// Grano fino que no se nota repetido: dos escalas giradas entre sí.
float grit(vec2 p) {
	return texture(noise_tex, mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * p * 0.47).r * 0.5 + texture(noise_tex, mat2(vec2(0.36, -0.93), vec2(0.93, 0.36)) * p * 1.03).r * 0.5;
}
// Viento: ráfagas anchas que cruzan el campo. Todo lo que se mueve usa la misma, y por eso
// se ven pasar por el pasto, los arbustos y los árboles una detrás de otra.
uniform vec2 breeze = vec2(1.0, 0.28);
uniform float gale = 1.0; // 1 = brisa
float gust(vec2 p) {
	float a = textureLod(noise_tex, p * 0.0105 - breeze * TIME * 0.050, 0.0).r;
	float b = textureLod(noise_tex, p * 0.031 - breeze * TIME * 0.085 + 0.37, 0.0).r;
	return smoothstep(0.38, 0.68, a * 0.72 + b * 0.28) * gale;
}
// Lleva un empujón del mundo al espacio de la malla (cada mata está girada distinto).
vec3 to_mesh(mat4 m, vec3 d) {
	return (d * mat3(m)) / max(dot(m[0].xyz, m[0].xyz), 0.0001);
}
float life_at(vec3 w) {
	if (w.x > 2500.0) {
		return 1.0; // el cielo del vuelo
	}
	float n = texture(noise_tex, w.xz * 0.013).r * 16.0 + texture(noise_tex, w.xz * 0.07 + w.y * 0.03).r * 6.0;
	return smoothstep(5.0, -5.0, w.x + n - 11.0 - bloom_x);
}
// Bajo el mar (capítulo 2): red de luz que baila sobre todo lo que mira hacia arriba.
uniform float sea = 0.0;
uniform float gloom = 0.0; // 1 = la fosa, donde no llega el sol
float sun_net(vec3 w, vec3 n) {
	if (sea < 0.5) {
		return 0.0;
	}
	vec2 p = w.xz + w.y * vec2(0.35, 0.2);
	vec2 bend = vec2(texture(noise_tex, p * 0.021 + TIME * 0.012).r, texture(noise_tex, p * 0.019 - TIME * 0.010 + 0.6).r) * 7.0;
	float a = texture(noise_tex, (p + bend) * 0.046 + TIME * 0.010).r - texture(noise_tex, (p - bend) * 0.052 - TIME * 0.008 + 0.4).r;
	float b = texture(noise_tex, (p - bend) * 0.027 - TIME * 0.006 + 0.2).r - texture(noise_tex, (p + bend) * 0.024 + TIME * 0.007).r;
	float net = pow(1.0 - min(1.0, abs(a) * 5.0), 6.0) * 1.35 + 0.7 * pow(1.0 - min(1.0, abs(b) * 5.5), 7.0);
	float broad = texture(noise_tex, p * 0.008 + TIME * 0.006).r; // zonas más claras que se corren
	return net * mix(0.45, 1.35, smoothstep(0.35, 0.65, broad)) * smoothstep(-0.1, 0.7, n.y) * (1.0 - gloom);
}
// Cómo se ve lo dormido: 1 = noche de luna con escarcha (valle) · 2 = mar de noche con
// plancton que brilla (arrecife) · 3 = noche violeta del desierto (dunas).
uniform float moonlit = 0.0;
vec3 asleep(vec3 c) {
	if (moonlit > 1.5) {
		float v = sqrt(max(dot(c, vec3(0.35, 0.5, 0.15)), 0.0));
		bool deep = moonlit < 2.5;
		vec3 dark = deep ? vec3(0.004, 0.012, 0.055) : vec3(0.012, 0.010, 0.075);
		vec3 half_ = deep ? vec3(0.018, 0.075, 0.240) : vec3(0.075, 0.065, 0.360);
		vec3 light = deep ? vec3(0.22, 0.50, 0.90) : vec3(0.42, 0.46, 1.25);
		vec3 night = mix(mix(dark, half_, smoothstep(0.06, 0.52, v)), light, smoothstep(0.46, 0.98, v));
		return mix(night, c * (deep ? vec3(0.45, 0.95, 1.5) : vec3(0.50, 0.55, 1.70)), 0.14);
	}
	if (moonlit > 0.5) {
		float v = sqrt(max(dot(c, vec3(0.3, 0.55, 0.15)), 0.0)); // parejo a la vista
		vec3 night = mix(vec3(0.010, 0.022, 0.100), vec3(0.060, 0.150, 0.480), smoothstep(0.05, 0.50, v));
		night = mix(night, vec3(0.34, 0.60, 1.05), smoothstep(0.45, 0.95, v));
		return mix(night, c * vec3(0.55, 0.85, 1.9), 0.16);
	}
	float g = dot(c, vec3(0.3, 0.55, 0.15));
	g = pow(max(g, 0.0), 1.25) * 1.35; // más contraste: dormido no es lavado
	return mix(vec3(g), c, 0.12) * vec3(0.55, 0.68, 1.02) + vec3(0.004, 0.006, 0.014);
}
// Escarcha: blanquea lo que mira al cielo y chispea al moverse la cámara.
vec3 frost(vec3 w, vec3 n, vec3 view_dir, float life) {
	if (moonlit < 0.5 || life > 0.98) {
		return vec3(0.0);
	}
	if (moonlit > 1.5) { // plancton que respira (mar) o granos de estrella (desierto)
		bool deep = moonlit < 2.5;
		vec2 g = (w.xz + w.y * vec2(0.6, 0.3)) * (deep ? 3.2 : 5.0);
		vec2 id = floor(g);
		float r = fract(sin(dot(id, vec2(41.3, 289.1))) * 43758.5453);
		vec2 at = 0.25 + 0.5 * vec2(fract(r * 37.0), fract(r * 91.0));
		float spot = smoothstep(deep ? 0.13 : 0.09, 0.0, length(fract(g) - at));
		float breath = pow(0.5 + 0.5 * sin(TIME * (0.5 + r) + r * 60.0), 3.0);
		vec3 tint = deep ? mix(vec3(0.10, 0.85, 1.0), vec3(0.55, 0.35, 1.0), step(0.6, fract(r * 13.0))) : mix(vec3(1.0, 0.65, 0.95), vec3(0.6, 0.75, 1.0), step(0.5, fract(r * 13.0)));
		return tint * step(deep ? 0.80 : 0.88, r) * spot * breath * (1.0 - life) * (1.0 - gloom * 0.7) * 1.3;
	}
	float up = smoothstep(0.35, 0.9, n.y);
	float rime = smoothstep(0.52, 0.72, texture(noise_tex, w.xz * 0.045).r * 0.5 + grit(w.xz * 0.6) * 0.5);
	vec2 cell = floor(w.xz * 16.0 + w.y * 5.0);
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float glint = step(0.985, h) * pow(max(0.0, sin(h * 900.0 + dot(view_dir, vec3(19.0, 7.0, 13.0)) + TIME * 0.7)), 12.0);
	return (vec3(0.10, 0.17, 0.32) * rime * 0.35 + vec3(0.65, 0.85, 1.2) * glint) * up * (1.0 - life);
}
// El sol bajo del desierto es naranja y ensucia el violeta: la noche pone su propia luz.
vec3 moon_fill(vec3 a, float life) {
	return moonlit > 2.5 ? a * vec3(0.12, 0.21, 0.48) * (1.0 - life) : vec3(0.0);
}
vec3 wave_light(float life) {
	if (moonlit > 0.5) {
		vec3 rim = moonlit < 1.5 ? vec3(1.0, 0.50, 0.12) : (moonlit < 2.5 ? vec3(0.15, 0.95, 0.80) : vec3(1.0, 0.36, 0.20));
		return rim * pow(4.0 * life * (1.0 - life), 5.0) * 0.30;
	}
	return vec3(1.0, 0.75, 0.30) * pow(4.0 * life * (1.0 - life), 3.0) * 0.55;
}
