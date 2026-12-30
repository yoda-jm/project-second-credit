shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define ART(c) (c)
#endif
// The body of the walls behind the laid bricks: crumbly lime mortar in front, coursed brickwork wherever a cut shows its
// sides, mapped by the world so that neighbours carry on. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 a = abs(wn);
	vec2 u = a.z > 0.5 ? wp.xy : a.x > 0.5 ? wp.zy : wp.xz;
	vec3 g = texture(t_clouds, u * 1.7).rgb;
	vec3 gg = texture(t_clouds, u * 5.1 + 0.3).rgb;
	vec3 big = texture(t_clouds, u * 0.11).rgb;
	vec3 lime = vec3(0.235, 0.205, 0.165) * (0.45 + 0.5 * g.g + 0.35 * gg.r) * (0.7 + 0.5 * big.g);
	vec3 br = LIN(texture(t_col, u * 0.62).rgb) * vec3(0.62, 0.55, 0.50) * (0.45 + 0.5 * big.g);
	vec3 t = texture(t_nrm, u * 0.62).rgb * 2.0 - 1.0;
	bool front = a.z > 0.5 && wp.z > 0.0;
	if (a.y > 0.5) { br *= wn.y > 0.0 ? vec3(0.85, 0.9, 0.95) : vec3(0.42, 0.46, 0.5); }
	if (wn.y > 0.5 && wp.z > -1.55) { br = lime * vec3(0.52, 0.47, 0.42); }          // between the paving: sand and dirt
	ALBEDO = ART(front ? lime : br);
	vec3 h = front ? vec3(gg.r - 0.5, texture(t_clouds, u * 5.1 + 0.8).r - 0.5, 0.0) * 0.9 : vec3(t.xy + vec2(0.15, 0.14), 0.0) * 0.8;
	vec3 wx = a.x > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), wy = a.y > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wx * h.x + wy * h.y, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
