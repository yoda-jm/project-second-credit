shader_type spatial;
// The bobsled channel's ice: sprayed white-blue ice, glossy and hard, clearer and bluer where it is thick at the foot
// of the walls, milky in patches where it was re-sprayed; the runners' grooves polished along the floor and swept
// up the banks, and fine scratches along the run that dull the shine. UV: x across (metres from the centre along
// the surface, + right), y along the run (metres). COLOR.r: 1 on the floor, 0 up the walls.

uniform vec3 tint : source_color = vec3(0.70, 0.76, 0.82);
uniform vec3 deep : source_color = vec3(0.42, 0.56, 0.68);
uniform vec3 milk : source_color = vec3(0.83, 0.86, 0.895);
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_packed : filter_linear_mipmap_anisotropic, repeat_enable;

varying float floorw;

void vertex() {
	floorw = COLOR.r;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float broad = texture(t_cloud, vec2(u * 0.16, v * 0.021)).r;
	float drip = texture(t_cloud, vec2(v * 0.35, u * 0.05 + 0.4)).r;     // sprayed on, it ran down the walls
	vec3 grain = texture(t_packed, vec2(u, v) * 0.42).rgb;
	float cut = smoothstep(0.4, 0.85, texture(t_detail, vec2(v * 0.035, u * 0.55)).r) + 0.7 * smoothstep(0.45, 0.85, texture(t_detail, vec2(v * 0.09, u * 0.9) + 0.37).r);
	// the runners' grooves: two polished lanes 0.67 m apart on the floor, fanning out as they climb the walls
	float wander = texture(t_cloud, vec2(v * 0.009, 0.2)).r - 0.5;
	float lane = abs(abs(u - wander * 0.5) - 0.335 - (1.0 - floorw) * 0.4 * sin(v * 0.07 + u));
	float groove = smoothstep(0.10, 0.0, lane) * (0.55 + 0.45 * floorw);
	float frost = clamp(smoothstep(0.25, 0.8, broad * 0.6 + drip * (1.0 - floorw) * 0.5 + 0.15) + (grain.b - 0.5) * 0.5, 0.0, 1.0);
	vec3 col = mix(tint, milk, frost);
	col = mix(col, deep, (1.0 - smoothstep(0.0, 0.6, abs(abs(u) - 0.9))) * 0.35 * floorw);  // thick ice at the walls' foot
	col = mix(col, deep, groove * 0.4);
	cut = clamp(cut * (0.5 + 0.5 * floorw), 0.0, 1.0);
	col = mix(col, vec3(0.95), cut * 0.55);
	ALBEDO = col * 0.9;
	SPECULAR = 0.5;
	ROUGHNESS = clamp(0.12 + 0.3 * frost + 0.35 * cut - 0.12 * groove, 0.05, 1.0);
	NORMAL_MAP = vec3(grain.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.5 * (1.0 - groove * 0.7);
}
