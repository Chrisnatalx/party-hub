// Personajes vistos de cerca: cuerpo de fieltro bajo el pelo, ropa de lana tejida, cuero,
// y ojos húmedos con iris y párpado. No emiten luz propia: toda les llega del bosque.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://games/aventura/shaders/flexion.gdshaderinc"
uniform sampler2D wool_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wool_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 dye = vec3(1.0);   // color de la ropa de cada persona (lo que es tela)
uniform vec3 hide = vec3(1.0);  // color del pelaje, en las piezas que vienen blancas
uniform vec3 lid = vec3(0.35, 0.16, 0.06); // color del párpado
varying vec3 opos;
varying vec3 rest;

void vertex() {
	opos = VERTEX;
	rest = NORMAL;
	flex(VERTEX, NORMAL, UV2.x, 0.0);
	vec3 a = abs(rest);
	TANGENT = normalize(cross(a.y > 0.8 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), NORMAL) + vec3(0.0001));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

float over(float a, float edge, float soft) {
	return smoothstep(edge - soft, edge + soft, a);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float lit = COLOR.a;
	float still = step(lit, 0.01);
	float cloth = clamp(smoothstep(0.71, 0.74, UV2.x) * smoothstep(0.87, 0.86, UV2.x) * still + step(0.59, UV2.x) * step(UV2.x, 0.61), 0.0, 1.0);
	float own = smoothstep(0.815, 0.819, UV2.x) * cloth;
	float hair = step(0.88, UV2.x) * still;
	float eye = step(0.125, UV2.x) * step(UV2.x, 0.155);
	col *= mix(vec3(1.0), dye, cloth * (1.0 - own));
	vec3 a = abs(rest);
	vec2 uv = (a.y > 0.8 ? opos.xz : a.x > a.z ? opos.zy : opos.xy) * 3.1;
	vec4 c = texture(wool_c, uv);
	vec4 n = texture(wool_n, uv);
	float weave = dot(c.rgb, vec3(0.33));
	float worn = texture(noise_tex, opos.xy * 0.8 + opos.zz * 0.6).r;
	vec3 wool = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))), 0.10) * clamp(1.0 + (weave - 0.5) * 2.3, 0.35, 1.5) * mix(0.80, 1.12, worn);
	wool = mix(wool, wool * vec3(0.52, 0.44, 0.36), smoothstep(0.42, 0.22, opos.y + (worn - 0.5) * 0.25) * 0.75 * step(opos.y, 0.6)); // el ruedo junta tierra
	col = mix(col, wool, cloth);
	col *= mix(vec3(1.0), hide * 0.45, hair);
	float leather = step(0.44, UV2.x) * step(UV2.x, 0.50);
	col *= mix(1.0, mix(0.55, 1.35, texture(noise_tex, uv * 1.7).r), leather);
	float rough = mix(clamp(UV2.x, 0.04, 1.0), 0.95, clamp(cloth + hair, 0.0, 1.0));
	vec3 glint = vec3(0.0);
	if (eye > 0.5) {
		vec2 p = UV - vec2(pose.x * 0.22, 0.02 - pose.y * 0.25);
		float r = length(p);
		float ang = atan(p.y, p.x);
		float fiber = 0.62 + 0.38 * sin(ang * 23.0 + sin(ang * 7.0) * 3.0) * smoothstep(0.40, 0.62, r);
		vec3 iris = col * fiber * mix(2.1, 0.85, smoothstep(0.36, 0.74, r)) * mix(0.55, 1.35, smoothstep(0.5, -0.6, p.y)); // la luz entra de arriba y prende abajo
		vec3 e = mix(iris, vec3(0.012, 0.008, 0.010), over(r, 0.80, 0.05));        // aro oscuro del iris
		e = mix(vec3(0.004), e, over(r, 0.50 + 0.03 * sin(TIME * 0.7 + beat.x), 0.035));  // pupila que respira
		e = mix(e, vec3(0.62, 0.56, 0.52) * 0.55, over(r, 0.95, 0.04) * step(length(UV), 1.4)); // apenas de blanco en el borde
		e *= mix(0.40, 1.0, smoothstep(0.95, 0.25, UV.y));                              // sombra del párpado
		vec2 g1 = (UV - vec2(-0.26, 0.38)) * vec2(1.0, 1.15);
		vec2 g2 = UV - vec2(0.30, -0.34);
		glint = vec3(1.0, 0.96, 0.90) * (smoothstep(0.25, 0.17, length(g1)) * 0.95 + smoothstep(0.13, 0.06, length(g2)) * 0.4);
		float line = mix(0.80, -0.92, pose.z) - 0.30 * UV.x * UV.x; // hasta dónde baja
		float shut = over(UV.y, line, 0.03);
		shut = max(shut, 1.0 - over(UV.y, -0.90 + 0.25 * UV.x * UV.x, 0.03));
		float lash = smoothstep(0.16, 0.03, abs(UV.y - line));
		col = mix(e, lid * mix(0.75, 1.1, worn), shut) * mix(1.0, 0.10, lash);
		glint *= 1.0 - max(shut, lash);
		rough = mix(0.035, 0.8, max(shut, lash));
		CLEARCOAT = 1.0 - max(shut, lash);
		CLEARCOAT_ROUGHNESS = 0.02;
	}
	ALBEDO = col;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), vec3(n.rg, 1.0), cloth);
	NORMAL_MAP_DEPTH = 2.4;
	ROUGHNESS = rough;
	METALLIC = UV2.y;
	SPECULAR = mix(0.5, 0.18, clamp(cloth + hair, 0.0, 1.0));
	AO = mix(1.0, mix(0.55, 1.0, smoothstep(0.1, 0.9, opos.y)), cloth) * mix(1.0, 0.72, smoothstep(1.02, 1.12, opos.y) * smoothstep(1.32, 1.2, opos.y));
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = col * 0.28 * cloth;
	EMISSION = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * lit * 2.2 + glint;
}
