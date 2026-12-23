// Pose de los personajes: una sola textura con los huesos de todos, un renglón por persona.
// Cada hueso son cuatro puntos (tres ejes y el origen); después vienen los datos de la cara.
uniform sampler2D bones_tex : filter_nearest, repeat_disable;
instance uniform float who : instance_index(0) = 0.0;
instance uniform vec3 dye : instance_index(1) = vec3(0.6, 0.05, 0.04); // color de la persona, para la tela
uniform vec3 fill = vec3(0.0); // relleno propio donde la escena deja las sombras casi negras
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

// La falda cae como una sola tela sobre las piernas. Cada columna del paño sale siempre hacia el
// mismo lado (`e`, su lugar en la ronda: por fuera y por dentro igual) y el empuje se reparte en una
// loma ancha alrededor de la pierna, así las columnas vecinas nunca se cruzan ni dejan puntas.
void legs_of(out vec3 leg[8]) {
	for (int k = 0; k < 2; k++) {
		float g = k == 0 ? -1.0 : 1.0;
		leg[k * 4] = joint(17 + k * 3, vec3(g * 0.115, 0.635, 0.0));
		leg[k * 4 + 1] = joint(18 + k * 3, vec3(g * 0.120, 0.365, 0.012));
		leg[k * 4 + 2] = joint(19 + k * 3, vec3(g * 0.125, 0.095, 0.0));
		leg[k * 4 + 3] = joint(19 + k * 3, vec3(g * 0.130, 0.085, 0.180));
	}
}

vec3 drape(vec3 p, vec3 e, float r, float loose, vec3 leg[8]) {
	float sum = 0.0;
	for (int i = 0; i < 7; i++) {
		if (i == 3) { continue; }
		vec3 d = leg[i + 1] - leg[i];
		vec3 q = p - leg[i] - d * (i % 4 == 2 ? 1.0 : clamp(dot(p - leg[i], d) / dot(d, d), 0.0, 1.0)); // del pie, sólo la punta
		float b = dot(q, e);
		float w = i % 4 == 0 ? r : r * 1.2; // la bota es más gruesa
		float x = max(0.0, 1.0 - (dot(q, q) - b * b) / (w * w * 5.0));
		float out_ = w - b;
		out_ = 0.5 * (out_ + sqrt(out_ * out_ + 0.0006)) * x * x;
		if (i % 4 > 0) { out_ *= i % 4 == 1 ? smoothstep(2.2 * w, 0.5 * w, q.y) : smoothstep(1.5 * w, 0.0, q.y); } // la pantorrilla y el pie pasan por debajo del ruedo
		out_ *= out_;
		out_ *= out_;
		sum += out_ * out_;
	}
	float push = pow(sum, 0.125) * loose;
	push = push / sqrt(sqrt(1.0 + pow(push / 0.55, 4.0)));
	return p + e * push + vec3(0.0, push * push * 1.7, 0.0); // cuelga de la cintura: al abrirse, sube
}
