// Pinos: se hamacan apenas y juntan nieve en la cara de arriba de cada rama.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = max(0.0, VERTEX.y);
	float w = sin(TIME * 1.1 + o.x * 0.13 + o.z * 0.17) + 0.4 * sin(TIME * 2.7 + o.x + VERTEX.y);
	VERTEX.x += w * h * h * 0.0016;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)); // con MSAA puede venir negativo y dar NaN
	float n = texture(noise_tex, wpos.xz * 0.6 + wpos.y * 0.37).r;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-4, 0.0));
	float s = smoothstep(0.42, 0.62, COLOR.a + (n - 0.5) * 0.7) * smoothstep(-0.1, 0.35, nw.y);
	ALBEDO = mix(col * (0.7 + 0.6 * n), vec3(0.78, 0.85, 0.95), s);
	ROUGHNESS = mix(0.85, 0.7, s);
	SPECULAR = 0.25;
	BACKLIGHT = mix(vec3(0.01, 0.03, 0.02), vec3(0.12, 0.16, 0.24), s);
}
