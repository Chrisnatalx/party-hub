// Noche de montaña: estrellas, luna con halo, nubes finas y la aurora, cortinas de verdad: se
// recorre el rayo de vista y cada capa se dobla con el ruido. `power` la enciende de a poco.
shader_type sky;
render_mode use_half_res_pass;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 moon_dir = vec3(-0.3, 0.6, -0.7);
uniform vec3 low = vec3(0.030, 0.060, 0.125);
uniform vec3 high = vec3(0.004, 0.009, 0.032);
uniform float power = 0.0;
uniform float haze = 0.0; // ventisca: tapa el cielo
uniform vec3 haze_c = vec3(0.10, 0.14, 0.22);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
vec3 veil(vec3 d) {
	if (d.y < 0.02 || power <= 0.001) {
		return vec3(0.0);
	}
	const int STEPS = 48;
	float jit = hash(d * 517.0 + fract(TIME) * 0.0);
	vec3 sum = vec3(0.0);
	float t = TIME;
	for (int i = 0; i < STEPS; i++) {
		float k = (float(i) + jit) / float(STEPS);
		vec2 p = d.xz * ((1.0 + k * 1.15) / (d.y + 0.10));
		vec2 wob = vec2(texture(noise_tex, p * 0.030 + vec2(t * 0.0022, 0.0)).r, texture(noise_tex, p * 0.041 + vec2(0.0, -t * 0.0017) + 0.5).r) - 0.5;
		float a = texture(noise_tex, p * vec2(0.030, 0.014) + wob * 0.30 + vec2(0.0, t * 0.0012)).r;
		float b = texture(noise_tex, p * vec2(0.017, 0.026) + wob * 0.42 + vec2(t * 0.0010, 0.31)).r;
		float cur = pow(clamp(1.0 - abs(a - 0.50) * 9.0, 0.0, 1.0), 2.0) + 0.8 * pow(clamp(1.0 - abs(b - 0.52) * 11.0, 0.0, 1.0), 2.0);
		float rays = 0.30 + 1.25 * pow(texture(noise_tex, vec2(p.x * 0.62 + wob.x * 3.0, p.y * 0.62 + wob.y * 3.0) + vec2(t * 0.004, 0.0)).r, 1.6);
		vec3 c = mix(vec3(0.05, 1.0, 0.46), vec3(0.16, 0.62, 0.95), smoothstep(0.10, 0.40, k));
		c = mix(c, vec3(0.62, 0.14, 0.92), smoothstep(0.32, 0.80, k));
		c += vec3(0.9, 0.12, 0.38) * smoothstep(0.10, 0.0, k) * 0.5; // ribete rosado abajo
		sum += c * cur * rays * exp(-k * 2.3) * smoothstep(0.0, 0.05, k);
	}
	float edge = smoothstep(0.02, 0.20, d.y) * mix(1.0, 0.55, smoothstep(0.6, 1.0, d.y));
	return sum * edge * power * 7.0 / float(STEPS);
}
void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		COLOR = veil(d);
		ALPHA = 1.0;
	} else {
		float up = clamp(d.y, 0.0, 1.0);
		vec3 col = mix(low, high, pow(up, 0.50));
		col += vec3(0.02, 0.09, 0.075) * power * exp(-up * 5.0);
		vec3 m = normalize(moon_dir);
		float c = dot(d, m);
		float disc = smoothstep(0.99900, 0.99925, c);
		float mare = texture(noise_tex, (d.xy - m.xy) * 8.0).r;
		col += disc * mix(vec3(0.45, 0.52, 0.64), vec3(1.25, 1.30, 1.36), smoothstep(0.35, 0.62, mare));
		col += vec3(0.35, 0.48, 0.75) * (pow(max(c, 0.0), 700.0) * 0.55 + pow(max(c, 0.0), 60.0) * 0.12 + pow(max(c, 0.0), 9.0) * 0.03);
		vec3 light = AT_CUBEMAP_PASS ? veil(d) : HALF_RES_COLOR.rgb;
		if (!AT_CUBEMAP_PASS) {
			vec3 g = d * 210.0;
			vec3 cell = floor(g);
			float h = hash(cell);
			float st = smoothstep(0.42, 0.0, length(fract(g) - 0.5)) * step(0.982, h);
			float tw = 0.6 + 0.4 * sin(TIME * (1.0 + h * 3.0) + h * 400.0);
			float milky = smoothstep(0.35, 0.0, abs(dot(d, normalize(vec3(0.5, 0.35, 0.62))))) * texture(noise_tex, d.xz * 0.8 + d.y).r;
			col += (st * tw * 1.7 + milky * 0.018) * mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.86, 0.7), fract(h * 57.0)) * smoothstep(0.0, 0.2, d.y) * (1.0 - disc);
		}
		float thin = smoothstep(0.50, 0.80, texture(noise_tex, d.xz / (d.y + 0.2) * 0.07 + TIME * 0.0011).r) * smoothstep(0.02, 0.2, d.y);
		col = mix(col, vec3(0.045, 0.065, 0.11) + light * 0.25, thin * 0.6) + light;
		COLOR = mix(col, haze_c, haze * smoothstep(0.75, 0.0, up));
	}
}
