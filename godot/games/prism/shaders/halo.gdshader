shader_type spatial;
// Prism Breaker: air alight: a soft round glow that faces us (by_way 0), or a trail drawn with its vertex colours (1). CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// the browser adds light to colours already made for the screen, where a full conversion would come out far too strong
#define OUT(c) (pow(max(c, vec3(0.0)), vec3(0.62)) * 0.75)
#else
#define OUT(c) (c)
#endif
uniform vec3 col = vec3(0.35, 0.75, 1.0);
uniform float power = 1.0;
uniform float by_way = 0.0;
void vertex() {
	if (by_way < 0.5) {
		mat4 m = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = m * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}
void fragment() {
	float k;
	if (by_way < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = dot(p, p);
		k = (exp(-r * 5.0) * 0.5 + exp(-r * 30.0)) * smoothstep(1.0, 0.5, r);
	} else {
		float x = abs(UV.x * 2.0 - 1.0);
		k = COLOR.a * (exp(-x * x * 5.0) - 0.0067);
	}
	ALBEDO = OUT(mix(col, vec3(1.0), by_way * 0.35 * k) * k * power);
}
