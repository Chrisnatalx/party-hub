// Hojas escaneadas: recorte, luz que las atraviesa, viento y pasto que se aparta y vuelve.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "cine.gdshaderinc"
uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float sway = 0.25; // cuánto se mueve por metro de alto
uniform float card = 0.0;  // 1 = ramita de copa (COLOR: profundidad, vaivén, azar)
uniform float shine = 0.9; // luz que pasa a través
uniform float range_ = 0.0; // se achica antes de desaparecer
varying vec3 w;
varying vec3 tone;
varying float deep;
varying float luck;
varying float flick;

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool leafy = card > 0.5;
	luck = leafy ? (COLOR.b > 0.01 ? COLOR.b : dice(floor(w.xz * 0.8))) : dice(root.xz);
	float kin = dice(root.xz + 3.7); // cada planta tiene su verde
	tone = mix(vec3(0.84, 0.97, 0.86), vec3(1.16, 1.05, 0.84), luck);
	if (leafy) {
		tone *= mix(mix(vec3(0.72, 0.92, 0.86), vec3(1.06, 1.04, 0.74), smoothstep(0.1, 0.6, kin)), vec3(1.55, 1.12, 0.46), smoothstep(0.80, 0.93, kin)); // de verde azulado a dorado
	}
	deep = leafy ? COLOR.r : clamp((w.y - root.y) * 2.5, 0.0, 1.0);
	float far = distance(root, CAMERA_POSITION_WORLD);
	if (range_ > 0.0) {
		VERTEX *= smoothstep(range_, range_ * 0.72, far);
	}
	float h = leafy ? COLOR.g : max(0.0, w.y - root.y);
	float g = gust(w.xz);
	float t = TIME + luck * 6.0;
	flick = g;
	vec3 push = vec3(breeze.x, 0.0, breeze.y) * (g * 1.1 + 0.18 * sin(t * 1.3 + w.x * 0.4));
	push += vec3(sin(t * 4.1 + w.x * 3.0), sin(t * 3.3 + w.z * 3.0) * 0.6, cos(t * 3.7 + w.y * 4.0)) * (0.05 + 0.16 * g);
	if (leafy) { // la rama entera cabecea lento, y la punta tiembla encima
		push += vec3(sin(TIME * 0.9 + root.x), 0.7 * sin(TIME * 1.15 + root.z + w.x * 0.25), cos(TIME * 0.8 + w.z * 0.2)) * (0.22 + 0.75 * g) * deep;
	}
	push *= sway * h;
	if (!leafy) {
		for (int i = 0; i < 8; i++) {
			if (abs(feet[i].w) > 0.02) { // 1 = alguien pisa acá; menos (o negativo) = la planta vuelve y se hamaca
				vec2 d = w.xz - feet[i].xy;
				float near = smoothstep(1.25, 0.25, length(d)) * smoothstep(1.4, 0.2, abs(root.y - feet[i].z)) * feet[i].w;
				push += vec3(normalize(d + 0.001).x, -0.55 * abs(feet[i].w), normalize(d + 0.001).y) * near * min(h, 0.8) * 0.75;
			}
		}
	}
	VERTEX += to_mesh(MODEL_MATRIX, push);
}

void fragment() {
	vec4 c = texture(c_tex, UV);
	float open = max(way_open(SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y), folk_open(CAMERA_POSITION_WORLD, w));
	if (!IN_SHADOW_PASS && open > 0.0 && mix(grain_of(FRAGCOORD), luck, card * 0.85) < smoothstep(0.12, 0.88, open)) { // se corren ramitas enteras, sin trama
		discard;
	}
	vec4 n = texture(n_tex, UV);
	vec3 a = c.rgb * tint * tone;
	a *= mix(0.34, 1.0, deep); // abajo y adentro llega menos luz
	float life = life_at(w);
	a = mood_of(a, life);
	ALBEDO = a;
	float lod = textureQueryLod(c_tex, UV).x;
	ALPHA = clamp(c.a * (1.0 + max(0.0, lod) * 0.45), 0.0, 1.0); // de lejos, las hojas finas no se borran
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(c_tex, 0));
	n.xy += vec2(sin(TIME * 7.0 + UV.x * 90.0 + luck * 9.0), cos(TIME * 6.1 + UV.y * 90.0)) * 0.05 * flick * card; // cada hoja titila
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = clamp(n.b + 0.1, 0.55, 1.0);
	SPECULAR = 0.20;
	BACKLIGHT = a * vec3(1.10, 1.0, 0.36) * shine * mix(0.35, 1.0, life);
	EMISSION = wave_light(life) * a * 1.5;
}
