shader_type spatial;
// Inkstorm: the line being drawn: a thread of plasma, white at heart (cold blue when drawn slowly), light running along it to the
// pen. UV.x is the distance along the line, UV.y the angle round it. The fuse leaves it dead behind (burnt: how far it has come); a
// broken line (break_c, break_r) is gone within break_r of break_c. CC BY-SA 4.0.
render_mode unshaded, cull_back, shadows_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define OUT(c) (c)
#endif
uniform float slow = 0.0;
uniform float length_ = 1.0;
uniform float burnt = -1.0;
uniform float break_c = 0.0;
uniform float break_r = -1.0;
void fragment() {
	float s = UV.x;
	if (break_r >= 0.0 && abs(s - break_c) < break_r) { discard; }
	vec3 base = mix(vec3(1.0, 0.50, 0.10), vec3(0.16, 0.55, 1.0), slow);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float flow = pow(0.5 + 0.5 * sin(s * 16.0 - TIME * 12.0), 8.0);
	float tip = smoothstep(length_ - 1.2, length_, s);
	vec3 col = base * (1.1 + flow * 1.2 + tip) + vec3(1.0) * pow(face, 4.0) * (0.9 + flow * 0.8 + tip * 1.2);
	if (burnt >= 0.0 && s < burnt) {
		float ember = exp(-(burnt - s) * 5.0);
		col = mix(vec3(0.02), vec3(3.0, 0.7, 0.10), ember);
	}
	ALBEDO = OUT(col);
}
