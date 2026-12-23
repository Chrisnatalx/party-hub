// Agua que cae al vacío: hilos que se estiran, se deshacen en bruma y no llegan a ningún lado.
// UV.x = a lo ancho · UV.y = 0 arriba, 1 abajo
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
#include "cloud.gdshaderinc"
varying vec3 w;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 push = vec3(breeze.x, 0.0, breeze.y) * (0.6 + gust(at.xz)) * UV.y * UV.y * 3.2;
	VERTEX += to_mesh(MODEL_MATRIX, push);
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float y = sqrt(UV.y) * 2.4 - TIME * 0.42; // acelera al caer
	float wide = texture(noise_tex, vec2(UV.x * 0.30, y * 0.16)).r;
	float thin = texture(noise_tex, vec2(UV.x * 1.30 + 0.3, y * 0.22)).r;
	float fine = texture(noise_tex, vec2(UV.x * 3.10 + 0.7, y * 0.40)).r;
	float strand = smoothstep(0.30, 0.68, wide * 0.42 + thin * 0.36 + fine * 0.22);
	float edge = min(UV.x, 1.0 - UV.x) * 2.0;
	float body = smoothstep(0.0, 0.5, edge + (thin - 0.55) * 0.5);
	float mist = smoothstep(0.25, 1.0, UV.y);
	vec3 c = mix(vec3(0.42, 0.62, 0.70), vec3(0.97, 0.98, 1.0), clamp(strand + mist * 0.6, 0.0, 1.0));
	float life = awake(w);
	ALBEDO = mood_of(c, life);
	EMISSION = ALBEDO * 0.10;
	BACKLIGHT = ALBEDO * vec3(1.0, 0.85, 0.7) * 0.8;
	ROUGHNESS = 0.3;
	ALPHA = body * mix(mix(0.35, 0.95, strand), strand * 0.55, mist) * smoothstep(1.0, 0.35, UV.y + (wide - 0.5) * 0.6) * smoothstep(0.0, 0.03, UV.y + 0.015);
}
