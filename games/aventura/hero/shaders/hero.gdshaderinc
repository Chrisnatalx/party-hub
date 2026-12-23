// Pose de los personajes: una sola textura con los huesos de todos, un renglón por persona.
// Cada hueso son cuatro puntos (tres ejes y el origen); después vienen los datos de la cara.
uniform sampler2D bones_tex : filter_nearest, repeat_disable;
instance uniform float who : instance_index(0) = 0.0;
instance uniform vec3 dye : instance_index(1) = vec3(0.6, 0.05, 0.04); // color de la persona, para la tela
const int DATA = 116; // después de los 29 huesos

vec3 info(int i) {
	return texelFetch(bones_tex, ivec2(DATA + i, int(who)), 0).rgb;
}

void bone(int i, float w, inout mat3 m, inout vec3 o) {
	int y = int(who);
	m[0] += texelFetch(bones_tex, ivec2(i * 4, y), 0).rgb * w;
	m[1] += texelFetch(bones_tex, ivec2(i * 4 + 1, y), 0).rgb * w;
	m[2] += texelFetch(bones_tex, ivec2(i * 4 + 2, y), 0).rgb * w;
	o += texelFetch(bones_tex, ivec2(i * 4 + 3, y), 0).rgb * w;
}

// Mezcla los cuatro huesos que mueven este vértice.
void pose_of(vec4 index, vec4 weight, out mat3 m, out vec3 o) {
	m = mat3(vec3(0.0), vec3(0.0), vec3(0.0));
	o = vec3(0.0);
	ivec4 b = ivec4(index * 255.0 + 0.5);
	bone(b.x, weight.x, m, o);
	if (weight.y > 0.002) { bone(b.y, weight.y, m, o); }
	if (weight.z > 0.002) { bone(b.z, weight.z, m, o); }
	if (weight.w > 0.002) { bone(b.w, weight.w, m, o); }
}

// Dónde queda ahora un punto de la pose de reposo que sigue a un solo hueso.
vec3 joint(int i, vec3 p) {
	mat3 m = mat3(vec3(0.0), vec3(0.0), vec3(0.0));
	vec3 o = vec3(0.0);
	bone(i, 1.0, m, o);
	return m * p + o;
}

// La falda no deja pasar las piernas: si el muslo o la pantorrilla la alcanzan, la tela sale
// hacia afuera (para donde mira) hasta quedar a `r` de la pierna.
vec3 drape(vec3 p, vec3 n, float r) {
	for (int k = 0; k < 2; k++) {
		float g = k == 0 ? -1.0 : 1.0;
		vec3 hip = joint(17 + k * 3, vec3(g * 0.115, 0.635, 0.0));
		vec3 knee = joint(18 + k * 3, vec3(g * 0.120, 0.365, 0.012));
		vec3 ankle = joint(19 + k * 3, vec3(g * 0.125, 0.095, 0.0));
		for (int j = 0; j < 2; j++) {
			vec3 a = j == 0 ? hip : knee;
			vec3 d = (j == 0 ? knee : ankle) - a;
			float t = clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0);
			vec3 q = p - a - d * t;
			float b = dot(q, n);
			float w = j == 0 ? r : r * 1.22; // la bota es más gruesa
			float h = b * b - dot(q, q) + w * w;
			if (h > 0.0) {
				p += n * clamp(sqrt(h) - b, 0.0, 0.32) * smoothstep(0.0, 0.35, h / (w * w));
			}
		}
	}
	return p;
}
