// Relieve sin coordenadas de textura: se proyecta desde los tres ejes. Lo usan piedra,
// corteza, escamas y suelo. `p` y `n` van en el mismo espacio (mundo u objeto).
uniform sampler2D nrm_tex : repeat_enable, filter_linear_mipmap_anisotropic;

vec3 tri_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}
float tri_noise(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).r * w.x + texture(t, p.xz).r * w.y + texture(t, p.xy).r * w.z;
}
vec3 tri_normal(vec3 p, vec3 n, float power) {
	vec3 w = tri_weights(n);
	vec2 a = texture(nrm_tex, p.zy).xy * 2.0 - 1.0;
	vec2 b = texture(nrm_tex, p.xz).xy * 2.0 - 1.0;
	vec2 c = texture(nrm_tex, p.xy).xy * 2.0 - 1.0;
	return normalize(n + (vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z) * power);
}
// Hueco punteado cuando algo tapa al grupo.
bool see_through(vec2 screen, vec2 frag, float depth, float focus) {
	vec2 q = (screen - 0.5) * vec2(1.6, 1.0);
	float hole = smoothstep(0.34, 0.16, length(q)) * smoothstep(2.0, 6.0, focus - depth);
	return hole * 0.94 > fract(52.9829189 * fract(dot(floor(frag), vec2(0.06711056, 0.00583715))));
}
