// Polvareda y humo: bocanadas iluminadas que crecen y se deshacen. Misma forma de guardar cada
// una que las chispas: matriz = velocidad, (tamaño, peso, frenado), origen.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float now = 0.0;
varying float age;
varying vec4 tint;
varying float luck;

void vertex() {
	float t = now - INSTANCE_CUSTOM.x;
	age = t / max(0.001, INSTANCE_CUSTOM.y);
	luck = INSTANCE_CUSTOM.w;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 p = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - exp(-k.z * t)) / max(0.01, k.z);
	p.y -= 0.5 * k.y * t * t;
	float size = (t < 0.0 || age > 1.0) ? 0.0 : k.x * (0.45 + INSTANCE_CUSTOM.z * sqrt(clamp(age, 0.0, 1.0)));
	float a = luck * 6.28 + age * (luck - 0.5) * 2.0;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(q * size, 0.0);
	NORMAL = normalize(vec3(q * 0.8, 0.6));
	tint = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 0.33 + luck * 7.0 + age * 0.05).r * 0.65 + texture(noise_tex, UV * 0.9 + luck * 3.0).r * 0.35;
	float a = smoothstep(0.0, 0.75, 1.0 - length(p) + (n - 0.55) * 1.3);
	float scene = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a * smoothstep(0.0, 0.12, age) * pow(1.0 - clamp(age, 0.0, 1.0), 1.5) * clamp((-q.z / q.w + VERTEX.z) / 0.35, 0.0, 1.0) * smoothstep(0.6, 1.8, -VERTEX.z);
	BACKLIGHT = tint.rgb * 0.5;
}
