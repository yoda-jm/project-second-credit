shader_type spatial;
// Nova Wardens: what flies between the towers: a head light, a tail light, on its lane. INSTANCE_CUSTOM: lane length, speed,
// start, tint. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
varying flat vec4 own;
void vertex() {
	own = INSTANCE_CUSTOM;
	float way = own.y > 0.0 ? 1.0 : -1.0;
	VERTEX.x = VERTEX.x * way + (fract(own.z + TIME * own.y / own.x) - 0.5) * own.x;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float head = exp(-(pow((p.x - 0.55) * 6.0, 2.0) + p.y * p.y * 9.0));
	float tail = exp(-(pow((p.x + 0.15) * 2.2, 2.0) + p.y * p.y * 20.0)) * 0.5;
	ALBEDO = ADD((vec3(1.0, 0.92, 0.8) * head + (own.w < 0.5 ? vec3(1.0, 0.12, 0.06) : neon_a) * tail) * 0.7);
}
