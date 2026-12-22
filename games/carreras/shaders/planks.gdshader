// Piso de madera lustrada del taller y pista de goma con flechas (rubber = 1).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rubber = 0.0;
varying vec3 wpos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fine = texture(noise_tex, wpos.xz * 0.45).r;
	if (rubber < 0.5) {
		float row = floor(wpos.z / 3.2);
		float along = wpos.x / 19.0 + hash(vec2(row, 3.0));
		vec2 id = vec2(floor(along), row);
		float h = hash(id);
		float grain = texture(noise_tex, vec2(wpos.x * 0.02 + h * 7.0, wpos.z * 0.55 + h * 3.0)).r;
		float veins = texture(noise_tex, vec2(wpos.x * 0.06, wpos.z * 1.9 + h * 9.0)).r;
		vec3 col = mix(vec3(0.23, 0.095, 0.035), vec3(0.50, 0.25, 0.10), h * 0.55 + grain * 0.6 - 0.1);
		col *= 0.72 + 0.5 * veins;
		vec2 e = min(vec2(fract(along), fract(wpos.z / 3.2)), 1.0 - vec2(fract(along), fract(wpos.z / 3.2))) * vec2(19.0, 3.2);
		float gap = smoothstep(0.02, 0.09, min(e.x, e.y));
		ALBEDO = col * mix(0.18, 1.0, gap);
		ROUGHNESS = mix(0.9, 0.16 + 0.30 * fine, gap);
		SPECULAR = 0.5;
	} else {
		vec3 col = mix(vec3(0.030, 0.034, 0.055), vec3(0.060, 0.066, 0.095), fine);
		float rib = smoothstep(0.35, 0.5, abs(fract(UV.y * 1.5) - 0.5));
		col *= 1.0 - 0.35 * rib;
		float rough = 0.42 + 0.2 * rib;
		// Bordes amarillos, línea central y flechas de avance que se encienden en cadena.
		float ax = abs(UV.x);
		float side = smoothstep(6.05, 6.1, ax) * smoothstep(6.5, 6.45, ax);
		float mid = step(ax, 0.12) * step(0.5, fract(UV.y / 6.0));
		vec3 paint_col = vec3(0.95, 0.62, 0.06);
		float ch = 0.0;
		for (int i = -1; i < 2; i += 2) {
			float x = abs(UV.x - float(i) * 3.2);
			float y = UV.y + x * 0.9;
			ch += step(x, 1.1) * step(0.72, fract(y / 9.0)) * step(fract(y / 9.0), 0.86);
		}
		float wear = 0.55 + 0.45 * smoothstep(0.3, 0.55, texture(noise_tex, wpos.xz * 0.3).r);
		col = mix(col, paint_col, (side + mid) * wear);
		col = mix(col, vec3(0.10, 0.62, 0.95), ch * wear);
		EMISSION = vec3(0.05, 0.45, 0.9) * ch * (0.06 + 0.9 * pow(fract(TIME * 0.9 - UV.y / 54.0), 6.0));
		if (UV.y < 2.4 && UV.y > 0.0) {
			col = mix(vec3(0.02), vec3(0.85), mod(floor(UV.x / 0.8) + floor(UV.y / 0.8), 2.0));
			EMISSION = vec3(0.0);
		}
		ALBEDO = col;
		ROUGHNESS = rough;
		SPECULAR = 0.5;
	}
}
