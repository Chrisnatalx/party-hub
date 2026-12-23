// Tela de araña en un disco: rayos, espiral y perlitas de rocío que destellan. UV al centro.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float spokes = 18.0;
uniform float turns = 13.0;
uniform vec3 tint = vec3(0.86, 0.93, 1.0);
uniform float power = 1.0;
instance uniform vec4 web : instance_index(0) = vec4(0.0, 0.0, 1.0, 0.0); // cuánto se deshizo, hundido, cuánto se ve, fase
varying float r_;

void vertex() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	r_ = r;
	float sag = (1.0 - smoothstep(0.0, 1.0, r));
	VERTEX += NORMAL * (0.06 * sin(TIME * 1.6 + web.w + p.x * 2.0) * sag - web.y * sag);
	VERTEX += NORMAL * web.x * 2.0 * (texture(noise_tex, UV).r - 0.3);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.28318 * spokes;
	float wob = sin(floor(a) * 12.9) * 0.5;
	float da = abs(fract(a + 0.5) - 0.5) / spokes * 6.28318 * r;
	float near_a = fract(a) - 0.5;
	float s = r * turns * (1.0 + 0.10 * (0.25 - near_a * near_a) * 4.0) + 0.12 * wob; // los hilos cuelgan entre rayos
	float ds = abs(fract(s) - 0.5) / turns;
	float px = max(length(fwidth(p)), 0.00001);
	float wide = 0.0022;
	float spoke = clamp((wide * 1.6 + px * 0.75 - da) / px, 0.0, 1.0) * min(1.0, wide * 5.0 / px + 0.35);
	float ring = clamp((wide + px * 0.75 - ds) / px, 0.0, 1.0) * step(0.10, r) * min(1.0, wide * 5.0 / px + 0.30);
	float bead_u = fract(a * 7.0 + wob * 3.0) - 0.5;
	float bead = smoothstep(0.012, 0.004, length(vec2(bead_u / (spokes * 7.0) * 6.28318 * r, ds))) * step(0.55, fract(sin(dot(floor(vec2(a * 7.0 + wob * 3.0, s)), vec2(12.99, 78.2))) * 43758.5)) * step(0.12, r);
	float line = max(spoke, ring);
	float gone = smoothstep(web.x * 1.5 - 0.35, web.x * 1.5 + 0.02, r * 0.75 + texture(noise_tex, UV * 1.3).r * 0.45 + 0.02 + step(web.x, 0.001));
	float edge = smoothstep(1.0, 0.97, r);
	float glint = pow(0.5 + 0.5 * sin(a * 2.7 + r * 9.0 + TIME * 0.7 + dot(VIEW.xy, vec2(9.0, 7.0))), 5.0);
	vec3 pearl = 0.62 + 0.38 * cos(vec3(0.0, 2.1, 4.2) + r * 7.0 + a * 0.6 + VIEW.x * 6.0);
	ALBEDO = tint * 0.8;
	EMISSION = tint * pearl * (0.35 + 1.7 * glint) * power + vec3(1.0, 0.95, 0.85) * bead * (0.7 + glint * 2.0) * power;
	ROUGHNESS = 0.3;
	ALPHA = clamp(line * (0.40 + 0.5 * glint) + bead * 0.95, 0.0, 1.0) * gone * edge * web.z;
}
