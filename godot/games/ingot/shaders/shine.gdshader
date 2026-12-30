shader_type spatial;
// What makes the gold be seen across the vault: laid over a pile of ingots, a little of its own light, and now and then a
// gleam that runs over the bars. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// the browser adds light to colours already made for the screen, where a full conversion would come out far too strong
#define ART(c) (pow(max(c, vec3(0.0)), vec3(0.85)) * 0.75)
#else
#define ART(c) (c)
#endif
varying vec3 wp;
varying flat float own;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].y * 0.61);
}
void fragment() {
	float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y * 0.5 + 0.5;
	float along = (wp.x + wp.y * 0.6) * 1.1;
	float at = fract(TIME * 0.38 + own) * 5.0 - 1.0;
	float k = fract((along - own * 7.0) * 0.25) * 4.0 - at;
	float gleam = exp(-k * k * 60.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = ART(vec3(1.0, 0.50, 0.045) * (0.10 + 0.34 * up * up + 0.16 * rim) + vec3(1.0, 0.78, 0.30) * gleam * 1.3);
}
