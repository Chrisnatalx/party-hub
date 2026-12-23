// Sombra traviesa: humo de noche con forma. Varias capas, cada vez más comidas por el ruido, que
// se atrasan al moverse; el borde deja pasar un resplandor violeta.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float layers = 7.0;
instance uniform vec3 drag = vec3(0.0); // para dónde se atrasa (espacio propio)
varying vec3 root;
varying float up;
varying float hem;

void vertex() {
	up = float(INSTANCE_ID) / (layers - 1.0);
	root = VERTEX;
	hem = smoothstep(1.35, 0.0, VERTEX.y);
	float t = TIME * 0.55;
	float a = textureLod(noise_tex, vec2(UV.x * 0.5 + t * 0.06, VERTEX.y * 0.16 - t * 0.22), 0.0).r - 0.5;
	float b = textureLod(noise_tex, vec2(UV.x * 0.9 - t * 0.10, VERTEX.y * 0.30 - t * 0.35 + 0.4), 0.0).r - 0.5;
	VERTEX += NORMAL * (up * mix(0.13, 0.40, hem) + (a * 0.75 + b * 0.45) * mix(0.10, 0.62, hem));
	VERTEX += drag * (hem * hem * 1.5 + up * 0.25);
	VERTEX.x += sin(TIME * 2.2 + VERTEX.y * 2.6) * 0.05 * (1.0 + hem);
	VERTEX.y += up * 0.06 * sin(TIME * 3.0 + UV.x * 12.0);
}

void fragment() {
	float t = TIME;
	float n = texture(noise_tex, vec2(UV.x * 1.5 + root.y * 0.10, root.y * 0.42 - t * 0.16)).r * 0.6 + texture(noise_tex, vec2(UV.x * 4.0, root.y * 1.1 - t * 0.33)).r * 0.4;
	n = smoothstep(0.26, 0.74, n);
	float eat = up * 1.02 + hem * hem * 0.38 - 0.10;
	vec2 face = (root.xy - vec2(0.0, 1.53)) / vec2(0.31, 0.17); // la capucha queda abierta: se ven los ojos
	eat += smoothstep(1.25, 0.75, length(face)) * step(0.05, root.z) * smoothstep(0.0, 0.2, up) * 1.5;
	ALPHA = clamp((n - eat) / max(fwidth(n), 0.03) * 0.6 + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = mix(vec3(0.010, 0.007, 0.022), vec3(0.026, 0.015, 0.058), up);
	ROUGHNESS = 1.0;
	EMISSION = vec3(0.20, 0.06, 0.62) * (edge * 0.16 + up * hem * 0.10) * smoothstep(0.35, 0.75, n) * (0.8 + 0.2 * sin(t * 2.0));
	BACKLIGHT = vec3(0.07, 0.03, 0.16) * up;
}
