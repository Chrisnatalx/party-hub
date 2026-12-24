// Lo que queda entre la cámara y alguien se hunde entero (en la nieve o en el techo), en vez de
// agujerearse: sin tramas ni puntitos. Va después de aurora.gdshaderinc.
uniform vec3 eye_at = vec3(0.0, 1000.0, 0.0);
uniform vec3 retreat = vec3(0.0); // radio y alto de la malla; z = 1 nace del piso, -1 cuelga; alto 0 = no se mueve
float retreat_at(vec3 foot, float r, float h) {
	float free = 1.0;
	for (int i = 0; i < 8; i++) {
		if (heroes_at[i].w > 0.5) {
			vec3 to = heroes_at[i].xyz - eye_at;
			float t = clamp(dot(foot.xz - eye_at.xz, to.xz) / max(dot(to.xz, to.xz), 0.01), 0.0, 1.0);
			vec3 p = eye_at + to * t;
			float off = distance(p.xz, foot.xz);
			float room = clamp(((p.y - foot.y) * retreat.z - 1.4) / h, 0.0, 1.0); // hasta dónde puede asomar sin tapar
			float side = max((retreat.z > 0.0 ? smoothstep(r + 0.6, r + 3.4, off) : smoothstep(r + 3.0, r + 11.0, off)), smoothstep(0.90, 1.0, t));
			free = min(free, mix(room, 1.0, side));
		}
	}
	return (1.0 - free) * h * retreat.z;
}
// Cuánto baja (en el mundo) la malla de esta matriz.
float sunk(mat4 m) {
	float s = length(m[1].xyz);
	return retreat.y > 0.0 ? retreat_at(m[3].xyz, retreat.x * s, retreat.y * s) : 0.0;
}
