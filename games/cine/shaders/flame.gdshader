// Fuego: láminas que miran a la cámara (giran en Y) con lenguas de ruido que suben.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 cold = vec3(0.80, 0.075, 0.006);
uniform vec3 hot = vec3(1.0, 0.30, 0.035);
uniform float power = 1.0;
uniform float seed = 0.0;
uniform float speed = 1.0;
varying float mine;

void vertex() {
	mine = INSTANCE_CUSTOM.y + seed;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - o;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	vec3 p = o + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + MODEL_MATRIX[1].xyz * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float y = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * speed;
	float a = texture(noise_tex, vec2(x * 0.16 + mine * 3.1, y * 0.22 - t * 0.34)).r;
	float b = texture(noise_tex, vec2(x * 0.42 + mine * 5.7, y * 0.46 - t * 0.80)).r;
	x += (a - 0.5) * 1.9 * y + (b - 0.5) * 0.7 * y;
	float body = mix(0.52, 0.10, pow(clamp(y, 0.0, 1.0), 0.8)) * smoothstep(-0.10, 0.12, y);
	float f = 1.0 - abs(x) / max(body, 0.01);
	f = f * 0.85 - y * 0.55 + (b - 0.42) * 2.1 * smoothstep(0.05, 0.6, y) + 0.22;
	f = smoothstep(0.0, 0.62, f) * smoothstep(1.0, 0.70, y);
	float scene = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float soft = clamp((-q.z / q.w + VERTEX.z) / 0.18, 0.0, 1.0);
	vec3 c = mix(cold, hot, smoothstep(0.25, 0.80, f));
	c = mix(c, vec3(1.0, 0.66, 0.22), smoothstep(0.82, 1.0, f) * 0.7);
	ALBEDO = c * f * soft * power * 1.5;
	ALPHA = f * f * soft * 0.55; // tapa un poco lo de atrás: sumando sola se quemaba en blanco
}
