shader_type spatial;
// Biosurge: whatever is itself a light. neon 1, 2: the hive's two colours; 3: its machines' heart; 4: what they shoot.
render_mode unshaded, shadows_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
uniform vec3 col = vec3(1.0);
uniform float power = 1.7;
uniform float neon = 0.0;
uniform float hot = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = neon > 3.5 ? orb : neon > 2.5 ? foe : neon > 1.5 ? neon_b : neon > 0.5 ? neon_a : col;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = OUT(air(mix(c, vec3(1.0), 0.05 + 0.22 * pow(face, 3.0) + hot * 0.5) * power, wpos, CAMERA_POSITION_WORLD));
}
