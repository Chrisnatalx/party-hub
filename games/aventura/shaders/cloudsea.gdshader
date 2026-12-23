// Mar de nubes debajo del vuelo.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float dark = 0.0;
varying vec3 wpos;
varying float tall;

float puff(vec2 p) {
	return texture(noise_tex, p * 0.0021 + TIME * 0.0004).r * 0.65 + texture(noise_tex, p * 0.0083 - TIME * 0.0006).r * 0.35;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float e = 14.0;
	tall = smoothstep(0.3, 0.75, puff(wpos.xz));
	float dx = smoothstep(0.3, 0.75, puff(wpos.xz + vec2(e, 0.0))) - tall;
	float dz = smoothstep(0.3, 0.75, puff(wpos.xz + vec2(0.0, e))) - tall;
	VERTEX.y += tall * 26.0;
	NORMAL = normalize(vec3(-dx * 26.0 / e, 1.0, -dz * 26.0 / e));
}

void fragment() {
	float f = texture(noise_tex, wpos.xz * 0.03 + TIME * 0.002).r * 0.6 + texture(noise_tex, wpos.xz * 0.11).r * 0.4;
	vec3 lit = mix(vec3(0.62, 0.55, 0.80), vec3(1.0, 0.92, 0.88), smoothstep(0.1, 0.9, tall + (f - 0.5) * 0.9));
	vec3 bad = mix(vec3(0.06, 0.05, 0.13), vec3(0.22, 0.24, 0.36), smoothstep(0.1, 0.9, tall + (f - 0.5)));
	ALBEDO = mix(lit * vec3(0.52, 0.54, 0.66), bad, dark);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.35, 0.28, 0.30) * (1.0 - dark);
	float flash = step(0.985, fract(sin(floor(TIME * 9.0) * 12.9898) * 43758.5)) * dark;
	EMISSION = vec3(0.6, 0.6, 1.0) * flash * tall * 1.5;
}
