shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// A ball of burning dust: a rough hot cloud that cools and thins (COLOR: its heat colour, alpha: how much is left).
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
varying vec3 op;
varying vec4 inst;
void vertex() {
	inst = COLOR;
	op = VERTEX;
	float a = textureLod(t_cloud, VERTEX.xy * 0.5 + MODEL_MATRIX[3].xy * 0.31 + TIME * 0.12, 0.0).r;
	float b = textureLod(t_cloud, VERTEX.zy * 0.7 + MODEL_MATRIX[3].yx * 0.23 - TIME * 0.1, 0.0).r;
	VERTEX += NORMAL * (a + b - 0.95) * 0.55;
}
void fragment() {
	float a = texture(t_cloud, op.xy * 0.45 + inst.a * 0.3 + TIME * 0.05).r;
	float b = texture(t_cloud, op.yz * 0.8 + 0.3 - TIME * 0.07).r;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = clamp(inst.a * 1.5 - 0.35 + (a - 0.5) * 1.5 + (b - 0.5) * 0.7 + (face - 0.6) * 0.5, 0.0, 1.0);
	float dense = smoothstep(0.05, 0.75, face + (a - 0.5) * 0.7) * smoothstep(0.0, 0.35, inst.a);
	vec3 fire = inst.rgb * (heat * heat * 5.0) + vec3(1.0, 0.85, 0.6) * pow(heat, 6.0) * 5.0;
	vec3 smoke = vec3(0.045, 0.04, 0.036) * (0.6 + a);
	ALBEDO = OUT((fire + smoke) * dense);
	ALPHA = dense * mix(0.55, 0.95, heat);
}
