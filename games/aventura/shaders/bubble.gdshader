// Burbuja: casi invisible de frente, nacarada en el borde, y tiembla como agua.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

void vertex() {
	float w = sin(TIME * 2.6 + VERTEX.y * 3.0) + 0.7 * sin(TIME * 3.4 + VERTEX.x * 4.0 + VERTEX.z * 2.0);
	VERTEX += NORMAL * w * 0.014;
}

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(f, 2.6);
	vec3 pearl = 0.62 + 0.38 * cos(vec3(0.0, 2.1, 4.2) + f * 7.0 + UV.y * 5.0 + TIME * 0.5);
	ALBEDO = vec3(0.70, 0.92, 1.0) * 0.4;
	EMISSION = mix(vec3(0.55, 0.90, 1.0), pearl, 0.55) * (rim * 0.85 + 0.03);
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	ALPHA = clamp(rim * 0.75 + 0.035, 0.0, 0.8);
}
