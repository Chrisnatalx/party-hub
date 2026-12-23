// El charco: espejo oscuro con ondas chicas, círculos de gotas y polen flotando.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 rings[12]; // x, z, edad, fuerza
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float s = 0.022 * pow(1.9, float(i));
		vec2 d = vec2(cos(float(i) * 2.2), sin(float(i) * 2.2));
		float a = texture(noise_tex, w.xz * s + d * TIME * 0.02).r;
		float bx = texture(noise_tex, (w.xz + vec2(0.35, 0.0)) * s + d * TIME * 0.02).r;
		float bz = texture(noise_tex, (w.xz + vec2(0.0, 0.35)) * s + d * TIME * 0.02).r;
		g += vec2(a - bx, a - bz) * (0.26 - 0.08 * float(i));
	}
	for (int i = 0; i < 12; i++) {
		if (rings[i].w > 0.0) {
			vec2 d = w.xz - rings[i].xy;
			float r = length(d);
			float front = rings[i].z * 5.0;
			float wave = sin((r - front) * 3.2) * exp(-abs(r - front) * 0.55) * exp(-rings[i].z * 1.1) * rings[i].w;
			g += d / max(r, 0.1) * wave * 0.35;
		}
	}
	vec3 n = normalize(vec3(g.x, 1.0, g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 u = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float deep = max(0.0, -u.z / u.w + VERTEX.z);
	vec2 uv = SCREEN_UV + NORMAL.xy * 0.035 * clamp(deep, 0.0, 1.0);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 under = textureLod(screen_tex, uv, 0.0).rgb * exp(-deep * vec3(0.70, 0.42, 0.50));
	float life = life_at(w);
	vec3 murk = mood_of(vec3(0.012, 0.034, 0.024), life);
	float foam = smoothstep(0.30, 0.05, deep);
	float pollen = smoothstep(0.70, 0.78, texture(noise_tex, w.xz * 0.9 + g * 0.1).r) * smoothstep(0.52, 0.66, texture(noise_tex, w.xz * 0.05 - TIME * 0.004).r);
	ALBEDO = mix(murk, vec3(0.55, 0.55, 0.35), max(foam * 0.35, pollen * 0.6));
	EMISSION = under * (1.0 - f) * 0.85 * (1.0 - pollen * 0.6);
	ROUGHNESS = mix(0.05, 0.5, pollen);
	SPECULAR = 0.6;
	ALPHA = smoothstep(0.0, 0.12, deep);
}
