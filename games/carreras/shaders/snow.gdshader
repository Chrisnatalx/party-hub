// Nieve: relieve fino, sombras azuladas, luz que se cuela de atrás y destellos de cristales.
// COLOR.r = roca que asoma (montañas).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float detail = 1.0;
// Los valores por defecto son nieve; arena, glasé y roca cambian los colores.
uniform vec3 col_a = vec3(0.66, 0.76, 0.92);
uniform vec3 col_b = vec3(0.86, 0.90, 0.96);
uniform vec3 rock_a = vec3(0.05, 0.06, 0.09);
uniform vec3 rock_b = vec3(0.14, 0.15, 0.19);
uniform vec3 back = vec3(0.10, 0.14, 0.22);
uniform float sparkle = 1.6;
uniform float ripple = 0.0; // ondas de viento en la arena
uniform float wet_y = -1000.0; // por debajo de esta altura está mojado

varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 a = (texture(nrm_tex, wpos.xz * 0.045).xy * 2.0 - 1.0) * 0.55;
	vec2 b = (texture(nrm_tex, wpos.zx * 0.31).xy * 2.0 - 1.0) * 0.35;
	vec2 d = (a + b) * detail;
	d.x += ripple * cos(wpos.x * 5.0 + wpos.z * 1.3 + texture(noise_tex, wpos.xz * 0.03).r * 22.0) * smoothstep(40.0, 12.0, length(VERTEX));
	vec3 nw = normalize(normalize(wnor) + vec3(d.x, 0.0, d.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float n = texture(noise_tex, wpos.xz * 0.02).r;
	vec3 snow_col = mix(col_a, col_b, smoothstep(0.3, 0.7, n));
	float strata = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 3.0) * 0.012).r;
	vec3 rock = mix(rock_a, rock_b, strata);
	float r = COLOR.r * smoothstep(0.35, 0.6, strata + COLOR.r * 0.4);
	ALBEDO = mix(snow_col, rock, r);
	float wet = smoothstep(wet_y + 0.9, wet_y, wpos.y);
	ALBEDO *= mix(1.0, 0.5, wet);
	ROUGHNESS = mix(0.72, 0.18, wet);
	SPECULAR = 0.35;
	BACKLIGHT = back * (1.0 - r);
	// Destellos: cada celda es un cristal con su propia orientación; brilla según el ángulo.
	float dist = length(VERTEX);
	float fade = smoothstep(26.0, 5.0, dist);
	if (fade > 0.0) {
		vec2 cell = floor(wpos.xz * 22.0);
		vec2 fc = fract(wpos.xz * 22.0) - 0.5;
		float h = hash(cell);
		vec3 vd = normalize(CAMERA_POSITION_WORLD - wpos);
		float ang = sin(h * 91.0 + dot(vd, vec3(37.0, 21.0, 43.0)));
		float g = step(0.955, h) * smoothstep(0.93, 1.0, ang) * smoothstep(0.35, 0.05, length(fc));
		EMISSION = vec3(0.75, 0.88, 1.0) * g * fade * sparkle * (1.0 - r);
	}
}
