shader_type spatial;
// Tinplate Turbo: the dark under a car, deepest where its wheels touch. Ours (CC BY-SA 4.0).
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.5, 1.5);
	vec2 d = max(abs(p) - vec2(0.78, 0.26), 0.0);
	float under = 0.8 * exp(-dot(d, d) * 26.0);
	float w = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 c = vec2(i < 2 ? 0.6 : -0.58, i % 2 == 0 ? 0.42 : -0.42);
		vec2 q = (p - c) * vec2(4.2, 6.0);
		w = max(w, exp(-dot(q, q)));
	}
	vec2 rim = smoothstep(vec2(0.0), vec2(0.15), min(UV, 1.0 - UV));
	ALBEDO = vec3(1.0 - clamp(max(under, 0.94 * w), 0.0, 1.0) * rim.x * rim.y);
}
