// Piedra, corteza y madera escaneadas, con nieve encima de lo que mira al cielo.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "aurora.gdshaderinc"
uniform sampler2D c_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float snow = 0.7;
uniform float painted = 0.0; // 1 = corteza de los abetos (COLOR.g = sombra de la raíz)
varying vec3 w;
varying vec3 wn;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y) || covers(w, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	vec4 c = texture(c_tex, UV);
	vec4 n = texture(n_tex, UV);
	vec3 nm = vec3(n.rg * 2.0 - 1.0, 0.0);
	vec3 wd = normalize(wn + (INV_VIEW_MATRIX * vec4(TANGENT * nm.x + BINORMAL * nm.y, 0.0)).xyz * 0.7);
	float patchy = texture(noise_tex, w.xz * 0.13 + w.y * 0.07).r;
	float blown = dot(wn.xz, -normalize(breeze)) * 0.35; // la ventisca la pega de un lado
	float cap = smoothstep(0.46, 0.66, wd.y + (patchy - 0.5) * 0.9 + blown + (snow - 0.7) * 1.3 + 0.10);
	vec3 base = mix(vec3(dot(c.rgb, vec3(0.33))), c.rgb, 0.6) * tint;
	vec3 a = mix(base, vec3(0.90, 0.94, 1.0), cap);
	float life = wake_at(w);
	vec3 view = normalize(CAMERA_POSITION_WORLD - w);
	float shine = glint(w, view, distance(CAMERA_POSITION_WORLD, w), 0.12) * cap;
	ALBEDO = mood_of(a, life);
	NORMAL_MAP = vec3(mix(n.rg, vec2(0.5) + (n.rg - 0.5) * 0.25, cap), 1.0);
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = mix(clamp(n.b, 0.4, 1.0), 0.7, cap);
	AO = mix(n.a, 1.0, cap) * (1.0 - COLOR.g * painted);
	AO_LIGHT_AFFECT = 0.5;
	SPECULAR = 0.35;
	vec3 sky = aurora_on(w, wd, life);
	EMISSION = a * (vec3(0.006, 0.012, 0.028) + sky * 0.16) + shine * vec3(0.8, 0.9, 1.0) * mix(0.6, 2.2, life) + wave_light(life) * a * vec3(0.35, 1.2, 2.6);
}
