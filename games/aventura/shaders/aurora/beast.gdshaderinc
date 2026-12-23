// Cuerpo de lobo (y del coloso): galope, trote y respiración en la placa de video.
// COLOR.a > 0 brilla. UV = (parte, avance 0..1 dentro de la parte).
// partes: 0 cuerpo · 1..4 patas (delantera izq, der, trasera izq, der) · 5 cuello y cabeza · 6 cola · 7 orejas · 8 ojos y nariz
instance uniform vec4 gait : instance_index(0) = vec4(0.0); // fase, cuánto galopa 0..1, giro de la cabeza, cabeceo
instance uniform vec3 hang : instance_index(1) = vec3(0.0); // para dónde se atrasa lo blando
uniform float hip = 1.0; // alto de la cadera
uniform float giant = 0.0;

mat2 rot2(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}
void swing(inout vec3 v, inout vec3 n, vec2 pivot, float a) {
	v.zy = rot2(a) * (v.zy - pivot) + pivot;
	n.zy = rot2(a) * n.zy;
}
void run_pose(inout vec3 v, inout vec3 n, vec2 part) {
	float id = part.x;
	float t = part.y;
	float ph = gait.x;
	float k = gait.y;
	if (id > 0.5 && id < 4.5) {
		bool front = id < 2.5;
		float shift = (front ? 0.0 : 2.5) + (mod(id, 2.0) < 0.5 ? 0.55 : 0.0);
		float p = ph + shift;
		float z = front ? 0.62 : -0.66;
		float low = smoothstep(0.42, 0.62, t);
		float fold = max(0.0, cos(p)) * (front ? -1.35 : 1.15) * k; // la pata que va por el aire se recoge
		swing(v, n, vec2(z * hip, 0.50 * hip), fold * low);
		swing(v, n, vec2(z * hip, 0.92 * hip), -sin(p) * 0.85 * k * smoothstep(0.0, 0.30, t));
	} else if (id > 5.5 && id < 6.5) {
		v.x += (sin(TIME * 2.6 + ph * 0.5 - t * 2.0) * mix(0.16, 0.10, k) + hang.x * 1.6) * t * hip;
		v.y += (mix(0.0, 0.42, k) + sin(ph - t * 1.5) * 0.12 * k + hang.y) * t * hip;
	}
	if (id > 4.5 && id < 5.5 || id > 6.5) {
		float h = id > 6.5 ? 1.0 : smoothstep(0.0, 0.7, t);
		vec3 c = vec3(0.0, 1.32, 0.86) * hip;
		v -= c;
		v.zy = rot2((gait.w + sin(ph + 0.8) * 0.12 * k) * h) * v.zy;
		v.xz = rot2(-gait.z * h) * v.xz;
		n.xz = rot2(-gait.z * h) * n.xz;
		v += c;
		if (id > 6.5 && id < 7.5) {
			v.z -= (0.12 * k + max(0.0, -hang.z)) * t * hip;
			v.x += sin(TIME * 3.1 + ph) * 0.02 * t * hip;
		}
	}
	// el lomo se estira y se encoge
	float s = v.z / hip;
	v.y += (sin(ph + s * 1.1) * 0.10 - abs(s) * sin(ph + 1.3) * 0.05) * k * hip;
	v.y += sin(TIME * 1.8 + v.z) * 0.010 * hip * (1.0 - k);
}
