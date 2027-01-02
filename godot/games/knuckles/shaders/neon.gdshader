shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "wet.gdshaderinc"
// Gas in a glass tube: near white along its middle, its own colour at the edge. CC BY-SA 4.0.
uniform vec3 colour : source_color = vec3(1.0, 0.2, 0.5);
uniform float power = 3.0;
uniform float on = 1.0;
void fragment() {
	float k = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 c = mix(colour * colour * 0.5, mix(colour, vec3(1.0), 0.16), pow(k, 1.6)) * power;
	ALBEDO = OUT(c * mix(0.05, 1.0, on));
}
