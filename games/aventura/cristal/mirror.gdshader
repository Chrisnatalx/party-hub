// Espejo pulido: refleja el cielo y el piso del lugar, con bisel que parte la imagen, rayitas
// de uso y polvo en el borde. UV = lugar en el disco (-1..1); COLOR.a = cuánto brilla.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 sky_tone = vec3(0.62, 0.66, 0.86);
uniform vec3 high_tone = vec3(0.18, 0.32, 0.72);
uniform vec3 ground_tone = vec3(0.16, 0.13, 0.12);
uniform vec3 sun_tone = vec3(1.0, 0.85, 0.6);
uniform vec3 sun_dir = vec3(-0.5, 0.7, 0.5);
instance uniform vec4 react : instance_index(0) = vec4(0.0);

void fragment() {
	float d = length(UV);
	vec2 out_ = UV / max(d, 0.001);
	float edge = smoothstep(0.80, 0.83, d);
	vec3 n = normalize(NORMAL + (TANGENT * out_.x + BINORMAL * out_.y) * (edge * 0.34 + 0.05 * d));
	vec3 w = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float haze = texture(noise_tex, UV * 0.23 + 0.4).r;
	float line = texture(noise_tex, vec2(dot(UV, vec2(0.8, 0.6)) * 2.4, dot(UV, vec2(-0.6, 0.8)) * 0.05)).r;
	vec3 seen = mix(ground_tone * 1.6, sky_tone, smoothstep(-0.12, 0.10, w.y + 0.06 * sin(w.x * 7.0) + 0.03 * sin(w.z * 13.0)));
	seen = mix(seen, high_tone * 1.4 + 0.06, smoothstep(0.08, 0.75, w.y));
	seen *= 0.75 + 0.6 * smoothstep(0.35, 0.75, texture(noise_tex, w.xz * 0.22 + w.y * 0.1).r);
	float s = max(dot(w, sun_dir), 0.0);
	seen += sun_tone * (pow(s, 220.0) * 8.0 + pow(s, 9.0) * 0.6);
	seen *= mix(vec3(0.86, 0.95, 1.0), vec3(1.15, 1.02, 0.92), edge * (0.5 + 0.5 * dot(out_, vec2(0.6, 0.8))));
	float dust = smoothstep(0.45, 0.8, haze) * 0.18 + smoothstep(0.90, 1.0, d) * 0.4;
	seen = mix(seen, sky_tone * 0.7 + 0.1, dust * 0.7) + smoothstep(0.66, 0.74, line) * 0.10;
	float sweep = fract(TIME * 0.16 + react.w * 0.1) * 5.0 - 1.5; // brillo que cruza cada tanto
	seen += vec3(1.0, 0.95, 0.8) * smoothstep(0.16, 0.0, abs(dot(UV, vec2(0.8, 0.6)) - sweep)) * (0.25 + 0.6 * react.x);
	NORMAL = n;
	ALBEDO = vec3(0.04);
	ROUGHNESS = 0.08 + 0.3 * dust;
	EMISSION = seen * 0.80 + vec3(1.0, 0.86, 0.5) * (react.z * 0.8 + react.y * 0.25 + react.x * 0.08);
}
