// Hojas sueltas. way 0: tiradas en el piso, que saltan con el viento y al pasar corriendo ·
// 1: las que caen de las copas, alrededor de la cámara · 2: las que levanta una pisada.
// INSTANCE_CUSTOM = (cuál de las 8, azar, —, —); en 2: (nacimiento, duración, cuál, azar) y la
// matriz lleva velocidad, tamaño y peso, como las chispas.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage, skip_vertex_transform;
#include "cine.gdshaderinc"
uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D ground_tex : filter_linear, repeat_disable; // alto del suelo
uniform vec4 ground_box = vec4(62.0, -32.0, 116.0, 64.0);
uniform int way = 0;
uniform float now = 0.0;
uniform float range_ = 24.0;
uniform vec3 center = vec3(0.0);
const vec3 BOX = vec3(46.0, 12.0, 46.0);
varying vec3 w;
varying float luck;

float floor_at(vec2 p) {
	return textureLod(ground_tex, (p - ground_box.xy + 0.5) / ground_box.zw, 0.0).r;
}
mat3 spin(vec3 a) {
	vec3 s = sin(a), c = cos(a);
	return mat3(vec3(c.y, 0.0, -s.y), vec3(0.0, 1.0, 0.0), vec3(s.y, 0.0, c.y)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c.x, s.x), vec3(0.0, -s.x, c.x)) * mat3(vec3(c.z, s.z, 0.0), vec3(-s.z, c.z, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	float cell = way == 2 ? INSTANCE_CUSTOM.z : INSTANCE_CUSTOM.x;
	luck = way == 2 ? INSTANCE_CUSTOM.w : INSTANCE_CUSTOM.y;
	UV = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + UV) * vec2(0.25, 0.5);
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	vec3 p = MODEL_MATRIX[3].xyz;
	mat3 m;
	if (way == 0) {
		m = mat3(MODEL_MATRIX);
		float g = gust(p.xz);
		float hop = smoothstep(0.55, 1.0, g) * max(0.0, sin(TIME * (2.0 + luck) + luck * 40.0)) * step(0.45, luck);
		vec3 off = vec3(breeze.x * hop * 0.30, hop * 0.10, breeze.y * hop * 0.30);
		float turn = hop * 1.6;
		for (int i = 0; i < 4; i++) { // alrededor de quien pasa se arremolinan
			if (feet[i].w > 0.02) {
				vec2 d = p.xz - feet[i].xy;
				float k = smoothstep(1.0, 0.25, length(d)) * smoothstep(0.9, 0.2, abs(p.y - feet[i].z)) * feet[i].w;
				vec2 o = normalize(d + 0.001);
				off += vec3(o.x + o.y * 0.6, 0.30 + 0.45 * luck, o.y - o.x * 0.6) * k * 0.42;
				turn += k * (3.0 + 4.0 * luck);
			}
		}
		m = m * spin(vec3(turn, turn * 0.7, 0.0));
		p += off;
		m *= smoothstep(range_, range_ * 0.7, distance(p, CAMERA_POSITION_WORLD));
	} else if (way == 1) {
		float t = TIME * mix(0.045, 0.085, luck) + luck * 17.0;
		float fall = fract(t);
		vec2 seed = p.xz + vec2(floor(t) * 7.31, floor(t) * 3.17);
		vec2 q = center.xz + mod(seed + breeze * (TIME * 0.35) - center.xz, BOX.xz) - BOX.xz * 0.5;
		float s = TIME * (1.3 + luck) + luck * 30.0;
		q += vec2(sin(s), cos(s * 0.8)) * 0.55;
		p = vec3(q.x, floor_at(q) + 0.02 + BOX.y * (1.0 - fall) + sin(s * 2.0) * 0.10, q.y);
		float calm = smoothstep(1.0, 0.985, fall); // al llegar, se acuesta
		m = spin(vec3(sin(s) * 0.9 * calm + s * 0.5 * calm * step(0.5, luck), s * 0.6, cos(s) * 0.7 * calm)) * mix(0.10, 0.17, luck);
		m *= smoothstep(1.0, 0.995, fall) * smoothstep(0.0, 0.03, fall) * smoothstep(1.2, 2.6, distance(p, CAMERA_POSITION_WORLD));
	} else {
		float t = now - INSTANCE_CUSTOM.x;
		float age = t / max(0.01, INSTANCE_CUSTOM.y);
		vec3 k = MODEL_MATRIX[1].xyz; // tamaño, peso, frenado
		p += MODEL_MATRIX[0].xyz * (1.0 - exp(-k.z * t)) / max(0.01, k.z) + vec3(sin(t * 7.0 + luck * 20.0), 0.0, cos(t * 6.0 + luck * 9.0)) * 0.12 * min(t, 1.0);
		p.y -= k.y * (t - (1.0 - exp(-1.8 * t)) / 1.8);
		float fl = floor_at(p.xz) + 0.03;
		float down = step(p.y, fl);
		p.y = max(p.y, fl);
		float a = (luck * 6.0 + t * (6.0 + 6.0 * luck)) * (1.0 - 0.0 * down);
		m = down > 0.5 ? spin(vec3(0.1, luck * 6.0, 0.1)) : spin(vec3(a, a * 0.6, luck * 3.0));
		m *= k.x * step(0.0, t) * smoothstep(1.0, 0.8, age);
	}
	w = p + m * v;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(m * n, 0.0)).xyz + vec3(0.0001));
	TANGENT = normalize((VIEW_MATRIX * vec4(m * vec3(1.0, 0.0, 0.0), 0.0)).xyz + vec3(0.0001));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	vec4 c = texture(c_tex, UV);
	vec4 n = texture(n_tex, UV);
	vec3 a = c.rgb * mix(0.62, 1.12, fract(luck * 7.3));
	float life = life_at(w);
	a = mood_of(a, life);
	ALBEDO = a;
	ALPHA = clamp(c.a * 1.2, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(c_tex, 0));
	NORMAL_MAP = vec3(n.rg, 1.0);
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	BACKLIGHT = a * vec3(1.1, 0.85, 0.4) * 1.2 * mix(0.3, 1.0, life);
}
