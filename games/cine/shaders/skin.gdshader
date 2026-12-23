// Personajes vistos de cerca: cuerpo de fieltro bajo el pelo, capa de lana tejida, ojos con
// brillo. No emiten luz propia: toda la que tienen les llega del bosque.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://games/aventura/shaders/flexion.gdshaderinc"
uniform sampler2D wool_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wool_n : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL + vec3(0.001, 0.0, 0.0)));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float cloth = smoothstep(0.71, 0.74, UV2.x) * smoothstep(0.87, 0.86, UV2.x) * step(COLOR.a, 0.01) + step(0.59, UV2.x) * step(UV2.x, 0.61);
	float hair = step(0.88, UV2.x) * step(COLOR.a, 0.01);
	vec2 uv = vec2(atan(opos.x, opos.z) * 0.62, opos.y * 1.25) * 2.6;
	vec4 c = texture(wool_c, uv);
	vec4 n = texture(wool_n, uv);
	float weave = dot(c.rgb, vec3(0.33));
	float fold = 0.5 + 0.5 * sin(atan(opos.x, opos.z) * 9.0);
	vec3 wool = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))), 0.12) * clamp(1.0 + (weave - 0.5) * 2.2, 0.35, 1.5) * mix(0.62, 1.05, mix(1.0, fold, smoothstep(1.0, 0.3, opos.y)));
	col = mix(col, wool, clamp(cloth, 0.0, 1.0));
	col *= mix(1.0, 0.42, hair);
	ALBEDO = col;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), vec3(n.rg, 1.0), clamp(cloth, 0.0, 1.0));
	NORMAL_MAP_DEPTH = 2.2;
	ROUGHNESS = mix(clamp(UV2.x, 0.04, 1.0), 0.95, clamp(cloth + hair, 0.0, 1.0));
	METALLIC = UV2.y;
	SPECULAR = mix(0.5, 0.18, clamp(cloth + hair, 0.0, 1.0));
	AO = mix(1.0, mix(0.55, 1.0, smoothstep(0.1, 0.9, opos.y)), clamp(cloth, 0.0, 1.0)) * mix(1.0, 0.72, smoothstep(1.02, 1.12, opos.y) * smoothstep(1.32, 1.2, opos.y));
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = col * 0.25 * cloth;
	EMISSION = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * COLOR.a * 2.2;
}
