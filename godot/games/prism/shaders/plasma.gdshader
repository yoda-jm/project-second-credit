shader_type spatial;
// Prism Breaker: the ball: a bead of plasma, white in the middle, with threads of blue that crawl over it. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define OUT(c) (c)
#endif
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
uniform vec3 tone = vec3(0.35, 0.75, 1.0);
varying vec3 lpos;
void vertex() { lpos = normalize(VERTEX); }
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float a = texture(t_detail, lpos.xy * 0.42 + vec2(TIME * 0.11, lpos.z * 0.3)).b;
	float b = texture(t_detail, lpos.zx * 0.55 - vec2(lpos.y * 0.2, TIME * 0.16)).b;
	float thread = exp(-pow((a - b) / 0.055, 2.0));
	vec3 c = tone * (0.55 + 1.3 * pow(1.0 - face, 1.5)) + vec3(1.0) * thread * 2.4 + vec3(1.0) * pow(face, 3.0) * 1.5;
	ALBEDO = OUT(c * 1.4);
}
