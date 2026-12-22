// Nevada: miles de copos sin estado. Cada copo se envuelve en una caja alrededor de la
// cámara que lo dibuja, así una sola malla sirve para las 4 pantallas.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 box = vec3(34.0, 20.0, 34.0);
uniform float speed = 1.0; // 1 = nieve; casi 0 = polvo flotando
uniform vec4 tint : source_color = vec4(0.88, 0.93, 1.0, 0.75);
uniform float grain = 1.0;
varying float alpha;

vec3 hash3(float n) {
	return fract(sin(vec3(n, n + 17.3, n + 41.7)) * vec3(43758.5453, 22578.1459, 19642.3490));
}

void vertex() {
	vec3 r = hash3(float(INSTANCE_ID) * 1.37 + 3.1);
	vec3 p = r * box;
	p.y -= TIME * (1.3 + r.x * 1.3) * speed;
	p.x += TIME * 0.8 * speed + sin(TIME * (0.6 + r.y) + r.z * 40.0) * 0.5;
	p.z += cos(TIME * (0.5 + r.z) + r.x * 40.0) * 0.5;
	vec3 c = CAMERA_POSITION_WORLD - INV_VIEW_MATRIX[2].xyz * box.z * 0.32;
	p = c + mod(p - c, box) - box * 0.5;
	vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	float size = (0.022 + 0.03 * r.y) * grain;
	alpha = smoothstep(0.7, 2.5, -vp.z) * smoothstep(box.z * 0.8, box.z * 0.4, -vp.z);
	VERTEX = vp + vec3(VERTEX.xy * size, 0.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb;
	ALPHA = smoothstep(1.0, 0.1, d) * alpha * tint.a;
}
