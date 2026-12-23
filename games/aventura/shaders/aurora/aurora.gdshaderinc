// Común a toda la montaña: lo de siempre (viento, magia que despierta, huecos delante de cámara)
// más la luz de la aurora, que recorre la nieve como si las cortinas pasaran por arriba.
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform float aurora = 0.0; // 0 apagada, 1 plena
uniform vec3 moon = vec3(-0.3, 0.6, -0.7);

vec3 aurora_tone(vec2 p, float t) {
	float a = textureLod(noise_tex, p * 0.0042 + vec2(t * 0.0060, -t * 0.0032), 0.0).r;
	float b = textureLod(noise_tex, p * 0.0090 + vec2(-t * 0.0085, t * 0.0050) + 0.4, 0.0).r;
	float band = smoothstep(0.40, 0.62, a) * (0.55 + 0.9 * smoothstep(0.35, 0.7, b));
	return mix(vec3(0.14, 0.72, 0.62), vec3(0.42, 0.30, 1.0), smoothstep(0.42, 0.66, b)) * band;
}
// Luz que cae de arriba sobre una cara con normal `n` (del mundo).
vec3 aurora_on(vec3 w, vec3 n, float life) {
	return aurora_tone(w.xz, TIME) * (0.35 + 0.65 * clamp(n.y, 0.0, 1.0)) * aurora * mix(0.15, 1.0, life);
}
uniform float whole = 0.0; // 1 = nunca se vuelve trama (el trineo: la gente va arriba)
uniform vec4 heroes_at[8]; // dónde está cada persona; w = 1 si hay que verla
// Trama fina: abre un hueco entre la cámara y cada personaje, para que ninguno quede tapado.
bool covers(vec3 w, vec3 eye, vec2 frag) {
	if (whole > 0.5) {
		return false;
	}
	float open = 0.0;
	for (int i = 0; i < 8; i++) {
		if (heroes_at[i].w > 0.5) {
			vec3 to = heroes_at[i].xyz - eye;
			float t = dot(w - eye, to) / dot(to, to);
			if (t > 0.0 && t < 1.0) {
				open = max(open, smoothstep(2.1, 1.1, distance(w, eye + to * t)) * smoothstep(1.0, 0.96, t));
			}
		}
	}
	return fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715)))) < open;
}
// La bajada ocurre lejos del resto: ahí ya está todo despierto.
float wake_at(vec3 w) {
	return w.x > 2500.0 ? 0.92 : life_at(w);
}
float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
// Destellos de escarcha: cristalitos con su propia inclinación; brillan sólo desde algún ángulo.
float glint(vec3 w, vec3 view, float dist, float many) {
	float lod = max(0.0, floor(log2(max(dist, 1.0) / 5.0)) + 1.0);
	float cell = 0.028 * exp2(lod);
	vec3 q = w / cell;
	vec3 c = floor(q);
	float h = hash3(c);
	vec3 tilt = normalize(vec3(h, hash3(c + 7.7), hash3(c + 19.3)) * 2.0 - 1.0 + vec3(0.0, 0.9, 0.0));
	float s = pow(max(0.0, dot(reflect(-view, tilt), normalize(moon))), 24.0);
	float dot_ = smoothstep(0.42, 0.10, length(fract(q) - 0.5));
	return step(1.0 - many, hash3(c + 3.1)) * s * dot_;
}
vec4 tri(sampler2D t, vec3 p, vec3 n, float k) {
	vec3 a = pow(abs(n), vec3(4.0));
	a /= a.x + a.y + a.z;
	return texture(t, p.zy * k) * a.x + texture(t, p.xz * k) * a.y + texture(t, p.xy * k) * a.z;
}
