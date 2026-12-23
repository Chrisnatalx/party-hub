// Mar de nubes con volumen (calidad Ultra). La malla es el techo de la capa; desde ahí cada
// rayo baja por la nube sumando densidad y luz, y frena si encuentra una isla.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D puff_tex : repeat_enable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float dark = 0.0;
uniform float thick = 34.0;
uniform vec3 sun_dir = vec3(-0.5, 0.72, 0.42);
uniform vec3 haze = vec3(0.50, 0.40, 0.60);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float roof(vec2 p) {
	float a = textureLod(noise_tex, p * 0.0017 + TIME * 0.0003, 0.0).r;
	float b = textureLod(noise_tex, p * 0.0056 - TIME * 0.0005, 0.0).r;
	return smoothstep(0.26, 0.78, a * 0.6 + b * 0.4);
}
// y: 0 = piso, 1 = techo de la capa
float density(vec3 p, float y, bool fine) {
	float puff = textureLod(puff_tex, p * vec3(0.0125, 0.017, 0.0125) + vec3(TIME * 0.002, 0.0, 0.0), 0.0).r;
	float d = roof(p.xz) * 0.62 + 0.10 + (puff - 0.5) * 0.62 - y;
	if (fine) {
		d -= (1.0 - textureLod(puff_tex, p * 0.052 - vec3(0.0, TIME * 0.004, 0.0), 0.0).r) * 0.30 - 0.06;
	}
	return clamp(d * 8.0, 0.0, 1.0);
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(wpos - cam);
	float start = length(wpos - cam);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float stop = length(v.xyz / v.w);
	float down = max(-dir.y, 0.03);
	float reach = min(thick / down, 260.0);
	float room = min(reach, stop - start);
	float step_ = reach / 34.0;
	float t = step_ * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float left = 1.0;
	vec3 sum = vec3(0.0);
	float phase = 0.75 + 0.6 * pow(max(dot(dir, sun_dir), 0.0), 4.0);
	vec3 lit = mix(vec3(1.04, 0.87, 0.78), vec3(0.20, 0.21, 0.34), dark) * phase;
	vec3 shade = mix(vec3(0.20, 0.19, 0.47), vec3(0.035, 0.035, 0.085), dark);
	float flash = step(0.985, fract(sin(floor(TIME * 9.0) * 12.9898) * 43758.5)) * dark;
	float base = wpos.y - thick;
	for (int i = 0; i < 34; i++) {
		if (t > room || left < 0.03) {
			break;
		}
		vec3 p = wpos + dir * t;
		float y = (p.y - base) / thick;
		float d = density(p, y, true);
		if (d > 0.01) {
			vec3 s = p + sun_dir * 7.0;
			float block = density(s, (s.y - base) / thick, false);
			s = p + sun_dir * 17.0;
			block += density(s, (s.y - base) / thick, false) * 0.8;
			float sun = exp(-block * 1.25) * (1.0 - 0.45 * exp(-d * 5.0));
			vec3 c = mix(shade * (0.55 + 0.75 * y), lit, sun) + vec3(0.6, 0.6, 1.0) * flash * y;
			float o = 1.0 - exp(-d * step_ * 0.30);
			sum += c * o * left;
			left *= 1.0 - o;
		}
		t += step_;
	}
	if (t <= room) { // el fondo de la capa es sólido: debajo no hay nada que ver
		sum += shade * 0.8 * left * step(0.03, left);
		left = 0.0;
	}
	float a = 1.0 - left;
	vec3 col = sum / max(a, 0.001);
	float far = 1.0 - exp(-start * mix(0.0011, 0.0035, dark));
	ALBEDO = mix(col, mix(haze, vec3(0.13, 0.12, 0.22), dark), far * far);
	ALPHA = a;
}
