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
vec3 asleep(vec3 c) {
	float g = dot(c, vec3(0.3, 0.55, 0.15));
	g = pow(max(g, 0.0), 1.25) * 1.35; // más contraste: dormido no es lavado
	return mix(vec3(g), c, 0.12) * vec3(0.55, 0.68, 1.02) + vec3(0.004, 0.006, 0.014);
}
vec3 wave_light(float life) {
	return vec3(1.0, 0.75, 0.30) * pow(4.0 * life * (1.0 - life), 3.0) * 0.55;
}
