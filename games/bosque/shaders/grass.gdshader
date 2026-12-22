// Pasto y helechos: se hamacan, y se iluminan cerca de la luz.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform vec2 light_at = vec2(0.0);
uniform float light_r = 12.0;
varying float inside;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float w = sin(TIME * 1.7 + o.x * 0.5 + o.z * 0.3) + 0.5 * sin(TIME * 3.7 + o.x * 1.3);
	VERTEX.x += w * h * h * 0.10;
	inside = smoothstep(light_r + 1.0, light_r - 1.0, distance(o.xz, light_at));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * (0.55 + 1.15 * UV.y);
	ALBEDO = mix(col * vec3(0.45, 0.42, 0.75), col, inside);
	ROUGHNESS = 0.95;
	BACKLIGHT = col * 0.5;
	EMISSION = col * COLOR.a * 1.3 * UV.y;
}
