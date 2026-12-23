// Piedra clara escaneada, proyectada por los tres lados (sin costuras), con musgo donde se
// junta el agua, incrustaciones de oro en el piso y tinta que la borra.
// Malla de MeshKit: COLOR = tinte y brillo propio · UV2 = (aspereza, oro) · UV = (musgo, sombra)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "cloud.gdshaderinc"
uniform sampler2D side_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D side_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D top_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D top_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 side_tint = vec3(1.0);
uniform vec3 top_tint = vec3(1.0);
uniform float side_scale = 0.35;
uniform float top_scale = 0.28;
uniform float relief = 0.9;
uniform float local = 0.0; // 1 = la textura viaja con el objeto
uniform float moss = 0.5;
uniform float strata = 0.0; // 1 = acantilado: capas acostadas, repisas con musgo y un tono por isla
instance uniform vec4 disc : instance_index(3) = vec4(0.0); // centro (x, z), radio, cuánto oro en el piso
varying vec3 w;
varying vec3 q;
varying vec3 tn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	q = mix(w, VERTEX, local);
	tn = mix(n, NORMAL, local);
}

float line(float d, float wide) {
	float f = fwidth(d);
	return 1.0 - smoothstep(wide - f, wide + f, abs(d));
}

void fragment() {
	vec2 ink = ink_at(w);
	if (ink.y > 0.5 || in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y)) {
		discard;
	}
	vec3 t = normalize(tn);
	vec3 b = pow(abs(t), vec3(5.0));
	b /= b.x + b.y + b.z;
	float up = step(0.0, t.y);
	vec2 ux = q.zy * side_scale;
	vec2 uz = q.xy * side_scale;
	vec2 uy = q.xz * mix(side_scale, top_scale, up);
	vec3 cy = up > 0.5 ? texture(top_c, uy).rgb * top_tint : texture(side_c, uy).rgb * side_tint;
	vec4 ny = up > 0.5 ? texture(top_n, uy) : texture(side_n, uy);
	vec4 nx = texture(side_n, ux);
	vec4 nz = texture(side_n, uz);
	if (strata > 0.5) { // las grietas de la foto son verticales: acostada, se lee como roca en capas
		vec2 bend = vec2(texture(noise_tex, q.xz * 0.010).r - 0.5) * 0.45; // capas que ondulan: no se repite
		ux = ux.yx + bend;
		uz = uz.yx + bend;
		nx = texture(side_n, ux).yxzw;
		nz = texture(side_n, uz).yxzw;
	}
	vec3 a = (texture(side_c, ux).rgb * b.x + texture(side_c, uz).rgb * b.z) * side_tint + cy * b.y;
	vec4 k = nx * b.x + ny * b.y + nz * b.z;
	vec3 bump = vec3(0.0, nx.y - 0.5, nx.x - 0.5) * b.x + vec3(ny.x - 0.5, 0.0, 0.5 - ny.y) * b.y + vec3(nz.x - 0.5, nz.y - 0.5, 0.0) * b.z;
	float gold = clamp(UV2.y, 0.0, 1.0);
	t = normalize(t + bump * 2.0 * relief * (1.0 - gold * 0.75));
	a *= pow(COLOR.rgb, vec3(2.2)) * mix(0.78, 1.18, texture(noise_tex, q.xz * 0.021 + q.y * 0.013).r * 1.4 - 0.2);
	float rough = clamp(k.b * 0.9 + 0.05, 0.3, 1.0);
	float ledge = 0.0;
	if (strata > 0.5) {
		float side = 1.0 - smoothstep(0.55, 0.85, tn.y);
		float who = texture(noise_tex, w.xz * 0.0045).r; // de isla en isla
		float warp = texture(noise_tex, w.xz * 0.02).r * 5.0 + texture(noise_tex, w.xz * 0.11 + w.y * 0.02).r * 0.9;
		float bed = texture(noise_tex, vec2((w.y + warp) * 0.045, who)).r;
		float fine = texture(noise_tex, vec2((w.y + warp) * 0.21, 0.37 + who)).r;
		vec3 grey = vec3(dot(a, vec3(0.33)));
		vec3 tone = mix(vec3(1.26, 1.26, 1.32), vec3(1.66, 1.44, 1.18), smoothstep(0.38, 0.62, who)); // gris azulado a crema
		vec3 rock = mix(mix(grey, a, 0.38), vec3(0.42), 0.35) * tone * mix(0.70, 1.18, smoothstep(0.32, 0.66, bed)) * mix(0.82, 1.10, smoothstep(0.36, 0.60, fine));
		a = mix(a, rock, side);
		float drip = texture(noise_tex, vec2((w.x + w.z) * 0.16, w.y * 0.018)).r; // chorreado de humedad
		a *= mix(1.0, 0.76, side * smoothstep(0.55, 0.72, drip));
		ledge = side * smoothstep(0.47, 0.66, texture(noise_tex, w.xz * 0.05 + w.y * 0.07).r) * smoothstep(-0.15, 0.35, t.y);
	}
	// piso: aros y rayos de oro gastado
	if (disc.w > 0.01 && t.y > 0.6) {
		vec2 d = w.xz - disc.xy;
		float r = length(d) / disc.z;
		float a12 = mod(atan(d.y, d.x), 0.5235988) - 0.2617994;
		float g = max(line((r - 0.86) * disc.z, 0.16), line((r - 0.80) * disc.z, 0.055));
		g = max(g, line((r - 0.44) * disc.z, 0.11));
		g = max(g, line(a12 * r * disc.z, 0.07) * step(0.44, r) * step(r, 0.80));
		float petal = r - 0.62 - 0.12 * cos(a12 * 12.0);
		g = max(g, line(petal * disc.z, 0.08) * step(0.46, r) * step(r, 0.79));
		g *= disc.w * smoothstep(0.22, 0.36, texture(noise_tex, w.xz * 0.13).r);
		gold = max(gold, g);
	}
	float wear = texture(noise_tex, q.xz * 0.31 + q.y * 0.27).r;
	a = mix(a, vec3(0.96, 0.62, 0.22) * mix(0.55, 1.12, wear), gold);
	rough = mix(rough, mix(0.42, 0.20, wear), gold);
	float grow = smoothstep(0.50, 0.78, t.y * 0.62 + texture(noise_tex, w.xz * 0.085 + w.y * 0.05).r * 0.7 + UV.x - (1.0 - moss) * 0.9) * (1.0 - gold);
	grow = max(grow, ledge * 0.85);
	vec3 mc = texture(moss_c, abs(t.y) > 0.5 ? w.xz * 0.4 : vec2(w.x + w.z, w.y) * 0.4).rgb;
	a = mix(a, mix(vec3(dot(mc, vec3(0.33))), mc, 1.5) * vec3(0.62, 0.80, 0.30), grow);
	float life = awake(w);
	ALBEDO = mix(mood_of(a, life), INK, ink.x);
	NORMAL = normalize((VIEW_MATRIX * vec4(local > 0.5 ? mat3(MODEL_MATRIX) * t : t, 0.0)).xyz);
	ROUGHNESS = mix(mix(rough, 0.95, grow), 0.12, ink.x);
	METALLIC = gold * (1.0 - ink.x) * mix(0.45, 0.75, life);
	SPECULAR = 0.4;
	AO = mix(1.0, k.a, 0.7) * (1.0 - clamp(UV.y, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = a * gold * 0.14 * (1.0 - ink.x) + wave_light(life) * a + ink_rim(ink.x) + pow(COLOR.rgb, vec3(2.2)) * COLOR.a * 3.0 * mix(0.15, 1.0, life);
}
