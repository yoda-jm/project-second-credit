shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A fin: thin rays fanning out through a clear membrane, ragged at the edge, lit from behind. (CC BY-SA 4.0)

void fragment() {
	float ray = abs(fract(UV.x + 0.12 * sin(UV.y * 5.0 + UV.x)) - 0.5) * 2.0;
	float k = smoothstep(0.55, 0.95, ray);
	float split = smoothstep(0.8, 1.0, UV.y) * (1.0 - k);
	vec3 col = max(COLOR.rgb, vec3(0.0));
	ALBEDO = col * (0.7 + 0.5 * k);
	ALPHA = mix(0.95, 0.42 + 0.35 * k, smoothstep(0.0, 0.5, UV.y)) * (1.0 - split);
	BACKLIGHT = col * 0.6;
	ROUGHNESS = 0.3;
}
