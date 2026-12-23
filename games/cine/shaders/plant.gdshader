// Hojas escaneadas: recorte, luz que las atraviesa, viento y pasto que se aparta.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "cine.gdshaderinc"
uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float sway = 0.25; // cuánto se mueve por metro de alto
uniform float card = 0.0;  // 1 = planchita de copa (COLOR.r = profundidad en la copa)
uniform float shine = 0.9; // luz que pasa a través
uniform float range_ = 0.0; // se achica antes de desaparecer
varying vec3 w;
varying float hue;
varying float deep;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hue = fract(sin(dot(card > 0.5 ? floor(w.xz * 0.3) : root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	deep = card > 0.5 ? COLOR.r : clamp((w.y - root.y) * 2.5, 0.0, 1.0);
	float far = distance(root, CAMERA_POSITION_WORLD);
	if (range_ > 0.0) {
		VERTEX *= smoothstep(range_, range_ * 0.72, far);
	}
	float h = card > 0.5 ? COLOR.g : max(0.0, w.y - root.y);
	float g = gust(w.xz);
	float t = TIME + hue * 6.0;
	vec3 push = vec3(breeze.x, 0.0, breeze.y) * (g * 1.1 + 0.18 * sin(t * 1.3 + w.x * 0.4));
	push += vec3(sin(t * 4.1 + w.x * 3.0), sin(t * 3.3 + w.z * 3.0) * 0.6, cos(t * 3.7 + w.y * 4.0)) * (0.05 + 0.16 * g);
	push *= sway * h;
	if (card < 0.5) {
		for (int i = 0; i < 8; i++) {
			if (feet[i].w > 0.5) {
				vec2 d = w.xz - feet[i].xy;
				float near = smoothstep(1.25, 0.25, length(d)) * smoothstep(1.4, 0.2, abs(root.y - feet[i].z));
				push += vec3(normalize(d + 0.001).x, -0.55, normalize(d + 0.001).y) * near * min(h, 0.8) * 0.75;
			}
		}
	}
	VERTEX += to_mesh(MODEL_MATRIX, push);
}

void fragment() {
	vec4 c = texture(c_tex, UV);
	if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y)) {
		discard;
	}
	vec4 n = texture(n_tex, UV);
	vec3 a = c.rgb * tint * mix(vec3(0.86, 0.95, 0.86), vec3(1.14, 1.05, 0.90), hue);
	a *= mix(0.42, 1.0, deep); // abajo y adentro llega menos luz
	float life = life_at(w);
	a = mood_of(a, life);
	ALBEDO = a;
	float lod = textureQueryLod(c_tex, UV).x;
	ALPHA = clamp(c.a * (1.0 + max(0.0, lod) * 0.45), 0.0, 1.0); // de lejos, las hojas finas no se borran
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(c_tex, 0));
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = clamp(n.b, 0.45, 1.0);
	SPECULAR = 0.3;
	BACKLIGHT = a * vec3(1.05, 1.0, 0.45) * shine * mix(0.35, 1.0, life);
	EMISSION = wave_light(life) * a * 1.5;
}
