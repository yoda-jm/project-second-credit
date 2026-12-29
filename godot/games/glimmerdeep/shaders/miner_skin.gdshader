shader_type spatial;
// The miner's skin (MakeHuman's picture), weathered and smudged with earth.
uniform sampler2D t_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 c = texture(t_skin, UV).rgb;
	float a = texture(t_cloud, UV * 5.0).r;
	float b = texture(t_cloud, UV * 23.0).r;
	float pore = texture(t_cloud, UV * 61.0).r;
	c = mix(vec3(dot(c, vec3(0.33))), c, 0.8) * vec3(0.66, 0.53, 0.46) * (0.82 + 0.36 * pore);
	c = mix(c, vec3(0.09, 0.06, 0.04), smoothstep(0.42, 0.74, a * 0.75 + b * 0.35) * 0.78);
	ALBEDO = c;
	ROUGHNESS = mix(0.42, 0.78, b * 0.5 + pore * 0.5);
	SPECULAR = 0.42;
	SSS_STRENGTH = 0.12;
	NORMAL = normalize(NORMAL + vec3(b - 0.5, texture(t_cloud, UV * 23.0 + 0.5).r - 0.5, 0.0) * 0.22);
	BACKLIGHT = vec3(0.1, 0.025, 0.012);
}
