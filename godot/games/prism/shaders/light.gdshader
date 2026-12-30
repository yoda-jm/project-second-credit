shader_type spatial;
// Prism Breaker: whatever is itself a light. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define OUT(c) (c)
#endif
uniform vec3 col = vec3(1.0);
uniform float power = 2.0;
instance uniform float hit = 0.0;
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = OUT(mix(col, vec3(1.0), 0.18 + 0.25 * face) * power * (1.0 + hit * 3.0));
}
