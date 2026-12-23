// Común a todo el bosque de cine: magia que despierta, viento y lo que se corre delante de cámara.
uniform float bloom_x = -40.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 breeze = vec2(1.0, 0.28);
uniform float gale = 1.0;
uniform vec4 feet[8];
uniform float yields = 1.0; // 0 = nunca tapa al grupo (cosas bajas)
uniform vec4 folk[4]; // el pecho de cada persona; w = 1 si está
uniform float focus_depth = 0.0; // distancia al grupo: lo que tapa se vuelve transparente

float gust(vec2 p) {
	float a = textureLod(noise_tex, p * 0.0105 - breeze * TIME * 0.045, 0.0).r;
	float b = textureLod(noise_tex, p * 0.031 - breeze * TIME * 0.075 + 0.37, 0.0).r;
	return smoothstep(0.38, 0.68, a * 0.72 + b * 0.28) * gale;
}
vec3 to_mesh(mat4 m, vec3 d) {
	return (d * mat3(m)) / max(dot(m[0].xyz, m[0].xyz), 0.0001);
}
float life_at(vec3 w) {
	float n = texture(noise_tex, w.xz * 0.013).r * 16.0 + texture(noise_tex, w.xz * 0.07 + w.y * 0.03).r * 6.0;
	return smoothstep(7.0, -7.0, w.x + n - 11.0 - bloom_x);
}
// Dormido: el mismo bosque sin sangre, frío y apagado. No se pinta: se le va el color.
vec3 mood_of(vec3 c, float life) {
	float g = dot(c, vec3(0.30, 0.58, 0.12));
	return mix(mix(vec3(g), c, 0.30) * vec3(0.62, 0.78, 1.0) * 0.80, c, life);
}
vec3 wave_light(float life) {
	return vec3(1.0, 0.62, 0.22) * pow(4.0 * life * (1.0 - life), 6.0) * 0.35;
}
// Cuánto hay que abrir (0..1) lo que está entre la cámara y el grupo: un hueco redondo.
float way_open(vec2 screen, float depth, float aspect) {
	if (focus_depth < 0.5 || depth > focus_depth - 1.6) {
		return 0.0;
	}
	vec2 d = (screen - vec2(0.5, 0.56)) * vec2(aspect, 1.0);
	float wide = smoothstep(8.5, 15.0, focus_depth); // grupo separado: hueco más grande, y nada pegado a la cámara
	float open = smoothstep(mix(0.52, 0.98, wide), mix(0.26, 0.62, wide), length(d)) * smoothstep(focus_depth - 1.6, focus_depth - 3.0, depth);
	open = max(open, wide * smoothstep(0.68, 0.52, depth / focus_depth)) * mix(step(depth, 2.4), 1.0, yields); // lo bajo no tapa: no se trama
	return max(open, smoothstep(1.6, 0.7, depth));
}
// Lo mismo, persona por persona: un caño libre entre la cámara y cada una.
float folk_open(vec3 cam, vec3 w) {
	if (yields < 0.5) {
		return 0.0;
	}
	float open = 0.0;
	vec3 ray = w - cam;
	float far = length(ray);
	ray /= max(far, 0.01);
	for (int i = 0; i < 4; i++) {
		if (folk[i].w > 0.5) {
			vec3 h = folk[i].xyz - cam;
			float along = dot(h, ray);
			float off = length(h - ray * along);
			open = max(open, (1.0 - smoothstep(0.75, 1.5, off)) * smoothstep(0.9, 1.6, along - far));
		}
	}
	return open;
}
float grain_of(vec4 frag) {
	return fract(52.9829189 * fract(dot(frag.xy, vec2(0.06711056, 0.00583715))));
}
// Trama fina: true = no dibujar.
bool in_the_way(vec4 frag, vec2 screen, float depth, float aspect) {
	return grain_of(frag) < smoothstep(0.18, 0.82, way_open(screen, depth, aspect));
}
// Igual, y además deja ver a cada persona por separado (hace falta el uniform `folk`).
bool in_their_way(vec4 frag, vec2 screen, float depth, float aspect, vec3 cam, vec3 w) {
	return grain_of(frag) < smoothstep(0.18, 0.82, max(way_open(screen, depth, aspect), folk_open(cam, w)));
}
