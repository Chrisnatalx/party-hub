// Copas y enredaderas: las mismas hojas recortadas, pero iluminadas como un volumen redondo. Con la normal
// de cada planchita y la luz atravesándolas, de lejos quedaban recortes planos y quemados, y de cerca a contraluz, negros.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, alpha_to_coverage;
#include "cloud.gdshaderinc"
uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic;
uniform float hang = 0.0; // 1 = cortina que cuelga de un borde, no copa
uniform vec3 heart = vec3(0.0, 4.6, 0.0);
varying vec3 round_;
varying vec3 local_;
varying float deep;
varying float hue;
varying vec3 w;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	hue = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	deep = COLOR.r;
	local_ = VERTEX;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	round_ = VERTEX - heart;
	NORMAL = normalize(mix(round_ * vec3(1.0, 0.8, 1.0) + vec3(0.0, 0.6, 0.0), vec3(NORMAL.x * 0.5, 0.6, 1.0), hang));
	float t = TIME * 1.1 + hue * 6.0;
	VERTEX += vec3(sin(t + VERTEX.y * 0.7), 0.3 * sin(t * 1.7 + VERTEX.x), cos(t * 0.8 + VERTEX.y * 0.6)) * 0.10 * COLOR.g;
	VERTEX += to_mesh(MODEL_MATRIX, vec3(breeze.x, 0.0, breeze.y) * gust(w.xz) * 0.26 * COLOR.g);
}
void fragment() {
	if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y)) {
		discard;
	}
	vec4 c = texture(c_tex, UV);
	float lod = textureQueryLod(c_tex, UV).x;
	ALPHA = clamp(c.a * (1.0 + max(0.0, lod) * 0.25), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(c_tex, 0));
	// dorados, rosados y verdes, uno por árbol
	vec3 tint = hue < 0.4 ? vec3(1.30, 0.86, 0.40) : (hue < 0.72 ? vec3(1.36, 0.72, 0.66) : vec3(0.78, 0.94, 0.48));
	float clump = smoothstep(0.34, 0.66, texture(noise_tex, local_.xy * 0.19 + local_.z * 0.13 + hue).r); // ramas claras y huecos
	tint = mix(tint, vec3(0.80, 0.98, 0.50), hang);
	float under = mix(smoothstep(-2.6, 2.4, round_.y), smoothstep(-5.5, 0.0, local_.y), hang); // la panza de la copa, en sombra
	float shade = mix(0.45, 1.0, deep) * mix(0.58, 1.12, clump) * mix(0.62, 1.0, under);
	vec3 a = c.rgb * tint * shade * 2.3;
	float life = awake(w);
	a = mood_of(min(a, vec3(0.62)), life);
	ALBEDO = a;
	EMISSION = wave_light(life) * a * 1.5;
	vec3 n = texture(n_tex, UV).rgb;
	vec3 whole = FRONT_FACING ? NORMAL : -NORMAL; // es la del volumen: no se da vuelta con la planchita
	NORMAL = normalize(whole + vec3(n.xy - 0.5, 0.0) * 0.7);
	ROUGHNESS = 0.95;
	BACKLIGHT = a * vec3(0.75, 0.55, 0.25) * deep;
	AO = mix(0.45, 1.0, deep);
	AO_LIGHT_AFFECT = 0.5;
}
