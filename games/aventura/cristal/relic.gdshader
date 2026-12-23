// Lo que se toca y no es cristal: piedra, mármol y metal escaneados, esmalte, nácar y vidrio con
// luz, en una sola malla de MeshKit. El dibujo va pegado al objeto (gira con él).
//   COLOR = color y luz propia · UV2 = (aspereza, metal)
//   aspereza >= 0,75 = piedra · metal >= 0,5 = metal gastado · lo liso = esmalte · UV.y < 0 = nácar
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "../shaders/vida.gdshaderinc"
#include "../shaders/detalle.gdshaderinc"
uniform sampler2D stone_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 stone_mean = vec3(0.6, 0.36, 0.17); // color medio de la foto: se le saca para poder teñir
uniform sampler2D metal_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 rust = vec3(0.10, 0.22, 0.17); // pátina en los huecos
uniform float scale = 0.45;
uniform float wakes = 0.0;
uniform float buried = 0.0; // alto (en la malla) hasta donde lo ensucia el piso
uniform vec3 soil = vec3(0.30, 0.18, 0.09);
instance uniform vec4 react : instance_index(0) = vec4(0.0);
varying vec3 o;
varying vec3 on;
varying vec3 wpos;
varying float down;

void vertex() {
	o = VERTEX;
	on = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	down = VERTEX.y;
}

void fragment() {
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	vec3 n0 = normalize(on);
	vec3 w = tri_weights(n0);
	float rough = clamp(UV2.x, 0.04, 1.0);
	float metal = smoothstep(0.35, 0.65, UV2.y);
	float stone = smoothstep(0.62, 0.80, rough) * (1.0 - metal);
	float pearl = max(0.0, -UV.y);
	float near = smoothstep(45.0, 12.0, -VERTEX.z);
	vec3 p = o * scale;
	vec4 sc = texture(stone_c, p.zy) * w.x + texture(stone_c, p.xz) * w.y + texture(stone_c, p.xy) * w.z;
	vec4 sn = texture(stone_n, p.zy) * w.x + texture(stone_n, p.xz) * w.y + texture(stone_n, p.xy) * w.z;
	vec4 mc = texture(metal_c, p.zy * 1.7) * w.x + texture(metal_c, p.xz * 1.7) * w.y + texture(metal_c, p.xy * 1.7) * w.z;
	vec4 mn = texture(metal_n, p.zy * 1.7) * w.x + texture(metal_n, p.xz * 1.7) * w.y + texture(metal_n, p.xy * 1.7) * w.z;
	float big = tri_noise(noise_tex, o * 0.11 + 0.3, w);
	float fine = tri_noise(noise_tex, o * 0.63, w);
	// piedra: la foto sin su color, teñida; manchas grandes y tierra abajo
	vec3 rock = col * clamp(sc.rgb / stone_mean, 0.25, 2.2) * mix(0.70, 1.22, big);
	// metal: rayones claros donde se gasta, pátina donde nadie toca
	float worn = clamp(dot(mc.rgb, vec3(0.33)) / 0.075, 0.0, 2.5);
	float old = smoothstep(0.50, 0.68, big * 0.6 + (1.0 - min(worn, 1.6) / 1.6) * 0.5 - n0.y * 0.10);
	vec3 gold = mix(col * mix(0.62, 1.12, smoothstep(0.4, 1.7, worn)), rust, old * 0.75);
	// lo demás: color con aguas suaves
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 soft = col * mix(0.80, 1.14, big * 0.5 + fine * 0.5);
	soft = mix(soft, soft * 0.6 + (0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + f * 5.0 + big * 5.0 + o.y * 2.5)) * 0.34, pearl * smoothstep(0.0, 0.7, f + 0.32));
	vec3 a = mix(mix(soft, rock, stone), gold, metal);
	float mud = buried > 0.0 ? smoothstep(buried * (0.5 + big), 0.0, down) * (1.0 - COLOR.a) : 0.0;
	a = mix(a, soil * mix(0.6, 1.3, fine), mud * 0.8);
	float life = mix(1.0, life_at(wpos), wakes);
	ALBEDO = mix(asleep(a), a, life);
	vec2 rel = mix((sn.rg * 2.0 - 1.0) * stone * 1.1, (mn.rg * 2.0 - 1.0) * 0.55, metal) * near;
	vec3 nn = normalize(n0 + (vec3(0.0, rel.y, rel.x) * w.x + vec3(rel.x, 0.0, rel.y) * w.y + vec3(rel.x, rel.y, 0.0) * w.z));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(nn - n0, 0.0)).xyz / length(MODEL_MATRIX[0].xyz));
	ROUGHNESS = clamp(mix(mix(rough * mix(0.85, 1.2, fine), mix(0.55, 1.0, sn.b), stone), mix(0.18, 0.62, mn.b) + old * 0.30, metal) + mud * 0.4, 0.05, 1.0);
	METALLIC = metal * (1.0 - old * 0.7) * (1.0 - mud) * mix(0.4, 1.0, life);
	SPECULAR = mix(0.5, 0.35, stone);
	AO = mix(1.0, mix(sn.a, mn.a, metal), 0.6);
	CLEARCOAT = (1.0 - stone) * (1.0 - metal) * smoothstep(0.42, 0.22, rough);
	CLEARCOAT_ROUGHNESS = 0.07;
	RIM = 0.18 * (1.0 - stone) * (1.0 - metal);
	float beat = 0.5 + 0.5 * sin(TIME * mix(1.8, 5.0, react.x) + react.w);
	float power = 1.15 * (0.85 + 0.15 * beat + react.x * (0.5 + 0.5 * beat) + react.y * 0.8 + react.z * 1.6);
	EMISSION = col * COLOR.a * power * mix(0.15, 1.0, life) + wave_light(life) * wakes;
	EMISSION += a * (react.x * 0.10 + react.z * 0.45) + mix(col, vec3(1.0), 0.4) * pow(f, 3.0) * (react.x * 0.22 * beat + react.z * 0.5);
}
