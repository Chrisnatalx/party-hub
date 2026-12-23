// Rayo de sol que baja por el agua: lámina suave que siempre mira a la cámara (gira en Y).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never, fog_disabled;
#include "vida.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float seed = MODEL_MATRIX[3].x * 0.37;
	float side = sin(UV.x * PI);
	float strands = texture(noise_tex, vec2(UV.x * 0.55 + seed + TIME * 0.006, 0.3 + TIME * 0.004)).r;
	strands = smoothstep(0.42, 0.75, strands);
	float breathe = 0.55 + 0.45 * sin(TIME * 0.45 + seed * 5.0);
	float tall = smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.08, UV.y);
	float near = smoothstep(4.0, 14.0, -VERTEX.z) * smoothstep(95.0, 50.0, -VERTEX.z);
	ALBEDO = vec3(0.50, 0.92, 0.86) * side * side * strands * breathe * tall * near * 0.34 * (1.0 - gloom) * mix(0.35, 1.0, life_at(wpos));
}
