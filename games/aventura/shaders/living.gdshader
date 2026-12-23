// Piedra, corteza y construcciones del valle, con relieve, musgo y la vuelta del color.
// Lo muy áspero (UV2.x >= 0.88) es piedra si es gris o corteza si es marrón.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
#include "detalle.gdshaderinc"
uniform float focus_depth = 20.0;
uniform float dry = 0.0; // 1 = el desierto (capítulo 3): lo áspero es arenisca y no hay musgo
varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float h = max(0.0, VERTEX.y - 1.0) * UV.y; // UV.y: cuánto se hamaca
	float w = sin(TIME * 1.2 + o.x * 0.3 + o.z * 0.2) + 0.5 * sin(TIME * 2.7 + wpos.x);
	float g = gust(o.xz + wpos.xz * 0.3);
	if (sea > 0.5) { // cada tallo serpentea de abajo hacia arriba con la corriente
		float y = max(VERTEX.y, 0.0);
		float slow = sin(TIME * 0.75 + o.x * 0.13 - y * 0.26);
		float mid = sin(TIME * 1.6 + o.z * 0.4 - y * 0.62);
		float small = min(y, 1.6);
		vec3 d = vec3(slow * 0.075 * y + mid * 0.022 * y, 0.0, sin(TIME * 0.9 + o.z * 0.2 - y * 0.35) * 0.040 * y);
		d += vec3(sin(TIME * 1.9 + wpos.x * 1.8 + wpos.z), 0.0, cos(TIME * 1.6 + wpos.z * 1.9)) * 0.10 * small;
		VERTEX += to_mesh(MODEL_MATRIX, d) * UV.y;
	} else {
		vec3 d = vec3(breeze.x, 0.0, breeze.y) * (w * 0.022 + g * 0.085) + vec3(0.0, sin(TIME * 4.7 + wpos.x * 1.6 + wpos.z) * 0.030 * g, 0.0);
		VERTEX += to_mesh(MODEL_MATRIX, d) * h;
		VERTEX.y += w * h * 0.010;
	}
}

