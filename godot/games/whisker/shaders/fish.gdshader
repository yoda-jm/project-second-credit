shader_type spatial;
// A goldfish's skin: rows of overlapping scales, each with its own tilt and a bright edge, wet all over; colours from the
// model's vertices (gold above, pearl below). Our own shader (CC BY-SA 4.0).

void fragment() {
	vec2 u = UV;                       // 18 rows round, 26 along
	float row = floor(u.y);
	vec2 c = vec2(fract(u.x + 0.5 * mod(row, 2.0)) - 0.5, fract(u.y));
	float d = length(vec2(c.x * 1.1, c.y - 0.05));
	vec2 id = vec2(floor(u.x + 0.5 * mod(row, 2.0)), row);
	if (d > 0.62) {                    // the scale of the row before shows here
		id += vec2(sign(c.x) * 0.5, 1.0);
		c = vec2(c.x - sign(c.x) * 0.5, c.y - 1.0);
		d = length(vec2(c.x * 1.1, c.y - 0.05));
	}
	float r = fract(sin(dot(id, vec2(12.99, 78.23))) * 4375.85);
	float on = smoothstep(4.0, 6.0, u.y);          // the head is smooth
	float far = clamp(fwidth(u.y) * 1.6, 0.0, 1.0);
	on *= 1.0 - far;
	float rim = smoothstep(0.45, 0.6, abs(d));
	vec3 col = max(COLOR.rgb, vec3(0.0));
	col *= mix(1.0, 0.72 + 0.5 * r, on) * mix(1.0, 0.55, rim * on);
	ALBEDO = col;
	METALLIC = 0.25 * on;
	ROUGHNESS = mix(0.2, 0.24 + 0.18 * r, on);
	SPECULAR = 0.6;
	NORMAL_MAP = vec3(0.5 + (c.x * 0.5 + (r - 0.5) * 0.25) * on, 0.5 + (c.y * 0.3 - rim * 0.25) * on, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	SSS_STRENGTH = 0.25;
	RIM = 0.2;
}
