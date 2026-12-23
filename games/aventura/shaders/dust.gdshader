// Polvo de arena: como las chispas, pero tapa en vez de sumar luz. Mismas columnas:
// 0 = velocidad, 1 = (tamaño, gravedad, frenado). CUSTOM = (nacimiento, duración, crecimiento, estirado)
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform float now = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying float age;
varying vec4 tint;
varying float seed;

void vertex() {
	float t = now - INSTANCE_CUSTOM.x;
	age = t / max(0.001, INSTANCE_CUSTOM.y);
	vec3 vel = MODEL_MATRIX[0].xyz;
	float drag = MODEL_MATRIX[1].z;
	vec3 p = MODEL_MATRIX[3].xyz + vel * (1.0 - exp(-drag * t)) / max(0.01, drag);
	p.y -= 0.5 * MODEL_MATRIX[1].y * t * t;
	float size = MODEL_MATRIX[1].x * (1.0 + INSTANCE_CUSTOM.z * age);
	if (t < 0.0 || age > 1.0) {
		size = 0.0;
	}
	vec3 v = (VIEW_MATRIX * vec4(vel - vec3(0.0, MODEL_MATRIX[1].y * t, 0.0), 0.0)).xyz;
	vec2 along = length(v.xy) > 0.01 ? normalize(v.xy) : vec2(1.0, 0.0);
	vec2 q = along * VERTEX.x * (1.0 + INSTANCE_CUSTOM.w) + vec2(-along.y, along.x) * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(q * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	tint = COLOR;
	seed = fract(INSTANCE_CUSTOM.x * 7.31 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.71);
}

void fragment() {
	vec2 u = UV - 0.5;
	float n = texture(noise_tex, u * 0.35 + seed * 7.0 + age * 0.06).r;
	float d = length(u) * 2.0 + (n - 0.5) * 0.9;
	float body = smoothstep(1.0, 0.15, d);
	ALBEDO = pow(tint.rgb, vec3(2.2)) * mix(0.72, 1.12, smoothstep(0.35, 0.65, n - u.y * 0.35));
	ALPHA = body * tint.a * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.35, 1.0, age));
}
