// Pajarito: INSTANCE_CUSTOM = (cuánto abre las alas, fase del aleteo, picoteo, azar). UV.y = peso del ala.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying float luck;

void vertex() {
	luck = INSTANCE_CUSTOM.w;
	float open = INSTANCE_CUSTOM.x;
	float side = sign(VERTEX.x);
	float k = UV.y;
	float a = mix(-1.25, 0.95 * sin(INSTANCE_CUSTOM.y - k * 0.7), open);
	float x = abs(VERTEX.x) - 0.045;
	if (k > 0.0) {
		float s = mix(0.42, 1.0, open);
		VERTEX = vec3(side * (0.045 + cos(a) * x * s), VERTEX.y + sin(a) * x * s, VERTEX.z - (1.0 - open) * x * 0.8);
		NORMAL = normalize(vec3(-side * sin(a), cos(a), 0.0));
	}
	float nod = INSTANCE_CUSTOM.z * smoothstep(0.02, 0.12, VERTEX.z);
	VERTEX.y -= nod * 0.10;
	VERTEX.z += nod * 0.02;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = mix(c, c.brg, step(0.6, luck) * 0.7);
	ROUGHNESS = 0.75;
	BACKLIGHT = c * 0.25;
}
