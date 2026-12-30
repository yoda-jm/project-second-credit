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
// A scanned thing, long in the building: dust on what looks up, its colours aged. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform float dust = 0.5;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 arm = texture(t_arm, UV).rgb;
	vec3 c = LIN(texture(t_col, UV).rgb) * LIN(tint);
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, saturation);
	vec3 g = texture(t_clouds, wp.xy * 0.7 + wp.z).rgb;
	float d = dust * (smoothstep(0.5, 0.95, wn.y) * (0.5 + 0.5 * g.g) + 0.22 * smoothstep(0.45, 0.8, g.g));
	ALBEDO = ART(mix(c, vec3(0.20, 0.175, 0.145), d));
	NORMAL_MAP = texture(t_nrm, UV).rgb;
	ROUGHNESS = mix(arm.g, 0.95, d);
	METALLIC = arm.b * (1.0 - d);
	SPECULAR = 0.4;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.4;
}
