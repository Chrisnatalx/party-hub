// El azul que rodea al arrecife: claro hacia la superficie, profundo hacia abajo.
shader_type sky;
uniform vec3 top : source_color = vec3(0.45, 0.88, 0.95);
uniform vec3 mid : source_color = vec3(0.06, 0.38, 0.55);
uniform vec3 deep : source_color = vec3(0.01, 0.07, 0.17);
uniform vec3 sun_dir = vec3(-0.4, 0.8, 0.4);

void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(mid, top, smoothstep(0.05, 0.95, h));
	c = mix(c, deep, smoothstep(0.02, -0.55, h));
	float s = max(0.0, dot(EYEDIR, normalize(sun_dir)));
	c += vec3(0.75, 0.95, 0.85) * (pow(s, 28.0) * 0.6 + pow(s, 5.0) * 0.18);
	COLOR = c;
}
