shader_type spatial;
// Prism Breaker: the light a splinter sheds on the floor under it. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// the browser adds light to colours already made for the screen, where a full conversion would come out far too strong
#define OUT(c) (pow(max(c, vec3(0.0)), vec3(0.70)) * 0.60)
#else
#define OUT(c) (c)
#endif
uniform float close = 0.0;
varying flat vec4 tint;
void vertex() { tint = INSTANCE_CUSTOM; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	ALBEDO = OUT(tint.rgb * (0.04 + floor(tint.a) / 100.0 * 0.5) * exp(-r * 4.0) * smoothstep(1.0, 0.6, r) * mix(1.0, 0.16, close));
}
