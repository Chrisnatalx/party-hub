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

uniform vec3 sky_tone = vec3(0.62, 0.66, 0.86);
uniform vec3 high_tone = vec3(0.18, 0.32, 0.72);
uniform vec3 ground_tone = vec3(0.16, 0.13, 0.12);
uniform vec3 sun_tone = vec3(1.0, 0.85, 0.6);
uniform vec3 sun_dir = vec3(-0.5, 0.7, 0.5);

void fragment() {
	if (UV2.y > 1.5) { // espejo: refleja el cielo y el piso del lugar, con bisel, rayitas y polvo en el borde
		vec2 disc = (o.xy - vec2(0.0, 1.9)) / 1.07;
		float d = length(disc);
		vec2 out_ = disc / max(d, 0.001);
		float edge = smoothstep(0.80, 0.83, d);
		vec3 n = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(out_, 0.0, 0.0)).xyz * (edge * 0.34 + 0.05 * d));
		vec3 w = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
		float haze = texture(noise_tex, disc * 0.23 + 0.4).r;
		float line = texture(noise_tex, vec2(dot(disc, vec2(0.8, 0.6)) * 2.4, dot(disc, vec2(-0.6, 0.8)) * 0.05)).r;
		vec3 seen = mix(ground_tone * 1.6, sky_tone, smoothstep(-0.12, 0.10, w.y + 0.06 * sin(w.x * 7.0) + 0.03 * sin(w.z * 13.0)));
		seen = mix(seen, high_tone * 1.4 + 0.06, smoothstep(0.08, 0.75, w.y));
		seen *= 0.75 + 0.6 * smoothstep(0.35, 0.75, texture(noise_tex, w.xz * 0.22 + w.y * 0.1).r);
		float s = max(dot(w, sun_dir), 0.0);
		seen += sun_tone * (pow(s, 220.0) * 8.0 + pow(s, 9.0) * 0.6);
		seen *= mix(vec3(0.86, 0.95, 1.0), vec3(1.15, 1.02, 0.92), edge * (0.5 + 0.5 * dot(out_, vec2(0.6, 0.8))));
		float dust = smoothstep(0.45, 0.8, haze) * 0.18 + smoothstep(0.90, 1.0, d) * 0.4;
		seen = mix(seen, sky_tone * 0.7 + 0.1, dust * 0.7) + smoothstep(0.66, 0.74, line) * 0.10;
		float sweep = fract(TIME * 0.16 + react.w * 0.1) * 5.0 - 1.5; // brillo que cruza cada tanto
		seen += vec3(1.0, 0.95, 0.8) * smoothstep(0.16, 0.0, abs(dot(disc, vec2(0.8, 0.6)) - sweep)) * (0.25 + 0.6 * react.x);
		seen = seen * 0.62 + vec3(0.62, 0.70, 0.84) * (0.42 + 0.20 * dot(disc, vec2(-0.5, 0.8))); // plata: de lejos tiene que leerse claro
		NORMAL = n;
		ALBEDO = vec3(0.04);
		ROUGHNESS = 0.08 + 0.3 * dust;
		EMISSION = seen * 0.95 + vec3(1.0, 0.86, 0.5) * (react.z * 0.8 + react.y * 0.25 + react.x * 0.08);
	} else {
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
		ALBEDO = mix(asleep(a * 1.45 + 0.01), a, life); // dormido tiene que verse contra el piso
		vec2 rel = mix((sn.rg * 2.0 - 1.0) * stone * 1.1, (mn.rg * 2.0 - 1.0) * 0.55, metal) * near;
		vec3 nn = normalize(n0 + (vec3(0.0, rel.y, rel.x) * w.x + vec3(rel.x, 0.0, rel.y) * w.y + vec3(rel.x, rel.y, 0.0) * w.z));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(nn - n0, 0.0)).xyz / length(MODEL_MATRIX[0].xyz));
		ROUGHNESS = clamp(mix(mix(rough * mix(0.85, 1.2, fine), mix(0.55, 1.0, sn.b), stone), mix(0.18, 0.62, mn.b) + old * 0.30, metal) + mud * 0.4, 0.05, 1.0);
		METALLIC = metal * (1.0 - old * 0.7) * (1.0 - mud) * mix(0.05, 1.0, life);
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
}
