// Marcas en el piso: ondas que se abren, avisos de ataque del jefe y círculo de cada persona.
// INSTANCE_CUSTOM = (nacimiento, duración, tipo: 0 onda, 1 aviso redondo, 2 aviso recto, 3 anillo fijo, libre)
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float now = 0.0;
varying vec4 tint;
varying vec4 info;

void vertex() {
	tint = COLOR;
	info = INSTANCE_CUSTOM;
	float t = (now - info.x) / max(0.001, info.y);
	if (t < 0.0 || t > 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float t = clamp((now - info.x) / max(0.001, info.y), 0.0, 1.0);
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float a = 0.0;
	if (info.z < 0.5) {
		float r = 1.0 - pow(1.0 - t, 3.0);
		a = (smoothstep(r - 0.28, r, d) - smoothstep(r, r + 0.03, d)) * (1.0 - t);
	} else if (info.z < 1.5) {
		a = step(d, 1.0) * (0.22 + 0.5 * step(d, t)) + smoothstep(0.07, 0.0, abs(d - 0.96));
		a *= 0.7 + 0.3 * sin(t * 40.0);
	} else if (info.z < 2.5) {
		float along = UV.y;
		a = step(abs(q.x), 1.0) * (0.25 + 0.55 * step(along, t)) + smoothstep(0.1, 0.0, abs(abs(q.x) - 0.94));
		a *= 0.6 + 0.4 * step(0.5, fract(along * 6.0 - t * 5.0 + abs(q.x) * 0.5));
	} else {
		a = smoothstep(0.10, 0.02, abs(d - 0.86)) + 0.22 * smoothstep(0.9, 0.0, d);
	}
	ALBEDO = tint.rgb * a * tint.a * 0.9;
}
