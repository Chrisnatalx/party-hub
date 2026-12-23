// Rayo de sol entre las copas: lámina a lo largo de la luz que gira para mirar a la cámara.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "cine.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun = vec3(0.62, 0.72, -0.52); // hacia dónde está
uniform vec3 warm = vec3(1.0, 0.74, 0.42);
uniform float power = 1.0;
varying vec3 w;
varying float seed;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(sun);
	vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - (o + up * 5.0)));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	seed = INSTANCE_CUSTOM.y;
	w = o + side * VERTEX.x * wide * (1.0 + 0.45 * (1.0 - UV.y)) + up * (VERTEX.y + 0.5) * tall;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float strands = texture(noise_tex, vec2(UV.x * 0.42 + seed * 7.0 + TIME * 0.004, seed + TIME * 0.007)).r;
	float side = (1.0 - x * x) * (1.0 - x * x);
	float tall = smoothstep(0.0, 0.40, 1.0 - UV.y) * smoothstep(0.0, 0.35, UV.y);
	float scene = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float soft = clamp((-q.z / q.w + VERTEX.z) / 3.0, 0.0, 1.0);
	float d = -VERTEX.z;
	float facing = clamp(dot(normalize(w - CAMERA_POSITION_WORLD), normalize(sun)) * 0.5 + 0.5, 0.0, 1.0); // sólo brilla a contraluz
	float phase = mix(0.10, 1.0, facing * facing * facing);
	float near = smoothstep(2.0, 8.0, d) * smoothstep(58.0, 34.0, d);
	float puff = 0.65 + 0.35 * texture(noise_tex, w.xy * 0.05 + vec2(TIME * 0.012, 0.0)).r * 2.0;
	float life = life_at(w);
	ALBEDO = mix(vec3(0.34, 0.50, 0.75) * 0.45, warm, life) * smoothstep(0.34, 0.72, strands) * side * tall * soft * near * puff * power * phase * 0.62 * (0.75 + 0.25 * sin(TIME * 0.35 + seed * 40.0));
}
