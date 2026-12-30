shader_type spatial;
// Inkstorm: the storm's body: ink drawn up into quills by what burns in it, black chrome with its colour along every edge.
// CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
uniform float rage = 0.0;
varying vec3 wpos;
varying vec3 lpos;
varying float tip;
float field(vec3 p) {
	// quills on a net of directions that slides over the ball
	vec3 q = p * 5.2 + vec3(now * 0.9, now * 0.6, -now * 0.7);
	float a = sin(q.x) * sin(q.y) * sin(q.z) + 0.5 * sin(q.x * 1.7 + 1.0) * sin(q.y * 1.9) * sin(q.z * 1.6 + 2.0);
	return pow(clamp(abs(a) * 1.25, 0.0, 1.0), 1.6);
}
void vertex() {
	vec3 p = normalize(VERTEX);
	float h = field(p);
	tip = h;
	float beat = 0.05 * sin(now * 5.0 + p.y * 4.0);
	VERTEX = p * (0.27 + beat + h * (0.34 + 0.12 * rage)) * vec3(1.0, 0.75, 1.0);
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = cross(dFdx(wpos), dFdy(wpos));
	float big = length(n);
	n = big > 1e-12 ? n / big : -v;                                  // as it shrinks to nothing: no direction to be had
	n = dot(n, v) > 0.0 ? -n : n;
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	vec3 col = vec3(0.004) + env(reflect(v, n), 1.2) * (0.16 + 0.8 * pow(c, 4.0)) * 1.8;
	float deep = 1.0 - smoothstep(0.0, 0.16, tip);                    // the gaps between the quills, where it burns
	col += storm_col * (pow(c, 3.0) * 0.55 + deep * 0.55 + 0.02);
	col += mix(storm_col, vec3(1.0), 0.5) * pow(deep, 6.0) * 0.9;
	ALBEDO = OUT(col);
}
