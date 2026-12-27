shader_type spatial;
// The water round a ship: a dark line where her side stands in it, a broken lace of foam, more of it at her bow.
render_mode depth_draw_never, shadows_disabled, blend_mix;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec2 hull = vec2(0.2, 0.7);
uniform vec2 half_size = vec2(0.6, 1.2);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_size;
	float v = clamp(p.y / hull.y, -1.0, 1.0);
	float w = hull.x * (v > 0.0 ? pow(max(1.0 - v * v, 0.0), 0.6) : 1.0 - 0.25 * v * v);
	float d = max(abs(p.x) - w, abs(p.y) - hull.y);
	float torn = texture(cloud, p * 1.1 + vec2(0.0, -TIME * 0.06)).r * 0.6 + texture(cloud, p * 3.1 + TIME * 0.04).r * 0.4;
	float near = smoothstep(0.13, 0.0, d);
	float foam = near * smoothstep(0.46, 0.66, torn + near * 0.06) * mix(0.35, 1.0, smoothstep(-0.2, 0.9, v));
	float dark = smoothstep(0.12, 0.0, d) * 0.65;
	ALBEDO = mix(vec3(0.01, 0.035, 0.04), vec3(0.62, 0.66, 0.65), clamp(foam * 1.4, 0.0, 1.0));
	ALPHA = max(foam * 0.6, dark);
	ROUGHNESS = 0.4;
}
