shader_type spatial;
// Nova Wardens: a shield of solid light: one cell per pixel of the rules, glass with bright edges; a band of light runs through
// it, wounds glow where it was hit. INSTANCE_CUSTOM: how open it lies (r), how fresh the wound beside it (g), seed (b). CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform vec3 tone = vec3(0.03, 0.85, 0.42);
varying flat vec4 own;
varying vec3 lpos;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	own = INSTANCE_CUSTOM;
	lpos = VERTEX / 0.05;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 a = abs(wnrm);
	vec2 q = a.z > 0.5 ? lpos.xy : a.x > 0.5 ? lpos.zy : lpos.xz;
	vec2 e = 0.5 - abs(q);
	float w = fwidth(q.x) * 0.8;
	float line = 1.0 - smoothstep(0.03, 0.10 + w, min(e.x, e.y));
	float soft = smoothstep(0.42, 0.0, min(e.x, e.y));
	float band = exp(-pow((fract((wpos.y - 2.3) * 0.55 - TIME * 0.35) - 0.5) * 9.0, 2.0));
	float flick = 0.9 + 0.1 * sin(TIME * (3.0 + own.b * 5.0) + own.b * 60.0);
	vec3 c = tone * (0.11 + 0.10 * soft + line * 0.42 + own.r * (0.30 + line * 0.9)) * flick * (1.0 + band * 0.8);
	c += env(reflect(v, wnrm), 1.6) * 0.16;
	c += lamplight(wpos, vec3(0.0, 0.0, 1.0), v, tone * 0.5 + 0.1, 0.5);
	c += (vec3(1.0, 0.55, 0.16) + tone) * own.g * (0.7 + line * 1.5);
	ALBEDO = OUT(c);
}
