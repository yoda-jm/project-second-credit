shader_type spatial;
// Nightbite: the small bulbs that are eaten: lit, a filament in warm glass; out, clear glass with the sheet behind it.
// INSTANCE_CUSTOM.x: how lit. CC BY-SA 4.0.
render_mode unshaded, cull_back, depth_draw_always;
#include "res://games/nightbite/shaders/night.gdshaderinc"
uniform bool alone = false;         // one big globe: how lit comes from here
uniform float lit = 1.0;
varying vec3 wpos;
varying vec3 wnrm;
varying flat float on;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	on = alone ? lit : INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float ndv = clamp(dot(-v, n), 0.0, 1.0);
	vec3 r = reflect(v, n);
	float f = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);
	float wire = pow(ndv, alone ? 5.0 : 3.0);
	vec3 hot = WARM * WARM * (0.35 + 0.75 * ndv) * (alone ? 2.2 : 1.5) + vec3(1.0, 0.66, 0.3) * wire * (alone ? 4.0 : 3.4);
	vec3 shine = env(r, 1.0) * f * 1.5 + lights_in(wpos, r, 1.0) * f;
	ALBEDO = OUT(hot * on + shine);
	ALPHA = clamp(mix(0.1 + 0.75 * (1.0 - ndv) * (1.0 - ndv) + dot(shine, vec3(0.3)), 1.0, min(on * 1.6, 1.0)), 0.0, 1.0);
}
