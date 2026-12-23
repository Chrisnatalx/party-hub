// Ala de mariposa: silueta, nervaduras y borde oscuro dibujados, con luz que la atraviesa.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
uniform vec3 tone : source_color = vec3(1.0, 0.6, 0.1);

void fragment() {
	vec2 p = vec2(UV.x, UV.y * 2.0 - 1.0); // x: del cuerpo a la punta
	vec2 q = p - vec2(0.06, 0.0);
	float a = atan(q.y, q.x + 0.0001);
	float r = length(q);
	float front = 0.92 * pow(max(0.0, cos((a + 0.62) * 1.15)), 0.55);
	float back = 0.70 * pow(max(0.0, cos((a - 0.80) * 1.30)), 0.60);
	float rim = max(max(front, back), 0.02) * (1.0 + 0.03 * sin(a * 26.0));
	float vein = (1.0 - smoothstep(0.0, 0.05, abs(sin(a * 9.0)) * r)) * 0.75;
	float edge = smoothstep(rim * 0.72, rim * 0.90, r);
	float dots = edge * (1.0 - smoothstep(0.20, 0.35, length(vec2(fract(a * 4.2) - 0.5, (r / max(rim, 0.01) - 0.88) * 7.0))));
	vec3 c = mix(tone * mix(0.75, 1.2, r), vec3(0.012, 0.010, 0.014), max(edge, vein));
	c = mix(c, vec3(0.85, 0.82, 0.72), dots);
	ALBEDO = c;
	ALPHA = 1.0 - smoothstep(-0.02, 0.02, r - rim);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ROUGHNESS = 0.55;
	BACKLIGHT = c * 0.9;
}
