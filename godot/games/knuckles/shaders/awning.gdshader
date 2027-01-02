shader_type spatial;
#include "wet.gdshaderinc"
// Wet canvas over a shop: a little of the window's light comes through it. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(0.3);
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(w.x, w.y + w.z) * 2.2; float k = dot(LIN(texture(t_col, p).rgb), vec3(0.33)) / 0.20, a = texture(t_clouds, p * 0.12).r;
	ALBEDO = OUT(colour * (0.55 + 0.35 * k) * (0.5 + 0.8 * a)); ROUGHNESS = 0.45; SPECULAR = 0.4;
	EMISSION = OUT(colour * vec3(1.0, 0.75, 0.5) * 0.10);
	NORMAL_MAP = texture(t_nrm, p).rgb; NORMAL_MAP_DEPTH = 0.6;
}
