// Pasto y flores: se hamacan; con la magia recuperan el color.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "vida.gdshaderinc"
varying float life;
varying vec3 at;
varying float wind;
uniform vec4 feet[8]; // x, z, altura, 1 si pisa

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	wind = gust(o.xz);
	float quick = sin(TIME * 3.1 + o.x * 1.3 + o.z * 0.9) + 0.6 * sin(TIME * 5.3 + o.z * 2.1);
	vec3 bend = vec3(breeze.x, 0.0, breeze.y) * (0.04 + 0.44 * wind) + vec3(breeze.y, 0.0, -breeze.x) * quick * (0.022 + 0.045 * wind);
	if (sea > 0.5) { // la marea: va y viene entera, con retardo de una mata a otra
		float tide = sin(TIME * 0.85 + o.x * 0.16 + wind * 2.5);
		bend = vec3(tide * 0.52, 0.0, 0.16 * sin(TIME * 0.6 + o.z * 0.2)) + vec3(0.06, 0.0, 0.05) * sin(TIME * 2.4 + o.x * 1.7 + h * 3.0);
		wind = 0.5 + 0.5 * tide;
	}
	for (int i = 0; i < 8; i++) { // se aparta al pasar
		vec2 d = o.xz - feet[i].xy;
		float near = smoothstep(1.35, 0.25, length(d)) * smoothstep(2.0, 0.6, abs(o.y - feet[i].z)) * feet[i].w;
		bend += vec3(d.x, -0.35, d.y) / max(length(d), 0.15) * near * 0.75;
	}
	float tall = max(VERTEX.y, 0.0);
	vec3 local = to_mesh(MODEL_MATRIX, bend) * (h * h * 0.7 + h * 0.3) * (sea > 0.5 ? 1.0 : 0.75);
	VERTEX += local;
	VERTEX.y = mix(VERTEX.y, sqrt(max(tall * tall - dot(local.xz, local.xz) * 0.55, tall * tall * 0.2)) + min(local.y, 0.0), step(0.001, tall));
	life = life_at(o);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX *= mix(0.88, 1.0, life);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)) * mix(0.42, 1.25, clamp(UV.y, 0.0, 1.0));
	// manchones claros y frescos, los mismos del suelo
	float big = texture(noise_tex, at.xz * 0.012).r;
	float mid = texture(noise_tex, at.xz * 0.07).r;
	col *= mix(vec3(0.62, 0.92, 0.95), vec3(1.25, 1.10, 0.75), smoothstep(0.3, 0.7, mid)) * mix(1.15, 0.85, smoothstep(0.42, 0.68, big));
	col *= 1.0 + (wind - 0.35) * 0.50 * UV.y; // la ráfaga peina y aclara: se la ve cruzar
	ALBEDO = mix(asleep(col), col, life);
	ROUGHNESS = 0.95;
	AO = mix(0.35, 1.0, UV.y);
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = col * 0.6 * life * UV.y;
	EMISSION = col * COLOR.a * 0.9 * UV.y * life + wave_light(life) * UV.y + (moonlit > 2.5 ? vec3(0.14, 0.06, 0.20) : (moonlit > 1.5 ? vec3(0.01, 0.13, 0.17) : vec3(0.05, 0.10, 0.22) * moonlit)) * (1.0 - life) * UV.y * UV.y * (0.7 + 0.6 * wind);
	EMISSION += moon_fill(ALBEDO, life) * 1.6;
}
