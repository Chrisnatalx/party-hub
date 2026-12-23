// Agua: deforma lo que hay debajo, se tiñe según lo hondo y refleja la orilla y el cielo.
// COLOR.r = profundidad (1 = 6 m). `ultra` prende el reflejo de los objetos.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float ultra = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(wpos.x * 0.3 + TIME * 1.1) + sin(wpos.z * 0.4 - TIME * 0.9)) * 0.05 * smoothstep(0.05, 0.4, COLOR.r);
}

vec3 view_at(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	float d = clamp(COLOR.r, 0.0, 1.0);
	vec2 a = texture(nrm_tex, wpos.xz * 0.040 + vec2(TIME * 0.010, TIME * 0.006)).xy * 2.0 - 1.0;
	vec2 b = texture(nrm_tex, wpos.zx * 0.115 - vec2(TIME * 0.018, TIME * 0.004)).xy * 2.0 - 1.0;
	vec2 c = texture(nrm_tex, wpos.xz * 0.34 + vec2(-TIME * 0.03, TIME * 0.022)).xy * 2.0 - 1.0;
	float far = smoothstep(70.0, 20.0, -VERTEX.z);
	vec2 q = a * 0.13 + b * 0.10 + c * 0.055 * far;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(q.x, 1.0, q.y)), 0.0)).xyz);
	// refracción: si el punto corrido queda delante del agua, no se corre
	vec2 soft = a * 0.10 + b * 0.045; // sólo olas anchas: las finas despedazan lo que hay abajo
	vec2 uv = SCREEN_UV + soft * 0.13 * smoothstep(0.0, 0.2, d) / max(1.0, -VERTEX.z * 0.07);
	vec3 bed = view_at(uv, INV_PROJECTION_MATRIX);
	if (bed.z > VERTEX.z) {
		uv = SCREEN_UV;
		bed = view_at(uv, INV_PROJECTION_MATRIX);
	}
	float path = clamp(length(bed - VERTEX), 0.0, 30.0);
	vec3 under = textureLod(screen_tex, uv, 0.0).rgb;
	float life = life_at(wpos);
	vec3 keep = exp(-path * mix(mix(vec3(0.16, 0.13, 0.11), vec3(0.17, 0.085, 0.045), moonlit), vec3(0.34, 0.070, 0.055), life));
	vec3 deep = mix(mix(vec3(0.045, 0.055, 0.095), vec3(0.008, 0.045, 0.150), moonlit), vec3(0.004, 0.115, 0.165), life);
	vec3 col = under * keep + deep * (1.0 - keep);
	// reflejo
	float fres = 0.025 + 0.975 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 ray = reflect(-VIEW, NORMAL);
	float hit = 0.0;
	vec3 seen = vec3(0.0);
	if (ultra > 0.5 && ray.z < 0.25) {
		float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float t = 0.4 + jit * 0.5;
		for (int i = 0; i < 26; i++) {
			vec3 p = VERTEX + ray * t;
			vec4 s = PROJECTION_MATRIX * vec4(p, 1.0);
			vec2 su = s.xy / s.w * 0.5 + 0.5;
			if (su.x < 0.0 || su.x > 1.0 || su.y < 0.0 || su.y > 1.0) {
				break;
			}
			float gap = view_at(su, INV_PROJECTION_MATRIX).z - p.z;
			if (gap > 0.0 && gap < 0.6 + t * 0.22) {
				vec2 e = smoothstep(vec2(0.0), vec2(0.12), su) * smoothstep(vec2(1.0), vec2(0.88), su);
				hit = e.x * e.y;
				seen = textureLod(screen_tex, su, 1.0).rgb;
				break;
			}
			t *= 1.17;
			t += 0.12;
		}
	}
	float n = texture(noise_tex, wpos.xz * 0.12 + TIME * 0.01).r;
	float lace = texture(noise_tex, wpos.xz * 0.55 - TIME * 0.015).r;
	float edge = path * 0.35 + (n - 0.5) * 0.35 + sin(TIME * 0.9 + wpos.x * 0.3) * 0.05;
	float foam = smoothstep(0.20, 0.02, edge) * smoothstep(0.30, 0.62, lace) * 0.75;
	col = mix(col, seen, hit * clamp(fres * 1.6 + 0.10, 0.0, 1.0));
	// camino de plata: brillitos que titilan sobre las crestas
	float crest = smoothstep(0.30, 0.62, dot(c, vec2(0.7, 0.7)) + dot(b, vec2(0.5)));
	col += mix(vec3(0.45, 0.65, 1.0), vec3(1.0, 0.85, 0.55), life) * pow(crest, 4.0) * fres * 2.2 * far;
	ALBEDO = vec3(foam * mix(0.55, 0.9, life));
	EMISSION = col * (1.0 - foam) + wave_light(life) * 0.6;
	SPECULAR = mix(0.5, 0.0, hit);
	ROUGHNESS = mix(0.07, 0.8, foam);
	ALPHA = smoothstep(-0.01, 0.02, COLOR.r) * smoothstep(0.0, 0.10, path);
}
