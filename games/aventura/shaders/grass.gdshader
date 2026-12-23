// Pasto y flores: se hamacan; con la magia recuperan el color.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "vida.gdshaderinc"
varying float life;
varying vec3 at;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float w = sin(TIME * 1.7 + o.x * 0.5 + o.z * 0.3) + 0.5 * sin(TIME * 3.7 + o.x * 1.3);
	VERTEX.x += w * h * h * 0.10;
	life = life_at(o);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX *= mix(mix(0.72, 0.88, moonlit), 1.0, life);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * mix(0.42, 1.25, clamp(UV.y, 0.0, 1.0));
	// manchones claros y frescos, los mismos del suelo
	float big = texture(noise_tex, at.xz * 0.012).r;
	float mid = texture(noise_tex, at.xz * 0.07).r;
	col *= mix(vec3(0.62, 0.92, 0.95), vec3(1.25, 1.10, 0.75), smoothstep(0.3, 0.7, mid)) * mix(1.15, 0.85, smoothstep(0.42, 0.68, big));
	ALBEDO = mix(asleep(col), col, life);
	ROUGHNESS = 0.95;
	AO = mix(0.35, 1.0, UV.y);
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = col * 0.6 * life * UV.y;
	EMISSION = col * COLOR.a * 0.9 * UV.y * life + wave_light(life) * UV.y + moonlit * (1.0 - life) * vec3(0.05, 0.10, 0.22) * UV.y * UV.y;
}
