shader_type spatial;
// Orange plastic safety net: a woven grid with long holes, sagging between its poles. UV in metres.
render_mode cull_disabled;
uniform vec3 col : source_color = vec3(0.82, 0.24, 0.06);
varying vec2 at;

void vertex() {
	at = UV;
	NORMAL.y += sin(UV.x * 3.1) * 0.25;
}

void fragment() {
	vec2 q = at * vec2(11.0, 22.0);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 e = 0.5 - abs(fract(q) - 0.5);
	vec2 w = fwidth(at * vec2(11.0, 22.0));
	float hole = smoothstep(0.17 - w.x, 0.17 + w.x, e.x) * smoothstep(0.24 - w.y, 0.24 + w.y, e.y);
	hole = mix(hole, 0.42, smoothstep(0.4, 1.0, max(w.x, w.y)));    // too fine to see: a tint
	float band = step(0.98, at.y) + step(at.y, 0.03);
	ALPHA = clamp(1.0 - hole * (1.0 - band), 0.0, 1.0);
	ALBEDO = col * (0.8 + 0.25 * sin(at.x * 3.1 + at.y * 2.0) * 0.5 + 0.1);
	ROUGHNESS = 0.55;
	BACKLIGHT = col * 0.4;
}
