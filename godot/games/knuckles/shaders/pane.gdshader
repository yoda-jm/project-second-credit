shader_type spatial;
#include "wet.gdshaderinc"
// A lit frosted panel, as in a shop door: brighter at its top, stained, its light uneven. CC BY-SA 4.0.
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(1.0, 0.8, 0.55);
uniform float power = 0.5;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(t_clouds, w.xy * vec2(0.4, 0.22)).r, b = texture(t_clouds, w.xy * 1.7).g;
	float k = smoothstep(0.2, 2.6, w.y) * (0.45 + 0.8 * a) * (0.75 + 0.35 * b);
	ALBEDO = OUT(colour * 0.12); ROUGHNESS = 0.4;
	EMISSION = OUT(colour * mix(vec3(1.0, 0.6, 0.3), vec3(1.0), k) * k * power);
}
