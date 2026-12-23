// Chispas: cada instancia es una partícula que se mueve sola. La matriz no es una matriz:
// columna 0 = velocidad, columna 1 = (tamaño, gravedad, frenado), origen = dónde nació.
// INSTANCE_CUSTOM = (nacimiento, duración, crecimiento, forma: 0 punto, 1 llama/humo)
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float now = 0.0;
uniform float floor_y = 0.05; // no bajan de acá
varying float age;
varying vec4 tint;
varying float shape;

void vertex() {
	float t = now - INSTANCE_CUSTOM.x;
	age = t / max(0.001, INSTANCE_CUSTOM.y);
	vec3 p = MODEL_MATRIX[3].xyz;
	float drag = MODEL_MATRIX[1].z;
	p += MODEL_MATRIX[0].xyz * (1.0 - exp(-drag * t)) / max(0.01, drag);
	p.y = max(floor_y, p.y - 0.5 * MODEL_MATRIX[1].y * t * t);
	float size = MODEL_MATRIX[1].x * (1.0 + INSTANCE_CUSTOM.z * age) * (1.0 - age * age);
	if (t < 0.0 || age > 1.0) {
		size = 0.0;
	}
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	tint = COLOR;
	shape = INSTANCE_CUSTOM.w;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float soft = pow(max(0.0, 1.0 - d), 1.6);
	float core = smoothstep(0.45, 0.0, d);
	vec3 c = mix(tint.rgb, vec3(1.0), core * 0.35 * (1.0 - shape));
	ALBEDO = c * (soft + core * (1.0 - shape)) * tint.a * 1.25 * (1.0 - smoothstep(0.5, 1.0, age));
}
