// Pista: nieve apisonada con huellas y placas de hielo negro que espejan las luces.
// UV = (metros desde el centro, metros desde la largada).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float all_ice = 0.0; // 1 = lago congelado

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float big = texture(noise_tex, wpos.xz * 0.018).r;
	float mid = texture(noise_tex, wpos.zx * 0.11).r;
	float fine = texture(noise_tex, wpos.xz * 0.7).r;
	float groove = texture(noise_tex, vec2(UV.x * 0.42, UV.y * 0.012)).r;
	float ice = smoothstep(0.44, 0.60, big * 0.62 + groove * 0.38 + (mid - 0.5) * 0.22);
	ice = max(ice * 0.95, all_ice * smoothstep(0.25, 0.5, big * 0.5 + mid * 0.5));
	// Rajaduras: líneas finas donde dos ruidos se cruzan.
	float cr = abs(texture(noise_tex, wpos.xz * 0.05 + (fine - 0.5) * 0.02).r - 0.5);
	float crack = (1.0 - smoothstep(0.0, 0.012, cr)) * ice;
	vec3 packed = mix(vec3(0.42, 0.51, 0.66), vec3(0.70, 0.77, 0.88), mid * 0.6 + groove * 0.4);
	vec3 deep = mix(vec3(0.035, 0.075, 0.13), vec3(0.09, 0.17, 0.25), mid);
	vec3 col = mix(packed, deep, ice);
	col = mix(col, vec3(0.55, 0.70, 0.82), crack * 0.6);
	float rough = mix(0.62, 0.07 + 0.16 * fine, ice);
	// Largada a cuadros, pintada sobre la nieve.
	if (all_ice < 0.5 && UV.y < 2.4 && UV.y > 0.0) {
		float chk = mod(floor(UV.x / 0.8) + floor(UV.y / 0.8), 2.0);
		col = mix(vec3(0.02), vec3(0.85), chk);
		rough = 0.25;
	}
	vec2 nn = (texture(nrm_tex, wpos.xz * 0.24).xy * 2.0 - 1.0) * mix(0.35, 0.035, ice);
	vec3 nw = normalize(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nw + vec3(nn.x, 0.0, nn.y)), 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.75, ice);
}
