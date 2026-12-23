// Común a la Ciudad de las Nubes: la magia que vuelve (igual que en el bosque de cine) y la
// tinta del Olvido, que mancha las cosas y después las borra.
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform float ink_x = -999.0; // en el camino que se borra: hasta dónde llegó
uniform float fade6[6]; // arena: 0 = entero · hasta 0.5 se mancha · 1 = no está

float awake(vec3 w) {
	return w.x > 2500.0 ? 1.0 : life_at(w); // el cielo del vuelo ya despertó
}
// x = cuánta tinta cubre · y = 1: acá no hay nada
vec2 ink_at(vec3 w) {
	float e = 0.0;
	if (w.x > 330.0 && w.x < 474.0) {
		e = smoothstep(ink_x + 7.0, ink_x - 2.0, w.x);
	} else if (w.x > 1470.0 && w.x < 1530.0) {
		vec2 d = w.xz - vec2(1500.0, 0.0);
		int s = int(floor(mod(atan(d.y, d.x) + 6.28318, 6.28318) / 6.28318 * 6.0)) % 6;
		e = fade6[s] * smoothstep(5.3, 6.0, length(d));
	}
	if (e < 0.004) {
		return vec2(0.0);
	}
	float n = smoothstep(0.24, 0.76, texture(noise_tex, w.xz * 0.045 + w.y * 0.03).r * 0.7 + texture(noise_tex, w.xz * 0.21 - w.y * 0.09).r * 0.3);
	return vec2(smoothstep(0.0, 0.16, e * 1.45 - n * 0.9), step(n, (e - 0.5) * 2.2) * step(0.5, e));
}
const vec3 INK = vec3(0.006, 0.005, 0.016);
// Filo violeta de la tinta
vec3 ink_rim(float ink) {
	return vec3(0.30, 0.12, 0.85) * pow(4.0 * ink * (1.0 - ink), 3.0) * 0.5;
}
