// Foto con esquinas redondeadas y bordes suaves.
shader_type canvas_item;
uniform vec2 size = vec2(400.0, 225.0);
uniform float radius = 22.0;
uniform float dim : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 q = abs(UV - 0.5) * size - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= 1.0 - dim * 0.65;
	c.rgb *= 1.0 - 0.55 * smoothstep(0.55, 1.0, UV.y); // abajo va el nombre
	COLOR = vec4(c.rgb, c.a * smoothstep(0.75, -0.75, d));
}
