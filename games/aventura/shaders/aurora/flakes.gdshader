// Nieve que cae alrededor de la cámara. Cada copo vive en una caja que se repite: no hay
// partículas que crear ni borrar. UV2 = semilla.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform vec2 blow = vec2(1.0, 0.2); // metros por segundo
uniform float fall = 1.3;
uniform float size = 0.018;
uniform vec3 box = vec3(26.0, 14.0, 26.0);
uniform vec3 tone = vec3(0.75, 0.85, 1.0);
uniform float many = 1.0;
uniform vec3 travel = vec3(0.0); // lo que avanzó el viaje, para que no salte
varying float fade;
void vertex() {
	vec3 s = vec3(UV2.x, UV2.y, COLOR.r);
	vec3 p = s * box;
	float t = TIME;
	p += vec3(blow.x, -fall * (0.6 + 0.8 * COLOR.g), blow.y) * t;
	p += vec3(sin(t * 1.3 + s.x * 40.0), 0.0, cos(t * 1.1 + s.y * 40.0)) * 0.35;
	vec3 c = CAMERA_POSITION_WORLD - INV_VIEW_MATRIX[2].xyz * box.z * 0.42;
	p = mod(p - c, box) - box * 0.5;
	vec3 v = (VIEW_MATRIX * vec4(c + p, 1.0)).xyz;
	vec3 vel = (VIEW_MATRIX * vec4(blow.x, -fall, blow.y, 0.0)).xyz;
	float sp = length(vel.xy);
	vec2 along = sp > 0.01 ? vel.xy / sp : vec2(0.0, 1.0);
	float big = size * (0.6 + COLOR.b) * step(COLOR.g, many);
	vec2 q = along * VERTEX.y * (1.0 + sp * 0.16) + vec2(-along.y, along.x) * VERTEX.x;
	VERTEX = v + vec3(q * big * (1.0 + max(0.0, -v.z) * 0.035), 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	fade = smoothstep(0.6, 2.2, -v.z) * smoothstep(0.5, 0.36, max(abs(p.x) / box.x, max(abs(p.y) / box.y, abs(p.z) / box.z)));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tone;
	ALPHA = smoothstep(1.0, 0.1, d) * fade * 0.75;
}
