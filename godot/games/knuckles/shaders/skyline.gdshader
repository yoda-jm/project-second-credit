shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
#include "wet.gdshaderinc"
// The lit town across the river: a photograph added to the night, its sky left out, fading before its edges. CC BY-SA 4.0.
uniform sampler2D t_town : source_color, filter_linear_mipmap_anisotropic;
uniform float strength = 1.0;
void fragment() {
	vec3 c = LIN(texture(t_town, UV).rgb);
	c = max(c - vec3(0.028, 0.028, 0.055), vec3(0.0));
	float e = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	ALBEDO = OUT(c * strength * e);
}
