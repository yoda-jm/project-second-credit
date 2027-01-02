shader_type spatial;
#include "wet.gdshaderinc"
// Road paint, worn through by tyres, wet. CC BY-SA 4.0.
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(0.6);
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(t_clouds, w.xz * 0.5).r, b = texture(t_clouds, w.xz * 3.1).g;
	if (a * 0.45 + b * 0.55 < 0.47) discard;
	ALBEDO = OUT(colour * (0.25 + 0.5 * b)); ROUGHNESS = 0.22; SPECULAR = 0.5;
}
