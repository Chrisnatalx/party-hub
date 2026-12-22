// Palmeras: igual que prop, pero de dos caras, con hojas que se hamacan y dejan pasar luz.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = max(0.0, VERTEX.y - 1.0);
	float w = sin(TIME * 1.3 + o.x * 0.2 + o.z * 0.15) + 0.5 * sin(TIME * 2.9 + VERTEX.x * 1.5 + o.z);
	VERTEX.x += w * h * h * 0.0022;
	VERTEX.y += sin(TIME * 2.2 + VERTEX.z * 1.4 + o.x) * 0.02 * h * smoothstep(0.5, 3.0, length(VERTEX.xz));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float green = smoothstep(0.02, 0.12, col.g - col.r);
	ALBEDO = col;
	ROUGHNESS = clamp(UV2.x, 0.05, 1.0);
	BACKLIGHT = col * green * 0.9;
	float tw = mix(1.0, 0.25 + 1.1 * smoothstep(-0.2, 0.7, sin(TIME * 2.6 + UV.x * 6.2831)), clamp(UV.y, 0.0, 1.0));
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * 2.6 * tw;
}
