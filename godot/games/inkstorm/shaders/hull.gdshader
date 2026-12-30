shader_type spatial;
// Inkstorm: machined metal: the frame, the pen, the sparks. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
uniform vec3 metal = vec3(0.10, 0.115, 0.15);
uniform float rough = 0.35;
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 lpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = MODEL_NORMAL_MATRIX * NORMAL;
	lpos = VERTEX;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	vec3 a = abs(n);
	vec2 q = a.y > 0.6 ? lpos.xz : a.x > 0.6 ? lpos.zy : lpos.xy;
	float brush = texture(t_detail, q * vec2(0.45, 6.0)).r - 0.5;
	float wear = texture(t_detail, q * 0.6 + 0.2).b;
	n = normalize(n + vec3(brush, 0.0, brush) * 0.12 * rough);
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	vec3 f = metal * (0.80 + 0.45 * wear + brush * 0.3) + (vec3(0.5) - metal * 0.5) * pow(c, 5.0);
	vec3 col = f * (env(reflect(v, n), 1.0 + rough * 1.6) * 2.4 + env(n, 3.0) * 0.4 + 0.03);
	col += lamplight(wpos, n, v, f, mix(80.0, 12.0, rough));
	ALBEDO = OUT(col);
}
