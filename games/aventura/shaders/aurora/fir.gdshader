// Ramas de abeto con nieve cargada: se mecen con la ráfaga y dejan pasar un poco de luz.
// COLOR.r = qué tan afuera de la copa, COLOR.g = largo de la rama (cuánto se mece).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "aurora.gdshaderinc"
uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic;
uniform float snow = 0.6;
varying vec3 w;
varying vec3 up;
varying float hue;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hue = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float g = gust(w.xz);
	float t = TIME + hue * 6.0;
	float h = max(0.0, w.y - root.y);
	vec3 push = vec3(breeze.x, 0.0, breeze.y) * (g * 0.9 + 0.12 * sin(t * 1.1 + w.x * 0.3)) * h * h * 0.0032;
	push += vec3(sin(t * 2.3 + w.z * 1.7), sin(t * 2.9 + w.x * 2.1), cos(t * 2.6 + w.y * 1.9)) * (0.03 + 0.14 * g) * COLOR.g;
	VERTEX += to_mesh(MODEL_MATRIX, push);
	up = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y) || covers(w, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	vec4 c = texture(c_tex, UV);
	vec4 n = texture(n_tex, UV);
	vec3 a = mix(vec3(dot(c.rgb, vec3(0.33))), c.rgb, 0.75) * vec3(0.44, 0.66, 0.62) * mix(0.8, 1.15, hue);
	a *= mix(0.30, 1.0, COLOR.r);
	float lie = texture(noise_tex, w.xz * 0.35 + w.y * 0.21).r;
	float cap = smoothstep(0.50, 0.66, lie * 0.7 + COLOR.b * 0.55 + (n.g - 0.5) * 0.35 + (snow - 0.6)) * (FRONT_FACING ? 1.0 : 0.30);
	a = mix(a, vec3(0.86, 0.91, 1.0) * mix(0.55, 1.0, COLOR.r), cap);
	float life = wake_at(w);
	ALBEDO = mood_of(a, life);
	float lod = textureQueryLod(c_tex, UV).x;
	ALPHA = clamp((c.a + cap * 0.18 * step(0.05, c.a)) * (1.0 + max(0.0, lod) * 0.55), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(c_tex, 0));
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = a * 0.35;
	EMISSION = a * (vec3(0.005, 0.011, 0.026) + aurora_on(w, vec3(0.0, 0.8, 0.0), life) * 0.15) * COLOR.r + wave_light(life) * a * vec3(0.35, 1.2, 2.6);
}
