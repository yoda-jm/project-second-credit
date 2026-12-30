shader_type spatial;
// Inkstorm: whatever is itself a light. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
uniform vec3 col = vec3(1.0);
uniform float power = 2.2;
uniform float neon = 0.0;
void fragment() {
	vec3 c = neon > 1.5 ? neon_b : neon > 0.5 ? neon_a : col;
	ALBEDO = OUT(mix(c, vec3(1.0), 0.08 + 0.2 * clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * power);
}
