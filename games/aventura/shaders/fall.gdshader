// Cascada de las islas: hilos de agua que caen, espuma arriba y bruma abajo.
// UV.x = a lo ancho · UV.y = 0 arriba, 1 abajo
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
#include "vida.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(UV.y * 5.0 - TIME * 1.6) * UV.y * 0.25;
}

void fragment() {
	float fall = UV.y * 1.3 - TIME * 0.32;
	float wide = texture(noise_tex, vec2(UV.x * 0.22, fall * 0.10)).r;
	float thin = texture(noise_tex, vec2(UV.x * 0.75 + 0.3, fall * 0.22)).r;
	float strand = smoothstep(0.30, 0.70, wide * 0.5 + thin * 0.5);
	float side = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float foam = max(smoothstep(0.12, 0.0, UV.y), smoothstep(0.45, 1.0, UV.y) * 0.8);
	vec3 col = mix(vec3(0.16, 0.46, 0.72), vec3(0.86, 0.95, 1.0), clamp(strand * 0.85 + foam * 0.5, 0.0, 1.0));
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life);
	EMISSION = ALBEDO * 0.25;
	ROUGHNESS = 0.25;
	ALPHA = side * mix(0.55, 0.95, strand) * smoothstep(1.0, 0.45, UV.y + (thin - 0.5) * 0.5);
}
