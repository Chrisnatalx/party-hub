// Todo lo que arma MeshKit: color por vértice, emisión, rugosidad y metal por pieza,
// nieve acumulada en lo que mira hacia arriba y titileo de las lamparitas.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform float coat : hint_range(0.0, 1.0) = 0.0;
uniform float glow_power = 2.6;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2)); // con MSAA puede venir negativo y dar NaN
	float n = texture(noise_tex, wpos.xz * 0.35 + wpos.y * 0.21).r;
	float grain = texture(noise_tex, (wpos.xy + wpos.zx) * 0.9).r;
	float cover = snow * smoothstep(0.45, 0.75, normalize(wnor).y + (n - 0.5) * 0.55) * (1.0 - step(0.02, COLOR.a));
	ALBEDO = mix(col * mix(0.86, 1.1, grain), vec3(0.80, 0.86, 0.95), cover);
	ROUGHNESS = clamp(mix(UV2.x, 0.65, cover), 0.05, 1.0);
	METALLIC = clamp(UV2.y, 0.0, 1.0) * (1.0 - cover);
	CLEARCOAT = coat * (1.0 - cover) * (1.0 - smoothstep(0.35, 0.5, UV2.x)); // lo mate (tela, madera) no lleva barniz
	CLEARCOAT_ROUGHNESS = 0.06;
	float tw = mix(1.0, 0.25 + 1.1 * smoothstep(-0.2, 0.7, sin(TIME * 2.6 + UV.x * 6.2831)), UV.y);
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * glow_power * tw;
}
