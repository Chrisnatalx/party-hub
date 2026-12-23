// La superficie del mar vista desde abajo: una red de luz que se mueve.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
#include "vida.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_tex, p * 0.020 + TIME * 0.010).r - texture(noise_tex, p * 0.024 - TIME * 0.008 + 0.4).r;
	float b = texture(noise_tex, p * 0.055 - TIME * 0.016).r - texture(noise_tex, p * 0.050 + TIME * 0.013 + 0.2).r;
	float net = pow(1.0 - min(1.0, abs(a) * 5.0), 3.0) + 0.7 * pow(1.0 - min(1.0, abs(b) * 5.0), 4.0);
	float away = smoothstep(130.0, 30.0, length(VERTEX));
	ALBEDO = vec3(0.45, 0.90, 0.90) * net * away * (1.0 - gloom) * mix(0.3, 0.9, life_at(wpos));
}
