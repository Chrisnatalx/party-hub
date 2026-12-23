// Bichos, hongos, frutos y flores: color por vértice con piel de cerca.
// UV2.x = aspereza · UV2.y > 0 = caparazón que cambia de color · UV2.y < 0 = deja pasar luz
// COLOR.a = luz propia · UV = (fase, peso): patas que caminan o tallos que se hamacan.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform float walk = 0.0;  // 1 = el peso mueve patas · 0 = lo hamaca el viento
uniform float hides = 1.0; // 0 = nunca se transparenta
uniform float asleep = 1.0; // 0 = siempre a todo color
instance uniform vec4 gait : instance_index(0) = vec4(0.0); // fase, cuánto camina, aplastado, brillo extra
varying vec3 w;
varying vec3 o;

void vertex() {
	o = VERTEX;
	if (walk > 0.5) {
		float a = gait.x + UV.x * 6.2831;
		VERTEX += vec3(0.0, max(0.0, sin(a)) * 0.32, cos(a) * 0.34) * UV.y * gait.y;
		VERTEX += vec3(0.05 * sin(TIME * 3.0 + UV.x * 9.0), 0.04 * sin(TIME * 4.1 + UV.x * 7.0), 0.0) * max(0.0, -UV.y);
	}
	VERTEX.y *= 1.0 - gait.z;
	VERTEX.xz *= 1.0 + gait.z * 0.6;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (walk < 0.5) {
		float g = gust(w.xz * 0.35);
		float t = TIME + MODEL_MATRIX[3].x;
		vec3 push = vec3(breeze.x, 0.0, breeze.y) * (g * 0.9 + 0.22 * sin(t * 1.1) + 0.08 * sin(t * 2.9 + w.y));
		VERTEX += to_mesh(MODEL_MATRIX, push * UV.y);
	}
}

void fragment() {
	if (hides > 0.5 && in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y)) {
		discard;
	}
	vec3 a = pow(COLOR.rgb, vec3(2.2));
	float big = texture(noise_tex, o.xz * 0.16 + o.y * 0.11).r;
	float fine = texture(noise_tex, o.xy * 0.75 + o.z * 0.53).r;
	float near = smoothstep(40.0, 8.0, -VERTEX.z);
	a *= mix(0.72, 1.25, big) * mix(1.0, mix(0.78, 1.18, fine), near);
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shell = max(0.0, UV2.y);
	vec3 pearl = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + f * 4.6 + o.y * 0.9 + big * 2.0);
	a = mix(a, a * 0.55 + pearl * length(a) * 0.75, shell * smoothstep(0.05, 0.9, f));
	float life = mix(1.0, life_at(w), asleep);
	a = mood_of(a, life);
	ALBEDO = a;
	NORMAL = normalize(NORMAL + (vec3(big, fine, texture(noise_tex, o.zy * 0.7).r) - 0.5) * 0.55 * near * smoothstep(0.25, 0.8, UV2.x));
	ROUGHNESS = clamp(UV2.x, 0.04, 1.0);
	METALLIC = shell * 0.55;
	SPECULAR = 0.5;
	CLEARCOAT = shell;
	CLEARCOAT_ROUGHNESS = 0.12;
	float thin = max(0.0, -UV2.y);
	BACKLIGHT = a * thin * vec3(1.35, 1.1, 0.9);
	RIM = 0.25 * smoothstep(0.5, 0.9, UV2.x);
	EMISSION = pow(COLOR.rgb, vec3(2.2)) * (COLOR.a * mix(0.15, 2.2, life) + gait.w) + a * thin * pow(f, 2.0) * 0.25 + wave_light(life) * a;
}
