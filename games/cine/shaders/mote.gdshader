// Polvo en el aire: se ve sólo donde le pega el sol, así que dibuja los rayos.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled, skip_vertex_transform;
uniform vec3 center = vec3(0.0);
uniform vec2 breeze = vec2(1.0, 0.28);
const vec3 BOX = vec3(26.0, 7.0, 26.0);
varying float luck;
varying float dim;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	luck = INSTANCE_CUSTOM.y;
	float t = TIME * 0.5 + luck * 50.0;
	p += vec3(breeze.x, 0.0, breeze.y) * TIME * mix(0.05, 0.22, luck) + vec3(sin(t), sin(t * 0.7) * 1.2, cos(t * 0.9)) * 0.5;
	p = center + mod(p - center, BOX) - BOX * 0.5;
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	float size = max(mix(0.010, 0.026, luck * luck), -v.z * 0.0011);
	dim = smoothstep(0.6, 2.0, -v.z) * smoothstep(18.0, 9.0, -v.z) * (0.5 + 0.5 * sin(t * 3.0));
	VERTEX = v + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = pow(max(0.0, 1.0 - length(UV - 0.5) * 2.0), 1.4) * dim;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * 0.20;
	}
}
