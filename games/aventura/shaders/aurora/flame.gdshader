// Fuego: lenguas de ruido que suben, siempre de frente a la cámara.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float strong : instance_index(3) = 1.0;
varying float seed;
void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.73);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * s, 0.0), vec4(up * s * mix(0.35, 1.0, strong), 0.0), vec4(normalize(cross(side, up)) * s, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	vec2 u = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME + seed * 20.0;
	float a = texture(noise_tex, vec2(u.x * 0.55 + seed, u.y * 0.34 - t * 0.55)).r;
	float b = texture(noise_tex, vec2(u.x * 1.3 - seed, u.y * 0.8 - t * 0.95)).r;
	u.x += (a - 0.5) * 0.55 * u.y + (b - 0.5) * 0.16 * u.y;
	float wide = 0.30 * (1.0 - u.y) * smoothstep(-0.05, 0.16, u.y) + 0.02;
	float body = smoothstep(wide, wide * 0.12, abs(u.x)) * smoothstep(1.0, 0.25, u.y + (b - 0.5) * 0.7);
	float heat = clamp(body * (1.15 - u.y * 0.75) + (a - 0.5) * 0.5 * body, 0.0, 1.0);
	vec3 c = mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.15, 0.55, heat));
	c = mix(c, vec3(1.0, 0.80, 0.36), smoothstep(0.62, 0.95, heat));
	ALBEDO = c * body * smoothstep(0.02, 0.10, u.y) * 1.5 * strong;
}
