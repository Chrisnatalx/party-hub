// Pasto y flores: se hamacan; con la magia recuperan el color.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "vida.gdshaderinc"
varying float life;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float w = sin(TIME * 1.7 + o.x * 0.5 + o.z * 0.3) + 0.5 * sin(TIME * 3.7 + o.x * 1.3);
	VERTEX.x += w * h * h * 0.10;
	life = life_at(o);
	VERTEX *= mix(0.72, 1.0, life);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * (0.5 + 0.9 * UV.y);
	ALBEDO = mix(asleep(col), col, life);
	ROUGHNESS = 0.95;
	BACKLIGHT = col * 0.35 * life;
	EMISSION = col * COLOR.a * 0.9 * UV.y * life + wave_light(life) * UV.y;
}
