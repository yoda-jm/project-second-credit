shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
// The soft darkness where a thing stands on the floor or hangs on a wall. (CC BY-SA 4.0)
uniform float strength = 0.6;
uniform float soft = 0.35;
void fragment() {
	vec2 d = min(UV, 1.0 - UV);
	float k = smoothstep(0.0, soft, d.x) * smoothstep(0.0, soft, d.y);
	ALBEDO = vec3(0.02, 0.013, 0.01);
	ALPHA = k * k * strength;
}
