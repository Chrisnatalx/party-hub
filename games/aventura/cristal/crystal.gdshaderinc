// Cristal tallado, macizo y transparente sin transparencia: cada cara dobla la mirada y la
// sigue por dentro hasta la cara de atrás, así se ven los filos de adentro, el corazón de luz y
// las vetas a su hondura real. Lo arma CrystalKit; las medidas van en radios de cada punta.
//   UV = (a lo ancho de la cara, media cara) · UV2 = (hasta el filo de arriba, para qué lado dobla)
//   COLOR = tinte y azar · CUSTOM0 = lugar dentro de la punta y su largo (< 0 = roca madre) · CUSTOM1 = giro
// TOUCH = se toca (reacciona) · CLEAR = además deja ver de verdad lo que tiene detrás.
#include "../shaders/vida.gdshaderinc"
#include "../shaders/detalle.gdshaderinc"
uniform float focus_depth = 0.0;
uniform float wakes = 1.0;      // 0 = siempre despierto
uniform float warm = 0.0;       // piso de luz: encendido nunca se ve marrón
uniform float heart = 0.6;      // cuánta luz lleva adentro
uniform vec3 sky_tone = vec3(0.62, 0.66, 0.86);
uniform vec3 high_tone = vec3(0.18, 0.32, 0.72);
uniform vec3 ground_tone = vec3(0.16, 0.13, 0.12);
uniform vec3 sun_tone = vec3(1.0, 0.85, 0.6);
uniform vec3 sun_dir = vec3(-0.5, 0.7, 0.5);
uniform vec4 ripple = vec4(0.0, 0.0, 0.0, -1.0); // festejo: centro y radio de la ola de luz
uniform vec3 ripple_tone = vec3(1.0);
#ifdef TOUCH
// cerca (0..1) · hasta dónde se encendió (0..1) · destello del toque · fase propia
instance uniform vec4 react : instance_index(0) = vec4(0.0, 0.0, 0.0, 0.0);
#endif
#ifdef CLEAR
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif
varying vec3 wpos;
varying vec3 eye;
varying vec3 q;
varying flat float tall;
varying flat vec3 up_l;
varying flat vec3 sun_l;
varying flat vec3 face_l;
varying flat vec3 side_l;

vec3 turned(vec4 r, vec3 d) {
	return d + 2.0 * cross(r.xyz, cross(r.xyz, d) + r.w * d);
}

