// Telas al viento: banderas que se despliegan, guirnaldas y cintas. Tejido escaneado, luz que
// la atraviesa y puntas deshilachadas.
// UV = (a lo ancho 0..1, a lo largo 0..1 desde donde cuelga) · COLOR = color · UV2.x = cuánto vuela
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "cloud.gdshaderinc"
uniform sampler2D weave : repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform vec4 cloth : instance_index(3) = vec4(1.0, 0.0, 0.0, 0.0); // desplegada 0..1, dibujo, fase
varying vec3 w;

void vertex() {
	float t = UV.y;
	float open = cloth.x;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float g = gust(at.xz) + 0.35;
	float free = t * t * UV2.x;
	float wave = TIME * 3.4 - t * 5.5 + cloth.z + UV.x * 1.4;
	vec3 push = vec3(breeze.x, 0.0, breeze.y) * free * g * 1.35;
	push += vec3(breeze.y, 0.0, -breeze.x) * (sin(wave) * 0.34 + sin(wave * 1.9 + 1.3) * 0.13) * free * (0.5 + g);
	push.y += (cos(wave) * 0.10 + g * 0.28) * free;
	VERTEX.y *= mix(0.10, 1.0, open);
	NORMAL = normalize(NORMAL + vec3(cos(wave) * 0.55 * min(1.0, t * 1.6), cos(wave) * 0.2, 0.0));
	VERTEX += to_mesh(MODEL_MATRIX, push * open);
	VERTEX.z += (1.0 - open) * sin(t * 60.0) * 0.13;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ink = ink_at(w);
	float torn = texture(noise_tex, vec2(UV.x * 0.8 + cloth.z, UV.y * 0.12)).r;
	if (ink.y > 0.5 || UV.y > 0.94 + (torn - 0.5) * 0.22) {
		discard;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec4 n = texture(weave, UV * vec2(2.0, 5.0));
	float side = abs(UV.x - 0.5) * 2.0;
	float gold = smoothstep(0.80, 0.83, side) * smoothstep(0.93, 0.90, side);
	vec2 d = (UV - vec2(0.5, 0.42)) * vec2(1.0, 3.4);
	float r = length(d);
	if (cloth.y > 0.5) { // sol de ocho puntas
		float a = atan(d.y, d.x);
		gold = max(gold, smoothstep(0.02, 0.0, r - 0.17 - 0.12 * pow(abs(cos(a * 4.0)), 3.0)) - smoothstep(0.10, 0.09, r) * 0.9);
	}
	gold *= smoothstep(0.25, 0.4, torn + 0.1);
	c = mix(c, vec3(0.95, 0.62, 0.22), gold);
	c *= 0.80 + 0.35 * n.b;
	float life = awake(w);
	c = mood_of(c, life);
	ALBEDO = mix(c, INK, ink.x);
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = mix(0.82, 0.38, gold);
	METALLIC = gold * 0.7;
	BACKLIGHT = c * (1.0 - gold) * 1.1 * (1.0 - ink.x);
	EMISSION = wave_light(life) * c + ink_rim(ink.x);
}
