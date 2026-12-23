// Cuerpos blandos: colas, orejas, capas, alas y tentáculos se doblan en la placa de video.
// `limb` dice qué clase de cuerpo es; lo que cambia cuadro a cuadro va por instancia.
uniform int limb = 0; // 1 personaje · 2 dragón · 3 ala de dragón · 4 pez · 5 manta · 6 aleta de manta · 7 medusa · 8 medusa farol
instance uniform vec3 hang : instance_index(0) = vec3(0.0); // para dónde se atrasa lo blando (espacio del cuerpo)
instance uniform vec4 pose : instance_index(1) = vec4(0.0); // personaje: giro y cabeceo de la cabeza, parpadeo, alto de los ojos · alas: x = amplitud
instance uniform vec3 beat : instance_index(2) = vec3(0.0); // fase, cuánto corre, cuánto nada

mat2 turn2(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}
// `rough` distingue partes: la cola es lo más áspero, los ojos lo más liso.
void flex(inout vec3 v, inout vec3 n, float rough, float id) {
	if (limb == 1) {
		if (rough < 0.12 && v.y > 1.4) {
			v.y = mix(v.y, pose.w, pose.z * 0.9);
		}
		float tail = step(0.93, rough) * smoothstep(-0.30, -1.10, v.z);
		if (tail > 0.0) {
			v.x += (sin(TIME * 2.3 + beat.x - tail * 1.6) * (0.10 + 0.12 * beat.y) + hang.x * 1.5) * tail;
			v.y += (sin(TIME * 1.7 + beat.x) * 0.04 + hang.y * 1.1) * tail;
			v.z += hang.z * 0.5 * tail;
		} else if (v.y > 1.12) {
			float head = smoothstep(1.12, 1.34, v.y);
			float ear = smoothstep(1.98, 2.75, v.y);
			v.xz += hang.xz * ear * 1.3;
			v.x += sin(TIME * 2.9 + beat.x) * 0.025 * ear;
			vec3 q = v - vec3(0.0, 1.25, 0.04);
			q.yz = turn2(pose.y * head) * q.yz;
			q.xz = turn2(-pose.x * head) * q.xz;
			v = q + vec3(0.0, 1.25, 0.04);
			n.yz = turn2(pose.y * head) * n.yz;
			n.xz = turn2(-pose.x * head) * n.xz;
		} else {
			float hem = smoothstep(1.05, 0.15, v.y) * step(rough, 0.86);
			float a = atan(v.x, v.z);
			vec2 out_ = vec2(sin(a), cos(a));
			float fold = sin(a * 9.0) * 0.030 + sin(a * 4.0 - TIME * 4.6 + beat.x) * (0.012 + 0.05 * beat.y + 0.03 * beat.z);
			v.xz += (out_ * fold + hang.xz * 0.9) * hem;
			v.y += max(0.0, -dot(out_, hang.xz)) * -0.10 * hem;
			n = normalize(n + vec3(out_.y, 0.0, -out_.x) * cos(a * 9.0) * -0.42 * hem);
		}
		v.z += sin(TIME * 5.2 + beat.x + v.y * 2.1) * 0.075 * beat.z;
	} else if (limb == 2) {
		float b = smoothstep(-0.3, -5.0, v.z);
		v.x += (sin(beat.x * 0.5 - b * 2.4) * 0.60 + hang.x * 1.4) * b * b;
		v.y += (sin(beat.x - b * 2.2) * 0.34 + hang.y * 1.6) * b * b;
		float f = smoothstep(0.8, 3.2, v.z);
		v.y += (-sin(beat.x + 0.5) * 0.13 - hang.y * 0.5) * f;
		v.x += (sin(beat.x * 0.5) * 0.06 - hang.x * 0.8) * f;
	} else if (limb == 3 || limb == 6) {
		float long_ = limb == 3 ? 4.6 : 4.2;
		float t = clamp(v.x / long_, 0.0, 1.0);
		float lag = beat.x - t * (limb == 3 ? 1.15 : 1.5) + v.z * 0.12;
		float a = pose.x * sin(lag) * (limb == 3 ? 1.0 : 0.55 + 0.75 * t);
		v.xy = turn2(a) * v.xy;
		n.xy = turn2(a) * n.xy;
		if (limb == 3) { // la membrana se infla al bajar y el ala se recoge al subir
			v.y -= pose.x * cos(lag) * 0.42 * sin(PI * t) * smoothstep(0.6, -1.6, v.z);
			v.z -= pose.x * max(0.0, cos(lag)) * 0.9 * t * t;
		}
	} else if (limb == 4) {
		float b = smoothstep(0.5, -1.0, v.z);
		float w = TIME * 10.0 + id * 1.9 + v.z * 3.4;
		v.x += sin(w) * 0.24 * b * b + sin(TIME * 10.0 + id * 1.9 + 2.2) * 0.03;
		n = normalize(n + vec3(0.0, 0.0, -cos(w) * 0.5 * b));
	} else if (limb == 5) {
		float b = smoothstep(-1.4, -6.6, v.z);
		v.x += (sin(TIME * 1.5 + beat.x * 0.3 - b * 3.2) * 0.75 + hang.x * 2.0) * b;
		v.y += (sin(beat.x - b * 2.6) * 0.42 + hang.y * 1.4) * b;
		v.y -= sin(beat.x) * 0.05 * smoothstep(0.5, 3.0, v.z);
	} else if (limb >= 7) {
		float big = limb == 8 ? 1.9 : 1.0;
		float d = clamp(-v.y / (1.9 * big), 0.0, 1.0);
		float phase = beat.x + (beat.x == 0.0 ? TIME * 2.4 : 0.0);
		v.xz *= 1.0 + 0.13 * sin(phase) * smoothstep(0.8 * big, -0.1 * big, v.y) * (1.0 - d * 0.5);
		v.xz += vec2(sin(TIME * 1.5 - d * 4.0 + v.x * 1.7 / big), cos(TIME * 1.2 - d * 3.6 + v.z * 1.7 / big)) * 0.26 * big * d;
		v.xz += hang.xz * d * 2.0;
		v.y += 0.16 * big * sin(phase - 1.2) * d;
	}
}
