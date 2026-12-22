// Cielo de noche: degradé, estrellas, luna con halo y aurora boreal en movimiento.
shader_type sky;
render_mode use_half_res_pass;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 moon_dir = vec3(-0.45, 0.42, -0.78);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 aurora(vec3 d) {
	vec3 sum = vec3(0.0);
	if (d.y < 0.03) {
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
	return sum * edge * 8.5 / float(STEPS);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		COLOR = aurora(d);
		ALPHA = 1.0;
	} else {
		float up = clamp(d.y, 0.0, 1.0);
		vec3 col = mix(vec3(0.040, 0.075, 0.185), vec3(0.003, 0.007, 0.030), pow(up, 0.55));
		col += vec3(0.30, 0.16, 0.13) * 0.35 * exp(-up * 14.0); // resplandor del pueblo
		vec3 m = normalize(moon_dir);
		float c = dot(d, m);
		float disc = smoothstep(0.99915, 0.99935, c);
		float mare = texture(noise_tex, (d.xy - m.xy) * 9.0).r;
		col += disc * mix(vec3(1.1, 1.15, 1.25), vec3(2.6, 2.7, 2.8), mare);
		col += vec3(0.35, 0.45, 0.70) * (pow(max(c, 0.0), 900.0) * 0.5 + pow(max(c, 0.0), 40.0) * 0.10);
		if (!AT_CUBEMAP_PASS) {
			vec3 g = d * 190.0;
			vec3 cell = floor(g);
			float h = hash(cell);
			float st = smoothstep(0.42, 0.0, length(fract(g) - 0.5)) * step(0.985, h);
			float tw = 0.65 + 0.35 * sin(TIME * (1.0 + h * 3.0) + h * 400.0);
			col += st * tw * mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), fract(h * 57.0)) * 1.6 * smoothstep(0.02, 0.25, d.y) * (1.0 - disc);
			col += HALF_RES_COLOR.rgb;
		} else {
			col += aurora(d);
		}
		COLOR = col;
	}
}
