// Gota de rocío enorme: tiembla, da vuelta el paisaje que tiene detrás y brilla en el borde.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float bend = 0.42;
instance uniform vec4 jelly : instance_index(0) = vec4(0.0); // sacudón (xyz) y fuerza del temblor
varying vec3 q;

void vertex() {
	q = VERTEX;
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = TIME * 3.4 + root.x * 0.0;
	float a = 0.020 + jelly.w * 0.10;
	float s = sin(t + VERTEX.y * 3.2) + 0.6 * sin(t * 1.6 + VERTEX.x * 4.0 + VERTEX.z * 2.6);
	VERTEX += NORMAL * s * a;
	VERTEX.xz += jelly.xz * (VERTEX.y + 0.6) * 0.5;
	VERTEX.y += dot(VERTEX.xz, jelly.xz) * 0.35;
	NORMAL = normalize(NORMAL + vec3(cos(t * 1.6 + VERTEX.x * 4.0), cos(t + VERTEX.y * 3.2), sin(t * 1.3 + VERTEX.z * 3.0)) * (0.035 + jelly.w * 0.14));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = 1.0 - facing;
	vec2 aspect = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	float size = clamp(9.0 / -VERTEX.z, 0.25, 1.6);
	vec2 off = vec2(-NORMAL.x, NORMAL.y) * aspect * bend * size * (0.6 + 1.9 * f * f);
	vec3 c;
	c.r = textureLod(screen_tex, clamp(SCREEN_UV + off * 0.95, vec2(0.002), vec2(0.998)), 1.0).r;
	c.g = textureLod(screen_tex, clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998)), 1.0).g;
	c.b = textureLod(screen_tex, clamp(SCREEN_UV + off * 1.06, vec2(0.002), vec2(0.998)), 1.0).b;
	float low = smoothstep(0.25, -0.85, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y); // la luz se junta abajo
	c = c * mix(vec3(0.90, 1.0, 0.98), vec3(0.42, 0.60, 0.62), smoothstep(0.55, 0.92, f));
	c += vec3(1.0, 0.86, 0.55) * low * smoothstep(0.75, 0.2, f) * 0.22;
	ALBEDO = vec3(0.01);
	EMISSION = min(c, vec3(3.0)) * (1.0 - 0.5 * pow(f, 5.0)) + vec3(0.75, 0.95, 1.0) * pow(f, 6.0) * 0.55;
	ROUGHNESS = 0.09; // más liso, el sol dejaba un punto quemado que el desenfoque agrandaba
	SPECULAR = 0.6;
	METALLIC = 0.0;
}
