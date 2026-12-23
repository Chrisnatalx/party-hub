// Suelo del valle. COLOR.r = sendero. Pasto, arena junto al agua, roca donde es empinado.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
uniform sampler2D nrm_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = NORMAL;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = texture(noise_tex, p * 0.012).r;
	float mid = texture(noise_tex, p * 0.07).r;
	float fine = texture(noise_tex, p * 0.5).r;
	vec3 grass = mix(vec3(0.060, 0.190, 0.040), vec3(0.200, 0.380, 0.070), smoothstep(0.3, 0.7, mid * 0.65 + fine * 0.35));
	grass = mix(grass, vec3(0.050, 0.240, 0.140), smoothstep(0.42, 0.68, big));
	float wood = smoothstep(82.0, 96.0, p.x) * smoothstep(206.0, 190.0, p.x) * smoothstep(12.0, 2.0, p.y);
	grass = mix(grass, mix(vec3(0.035, 0.100, 0.070), vec3(0.070, 0.190, 0.100), mid), wood * 0.85);
	vec3 dirt = mix(vec3(0.260, 0.170, 0.095), vec3(0.480, 0.350, 0.210), fine);
	vec3 col = mix(grass, dirt, smoothstep(0.35, 0.62, COLOR.r + (mid - 0.5) * 0.7));
	float shore = smoothstep(0.85, 0.35, wpos.y + (mid - 0.5) * 0.7);
	col = mix(col, mix(vec3(0.62, 0.50, 0.32), vec3(0.82, 0.70, 0.48), fine), shore);
	float steep = smoothstep(0.80, 0.62, normalize(wnor).y + (mid - 0.5) * 0.22);
	vec3 rock = mix(vec3(0.17, 0.17, 0.21), vec3(0.42, 0.39, 0.40), texture(noise_tex, vec2(p.x * 0.08, wpos.y * 0.16)).r * 0.6 + fine * 0.4);
	col = mix(col, rock, steep);
	col = mix(col, vec3(0.82, 0.88, 0.97), smoothstep(27.0, 33.0, wpos.y + mid * 6.0) * smoothstep(0.45, 0.7, normalize(wnor).y) * step(p.x, 500.0));
	float sunk = smoothstep(-0.2, -4.5, wpos.y);
	col = mix(col, vec3(0.055, 0.21, 0.19) * (0.6 + 0.8 * mid), sunk * 0.8);
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life);
	ROUGHNESS = 0.93;
	SPECULAR = 0.3;
	NORMAL_MAP = texture(nrm_tex, p * 0.22).rgb;
	NORMAL_MAP_DEPTH = 0.7 + steep;
	// Reflejos de luz que bailan en el fondo
	float ca = texture(noise_tex, p * 0.09 + TIME * 0.012).r - texture(noise_tex, p * 0.10 - TIME * 0.010 + 0.4).r;
	float caustic = pow(1.0 - min(1.0, abs(ca) * 7.0), 4.0) * smoothstep(-0.1, -1.2, wpos.y);
	EMISSION = vec3(0.35, 0.85, 0.75) * caustic * 0.28 * mix(0.25, 1.0, life) + wave_light(life);
}
