shader_type spatial;
// A face out in the cold: a photographed skin (MakeHuman, CC0), pores close up, red cheeks and nose, light passing at the edges.
uniform sampler2D t_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
uniform float cold = 0.25;

void fragment() {
	vec3 c = texture(t_skin, UV).rgb;
	vec3 d = texture(t_detail, UV * 34.0).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.72);      // the scans are warm studio light
	ALBEDO = c * mix(vec3(1.0), vec3(1.06, 0.88, 0.86), cold) * (0.92 + 0.16 * d.r);
	ROUGHNESS = 0.6 + 0.22 * (d.g - 0.5);
	SPECULAR = 0.42;
	BACKLIGHT = vec3(0.09, 0.03, 0.02);
}
