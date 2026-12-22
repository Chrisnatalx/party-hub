// Pista: nieve apisonada con huellas y placas de hielo negro que espejan las luces.
// UV = (metros desde el centro, metros desde la largada).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float all_ice = 0.0; // 1 = lago congelado
// Por defecto nieve y hielo. En la playa: arena y arena mojada; en golosinas: chocolate.
uniform vec3 packed_a = vec3(0.42, 0.51, 0.66);
uniform vec3 packed_b = vec3(0.70, 0.77, 0.88);
uniform vec3 deep_a = vec3(0.035, 0.075, 0.13);
uniform vec3 deep_b = vec3(0.09, 0.17, 0.25);
uniform float cracks = 0.6;
uniform float sprinkles = 0.0; // granas de colores

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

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
	vec3 packed = mix(packed_a, packed_b, mid * 0.6 + groove * 0.4);
	vec3 deep = mix(deep_a, deep_b, mid);
	vec3 col = mix(packed, deep, ice);
	col = mix(col, vec3(0.55, 0.70, 0.82), crack * cracks);
	float rough = mix(0.62, 0.07 + 0.16 * fine, ice);
	if (sprinkles > 0.0) {
		vec2 g = wpos.xz * 2.6;
		vec2 cell = floor(g);
		float h = hash(cell);
		float ang = h * 40.0;
		vec2 q = fract(g) - 0.5 - (vec2(hash(cell + 7.0), hash(cell + 13.0)) - 0.5) * 0.45;
		q = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * q;
		q.x = max(abs(q.x) - 0.12, 0.0);
		float on = smoothstep(0.075, 0.05, length(q)) * step(1.0 - sprinkles, h) * smoothstep(70.0, 25.0, length(VERTEX));
		vec3 pick = 0.5 + 0.5 * cos(6.2831 * (h * 9.0 + vec3(0.0, 0.33, 0.67)));
		col = mix(col, pick, on * 0.9);
		rough = mix(rough, 0.35, on);
	}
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
