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
