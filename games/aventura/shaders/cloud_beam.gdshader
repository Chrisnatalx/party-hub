// Puente de luz: placas de vidrio encendido que se arman desde la losa y titilan al irse.
// UV = metros (a lo largo, a lo ancho desde el centro)
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform vec4 span : instance_index(3) = vec4(0.0); // hasta dónde llegó, largo, urgencia 0..1, medio ancho
varying vec3 w;

vec2 hexa(vec2 p, out vec2 id) {
	vec2 s = vec2(1.7320508, 1.0);
	vec4 c = floor(vec4(p, p - vec2(0.8660254, 0.5)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	bool first = dot(h.xy, h.xy) < dot(h.zw, h.zw);
	id = first ? c.xy : c.zw + 0.5;
	vec2 q = abs(first ? h.xy : h.zw);
	return vec2(0.5 - max(q.y, dot(q, vec2(0.8660254, 0.5))), 0.0);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 2.0 + UV.x * 0.5) * 0.02;
}

void fragment() {
	vec2 id;
	float e = hexa(UV * 0.85, id).x;
	float r = fract(sin(dot(id, vec2(41.3, 289.1))) * 43758.5453);
	float built = smoothstep(0.0, 2.2, span.x - UV.x - r * 2.5);
	float edge = smoothstep(0.10, 0.02, e);
	float rail = smoothstep(0.26, 0.05, span.w - abs(UV.y));
	float run = pow(0.5 + 0.5 * sin(UV.x * 1.3 - TIME * 5.0 + r), 8.0);
	float blink = mix(1.0, step(0.25, fract(TIME * 5.0 + r)), span.z * step(0.45, r));
	float f = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	vec3 rainbow = 0.55 + 0.45 * cos(vec3(0.0, 2.1, 4.2) + UV.x * 0.22 + UV.y * 0.6 + f * 4.0);
	vec3 c = mix(vec3(1.0, 0.80, 0.42), rainbow, 0.38);
	ALBEDO = c * 0.25;
	EMISSION = c * (0.28 + edge * 1.1 + rail * 2.4 + run * 0.6 + f * 0.5) * mix(1.0, 0.8, span.z);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = clamp(0.30 + edge * 0.5 + rail * 0.6 + run * 0.2 + f * 0.2, 0.0, 0.95) * built * blink * smoothstep(span.y + 0.1, span.y - 0.1, UV.x);
	ALPHA *= smoothstep(-0.02, 0.05, e);
}