void fragment() {
	if (see_through(SCREEN_UV, FRAGCOORD.xy, -VERTEX.z, focus_depth)) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float hi = max(COLOR.r, max(COLOR.g, COLOR.b));
	float sat = (hi - min(COLOR.r, min(COLOR.g, COLOR.b))) / max(hi, 0.01);
	float raw = smoothstep(0.84, 0.90, UV2.x) * (1.0 - COLOR.a);
	float stone = raw * smoothstep(0.30, 0.20, sat);
	float bark = raw * smoothstep(0.24, 0.32, sat) * step(COLOR.g, COLOR.r) * smoothstep(0.75, 0.6, COLOR.r);
	float sandy = raw * dry;
	stone *= 1.0 - dry;
	bark *= 1.0 - dry;
	vec3 n = normalize(wnor);
	vec3 w = tri_weights(n);
	float big = tri_noise(noise_tex, wpos * 0.07, w);
	float mid = tri_noise(noise_tex, wpos * 0.33, w);
	float fine = mix(0.5, tri_noise(noise_tex, wpos * 1.3, w), smoothstep(85.0, 22.0, -VERTEX.z)); // de lejos sería ruido
	// piedra: manchas, vetas oscuras y bordes gastados
	float vein = smoothstep(0.05, 0.0, abs(tri_noise(noise_tex, wpos * 0.16 + 0.3, w) - 0.5));
	float away = smoothstep(22.0, 60.0, -VERTEX.z); // de lejos las vetas finas serían un garabato: grietas anchas y capas
	float crack = smoothstep(0.045, 0.0, abs(tri_noise(noise_tex, wpos * 0.017 + 0.3, w) - 0.5));
	vein = mix(vein, crack * 0.8, away);
	vec3 rock = col * mix(0.50, 1.40, mid * 0.55 + fine * 0.45) * mix(vec3(1.10, 1.0, 0.88), vec3(0.86, 0.98, 1.14), big);
	rock *= 1.0 - vein * 0.5;
	rock *= mix(1.0, mix(0.70, 1.22, smoothstep(0.35, 0.65, texture(noise_tex, vec2((wpos.x + wpos.z) * 0.004, wpos.y * 0.055 + big * 0.10)).r)), away);
	col = mix(col * mix(0.80, 1.15, mid), rock, stone);
	// corteza: surcos a lo largo del tronco
	float groove = texture(noise_tex, vec2(atan(n.z, n.x) * 1.4 + wpos.y * 0.02, wpos.y * 0.09)).r;
	groove = smoothstep(0.36, 0.60, groove * 0.7 + fine * 0.3);
	col = mix(col, col * mix(0.28, 1.45, groove), bark);
	// musgo: arriba y del lado de la sombra
	float moss = max(stone, bark * 0.85) * smoothstep(0.30, 0.78, n.y * 0.75 + (mid - 0.5) * 1.1 + (big - 0.5) * 0.6 + bark * smoothstep(3.0, 0.0, wpos.y) * 0.3);
	vec3 crust = sea > 0.5 ? mix(mix(vec3(0.20, 0.07, 0.16), vec3(0.42, 0.18, 0.30), fine), mix(vec3(0.03, 0.17, 0.16), vec3(0.12, 0.38, 0.30), fine), smoothstep(0.4, 0.6, big)) : mix(vec3(0.045, 0.110, 0.022), vec3(0.17, 0.29, 0.05), fine);
	col = mix(col, crust, moss * (1.0 - 0.35 * sea));
	// arenisca: capas horizontales, picaduras y polvo de arena arriba
	float strata = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.010, wpos.y * 0.16 + big * 0.12)).r;
	vec3 sandstone = col * mix(0.62, 1.22, smoothstep(0.32, 0.68, strata)) * mix(0.68, 1.22, fine * 0.6 + mid * 0.4);
	sandstone = mix(sandstone, vec3(0.60, 0.36, 0.19) * (0.7 + 0.6 * fine), smoothstep(0.45, 0.85, n.y + (mid - 0.5) * 0.5) * 0.75);
	col = mix(col, sandstone, sandy);
	// césped sobre islas y rocas
	float turf = (1.0 - dry) * raw * step(COLOR.r, COLOR.g) * smoothstep(0.35, 0.5, sat) * smoothstep(0.2, 0.6, n.y);
	vec3 lawn = mix(vec3(0.050, 0.155, 0.030), vec3(0.17, 0.31, 0.055), smoothstep(0.15, 0.85, grit(wpos.xz * 0.35) * 0.35 + big * 0.65));
	col = mix(col, lawn, turf * 0.85);
	// cristales: caras planas, más claros hacia el filo
	float gem = step(UV2.x, 0.2) * step(0.05, UV2.y) * smoothstep(0.6, 0.4, COLOR.a);
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life);
	float near = smoothstep(90.0, 15.0, -VERTEX.z); // de lejos el relieve fino sólo haría ruido
	vec3 nn = tri_normal(wpos * 0.30, n, (stone + sandy * 0.9 + bark * 0.5 + 0.12) * mix(0.35, 1.0, near));
	nn = tri_normal(wpos * 0.95, nn, (stone * 0.55 + sandy * 0.6 + bark * 0.7 + moss * 0.5) * near);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	if (gem > 0.5) {
		vec3 flat_ = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = normalize(mix(NORMAL, dot(flat_, VIEW) < 0.0 ? -flat_ : flat_, 0.85));
	}
	ROUGHNESS = clamp(UV2.x, 0.05, 1.0) - stone * (1.0 - moss) * 0.22 * smoothstep(0.4, 0.7, mid);
	METALLIC = UV2.y * life;
	AO = 1.0 - (stone * vein * 0.5 + bark * (1.0 - groove) * 0.6);
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = col * 0.25 * UV.y * life;
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * 1.5 * life + wave_light(life) + frost(wpos, n, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, life);
	EMISSION += moon_fill(ALBEDO, life);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float inner = smoothstep(0.25, 0.75, texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 0.35) * 0.007).r);
	ALBEDO *= mix(1.0, mix(0.30, 0.85, inner), gem);
	EMISSION += ALBEDO * sun_net(wpos, n) * mix(0.35, 1.0, life);
	EMISSION += gem * life * col * (edge * 0.8 + inner * inner * 0.35);
}
