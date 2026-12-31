shader_type spatial;
// Biosurge: machined metal. many = 1: a splinter, INSTANCE_CUSTOM: its colour, how hot it is. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
uniform vec3 metal = vec3(0.10, 0.115, 0.15);
uniform float rough = 0.35;
uniform float many = 0.0;
uniform float wild = 0.0;                                          // 1: a machine of the hive: darker, its colour along its edges
uniform float hot = 0.0;                                           // just hit
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 lpos;
varying vec3 lnrm;
varying flat vec4 own;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = MODEL_NORMAL_MATRIX * NORMAL;
	lpos = VERTEX;
	lnrm = NORMAL;
	own = many > 0.5 ? INSTANCE_CUSTOM : vec4(0.0);
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm + vec3(0.0, 1e-6, 0.0));
	vec3 a = abs(lnrm);
	vec2 q = a.y > 0.6 ? lpos.xz : a.x > 0.6 ? lpos.zy : lpos.xy;
	float brush = texture(t_detail, q * vec2(0.45, 6.0)).r - 0.5;
	float wear = texture(t_detail, q * 0.9 + 0.2).b;
	n = normalize(n + vec3(brush, 0.0, brush) * 0.12 * rough);
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	vec3 f = metal * mix(1.0, 0.35, many) * (0.80 + 0.45 * wear + brush * 0.3) + (vec3(0.5) - metal * 0.5) * pow(c, 5.0);
	vec3 col = f * (env(reflect(v, n), 1.0 + rough * 1.6) * mix(1.9, 2.3, wild) + env(n, 3.0) * mix(0.35, 0.20, wild) + 0.03);
	col += foe * wild * (0.030 + 0.75 * pow(c, 2.2));
	col += lamplight(wpos, n, v, f, mix(80.0, 12.0, rough));
	col += mix(own.rgb, vec3(1.0, 0.42, 0.10), 0.45) * own.a * (0.08 + 0.9 * pow(c, 1.5) + wear * 0.25);
	col += foe * hot * (0.15 + 0.6 * pow(c, 1.5));
	ALBEDO = OUT(air(col, wpos, CAMERA_POSITION_WORLD));
}
