// Suelo del bosque: musgo, sendero de tierra y el círculo de luz que protege. Afuera, oscuridad.
// COLOR.r = cuánto es sendero.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 light_at = vec2(0.0);
uniform float light_r = 12.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = texture(noise_tex, p * 0.021).r;
	float mid = texture(noise_tex, p * 0.09).r;
	float fine = texture(noise_tex, p * 0.55).r;
	vec3 moss = mix(vec3(0.018, 0.065, 0.040), vec3(0.075, 0.170, 0.055), smoothstep(0.3, 0.7, mid * 0.6 + fine * 0.4));
	moss = mix(moss, vec3(0.030, 0.085, 0.105), smoothstep(0.45, 0.7, big));
	vec3 dirt = mix(vec3(0.075, 0.048, 0.040), vec3(0.185, 0.125, 0.090), fine);
	float road = smoothstep(0.35, 0.65, COLOR.r + (mid - 0.5) * 0.9);
	vec3 col = mix(moss, dirt, road);
	// Losas hundidas en el sendero
	vec2 cell = floor(p / 1.5);
	vec2 off = vec2(fract(sin(dot(cell, vec2(12.9, 78.2))) * 4375.5), fract(sin(dot(cell, vec2(39.3, 11.1))) * 2375.7));
	float stone = smoothstep(0.62, 0.54, length(fract(p / 1.5) - 0.3 - off * 0.4) * 1.9 + (fine - 0.5) * 0.3) * step(0.45, off.x) * road;
	col = mix(col, mix(vec3(0.13, 0.14, 0.17), vec3(0.24, 0.25, 0.28), mid), stone);
	NORMAL_MAP = texture(nrm_tex, p * 0.35).rgb;
	NORMAL_MAP_DEPTH = 1.1 - stone * 0.6;
	float d = distance(p, light_at);
	float wob = (texture(noise_tex, vec2(atan(p.y - light_at.y, p.x - light_at.x) * 0.5, TIME * 0.05)).r - 0.5) * 0.8;
	float inside = smoothstep(light_r + 0.7, light_r - 0.7, d + wob * 0.4);
	ALBEDO = mix(col * vec3(0.42, 0.40, 0.72), col, inside);
	ROUGHNESS = mix(0.92, 0.5, stone);
	float edge = exp(-abs(d + wob - light_r) * 2.6);
	float haze = smoothstep(light_r - 3.5, light_r, d) * inside;
	EMISSION = vec3(1.0, 0.66, 0.24) * (edge * 0.55 + haze * 0.05);
	EMISSION += vec3(0.16, 0.03, 0.26) * (1.0 - inside) * smoothstep(0.52, 0.8, texture(noise_tex, p * 0.05 + TIME * 0.012).r) * 0.5;
}
