// Cielo de noche: degradé, estrellas, luna con halo y aurora boreal en movimiento.
shader_type sky;
render_mode use_half_res_pass;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 moon_dir = vec3(-0.45, 0.42, -0.78);
uniform vec3 low = vec3(0.040, 0.075, 0.185); // horizonte
uniform vec3 high = vec3(0.003, 0.007, 0.030); // cenit
uniform vec3 rim = vec3(0.105, 0.056, 0.045); // resplandor pegado al horizonte
uniform float night = 1.0; // estrellas y luna
uniform float aurora_power = 1.0;
uniform float sun = 0.0; // brillo del sol, en lugar de la luna
uniform vec3 sun_tint = vec3(1.0, 0.92, 0.75);
uniform float clouds = 0.0;
uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_dark = vec3(0.6, 0.68, 0.8);

vec3 add_clouds(vec3 col, vec3 d) {
	if (d.y < 0.01) {
		return col;
	}
	vec2 p = d.xz / (d.y + 0.16);
	vec2 mv = vec2(TIME * 0.0022, TIME * 0.0009);
	float a = texture(noise_tex, p * 0.055 + mv).r;
	float b = texture(noise_tex, p * 0.21 + mv * 2.0).r;
	float dens = smoothstep(0.52, 0.76, a * 0.72 + b * 0.38);
	vec2 to_sun = normalize(moon_dir.xz + 1e-4) * 0.35;
	float a2 = texture(noise_tex, (p + to_sun) * 0.055 + mv).r;
	float lit = clamp(0.55 + (a - a2) * 3.5 + (0.6 - b) * 0.8, 0.0, 1.0);
	vec3 c = mix(cloud_dark, cloud_lit, lit);
	c += sun_tint * pow(max(dot(d, normalize(moon_dir)), 0.0), 12.0) * sun * 0.25;
	return mix(col, c, dens * clouds * smoothstep(0.01, 0.16, d.y));
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 aurora(vec3 d) {
	vec3 sum = vec3(0.0);
	if (d.y < 0.03 || aurora_power <= 0.0) {
		return sum;
	}
	const int STEPS = 40;
	float jit = hash(d * 517.0);
	for (int i = 0; i < STEPS; i++) {
		float k = (float(i) + jit) / float(STEPS);
		float h = 1.0 + k * 0.95; // altura de la capa
		vec2 p = d.xz * (h / (d.y + 0.12));
		float warp = texture(noise_tex, p * 0.035 + vec2(TIME * 0.0016, 0.0)).r - 0.5;
		float band = texture(noise_tex, p * 0.022 + warp * 0.35 + vec2(0.0, TIME * 0.0011)).r;
		float curtain = pow(clamp(1.0 - abs(band - 0.5) * 7.5, 0.0, 1.0), 2.2);
		float rays = 0.45 + 0.9 * texture(noise_tex, vec2(p.x * 0.55 + warp * 2.0, p.y * 0.55)).r;
		vec3 col = mix(vec3(0.08, 1.0, 0.50), vec3(0.55, 0.16, 0.95), smoothstep(0.08, 0.85, k));
		sum += col * curtain * rays * exp(-k * 2.6);
	}
	float edge = smoothstep(0.03, 0.22, d.y) * smoothstep(1.0, 0.55, d.y);
	return sum * edge * aurora_power * 8.5 / float(STEPS);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		COLOR = aurora(d);
		ALPHA = 1.0;
	} else {
		float up = clamp(d.y, 0.0, 1.0);
		vec3 col = mix(low, high, pow(up, 0.55));
		col += rim * exp(-up * 14.0);
		vec3 m = normalize(moon_dir);
		float c = dot(d, m);
		float disc = smoothstep(0.99915, 0.99935, c) * night;
		float mare = texture(noise_tex, (d.xy - m.xy) * 9.0).r;
		col += disc * mix(vec3(1.1, 1.15, 1.25), vec3(2.6, 2.7, 2.8), mare);
		col += vec3(0.35, 0.45, 0.70) * (pow(max(c, 0.0), 900.0) * 0.5 + pow(max(c, 0.0), 40.0) * 0.10) * night;
		if (sun > 0.0) {
			col += sun_tint * (pow(max(c, 0.0), 8.0) * 0.12 + pow(max(c, 0.0), 90.0) * 0.45) * sun;
			if (!AT_CUBEMAP_PASS) {
				col += sun_tint * smoothstep(0.9988, 0.9992, c) * 14.0 * sun;
			}
		}
		if (clouds > 0.0) {
			col = add_clouds(col, d);
		}
		if (!AT_CUBEMAP_PASS) {
			vec3 g = d * 190.0;
			vec3 cell = floor(g);
			float h = hash(cell);
			float st = smoothstep(0.42, 0.0, length(fract(g) - 0.5)) * step(0.985, h);
			float tw = 0.65 + 0.35 * sin(TIME * (1.0 + h * 3.0) + h * 400.0);
			col += st * tw * mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), fract(h * 57.0)) * 1.6 * smoothstep(0.02, 0.25, d.y) * (1.0 - disc) * night;
			col += HALF_RES_COLOR.rgb;
		} else {
			col += aurora(d);
		}
		COLOR = col;
	}
}
