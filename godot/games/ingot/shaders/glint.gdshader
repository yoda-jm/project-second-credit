shader_type spatial;
// The light a pile of gold throws about it, and the star that flashes on a corner of it. A square that faces us. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// the browser adds light to colours already made for the screen, where a full conversion would come out far too strong
#define ART(c) (pow(max(c, vec3(0.0)), vec3(0.80)) * 0.80)
#else
#define ART(c) (c)
#endif
varying flat float own;
void vertex() {
	own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].y * 0.61);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(1.0, 0.6, length(p));
	vec3 c = vec3(1.0, 0.50, 0.10) * exp(-dot(p, p) * 5.0) * 0.13;
	float t = fract(TIME * 0.38 + own);
	float on = smoothstep(0.52, 0.62, t) * smoothstep(0.80, 0.66, t);
	vec2 q = p - vec2(0.16, -0.10);                       // which corner
	float a = (t - 0.6) * 1.2;
	q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
	vec2 b = abs(q);
	float star = exp(-b.x * 7.0 - b.y * 75.0) + exp(-b.y * 7.0 - b.x * 75.0) + exp(-dot(q, q) * 240.0) * 1.3;
	c += vec3(1.0, 0.90, 0.62) * star * on * 2.6;
	ALBEDO = ART(c * edge);
}
