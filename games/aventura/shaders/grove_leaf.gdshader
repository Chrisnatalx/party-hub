// Hojas y pastos vistos por un bicho: nervaduras que se ramifican, celdas, gotitas y luz que las
// atraviesa. UV = (a lo ancho, a lo largo) · UV2 = (cuánto se hamaca, fase) · COLOR = tinte.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform float veins = 1.0;   // 0 = pasto: nervios paralelos · 1 = nervio central y laterales
uniform float ribs = 9.0;    // pares de nervios laterales
uniform float shine = 1.0;   // luz que pasa a través
uniform float dry = 0.0;     // hoja caída: manchas y bordes quemados
uniform float range_ = 0.0;
uniform float sway = 1.0;
varying vec3 w;
varying float hue;
varying vec3 tone;
varying float tall;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tall = w.y - root.y;
	hue = fract(sin(dot(root.xz + UV2.y, vec2(12.9898, 78.233))) * 43758.5453);
	tone = pow(COLOR.rgb, vec3(2.2));
	if (range_ > 0.0) {
		VERTEX *= smoothstep(range_, range_ * 0.75, distance(root, CAMERA_POSITION_WORLD));
	}
	float g = gust(w.xz * 0.35);
	float t = TIME * 0.8 + hue * 6.0;
	vec3 push = vec3(breeze.x, 0.0, breeze.y) * (g * 1.5 + 0.35 * sin(t + w.x * 0.05) + 0.12 * sin(t * 2.7 + w.z * 0.2));
	push.y += 0.30 * sin(t * 1.7 + w.x * 0.1) * (0.4 + g);
	VERTEX += to_mesh(MODEL_MATRIX, push * UV2.x * sway);
	TANGENT = normalize(cross(vec3(0.0, 0.0, 1.0), NORMAL) + 0.0001);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

vec2 h2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}
// distancia al borde entre celdas (la red fina de la hoja)
float net(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 q = vec2(float(x), float(y));
			vec2 d = q + h2(c + q) - f;
			float l = dot(d, d);
			if (l < a) { b = a; a = l; } else if (l < b) { b = l; }
		}
	}
	return sqrt(b) - sqrt(a);
}
float line(float d, float wide) {
	float aa = fwidth(d);
	return 1.0 - smoothstep(wide, wide + max(aa * 1.4, 0.0001), abs(d));
}

void fragment() {
	if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y)) {
		discard;
	}
	float across = UV.x * 2.0 - 1.0;
	float far = -VERTEX.z;
	float near = smoothstep(42.0, 9.0, far);
	float main_, side, cells;
	float bump = 0.0;
	if (veins > 0.5) {
		main_ = line(across, 0.055 * (1.15 - UV.y));
		float s = UV.y * ribs - abs(across) * ribs * 0.42 + sin(across * 4.0) * 0.10;
		float d = abs(fract(s) - 0.5);
		side = 1.0 - smoothstep(0.035, 0.035 + max(fwidth(s) * 1.5, 0.02), 0.5 - d);
		float t = fract(s) - 0.5;
		cells = near > 0.01 ? smoothstep(0.16, 0.02, net(vec2(across * 11.0, UV.y * ribs * 3.6))) * near : 0.0;
		bump = cos(t * 6.2831) * 0.5;
	} else {
		main_ = line(across, 0.07);
		float s = across * 11.0;
		side = (0.5 + 0.5 * cos(s * 6.2831)) * 0.55 * smoothstep(60.0, 12.0, far * (0.3 + fwidth(s)));
		cells = near * 0.35 * smoothstep(0.5, 0.75, texture(noise_tex, vec2(across * 1.7, w.y * 0.10)).r);
		bump = sin(s * 6.2831) * 0.35 * near;
	}
	float blotch = texture(noise_tex, vec2(UV.x * 0.5, UV.y) * 0.55 + hue).r;
	float fine = texture(noise_tex, vec2(UV.x * 0.5, UV.y * 1.5) * 3.0 + hue).r;
	vec3 a = tone * mix(vec3(0.72, 0.90, 0.70), vec3(1.25, 1.06, 0.80), hue) * mix(0.66, 1.28, blotch) * mix(0.86, 1.12, fine);
	a *= mix(0.30 + 0.35 * veins, 1.0, smoothstep(-1.0, 16.0, tall)); // abajo llega menos luz
	float edge = smoothstep(0.80, 1.0, abs(across) + 0.18 * (fine - 0.5));
	a = mix(a, vec3(0.35, 0.20, 0.07), edge * 0.30 + smoothstep(0.66, 0.76, blotch) * 0.35 * (1.0 - veins * 0.4));
	vec3 vein_c = a * vec3(1.45, 1.35, 1.15) + vec3(0.03, 0.035, 0.008);
	float v = max(main_, side * 0.62);
	a = mix(a, vein_c, max(v * 0.75, cells * 0.32));
	if (dry > 0.0) {
		vec3 d = mix(vec3(0.33, 0.15, 0.05), vec3(0.62, 0.32, 0.10), blotch) * mix(0.55, 1.2, fine) * tone * 2.0;
		a = mix(a, mix(d, d * 0.45, v * 0.8), dry);
	}
	float life = life_at(w);
	a = mood_of(a, life);
	ALBEDO = a;
	float relief = bump * (veins > 0.5 ? near * 0.7 + 0.3 : 1.0);
	NORMAL = normalize(NORMAL + (TANGENT * dFdx(relief) + BINORMAL * dFdy(relief)) * 0.0 + TANGENT * relief * 0.20 * (veins > 0.5 ? sign(across) * 0.5 : 1.0));
	ROUGHNESS = mix(0.34, 0.62, fine) + dry * 0.25;
	SPECULAR = 0.42;
	float thick = 1.0 - 0.55 * v - 0.25 * cells;
	BACKLIGHT = (a * vec3(1.35, 1.25, 0.55) + a.g * vec3(0.10, 0.14, 0.0)) * shine * thick * mix(0.40, 1.15, life);
	EMISSION = wave_light(life) * a * 2.0;
}
