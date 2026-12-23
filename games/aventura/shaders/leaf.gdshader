// Copas y arbustos: planchitas con hojas recortadas y un corazón oscuro que tapa los huecos.
// UV = lugar en la lámina de hojas · UV2 = (sombra propia, cuánto se hamaca)
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "vida.gdshaderinc"
#include "detalle.gdshaderinc"
uniform sampler2D leaf_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float focus_depth = 20.0;
varying vec3 wpos;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float slow = sin(TIME * 1.1 + o.x * 0.3 + o.z * 0.2) + 0.5 * sin(TIME * 2.3 + wpos.x * 0.5);
	float quick = sin(TIME * 4.3 + wpos.x * 2.1 + wpos.y * 1.7) * length(UV - 0.5);
	float g = gust(o.xz + wpos.xz * 0.4);
	VERTEX += to_mesh(MODEL_MATRIX, vec3(breeze.x, 0.0, breeze.y) * (slow * 0.020 + g * 0.060)) * max(0.0, VERTEX.y - 1.0) * UV2.y;
	VERTEX += NORMAL * quick * (0.07 + 0.16 * g) * UV2.y; // en la ráfaga tiemblan todas las hojas
}

void fragment() {
	if (see_through(SCREEN_UV, FRAGCOORD.xy, -VERTEX.z, focus_depth)) {
		discard;
	}
	vec4 t = texture(leaf_tex, UV);
	vec2 px = fwidth(UV) * 256.0;
	ALPHA = clamp(t.a * (1.0 + max(0.0, log2(max(px.x, px.y))) * 0.30), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * mix(0.60, 1.30, t.r);
	float patch_ = texture(noise_tex, wpos.xz * 0.06 + wpos.y * 0.05).r;
	col *= mix(vec3(0.80, 0.86, 1.05), vec3(1.22, 1.10, 0.85), patch_);
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life) * UV2.x;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // las normales son las de la copa, no las de cada planchita
	}
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	AO = UV2.x;
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = col * 0.75 * life * UV2.x;
	EMISSION = col * COLOR.a * life + wave_light(life);
}
