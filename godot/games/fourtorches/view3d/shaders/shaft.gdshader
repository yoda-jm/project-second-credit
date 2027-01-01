shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// Light rising from the stairs: full in the middle of the shaft, gone at its sides and its top. Our own (CC BY-SA 4.0).
uniform float strength = 0.22;
uniform vec3 tint : source_color = vec3(0.4, 0.8, 1.0);

void fragment() {
	float middle = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float beam = 0.75 + 0.25 * sin(UV.x * 50.0 + TIME * 0.7) * sin(UV.x * 31.0 - TIME * 0.4);
	ALBEDO = tint * middle * beam * pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.5) * strength;
}
