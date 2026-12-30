shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// Skin (MakeHuman's picture): pores, a day's beard and the red of nose, ears and knuckles (UV2, from the model). CC BY-SA 4.0.
uniform sampler2D t_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 c = LIN(texture(t_skin, UV).rgb);
	float a = texture(t_cloud, UV * 7.0).g, b = texture(t_cloud, UV * 26.0).g;
	vec2 q = UV * 42.0;
	float pore = texture(t_cloud, q).r, px = texture(t_cloud, q + vec2(0.0022, 0.0)).r - pore, py = texture(t_cloud, q + vec2(0.0, 0.0022)).r - pore;
	c = mix(vec3(dot(c, vec3(0.33))), c, 0.9) * vec3(0.66, 0.54, 0.47) * (0.80 + 0.22 * pore + 0.20 * a);
	c = mix(c, c * vec3(1.10, 0.66, 0.58), UV2.y * 0.55);
	float hair = smoothstep(0.35, 0.8, texture(t_cloud, UV * vec2(95.0, 60.0)).r);
	c = mix(c, c * vec3(0.42, 0.42, 0.45), UV2.x * (0.35 + 0.45 * hair));
	c *= 1.0 - 0.25 * smoothstep(0.55, 0.9, b * 0.5 + a * 0.5);
	ALBEDO = OUT(c);
	ROUGHNESS = clamp(0.46 + 0.22 * pore - 0.12 * UV2.y + 0.15 * UV2.x, 0.3, 0.9);
	SPECULAR = 0.45;
	SSS_STRENGTH = 0.12;
	NORMAL = normalize(NORMAL + vec3(px, py, 0.0) * 0.55);
}
