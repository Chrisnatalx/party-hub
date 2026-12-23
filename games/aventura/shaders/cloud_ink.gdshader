// La tinta viva del Olvido: superficie que se revuelve, brillo húmedo y filo violeta. Con
// `heal` se va aclarando hasta quedar hecha nube de amanecer.
// UV2.x = cuánto ondula · COLOR.a = brillo (ojos)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float heal = 0.0;
uniform float flow = 1.0; // hacia dónde corre: 1 = chorrea
instance uniform vec4 body : instance_index(3) = vec4(0.0); // fase, empuje x, empuje z, encogida
varying vec3 o;
varying float amount;

float churn(vec3 p) {
	float t = TIME * 0.09;
	return textureLod(noise_tex, vec2(atan(p.x, p.z) * 0.32 + body.x, p.y * 0.055 * flow + t), 0.0).r * 0.65
		+ textureLod(noise_tex, vec2(p.x + p.z, p.y * 0.6) * 0.11 + vec2(0.0, t * 2.1) + body.x, 0.0).r * 0.35;
}
void vertex() {
	o = VERTEX;
	amount = UV2.x;
	float n = churn(VERTEX);
	VERTEX += NORMAL * (n - 0.42) * 2.2 * UV2.x;
	float low = UV.y;
	VERTEX.x += (sin(TIME * 1.3 + body.x + low * 3.5) * 0.5 + body.y) * low * low * UV2.x;
	VERTEX.z += (cos(TIME * 1.1 + body.x + low * 3.0) * 0.4 + body.z) * low * low * UV2.x;
}
void fragment() {
	float n = texture(noise_tex, vec2(atan(o.x, o.z) * 0.64 + body.x, o.y * 0.11 * flow + TIME * 0.12)).r;
	float vein = texture(noise_tex, o.xy * 0.21 + vec2(0.0, TIME * 0.05)).r;
	NORMAL = normalize(NORMAL + (vec3(n, vein, n * vein) - vec3(0.5, 0.5, 0.25)) * 1.5 * min(1.0, amount));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 oil = 0.5 + 0.5 * cos(vec3(3.6, 5.2, 0.6) + f * 5.0 + n * 6.0);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	vec3 cloud = mix(vec3(0.92, 0.80, 0.76), vec3(1.0, 0.93, 0.86), n);
	// primero se abren vetas de luz en la tinta; recién al final toda ella se vuelve nube
	float whole = smoothstep(0.5, 1.0, heal);
	float crack = smoothstep(0.10, 0.02, abs(n - 0.5)) * smoothstep(0.35, 0.6, vein + heal * 0.35) * smoothstep(0.03, 0.4, heal) * step(0.01, amount);
	ALBEDO = mix(tint * mix(0.5, 1.6, vein), cloud, whole * step(0.01, amount));
	ROUGHNESS = mix(0.14 + n * 0.25, 1.0, whole);
	SPECULAR = mix(0.6, 0.1, whole);
	BACKLIGHT = vec3(0.9, 0.6, 0.5) * whole;
	EMISSION = mix(oil * vec3(0.32, 0.16, 0.75) * f * 0.7, vec3(1.0, 0.70, 0.45) * (0.05 + f * 0.35), whole) + vec3(1.0, 0.60, 0.22) * crack * 2.2 * (1.0 - whole) + tint * COLOR.a * 3.0;
}
