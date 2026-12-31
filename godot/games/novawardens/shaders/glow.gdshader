shader_type spatial;
// Nova Wardens: air alight. kind 0: a soft round glow; 1: a spark, drawn out along its way (its colour with the instance);
// 2: a ring that opens (age 0..1); 3: a beam, brightest at its foot. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform vec3 col = vec3(1.0);
uniform float power = 1.0;
uniform int kind = 0;
uniform float many = 0.0;
instance uniform float age = 0.0;
varying flat vec4 own;
void vertex() { own = many > 0.5 ? INSTANCE_CUSTOM : vec4(col, power); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	float k = 0.0;
	if (kind == 0) {
		k = (exp(-r * 5.0) * 0.4 + exp(-r * 26.0) * 0.8) * smoothstep(1.0, 0.5, r);
	} else if (kind == 1) {
		k = exp(-p.x * p.x * 9.0) * smoothstep(1.0, 0.2, abs(p.y)) * 1.6;
	} else if (kind == 2) {
		float d = sqrt(r);
		float at = 1.0 - pow(1.0 - age, 3.0);
		float x = (d - at * 0.94) / mix(0.10, 0.02, age);
		k = (exp(-x * x) + exp(-max(at * 0.94 - d, 0.0) * 7.0) * 0.18 * step(d, at * 0.94)) * (1.0 - age) * (1.0 - age);
	} else {
		float w = mix(0.10, 1.0, 1.0 - UV.y);
		k = exp(-pow(p.x / w, 2.0) * 4.0) * pow(UV.y, 1.6) / (w * 3.0 + 0.4) * smoothstep(1.0, 0.8, abs(p.x));
	}
	ALBEDO = ADD(mix(own.rgb, vec3(1.0), kind == 1 ? 0.35 : 0.0) * k * own.a * (kind == 1 ? 1.0 : mix(1.0, 0.45, close)));
}
