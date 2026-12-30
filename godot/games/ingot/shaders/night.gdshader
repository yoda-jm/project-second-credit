shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The harbour town in the evening (a photograph). CC BY-SA 4.0.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#else
#define ART(c) (c)
#define LIN(c) (c)
#endif
uniform sampler2D t_sky : source_color, filter_linear_mipmap;
uniform float ahead = 0.0;       // slides the town along, so that its church stands behind the way out
uniform float power = 0.62;
void fragment() {      // the photograph above, the dark of the ground below it
	float v = UV.y * 2.0;
	vec3 c = LIN(textureLod(t_sky, vec2(1.0 - abs(1.0 - mod(UV.x * 74.0 / 28.76 + ahead, 2.0)), min(v, 0.998)), 0.0).rgb);
	ALBEDO = ART(mix(c, vec3(0.008, 0.009, 0.013), smoothstep(0.93, 0.998, v)) * power);
}
