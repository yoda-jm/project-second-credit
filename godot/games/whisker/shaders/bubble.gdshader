shader_type spatial;
render_mode depth_draw_never, shadows_disabled, specular_schlick_ggx;
// An air bubble under water: nearly invisible in its middle, a bright silvery rim, a small highlight. (CC BY-SA 4.0)
void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.75, 0.92, 0.95);
	EMISSION = vec3(0.35, 0.6, 0.62) * pow(edge, 3.0);
	ALPHA = clamp(0.05 + 0.85 * pow(edge, 2.5) + 0.7 * smoothstep(0.93, 0.98, dot(NORMAL, normalize(vec3(-0.35, 0.6, 0.72)))), 0.0, 1.0);
	ROUGHNESS = 0.05;
}
