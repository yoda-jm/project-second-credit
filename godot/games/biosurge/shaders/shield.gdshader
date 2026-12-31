shader_type spatial;
// Biosurge: the shield: a skin of six-sided cells, bright at its edge. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
varying vec3 l;
void vertex() { l = VERTEX; }
void fragment() {
	float c = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 g = l.xz * 5.0;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 f = abs(fract(g) - 0.5);
	float cell = smoothstep(0.40, 0.48, max(f.x, f.y));
	float band = pow(0.5 + 0.5 * sin(l.z * 6.0 + now * 7.0), 8.0);
	ALBEDO = ADD(vec3(0.12, 0.75, 1.0) * (pow(c, 2.5) * 0.9 + cell * 0.10 + band * 0.12));
}
