// Cielo de la ciudad: panorama real (Poly Haven) con el color del amanecer más encendido,
// azul profundo arriba y el resplandor del sol, que se apaga cuando manda el Olvido.
shader_type sky;
uniform sampler2D pan : source_color, filter_linear, repeat_enable, hint_default_black;
uniform vec3 sun_dir = vec3(0.59, 0.26, -0.76);
uniform float dark = 0.0;

void sky() {
	vec3 c = texture(pan, SKY_COORDS).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	float toward = max(dot(EYEDIR, normalize(sun_dir * vec3(1.0, 0.35, 1.0))), 0.0);
	c = mix(vec3(g), c, 1.75);
	vec3 grade = mix(vec3(1.18, 0.86, 0.80), vec3(0.42, 0.62, 1.12), smoothstep(0.02, 0.65, up));
	grade = mix(grade, vec3(1.45, 0.92, 0.52), 0.75 * pow(toward, 4.0));
	c = max(c, vec3(0.0)) * grade;
	c = min(c, vec3(9.0));
	c += vec3(1.0, 0.52, 0.22) * (pow(toward, 10.0) * 0.55 + pow(toward, 90.0) * 1.4);
	float low = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(low) * vec3(0.52, 0.48, 0.80), dark * 0.75);
	COLOR = c;
}
