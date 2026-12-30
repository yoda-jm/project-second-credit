shader_type spatial;
// Nova Wardens: whatever is itself a light. many = 1: its colour comes with the instance. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform vec3 col = vec3(1.0);
uniform float power = 2.0;
uniform float many = 0.0;
uniform float neon = 0.0;                                         // 1: the city's first colour, 2: its second
uniform float stands = 0.0;
varying flat vec4 own;
varying flat float up;
varying float high;
void vertex() { up = sign(determinant(mat3(MODEL_MATRIX))); high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; own = many > 0.5 ? INSTANCE_CUSTOM : vec4(0.0); }
void fragment() {
	if (stands > 0.5 && high * up < 0.0) { discard; }
	vec3 c = many > 0.5 ? own.rgb : neon > 1.5 ? neon_b : neon > 0.5 ? neon_a : col;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = OUT(mix(c, vec3(1.0), 0.06 + (many > 0.5 ? 0.10 : 0.22) * face) * power * (many > 0.5 ? mix(1.5, 0.9, close) : 1.0) * (1.0 + own.a * 2.5));
}
