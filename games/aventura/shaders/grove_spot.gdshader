// Mancha de ala: color más forma, para que también se distinga sin ver los colores.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley;
uniform vec3 colors[4] : source_color;
instance uniform vec4 look : instance_index(0) = vec4(-1.0, 1.0, 0.0, 0.0); // color, cuánto se ve, violeta, pulso

float form(vec2 p, int k) {
	float a = atan(p.y, p.x);
	float r = length(p);
	if (k == 0) { return r - 0.42; }                                    // círculo
	if (k == 1) { return r - 0.36 - 0.13 * cos(a * 5.0); }              // flor
	if (k == 2) { p.y += 0.08; return max(abs(p.x) * 0.866 + p.y * 0.5, -p.y) - 0.27; } // triángulo
	return max(r - 0.45, 0.36 - length(p - vec2(0.24, 0.0)));           // luna
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	int k = int(look.x + 0.5);
	float px = fwidth(r) * 1.5;
	float disc = 1.0 - smoothstep(0.95 - px, 0.95, r);
	vec3 c = vec3(0.30, 0.27, 0.24);
	float glow = 0.05;
	if (look.x > -0.5) {
		c = colors[k];
		float s = 1.0 - smoothstep(-px, px, form(p * 1.25, k));
		c = mix(c * 0.80, vec3(1.0, 0.98, 0.92), s * 0.92);
		glow = 0.30;
	} else {
		c = mix(c, vec3(0.62, 0.58, 0.50), smoothstep(0.03, 0.0, abs(r - 0.55 - 0.03 * sin(atan(p.y, p.x) * 8.0 + TIME))));
	}
	float ring = smoothstep(0.80 - px, 0.80, r);
	c = mix(c, mix(vec3(0.06, 0.04, 0.05), vec3(0.45, 0.16, 0.95), look.z), ring);
	glow += ring * look.z * (0.8 + 0.5 * sin(TIME * 3.0));
	ALBEDO = c * look.y;
	EMISSION = c * (glow + look.w) * look.y;
	ROUGHNESS = 0.6;
	ALPHA = disc * mix(0.25, 1.0, look.y);
}
