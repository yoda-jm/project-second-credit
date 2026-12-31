shader_type spatial;
// Biosurge: air alight. kind 0: a soft round glow; 1: a spark, drawn out along its way; 2: a ring that opens (age 0..1); 3: a beam
// across UV.x; 4: a flame, its foot at UV.y 0. many = 1: colour and strength come with the instance. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
uniform vec3 col = vec3(1.0);
uniform float power = 1.0;
uniform int kind = 0;
uniform float many = 0.0;
uniform float age = 0.0;
varying flat vec4 own;
void vertex() { own = many > 0.5 ? INSTANCE_CUSTOM : vec4(col, power); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	float k = 0.0;
	float white = 0.0;
	if (kind == 0) {
		k = (exp(-r * 5.0) * 0.4 + exp(-r * 26.0) * 0.8) * smoothstep(1.0, 0.5, r);
	} else if (kind == 1) {
		k = exp(-p.x * p.x * 9.0) * smoothstep(1.0, 0.2, abs(p.y)) * 1.6;
		white = 0.35;
	} else if (kind == 2) {
		float d = sqrt(r);
		float at = 1.0 - pow(1.0 - age, 3.0);
		float x = (d - at * 0.94) / mix(0.10, 0.02, age);
		k = (exp(-x * x) + exp(-max(at * 0.94 - d, 0.0) * 7.0) * 0.18 * step(d, at * 0.94)) * (1.0 - age) * (1.0 - age);
	} else if (kind == 3) {
		k = exp(-p.x * p.x * 60.0) * 1.6 + exp(-p.x * p.x * 6.0) * 0.35 * smoothstep(1.0, 0.6, abs(p.x));
		k *= 0.85 + 0.15 * sin(UV.y * 60.0 + now * 50.0);
		white = 0.5 * exp(-p.x * p.x * 80.0);
	} else {
		float y = clamp(UV.y, 0.0, 1.0);
		float w = mix(0.75, 0.12, y);
		k = exp(-p.x * p.x / (w * w) * 3.0) * pow(1.0 - y, 1.4) * smoothstep(0.0, 0.06, y) * 1.7;
		white = 0.6 * exp(-p.x * p.x / (w * w) * 9.0) * (1.0 - y);
	}
	ALBEDO = ADD(mix(own.rgb, vec3(1.0), white) * k * own.a);
}
