// Nieve: relieve fino, sombras azuladas, luz que se cuela de atrás y destellos de cristales.
// COLOR.r = roca que asoma (montañas).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float detail = 1.0;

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
	vec3 nw = normalize(normalize(wnor) + vec3(d.x, 0.0, d.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float n = texture(noise_tex, wpos.xz * 0.02).r;
	vec3 snow_col = mix(vec3(0.66, 0.76, 0.92), vec3(0.86, 0.90, 0.96), smoothstep(0.3, 0.7, n));
	float strata = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 3.0) * 0.012).r;
	vec3 rock = mix(vec3(0.05, 0.06, 0.09), vec3(0.14, 0.15, 0.19), strata);
	float r = COLOR.r * smoothstep(0.35, 0.6, strata + COLOR.r * 0.4);
	ALBEDO = mix(snow_col, rock, r);
	ROUGHNESS = 0.72;
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.10, 0.14, 0.22) * (1.0 - r);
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
		EMISSION = vec3(0.75, 0.88, 1.0) * g * fade * 1.6 * (1.0 - r);
	}
}
