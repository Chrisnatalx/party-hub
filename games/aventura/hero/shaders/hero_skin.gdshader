// Todo el personaje en un dibujo: piel bajo el pelo, lana tejida, cuero, metal, ojos con iris,
// brillo y párpados, cejas y boca que cambian con el humor. La clase de material viene en UV2.x.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "hero.gdshaderinc"
uniform sampler2D wool_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wool_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float bare = 0.0; // 1 = sin capas de pelo encima: la piel se ve entera
varying vec3 opos;
varying vec3 rest;
varying flat vec3 gaze;   // mirada x, y, párpados
varying flat vec3 mood;   // humor, sonrisa, boca abierta
varying flat float cold;  // escarcha

void vertex() {
	opos = VERTEX;
	rest = NORMAL;
	gaze = info(0);
	mood = info(1);
	cold = info(2).x;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float kind = UV2.x;
	if (kind > 0.155 && kind < 0.165) { // boca: una tira que se curva y se abre
		vec3 up = normalize(vec3(0.0, 1.0, 0.0) - n * n.y);
		float u = UV.x;
		float arc = 1.0 - u * u;
		float wide = mix(0.70, 1.0, abs(mood.y)) * mix(1.0, 0.72, mood.z);
		float mid = -mood.y * arc * 0.030 + 0.012 * mood.y;
		float half_ = 0.0085 * (0.35 + 0.65 * arc) + mood.z * 0.040 * sqrt(max(arc, 0.0));
		v.x *= wide;
		v += up * (mid + UV.y * half_ - mood.z * 0.022 * arc) + n * 0.004;
	} else if (kind > 0.175 && kind < 0.185) { // cejas: enojo hacia adentro, susto o alegría para arriba
		float grim = max(0.0, -mood.x);
		float glad = max(0.0, mood.x);
		v.z -= 0.07 * (1.0 - smoothstep(0.50, 0.85, abs(mood.x))); // en reposo y al correr quedan bajo la piel: sólo asoman con un humor fuerte
		v.y += UV.x * 0.030 * (grim * 1.3 - glad * 0.25) + 0.020 * glad - 0.018 * grim + 0.018 * gaze.y - 0.012 * gaze.z;
	} else if (kind > 0.77 && kind < 0.79) { // capa: ondas que bajan
		float w = UV.y * UV.y;
		float a = UV.x * 9.0 - UV.y * 4.0;
		float t = TIME * 5.2 + who * 1.7;
		vec3 air = info(3);
		float puff = 0.010 + 0.030 * clamp(length(air), 0.0, 1.0);
		v += n * sign(-n.z) * (sin(a - t) + 0.5 * sin(a * 1.9 - t * 1.7)) * puff * w;
		n = normalize(n + vec3(cos(a - t) * puff * 7.0 * w, 0.0, 0.0));
	}
	mat3 m;
	vec3 o;
	pose_of(CUSTOM0, CUSTOM1, m, o);
	VERTEX = m * v + o;
	NORMAL = normalize(m * n);
	if (kind > 0.795 && kind < 0.805 && UV.x > 0.02) { // falda
		vec3 leg[8];
		legs_of(leg);
		vec3 e = normalize(m * vec3(opos.x, 0.0, opos.z));
		vec3 s = normalize(cross(NORMAL, abs(NORMAL.y) > 0.8 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 t = cross(NORMAL, s);
		float lining = step(1.5, UV.x); // el forro es la misma tela corrida apenas hacia adentro: nunca la atraviesa
		float loose = UV.x - 2.0 * lining;
		vec3 at = drape(VERTEX, e, UV.y, loose, leg);
		s = drape(VERTEX + s * 0.02, e, UV.y, loose, leg) - at; // la luz sigue a la tela ya corrida
		t = drape(VERTEX + t * 0.02, e, UV.y, loose, leg) - at;
		NORMAL = normalize(cross(s, t));
		VERTEX = at + NORMAL * 0.012 * lining;
	}
	vec3 a = abs(rest);
	TANGENT = normalize(m * cross(a.y > 0.8 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), rest) + vec3(0.0001));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

float over(float a, float edge, float soft) {
	return smoothstep(edge - soft, edge + soft, a);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float kind = UV2.x;
	float cloth = step(0.77, kind) * step(kind, 0.86);
	float cape = cloth * step(kind, 0.79);
	float own = cloth * step(0.81, kind);
	float hair = step(0.88, kind);
	col *= mix(vec3(1.0), dye, cloth * (1.0 - own));
	vec3 a = abs(rest);
	vec2 uv = (a.y > 0.8 ? opos.xz : a.x > a.z ? opos.zy : opos.xy) * 3.3;
	uv = mix(uv, UV * vec2(3.4, 2.3), cape);
	vec3 n = texture(wool_n, uv).rgb;
	float worn = texture(noise_tex, opos.xy * 0.8 + opos.zz * 0.6).r;
	float weave = dot(texture(wool_c, uv).rgb, vec3(0.33));
	vec3 wool = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))), 0.08) * clamp(1.0 + (weave - 0.5) * 2.2, 0.4, 1.5) * mix(0.82, 1.12, worn);
	wool = mix(wool, wool * vec3(0.55, 0.46, 0.38), smoothstep(0.30, 0.05, opos.y + (worn - 0.5) * 0.2) * 0.6);
	col = mix(col, wool, cloth);
	float leather = step(0.44, kind) * step(kind, 0.485);
	float grain = texture(noise_tex, uv * 1.7).r;
	col *= mix(1.0, mix(0.60, 1.30, grain) * mix(1.0, 0.6, smoothstep(0.10, 0.02, opos.y)), leather);
	col *= mix(1.0, mix(mix(0.90, 0.50, smoothstep(0.15, 0.55, UV.x)), 0.92, bare), hair); // donde el pelo es corto se ve la piel: no puede ser oscura
	float rough = mix(clamp(kind, 0.04, 1.0) + leather * (grain - 0.5) * 0.3, 0.95, clamp(cloth + hair, 0.0, 1.0));
	vec3 glint = vec3(0.0);
	if (kind > 0.13 && kind < 0.15) {
		vec2 p = UV - vec2(gaze.x * 0.24, 0.02 + gaze.y * 0.20);
		float r = length(p);
		float ang = atan(p.y, p.x);
		float fiber = 0.66 + 0.34 * sin(ang * 23.0 + sin(ang * 7.0) * 3.0) * smoothstep(0.40, 0.62, r);
		vec3 iris = col * fiber * mix(2.3, 0.85, smoothstep(0.36, 0.76, r)) * mix(0.55, 1.45, smoothstep(0.5, -0.6, p.y)); // la luz entra de arriba y prende abajo
		vec3 e = mix(iris, vec3(0.012, 0.008, 0.010), over(r, 0.82, 0.05));
		e = mix(vec3(0.004), e, over(r, 0.50 + 0.06 * max(0.0, mood.x) + 0.02 * sin(TIME * 0.7 + who), 0.035)); // pupila que respira
		e = mix(e, vec3(0.66, 0.61, 0.57) * 0.62, over(r, 0.97, 0.04) * step(length(UV), 1.4));
		e *= mix(0.40, 1.0, smoothstep(0.95, 0.25, UV.y));
		glint = vec3(1.0, 0.96, 0.90) * (smoothstep(0.27, 0.19, length((UV - vec2(-0.26, 0.38)) * vec2(1.0, 1.15))) * 0.95 + smoothstep(0.14, 0.07, length(UV - vec2(0.30, -0.34))) * 0.45);
		// párpados: bajan al pestañear, se inclinan con enojo y el de abajo sube con la risa
		float inward = -sign(opos.x) * UV.x;
		float grim = max(0.0, -mood.x);
		float line = mix(0.86 - 0.14 * grim, -0.92, gaze.z) - 0.30 * UV.x * UV.x - 0.15 * grim * inward;
		float low = mix(-0.92, -0.42, max(0.0, mood.x) * 0.75) + mix(0.25, -0.10, max(0.0, mood.x)) * UV.x * UV.x;
		float shut = max(over(UV.y, line, 0.03), 1.0 - over(UV.y, low, 0.03));
		float lash = max(smoothstep(0.17, 0.04, abs(UV.y - line)), 0.5 * smoothstep(0.09, 0.02, abs(UV.y - low)) * max(0.0, mood.x));
		vec3 lid = info(4) * 0.62;
		col = mix(e, lid * mix(0.75, 1.1, worn), shut) * mix(1.0, 0.10, lash);
		glint *= 1.0 - max(shut, lash);
		rough = mix(0.035, 0.8, max(shut, lash));
		CLEARCOAT = 1.0 - max(shut, lash);
		CLEARCOAT_ROUGHNESS = 0.02;
	} else if (kind > 0.155 && kind < 0.165) {
		float inside = smoothstep(0.15, 0.45, mood.z);
		vec3 deep = mix(vec3(0.16, 0.018, 0.02), vec3(0.62, 0.13, 0.13), smoothstep(0.05, -0.35, UV.y - 0.35 * UV.x * UV.x));
		col = mix(col * 0.6, deep, inside * smoothstep(1.0, 0.72, abs(UV.y)) * smoothstep(1.0, 0.86, abs(UV.x)));
		rough = 0.35;
	}
	float ice = cold * smoothstep(0.75 - cold * 0.7, 1.0 - cold * 0.5, worn + rest.y * 0.25 + 0.25);
	col = mix(col, vec3(0.62, 0.80, 0.95), ice * 0.8);
	ALBEDO = col;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), vec3(n.rg, 1.0), cloth);
	NORMAL_MAP_DEPTH = 2.2;
	ROUGHNESS = mix(rough, 0.25, ice * 0.6);
	METALLIC = UV2.y * (1.0 - ice);
	SPECULAR = mix(0.5, 0.18, clamp(cloth + hair, 0.0, 1.0));
	AO = mix(1.0, mix(0.55, 1.0, smoothstep(0.30, 0.95, opos.y)), cloth * (1.0 - cape)) * mix(1.0, 0.70, smoothstep(1.00, 1.10, opos.y) * smoothstep(1.28, 1.18, opos.y));
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = col * mix(0.28, 0.65, cape) * cloth;
	EMISSION = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * COLOR.a * 2.2 + glint + col * fill * AO * (1.0 - UV2.y * 0.7);
}
