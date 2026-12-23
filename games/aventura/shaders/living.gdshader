// Plantas, piedras y construcciones del valle. Como prop de Carreras, más la vuelta del color
// y un hueco punteado cuando algo tapa al grupo.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "vida.gdshaderinc"
uniform float focus_depth = 20.0;
varying vec3 wpos;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(0.0, VERTEX.y - 1.0) * UV.y; // UV.y: cuánto se hamaca
	float w = sin(TIME * 1.2 + o.x * 0.3 + o.z * 0.2) + 0.5 * sin(TIME * 2.7 + wpos.x);
	VERTEX.x += w * h * 0.03;
	VERTEX.y += w * h * 0.012;
}

void fragment() {
	float depth = -VERTEX.z;
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.6, 1.0);
	float hole = smoothstep(0.34, 0.16, length(q)) * smoothstep(2.0, 6.0, focus_depth - depth);
	float dith = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (hole * 0.94 > dith) {
		discard;
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float grain = texture(noise_tex, (wpos.xy + wpos.zx) * 0.45).r;
	col *= mix(0.72, 1.2, grain);
	float life = life_at(wpos);
	ALBEDO = mix(asleep(col), col, life);
	ROUGHNESS = clamp(UV2.x, 0.05, 1.0);
	METALLIC = UV2.y * life;
	BACKLIGHT = col * 0.25 * UV.y * life;
	EMISSION = col * clamp(COLOR.a, 0.0, 1.0) * 1.5 * life + wave_light(life);
}
