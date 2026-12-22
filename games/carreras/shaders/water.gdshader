// Mar, y también río de chocolate. COLOR.r = profundidad (0 = orilla, 1 = 4 m o más).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 shallow = vec3(0.10, 0.52, 0.52);
uniform vec3 deep = vec3(0.005, 0.10, 0.22);
uniform vec3 foam_col = vec3(0.92, 0.97, 1.0);
uniform float foam = 1.0;
uniform float flow = 1.0;
uniform float shine = 0.06;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * flow;
	VERTEX.y += (sin(wpos.x * 0.21 + t * 1.1) + sin(wpos.z * 0.27 - t * 0.9 + wpos.x * 0.08)) * 0.11 * smoothstep(0.1, 0.7, COLOR.r);
}

void fragment() {
	float t = TIME * flow;
	float dpt = clamp(COLOR.r, 0.0, 1.0);
	vec2 a = texture(nrm_tex, wpos.xz * 0.035 + vec2(t * 0.010, t * 0.006)).xy * 2.0 - 1.0;
	vec2 b = texture(nrm_tex, wpos.zx * 0.11 - vec2(t * 0.018, t * 0.004)).xy * 2.0 - 1.0;
	vec2 q = (a * 0.5 + b * 0.35) * 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(q.x, 1.0, q.y)), 0.0)).xyz);
	float n = texture(noise_tex, wpos.xz * 0.12 + vec2(t * 0.012)).r;
	vec3 col = mix(shallow, deep, smoothstep(0.02, 0.85, dpt + (n - 0.5) * 0.12));
	// Olas que llegan a la orilla: franjas de igual profundidad que avanzan.
	float w = fract(dpt * 5.0 + t * 0.16 + (n - 0.5) * 0.5);
	float line = smoothstep(0.80, 0.97, w) * smoothstep(0.42, 0.05, dpt);
	float edge = smoothstep(0.055, 0.0, dpt + (n - 0.5) * 0.05);
	float f = clamp(line * smoothstep(0.35, 0.6, texture(noise_tex, wpos.xz * 0.5).r + 0.15) + edge, 0.0, 1.0) * foam;
	ALBEDO = mix(col, foam_col, f);
	ROUGHNESS = mix(shine, 0.7, f);
	SPECULAR = 0.6;
}
