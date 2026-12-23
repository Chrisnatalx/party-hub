// Piedra, corteza y madera escaneadas. Lo que mira al cielo junta musgo, y abajo se funde con
// la tierra para que nada parezca apoyado encima.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "cine.gdshaderinc"
uniform sampler2D c_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float moss = 0.6;
uniform vec3 tint = vec3(1.0);
uniform float relief = 1.0;
uniform float painted = 0.0; // 1 = la malla trae color por vértice (r = más musgo, g = sombra)
uniform float ember = 0.0;   // 1 = leña que se quema: carbón cerca del centro, con brasas en las grietas
uniform vec3 ember_at = vec3(0.0);
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	if (!IN_SHADOW_PASS && in_their_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, CAMERA_POSITION_WORLD, w)) {
		discard;
	}
	vec4 c = texture(c_tex, UV);
	vec4 n = texture(n_tex, UV);
	vec3 nm = vec3(n.rg * 2.0 - 1.0, 0.0) * relief;
	nm.z = sqrt(max(0.05, 1.0 - dot(nm.xy, nm.xy)));
	vec3 wd = normalize(wn + (INV_VIEW_MATRIX * vec4(TANGENT * nm.x + BINORMAL * nm.y, 0.0)).xyz * 0.8);
	vec3 a = c.rgb * tint;
	float patchy = texture(noise_tex, w.xz * 0.09 + w.y * 0.05).r;
	float grow = smoothstep(0.52, 0.80, wd.y * 0.75 + patchy * 0.55 + COLOR.r * painted * 0.5 - (1.0 - moss) * 0.7);
	vec2 mt = w.xz * 0.42;
	vec2 ms = vec2(abs(wn.x) > abs(wn.z) ? w.z : w.x, w.y) * 0.42;
	float side = smoothstep(0.72, 0.52, abs(wn.y)); // en las caras paradas se proyecta de costado
	vec3 mc = mix(texture(moss_c, mt).rgb, texture(moss_c, ms).rgb, side);
	vec3 mn = mix(texture(moss_n, mt).rgb, texture(moss_n, ms).rgb, side);
	mc = mix(vec3(dot(mc, vec3(0.33))), mc, 1.5) * vec3(0.48, 0.74, 0.22);
	a = mix(a, mc, grow);
	nm.xy = mix(nm.xy, (mn.rg * 2.0 - 1.0) * 0.8, grow * 0.8);
	float life = life_at(w);
	ALBEDO = mood_of(a, life);
	NORMAL_MAP = vec3(nm.xy * 0.5 + 0.5, 1.0);
	ROUGHNESS = mix(clamp(n.b, 0.35, 1.0), 0.95, grow);
	AO = mix(1.0, n.a, 0.8) * (1.0 - COLOR.g * painted);
	AO_LIGHT_AFFECT = 0.5;
	SPECULAR = 0.35;
	EMISSION = wave_light(life) * a;
	if (ember > 0.5) {
		float burn = smoothstep(0.85, 0.20, length(w - ember_at) + (patchy - 0.5) * 0.5);
		float hot = texture(noise_tex, w.xz * 0.9 + w.y * 0.8 + TIME * 0.015).r;
		ALBEDO *= mix(1.0, 0.10, burn);
		ROUGHNESS = mix(ROUGHNESS, 0.95, burn);
		float crack = smoothstep(0.62, 0.30, c.g + n.a * 0.25) * smoothstep(0.40, 0.66, hot);
		EMISSION += vec3(1.0, 0.16, 0.02) * burn * (crack * 2.6 + smoothstep(0.55, 0.75, hot) * 0.5) * (0.75 + 0.25 * sin(TIME * 3.0 + w.x * 9.0));
	}
}
