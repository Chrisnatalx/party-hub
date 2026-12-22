// Bichos: color por vértice, patas que corren y alas que aletean en la placa de video.
// INSTANCE_CUSTOM = (fase, golpe recibido, congelado, velocidad de las patas)
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 state;
varying float glow_beat;

void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float go = TIME * INSTANCE_CUSTOM.w * (1.0 - INSTANCE_CUSTOM.z);
	float w = UV.y;
	if (w > 0.0) {
		float s = go * 16.0 + UV.x * 6.2831 + ph;
		VERTEX.z += sin(s) * w * 0.16 * (1.0 + length(VERTEX) * 0.25);
		VERTEX.y += max(0.0, cos(s)) * w * 0.14;
	} else if (w < 0.0) {
		VERTEX.y += sin(go * 24.0 + ph) * -w * 0.62;
	}
	VERTEX *= 1.0 + 0.16 * INSTANCE_CUSTOM.y;
	state = INSTANCE_CUSTOM.xyz;
	glow_beat = 0.75 + 0.35 * sin(TIME * 4.0 + ph);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float ice = clamp(state.z, 0.0, 1.0);
	ALBEDO = mix(col, vec3(0.35, 0.72, 1.0), ice * 0.7);
	ROUGHNESS = mix(clamp(UV2.x, 0.05, 1.0), 0.1, ice);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * 1.5 * glow_beat * (1.0 - ice);
	EMISSION += rim * mix(vec3(0.20, 0.10, 0.42), vec3(0.2, 0.6, 1.0), ice) * 0.55;
	EMISSION += vec3(1.0, 0.85, 0.7) * clamp(state.y, 0.0, 1.0) * 0.55;
}
