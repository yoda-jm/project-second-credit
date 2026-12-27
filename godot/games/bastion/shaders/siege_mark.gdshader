shader_type spatial;
// The player's marks, light laid over the model: the piece to place (0: a clear block with bright edges), the aim (1), a ring
// round a castle (2) and the glow at the foot of a gap (3).
render_mode unshaded, depth_draw_never, shadows_disabled, cull_back;
uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 half_size = vec3(0.47, 0.3, 0.47);
varying vec3 v;
varying vec4 c;

void vertex() {
	v = VERTEX;
	c = kind == 0 || kind == 3 ? COLOR : vec4(1.0);
}

float line(float d, float w) {
	float a = fwidth(d) + 0.004;
	return smoothstep(w + a, w - a, abs(d));
}

void fragment() {
	vec4 col = c * tint;
	float a = 0.0;
	if (kind == 0) {
		vec3 q = half_size - abs(v);
		float e = q.x + q.y + q.z - min(q.x, min(q.y, q.z)) - max(q.x, max(q.y, q.z));       // the second nearest side: how far from an edge
		a = 0.42 + 0.58 * smoothstep(0.07, 0.03, e) + 0.12 * smoothstep(0.3, 0.0, e);
	} else {
		vec2 p = v.xz;
		float r = length(p);
		if (kind == 1) {
			float t = min(abs(p.x), abs(p.y));
			a = max(line(r - 0.62, 0.035), line(t, 0.03) * step(0.45, r) * step(r, 0.95));
			a = max(a, smoothstep(0.09, 0.05, r));
			a = max(a, 0.22 * smoothstep(0.3, 0.0, abs(r - 0.62)));
		} else if (kind == 2) {
			a = max(line(r - 1.62, 0.04), 0.35 * smoothstep(0.35, 0.0, abs(r - 1.62)));
		} else {
			a = 0.9 * smoothstep(0.75, 0.1, r);
		}
	}
	ALBEDO = col.rgb;
	ALPHA = clamp(a * col.a, 0.0, 1.0);
}
