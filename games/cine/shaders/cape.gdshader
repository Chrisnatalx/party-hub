// Capa de lana: la simulación mueve una malla de 7 x 6 puntos y acá se vuelve una tela curva y
// suave (superficie B-spline), con derecho y revés, ribete y luz que la atraviesa.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 knots[42];
uniform vec3 dye = vec3(0.6, 0.05, 0.04);
uniform sampler2D wool_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wool_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

vec4 basis(float t) {
	float s = 1.0 - t;
	return vec4(s * s * s, 3.0 * t * t * t - 6.0 * t * t + 4.0, 3.0 * s * s * s - 6.0 * s * s + 4.0, t * t * t) / 6.0;
}
vec4 slope(float t) {
	float s = 1.0 - t;
	return vec4(-s * s, 3.0 * t * t - 4.0 * t, -3.0 * s * s + 4.0 * s, t * t) * 0.5;
}
vec3 knot(int x, int y) { // fuera del borde se sigue en línea recta: la tela llega hasta el último punto
	int cx = clamp(x, 0, 6);
	int cy = clamp(y, 0, 5);
	vec3 p = knots[cy * 7 + cx];
	if (x < 0) { p += knots[cy * 7] - knots[cy * 7 + 1]; }
	if (x > 6) { p += knots[cy * 7 + 6] - knots[cy * 7 + 5]; }
	if (y < 0) { p += knots[cx] - knots[7 + cx]; }
	if (y > 5) { p += knots[35 + cx] - knots[28 + cx]; }
	return p;
}

void vertex() {
	vec2 g = UV * vec2(6.0, 5.0);
	ivec2 i = ivec2(clamp(floor(g), vec2(0.0), vec2(5.0, 4.0)));
	vec2 f = g - vec2(i);
	vec4 bx = basis(f.x), by = basis(f.y), dx = slope(f.x), dy = slope(f.y);
	vec3 p = vec3(0.0), tu = vec3(0.0), tv = vec3(0.0);
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec3 k = knot(i.x + x - 1, i.y + y - 1);
			p += k * bx[x] * by[y];
			tu += k * dx[x] * by[y];
			tv += k * bx[x] * dy[y];
		}
	}
	float fold = sin(UV.x * 44.0 + sin(UV.y * 3.0) * 0.8) * UV.y; // pliegues que nacen en el cuello
	vec3 n = normalize(cross(tu, tv) + vec3(0.0001));
	VERTEX = p + n * fold * 0.018;
	NORMAL = normalize(n - normalize(tu) * cos(UV.x * 44.0) * UV.y * 0.42);
	TANGENT = normalize(tu);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	vec2 uv = UV * vec2(4.6, 2.6);
	vec4 c = texture(wool_c, uv);
	vec4 n = texture(wool_n, uv);
	float weave = dot(c.rgb, vec3(0.33));
	float worn = texture(noise_tex, UV * 0.9).r;
	vec3 col = dye * clamp(1.0 + (weave - 0.5) * 2.3, 0.35, 1.5) * mix(0.78, 1.14, worn);
	float rim = max(smoothstep(0.945, 0.955, UV.y), smoothstep(0.030, 0.024, min(UV.x, 1.0 - UV.x)));
	vec3 gold = vec3(0.62, 0.42, 0.16) * mix(0.6, 1.3, weave);
	col = mix(col, gold, rim * (0.6 + 0.4 * step(0.5, fract((UV.x + UV.y) * 40.0))));
	if (!FRONT_FACING) {
		col = mix(col * 0.55, vec3(0.20, 0.15, 0.10) * (0.6 + weave), 0.45);
	}
	col = mix(col, col * vec3(0.55, 0.46, 0.38), smoothstep(0.80, 1.0, UV.y + (worn - 0.5) * 0.3) * 0.6);
	ALBEDO = col;
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 2.0;
	ROUGHNESS = 0.95;
	SPECULAR = 0.16;
	BACKLIGHT = dye * vec3(0.75, 0.55, 0.42);
}
