// La magia que vuelve: lo que queda a la izquierda de `bloom_x` tiene color; el resto está
// dormido, gris azulado y con niebla. En el borde pasa una ola de luz dorada.
uniform float bloom_x = -40.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;

// Grano fino que no se nota repetido: dos escalas giradas entre sí.
float grit(vec2 p) {
	return texture(noise_tex, mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * p * 0.47).r * 0.5 + texture(noise_tex, mat2(vec2(0.36, -0.93), vec2(0.93, 0.36)) * p * 1.03).r * 0.5;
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
	float a = texture(noise_tex, p * 0.052 + TIME * 0.011).r - texture(noise_tex, p * 0.060 - TIME * 0.009 + 0.4).r;
	float b = texture(noise_tex, p * 0.034 - TIME * 0.007 + 0.2).r - texture(noise_tex, p * 0.030 + TIME * 0.008).r;
	float net = pow(1.0 - min(1.0, abs(a) * 5.5), 4.0) + 0.6 * pow(1.0 - min(1.0, abs(b) * 6.0), 5.0);
	return net * smoothstep(-0.1, 0.7, n.y) * (1.0 - gloom);
}
uniform float moonlit = 0.0; // 1 = el valle (capítulo 1): dormido es noche de luna con escarcha
vec3 asleep(vec3 c) {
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
	float up = smoothstep(0.35, 0.9, n.y);
	float rime = smoothstep(0.52, 0.72, texture(noise_tex, w.xz * 0.045).r * 0.5 + grit(w.xz * 0.6) * 0.5);
	vec2 cell = floor(w.xz * 16.0 + w.y * 5.0);
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float glint = step(0.985, h) * pow(max(0.0, sin(h * 900.0 + dot(view_dir, vec3(19.0, 7.0, 13.0)) + TIME * 0.7)), 12.0);
	return (vec3(0.10, 0.17, 0.32) * rime * 0.35 + vec3(0.65, 0.85, 1.2) * glint) * up * (1.0 - life);
}
vec3 wave_light(float life) {
	if (moonlit > 0.5) {
		return vec3(1.0, 0.50, 0.12) * pow(4.0 * life * (1.0 - life), 5.0) * 0.40;
	}
	return vec3(1.0, 0.75, 0.30) * pow(4.0 * life * (1.0 - life), 3.0) * 0.55;
}
