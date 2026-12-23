// Agua transparente de la laguna y el mar. COLOR.r = profundidad (1 = 6 m).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(wpos.x * 0.3 + TIME * 1.1) + sin(wpos.z * 0.4 - TIME * 0.9)) * 0.05 * smoothstep(0.05, 0.4, COLOR.r);
}

void fragment() {
	float d = clamp(COLOR.r, 0.0, 1.0);
	vec2 a = texture(nrm_tex, wpos.xz * 0.045 + vec2(TIME * 0.010, TIME * 0.006)).xy * 2.0 - 1.0;
	vec2 b = texture(nrm_tex, wpos.zx * 0.13 - vec2(TIME * 0.018, TIME * 0.004)).xy * 2.0 - 1.0;
	vec2 q = (a * 0.5 + b * 0.35) * 0.4;
	vec3 wn = normalize(vec3(q.x, 1.0, q.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float n = texture(noise_tex, wpos.xz * 0.12 + TIME * 0.01).r;
	vec3 col = mix(vec3(0.16, 0.66, 0.60), vec3(0.015, 0.20, 0.34), smoothstep(0.0, 0.9, d));
	float foam = smoothstep(0.05, 0.0, d + (n - 0.5) * 0.04);
	float life = life_at(wpos);
	col = mix(col, vec3(0.95), foam);
	ALBEDO = mix(asleep(col), col, life);
	ALPHA = clamp(mix(0.30, 0.62, d) + fres * 0.5 + foam * 0.5, 0.0, 0.96) * smoothstep(-0.01, 0.015, COLOR.r);
	ROUGHNESS = mix(0.05, 0.6, foam);
	SPECULAR = 0.6;
	float glint = pow(texture(noise_tex, wpos.xz * 0.9 + TIME * 0.03).r * texture(noise_tex, wpos.zx * 0.7 - TIME * 0.02).r * 2.1, 9.0);
	EMISSION = vec3(0.7, 1.0, 0.95) * min(glint, 1.5) * 0.35 * life + wave_light(life) * 0.6;
}
