// Alas: de libélula (transparentes, con red de nervios y nácar) o de mariposa (con dibujo).
// UV = (largo desde la raíz 0..1, ancho 0..1) · COLOR = color de base.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#include "res://games/cine/shaders/cine.gdshaderinc"
uniform float glass = 1.0; // 1 = libélula
uniform float asleep = 0.0;
instance uniform vec4 flap : instance_index(0) = vec4(0.0); // fase, amplitud, plegado fijo, brillo
varying vec3 w;

void vertex() {
	float t = clamp(VERTEX.x / 5.0, 0.0, 1.0);
	float a = flap.z + flap.y * sin(flap.x - t * 0.9 + VERTEX.z * 0.08);
	float c = cos(a), s = sin(a);
	VERTEX.xy = vec2(c * VERTEX.x - s * VERTEX.y, s * VERTEX.x + c * VERTEX.y);
	NORMAL.xy = vec2(c * NORMAL.x - s * NORMAL.y, s * NORMAL.x + c * NORMAL.y);
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float v = UV.y * 2.0 - 1.0;
	float fw = fwidth(UV.x * 16.0);
	float cross_ = abs(fract(UV.x * 16.0 + v * v * 1.4 + sin(floor(UV.y * 7.0) * 3.1) * 0.5) - 0.5);
	float ray = abs(fract(UV.y * 7.0 * (0.55 + 0.45 * UV.x) ) - 0.5);
	float lines = max(smoothstep(0.42, 0.5, ray), smoothstep(0.43, 0.5, cross_) * 0.7) * smoothstep(1.2, 0.2, fw);
	lines = max(lines, smoothstep(0.90, 0.98, abs(v)));
	vec3 pearl = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + UV.x * 6.0 + v * 2.0 + f * 5.0);
	if (glass > 0.5) {
		float spot = smoothstep(0.86, 0.88, UV.x) * smoothstep(0.95, 0.93, UV.x) * step(0.55, v);
		ALBEDO = mix(mix(vec3(0.75, 0.9, 1.0), pearl, 0.45) * 0.55, base * 0.25, lines * 0.9);
		EMISSION = pearl * (0.05 + 0.40 * pow(f, 2.0)) + base * spot + base * flap.w;
		ALPHA = clamp(0.16 + lines * 0.62 + spot + 0.30 * f, 0.0, 0.95);
		ROUGHNESS = 0.10;
	} else {
		float life = mix(1.0, life_at(w), asleep);
		float rim = smoothstep(0.76, 0.90, max(UV.x, abs(v) * 0.94));
		float eye = smoothstep(0.55, 0.0, length(vec2((UV.x - 0.84) * 9.0, fract(UV.y * 6.0) - 0.5) * 2.0));
		vec3 a = base * mix(0.55, 1.35, UV.x) * mix(0.8, 1.2, texture(noise_tex, UV * vec2(1.0, 0.5) * 2.0).r);
		a = mix(a, base * 0.10 + vec3(0.012, 0.008, 0.010), max(rim, lines * 0.75));
		a = mix(a, base * vec3(1.5, 1.3, 1.1), smoothstep(0.62, 0.70, UV.x) * smoothstep(0.78, 0.74, UV.x) * (1.0 - lines));
		a = mix(a, vec3(0.95, 0.90, 0.78), eye * rim);
		float scales = texture(noise_tex, UV * vec2(14.0, 9.0)).r;
		a *= mix(0.8, 1.2, scales);
		ALBEDO = mood_of(a, life);
		BACKLIGHT = ALBEDO * 0.9;
		EMISSION = pearl * base * pow(f, 2.0) * 0.4 + base * flap.w;
		ROUGHNESS = 0.55;
		ALPHA = 1.0;
	}
}
