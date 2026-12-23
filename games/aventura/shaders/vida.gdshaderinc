// La magia que vuelve: lo que queda a la izquierda de `bloom_x` tiene color; el resto está
// dormido, gris azulado y con niebla. En el borde pasa una ola de luz dorada.
uniform float bloom_x = -40.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;

float life_at(vec3 w) {
	if (w.x > 2500.0) {
		return 1.0; // el cielo del vuelo
	}
	float n = texture(noise_tex, w.xz * 0.013).r * 16.0 + texture(noise_tex, w.xz * 0.07 + w.y * 0.03).r * 6.0;
	return smoothstep(5.0, -5.0, w.x + n - 11.0 - bloom_x);
}
vec3 asleep(vec3 c) {
	float g = dot(c, vec3(0.3, 0.55, 0.15));
	return mix(vec3(g), c, 0.10) * vec3(0.62, 0.70, 0.95) + vec3(0.008, 0.010, 0.018);
}
vec3 wave_light(float life) {
	return vec3(1.0, 0.75, 0.30) * pow(4.0 * life * (1.0 - life), 3.0) * 0.55;
}