void vertex() {
	vec4 back = vec4(-CUSTOM1.xyz, CUSTOM1.w);
	mat4 inv = inverse(MODEL_MATRIX);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	q = CUSTOM0.xyz;
	tall = CUSTOM0.w;
	eye = turned(back, (inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX);
	up_l = turned(back, normalize((inv * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	sun_l = turned(back, normalize((inv * vec4(sun_dir, 0.0)).xyz));
	face_l = turned(back, NORMAL);
	side_l = turned(back, TANGENT.xyz);
}

vec3 around(vec3 d) {
	float u = dot(d, up_l);
	vec3 c = mix(ground_tone, sky_tone, smoothstep(-0.45, 0.20, u));
	c = mix(c, high_tone, smoothstep(0.15, 0.95, u));
	c *= 0.16 + 1.35 * smoothstep(-0.7, 0.9, sin(dot(d, vec3(5.1, 2.9, 6.3)) + 1.0)); // nubes y sombras: que cada cara vea algo distinto
	return c + sun_tone * (pow(max(dot(d, sun_l), 0.0), 30.0) * 3.0 + pow(max(dot(d, sun_l), 0.0), 4.0) * 0.5);
}

void fragment() {
	#ifndef TOUCH
	if (focus_depth > 0.5 && see_through(SCREEN_UV, FRAGCOORD.xy, -VERTEX.z, focus_depth)) {
		discard;
	}
	#endif
	float life = mix(1.0, life_at(wpos), wakes);
	vec3 tint = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float luck = COLOR.a;
	float wave = 0.0;
	if (ripple.w >= 0.0) {
		float off = distance(wpos, ripple.xyz) - ripple.w;
		wave = smoothstep(5.0, 0.0, abs(off)) * smoothstep(90.0, 30.0, ripple.w);
	}
	if (tall < 0.0) { // roca madre: de acá nacen las puntas
		float a = texture(noise_tex, wpos.xz * 0.21 + wpos.y * 0.13).r;
		float b = texture(noise_tex, wpos.xy * 0.83 + wpos.z * 0.61).r;
		vec3 rock = mix(vec3(0.045, 0.043, 0.060), vec3(0.24, 0.215, 0.22), a * 0.5 + b * 0.5) * mix(0.55, 1.15, smoothstep(-0.2, 0.7, q.y));
		rock += tint * 0.10 * smoothstep(0.62, 0.75, b);
		ALBEDO = mix(asleep(rock), rock, life);
		NORMAL = normalize(NORMAL + (vec3(a, b, texture(noise_tex, wpos.zy * 0.7).r) - 0.5) * 1.3);
		ROUGHNESS = mix(0.95, 0.55, smoothstep(0.55, 0.75, b));
		EMISSION = tint * heart * 0.10 * smoothstep(0.0, 0.9, q.y) * life + tint * wave * 0.25;
	} else {
		vec3 v = normalize(eye);
		// la cara: filos gastados que agarran luz y rayitas de crecimiento
		float px = max(fwidth(UV.x), 0.0001);
		float n1 = texture(noise_tex, vec2(q.y * 0.16 + luck * 7.0, luck * 3.0 + UV.x * 0.10)).r;
		float n2 = texture(noise_tex, vec2(q.y * 1.1 + luck * 5.0, luck + dot(face_l, vec3(0.7, 0.2, 0.4)))).r;
		float wide = 0.045 + 0.085 * n1 * n1 * 2.0;
		float bw = max(wide, px * 1.3);
		float power = min(1.0, wide / bw * 1.2);
		float da = UV.y - abs(UV.x);
		float ea = smoothstep(bw, 0.0, da) * power;
		float eb = smoothstep(bw, 0.0, UV2.x) * power;
		float side = step(0.0, UV2.y); // 1 = cara del costado, 0 = faceta de la punta
		float ka = sign(UV.x) * ea * 0.75 + (n1 - 0.5) * 0.10;
		float kb = UV2.y * eb * 0.55 + side * (n2 - 0.5) * 0.34 * smoothstep(0.10, 0.02, px);
		vec3 rise = cross(face_l, side_l);
		vec3 n = normalize(face_l + side_l * ka + rise * kb);
		NORMAL = normalize(NORMAL + TANGENT * ka + BINORMAL * kb);
		// adentro: la mirada doblada hasta la primera cara que encuentre
		vec3 d = refract(-v, n, 0.66);
		float t = 60.0;
		float t2 = 60.0;
		vec3 m = vec3(0.0, -1.0, 0.0);
		for (int i = 0; i < 6; i++) {
			float a = 1.0471976 * float(i);
			vec3 out_ = vec3(cos(a), 0.0, sin(a));
			for (int j = 0; j < 2; j++) {
				float den = dot(d, out_);
				if (den > 0.001) {
					float far = max(0.02, ((j == 0 ? 0.90 : out_.y * tall) - dot(q, out_)) / den);
					if (far < t) {
						t2 = t;
						t = far;
						m = out_;
					} else {
						t2 = min(t2, far);
					}
				}
				out_ = normalize(vec3(out_.x, (0.85 + 0.35 * sin(float(i) * 2.0 + luck * 9.0)) / (0.30 * max(tall, 1.0)), out_.z));
			}
		}
		if (d.y < -0.001 && -q.y / d.y < t) { // hacia abajo se pierde en la roca
			t2 = t;
			t = max(0.02, -q.y / d.y);
			m = vec3(0.0, -1.0, 0.0);
		}
		t = min(t, 4.0);
		vec3 e = q + d * t;
		float whole = smoothstep(0.62, 0.80, dot(d, m)); // de frente deja pasar; de costado rebota
		vec3 bounce = reflect(d, m);
		vec3 split = (m - d * dot(m, d)) * 0.085; // cada color sale por un lado apenas distinto
		vec3 seen;
		seen.r = mix(around(bounce - split).r, around(d - split).r, whole);
		seen.g = mix(around(bounce).g, around(d).g, whole);
		seen.b = mix(around(bounce + split).b, around(d + split).b, whole);
		#ifdef CLEAR
		{ // lo que hay detrás, corrido por la cara de adelante y la de atrás
			vec3 bent = NORMAL - (VIEW_MATRIX * vec4(0.0, 0.25, 0.0, 0.0)).xyz * whole;
			vec2 off = vec2(-bent.x, bent.y) * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * clamp(1.1 / -VERTEX.z, 0.01, 0.22);
			vec3 back;
			back.r = textureLod(screen_tex, clamp(SCREEN_UV + off * 0.90, 0.002, 0.998), 1.5).r;
			back.g = textureLod(screen_tex, clamp(SCREEN_UV + off, 0.002, 0.998), 1.5).g;
			back.b = textureLod(screen_tex, clamp(SCREEN_UV + off * 1.12, 0.002, 0.998), 1.5).b;
			seen = mix(seen, min(back, vec3(3.0)) * 1.25, 0.25 + 0.45 * whole);
		}
		#endif
		// vetas, velos y burbujas a dos honduras
		vec3 p1 = q + d * t * 0.33;
		vec3 p2 = q + d * t * 0.72;
		float c1 = texture(noise_tex, p1.xy * 0.13 + p1.z * 0.09 + luck).r;
		float c2 = texture(noise_tex, p2.zy * 0.17 + p2.x * 0.11 + luck * 2.0).r;
		float veil = smoothstep(0.46, 0.74, c1) * 0.6 + smoothstep(0.50, 0.76, c2) * 0.4;
		float crack = smoothstep(0.016, 0.0, abs(c1 - 0.50)) + 0.7 * smoothstep(0.012, 0.0, abs(c2 - 0.47));
		float speck = smoothstep(0.78, 0.82, texture(noise_tex, p1.zy * 0.7 + p1.x * 0.5).r) * smoothstep(0.05, 0.01, px);
		float root = smoothstep(1.9, 0.0, q.y); // abajo es lechoso, arriba limpio
		// corazón: una vara de luz en el eje que late
		vec2 axis = d.xz / max(length(d.xz), 0.02);
		float near = abs(axis.x * q.z - axis.y * q.x);
		float depth = clamp(-dot(q.xz, axis) / max(length(d.xz), 0.02), 0.0, t);
		float hy = (q.y + d.y * depth) / max(tall, 0.5);
		float core = exp(-near * near * 14.0) * smoothstep(1.02, 0.55, hy) * smoothstep(-0.25, 0.25, hy);
		float beat = 0.80 + 0.20 * sin(TIME * 1.7 + luck * 3.0 + wpos.x * 0.2);
		float lit = heart * beat;
		float flash = 0.0;
		#ifdef TOUCH
		beat = 0.5 + 0.5 * sin(TIME * mix(1.7, 5.0, react.x) + react.w + luck);
		float h = q.y / max(tall, 0.5);
		float front = react.y * 1.35 - 0.15 - h; // la carga sube de la raíz a la punta
		float full = smoothstep(-0.02, 0.14, front) * step(0.001, react.y);
		lit = heart * (0.70 + 0.30 * beat + react.x * (0.35 + 0.55 * beat)) + full * 0.55;
		flash = react.z + smoothstep(0.12, 0.0, abs(front)) * step(0.001, react.y) * step(react.y, 0.999) * 1.4;
		#endif
		lit = lit * life + wave * 1.6;
		vec3 pure = tint / max(max(tint.r, tint.g), max(tint.b, 0.05));
		vec3 body = seen * pow(max(pure, vec3(0.03)), vec3(0.45 + 0.95 * min(t, 2.2)));
		float inner = exp(-max(0.0, t2 - t) * 13.0) * smoothstep(0.05, 0.4, t);
		body += (sky_tone * 0.5 + pure * 0.5) * inner * 0.42;                              // filos de atrás
		body = mix(body, (sky_tone * 0.35 + 0.1) * mix(pure, vec3(1.0), 0.30), clamp(veil * 0.20 + root * 0.34, 0.0, 0.7));
		body += mix(pure, vec3(1.0), 0.6) * (crack * 0.13 + speck * 0.30);
		body += mix(pure, vec3(1.0), core * core * 0.30) * core * min(lit, 1.3) * 0.85 + pure * (lit * (0.05 + 0.14 * veil) + warm);
		body += mix(pure, vec3(1.0), 0.5) * max(ea, eb) * (0.10 + 0.20 * lit);              // filo encendido
		body += mix(pure, ripple_tone, 0.5) * wave * 0.5 + mix(pure, vec3(1.0), 0.5) * flash * (0.35 + core + max(ea, eb));
		vec3 cold = asleep(tint * 0.5 + 0.10) * (0.45 + 0.9 * dot(seen, vec3(0.33)) + 0.5 * inner);
		body = mix(cold, body, life);
		float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
		ALBEDO = mix(tint, vec3(0.7), root * 0.30) * (0.05 + 0.12 * veil + 0.16 * root);
		ROUGHNESS = clamp(0.05 + 0.10 * n1 + 0.30 * root * veil + 0.2 * px, 0.04, 0.7);
		SPECULAR = 0.65;
		EMISSION = body * (1.0 - f * 0.8) + wave_light(life) * wakes;
	}
}
