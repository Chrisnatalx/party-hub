// Mar de nubes al amanecer (capítulo 6), hermano de cloudvol: el sol está casi en el horizonte
// y prende los bordes de cada copo. `steps` baja con la calidad. La malla es el techo de la capa; desde ahí cada
// rayo baja por la nube sumando densidad y luz, y frena si encuentra una isla.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D puff_tex : repeat_enable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float dark = 0.0; // 1 = manchado por el Olvido
uniform int steps = 34;
uniform float thick = 26.0;
uniform vec3 sun_dir = vec3(0.58, 0.30, -0.75);
uniform vec3 haze = vec3(0.86, 0.66, 0.64);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float roof(vec2 p) {
	float a = textureLod(noise_tex, p * 0.0017 + TIME * 0.0003, 0.0).r;
	float b = textureLod(noise_tex, p * 0.0056 - TIME * 0.0005, 0.0).r;
	return smoothstep(0.26, 0.78, a * 0.6 + b * 0.4);
}
// Cuánto se está adentro de la nube (> 0) o cuánto falta para tocarla (< 0), en altos de capa.
// y: 0 = piso, 1 = techo. `near` = 1 de cerca: el detalle chico se apaga lejos, donde sólo haría ruido.
float field(vec3 p, float y, float near) {
	float puff = textureLod(puff_tex, p * vec3(0.0125, 0.017, 0.0125) + vec3(TIME * 0.002, 0.0, 0.0), 0.0).r;
	float d = roof(p.xz) * 0.62 + 0.10 + (puff - 0.5) * 0.62 - y;
	float curl = near > 0.01 ? textureLod(puff_tex, p * 0.052 - vec3(0.0, TIME * 0.004, 0.0), 0.0).r : 0.5;
	return d - (1.0 - mix(0.5, curl, near)) * 0.30 + 0.06;
}
float density(vec3 p, float y, float near) {
	return clamp(field(p, y, near) * 8.0, 0.0, 1.0);
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(wpos - cam);
	float start = length(wpos - cam);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float stop = length(v.xyz / v.w);
	float down = max(-dir.y, 0.03);
	float room = min(min(thick / down, 420.0), stop - start);
	// Afuera se avanza lo que falta para tocar la nube; al tocarla se afina el borde y recién ahí se
	// suma. Nada se sortea por píxel: sin TAA, el ruido de los pasos quedaba dibujado como un peine.
	float t = 0.0;
	float free = 0.0; // hasta dónde seguro no hay nube
	bool inside = false;
	float left = 1.0;
	vec3 sum = vec3(0.0);
	float toward = max(dot(dir, sun_dir), 0.0);
	float phase = 0.72 + 0.55 * pow(toward, 3.0) + 0.9 * pow(toward, 16.0);
	vec3 lit = mix(vec3(1.12, 0.80, 0.60), vec3(0.24, 0.21, 0.40), dark) * phase;
	vec3 shade = mix(vec3(0.34, 0.33, 0.56), vec3(0.030, 0.026, 0.085), dark);
	float base = wpos.y - thick;
	for (int i = 0; i < steps; i++) {
		if (t >= room || left < 0.03) {
			break;
		}
		vec3 p = wpos + dir * t;
		float near = smoothstep(420.0, 120.0, start + t);
		float f = field(p, (p.y - base) / thick, near);
		if (f <= 0.0) {
			inside = false;
			free = t;
			t += clamp(-f * thick * 0.85, 0.5 + (start + t) * 0.006, 30.0);
			continue;
		}
		if (!inside) {
			inside = true;
			float far_ = t;
			for (int k = 0; k < 5; k++) {
				float mid = (free + far_) * 0.5;
				vec3 m = wpos + dir * mid;
				if (field(m, (m.y - base) / thick, near) > 0.0) {
					far_ = mid;
				} else {
					free = mid;
				}
			}
			t = far_;
		}
		float step_ = min(1.6 + (start + t) * 0.008, room - t);
		p = wpos + dir * (t + step_ * 0.5);
		float y = (p.y - base) / thick;
		float d = density(p, y, near);
		vec3 s = p + sun_dir * 7.0;
		float block = density(s, (s.y - base) / thick, 0.0);
		s = p + sun_dir * 17.0;
		block += density(s, (s.y - base) / thick, 0.0) * 0.8;
		float sun = exp(-block * 1.25) * (1.0 - 0.45 * exp(-d * 5.0));
		vec3 c = mix(shade * (0.55 + 0.75 * y), lit, sun);
		float o = 1.0 - exp(-d * step_ * 0.30);
		sum += c * o * left;
		left *= 1.0 - o;
		t += step_;
	}
	bool skims = thick / down > 420.0 && stop - start > 420.0; // rasante al horizonte: tampoco es el piso
	if (left > 0.03 && (t < room || skims)) { // no se llegó al fondo: detrás hay más nube, del color de la que ya se vio
		sum += (left < 0.9 ? sum / (1.0 - left) : mix(shade, lit, 0.6)) * left;
		left = 0.0;
	} else if (stop - start > room + 0.5) { // piso de la capa: debajo no hay nada que ver
		sum += shade * 0.8 * left;
		left = 0.0;
	}
	float a = 1.0 - left;
	vec3 col = sum / max(a, 0.001);
	float far = 1.0 - exp(-start * mix(0.0011, 0.0035, dark));
	ALBEDO = mix(col, mix(haze, vec3(0.13, 0.12, 0.22), dark), far * far);
	ALPHA = a;
}
