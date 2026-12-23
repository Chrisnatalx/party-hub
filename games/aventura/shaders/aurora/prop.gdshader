// Lo que se arma por código (casas, trineo, faroles, campanas): color por vértice, veta de madera
// escaneada donde es áspero, nieve encima y ventanas que alumbran.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "aurora.gdshaderinc"
uniform sampler2D g_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D g_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float snow = 0.6;
uniform float grain = 0.45;
varying vec3 w;
varying vec3 wn;
varying vec3 o;
varying vec3 on;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	o = VERTEX;
	on = NORMAL;
}
void fragment() {
	if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y) || covers(w, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float woody = smoothstep(0.74, 0.86, UV2.x);
	vec3 n0 = normalize(on);
	vec4 g = tri(g_c, o, n0, 0.55);
	vec2 gn = tri(g_n, o, n0, 0.55).rg * 2.0 - 1.0;
	float tone = dot(g.rgb, vec3(0.33));
	col *= mix(1.0, clamp(0.35 + tone * 2.6, 0.3, 1.7), woody * grain * 1.6);
	vec3 n = normalize(wn + vec3(gn.x, gn.y, -gn.x) * 0.55 * woody);
	float patchy = texture(noise_tex, w.xz * 0.21 + w.y * 0.09).r;
	float cap = smoothstep(0.50, 0.72, n.y + (patchy - 0.5) * 0.8 + (snow - 0.6)) * step(COLOR.a, 0.05) * step(0.01, snow);
	col = mix(col, vec3(0.90, 0.94, 1.0), cap);
	float life = wake_at(w);
	ALBEDO = mix(mood_of(col, life), col, COLOR.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(clamp(UV2.x, 0.05, 1.0), 0.72, cap);
	METALLIC = UV2.y * (1.0 - cap);
	SPECULAR = 0.4;
	vec3 view = normalize(CAMERA_POSITION_WORLD - w);
	EMISSION = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * COLOR.a * 2.6;
	EMISSION += col * (vec3(0.006, 0.012, 0.028) + aurora_on(w, n, life) * 0.15) * (1.0 - COLOR.a) + glint(w, view, distance(CAMERA_POSITION_WORLD, w), 0.10) * cap * mix(0.6, 2.0, life);
}
