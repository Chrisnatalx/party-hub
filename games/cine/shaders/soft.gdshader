// Hongos, bayas y otras cosas de carne blanda: color por vértice, manchas, humedad y luz que se
// mete adentro. COLOR.a = brillo propio, que late despacio.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "cine.gdshaderinc"
uniform float pulse = 1.0;
varying vec3 w;
varying vec3 o;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	o = VERTEX;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float a = texture(noise_tex, o.xz * 1.9 + o.y * 0.7).r;
	float b = texture(noise_tex, o.xz * 9.0 + o.yy * 5.0).r;
	c *= mix(0.68, 1.25, a) * mix(0.85, 1.12, b);
	float life = life_at(w);
	c = mood_of(c, max(life, step(0.01, COLOR.a)));
	ALBEDO = c;
	ROUGHNESS = clamp(UV2.x * mix(0.75, 1.25, b), 0.12, 1.0);
	SPECULAR = 0.45;
	BACKLIGHT = c * vec3(1.0, 0.62, 0.40) * 0.55;
	EMISSION = c * COLOR.a * 2.6 * (0.72 + 0.28 * sin(TIME * 1.4 + o.x * 2.0 + w.x)) * pulse;
}
