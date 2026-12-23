// Hielo macizo: adentro se ven grietas y burbujas a distintas hondura, el borde se enciende y la
// luz lo atraviesa. COLOR.rgb = tinte, COLOR.a = luz propia.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "aurora.gdshaderinc"
#include "../../cristal/retreat.gdshaderinc"
uniform float snow = 0.4;
uniform float inner = 1.0; // cuánta luz lleva adentro
uniform vec3 through = vec3(0.10, 0.45, 0.70); // color de la luz que lo cruza
uniform float worldly = 1.0; // 1 = el dibujo queda fijo en el mundo; 0 = va con el objeto
instance uniform float heat : instance_index(4) = 0.0; // se pone naranja y chorrea al derretirse
instance uniform float gone : instance_index(5) = 0.0; // 0..1: se abre en trama cuando la cámara lo cruza
varying vec3 w;
varying vec3 o;
varying vec3 wn;
varying vec3 on;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	o = mix(VERTEX, w, worldly);
	on = mix(NORMAL, wn, worldly);
	VERTEX -= (inverse(MODEL_MATRIX) * vec4(0.0, sunk(MODEL_MATRIX), 0.0, 0.0)).xyz;
}
void fragment() {
	if (retreat.y > 0.0) { // se hunde entero: no hace falta agujerearlo
	} else if (in_the_way(FRAGCOORD, SCREEN_UV, -VERTEX.z, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y) || covers(w, CAMERA_POSITION_WORLD, FRAGCOORD.xy)
			|| fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) < gone) {
		discard;
	}
	vec3 view = normalize(CAMERA_POSITION_WORLD - w);
	vec3 n0 = normalize(on);
	vec3 r = tri(noise_tex, o, n0, 0.23).rrr;
	float r2 = tri(noise_tex, o + 3.7, n0, 0.71).r;
	vec3 bump = vec3(r2 - 0.5, tri(noise_tex, o.zxy + 1.3, n0, 0.61).r - 0.5, r.x - 0.5) * 0.55;
	vec3 n = normalize(wn + bump * (0.6 + heat * 0.6));
	float rim = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 2.6);
	float crack = 0.0;
	float cloud = 0.0;
	for (int i = 0; i < 3; i++) {
		vec3 p = o - view * (0.16 + 0.42 * float(i));
		float q = tri(noise_tex, p + float(i) * 5.1, n0, 0.12 + 0.05 * float(i)).r;
		float q2 = tri(noise_tex, p.yzx + float(i) * 2.3, n0, 0.27).r;
		crack += smoothstep(0.018, 0.0, abs(q - 0.5)) * (0.9 - 0.24 * float(i)) + smoothstep(0.012, 0.0, abs(q2 - 0.52)) * 0.4;
		cloud += smoothstep(0.42, 0.72, q2) * 0.33;
	}
	float life = wake_at(w);
	float cap = smoothstep(0.55, 0.78, n.y + (r2 - 0.5) * 0.7 + (snow - 0.5)) * (1.0 - heat);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	vec3 a = tint * mix(0.16, 0.55, cloud) + vec3(0.35, 0.5, 0.6) * crack * 0.30;
	a = mix(a, vec3(0.88, 0.93, 1.0), max(cap, 0.0));
	a *= mix(vec3(1.0), vec3(1.0, 0.50, 0.22), heat); // celeste + naranja daba gris: primero se entibia
	ALBEDO = mood_of(a, life);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(mix(0.10, 0.42, clamp(r.x * 1.3 - 0.35 + crack * 0.2, 0.0, 1.0)), 0.7, cap) * mix(1.0, 0.3, heat);
	SPECULAR = 0.75;
	vec3 sky = aurora_on(w, n, life);
	vec3 lit = through * (0.045 + 0.34 * cloud + 0.55 * crack * 0.5 + 0.55 * rim) * inner * mix(0.30, 1.0, life);
	lit += sky * (0.22 + 0.5 * rim + 0.3 * cloud) + tint * COLOR.a * 2.4 * (0.6 + 0.5 * cloud);
	lit *= 1.0 - cap * 0.8;
	lit *= mix(vec3(1.0), vec3(1.0, 0.30, 0.10), heat);
	lit += vec3(1.0, 0.34, 0.06) * heat * (0.25 + 1.6 * crack + 0.7 * rim);
	lit += glint(w, view, distance(CAMERA_POSITION_WORLD, w), 0.08) * mix(0.8, 2.6, life);
	EMISSION = lit + wave_light(life) * vec3(0.10, 0.45, 0.9);
	BACKLIGHT = through * 0.5 * (1.0 - heat);
}
