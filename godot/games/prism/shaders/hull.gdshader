shader_type spatial;
// Prism Breaker: the arena's metal: brushed, dark, seamed; it mirrors the lamps above and the floor below, and the balls light
// it as they go by. All worked out here, so that it looks the same whatever the renderer. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/prism/shaders/arena.gdshaderinc"
uniform vec3 metal = vec3(0.10, 0.115, 0.15);
uniform float rough = 0.35;
uniform float flash = 0.0;
instance uniform float hit = 0.0;
instance uniform float alone = 0.0;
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
	float brush = texture(t_detail, q * vec2(0.22, 4.2)).r - 0.5;
	float wear = texture(t_detail, q * 0.31 + 0.2).b;
	n = normalize(n + vec3(brush, 0.0, brush) * 0.10 * rough);
	vec3 r = reflect(v, n);
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	vec3 f = metal * (0.85 + 0.35 * wear + brush * 0.3) + (vec3(0.5) - metal * 0.5) * c * c * c * c * c;
	vec3 seen = r.y > 0.0 || alone > 0.5 ? env(r, 1.0 + rough * 4.0) * 1.6 : floor_at(wpos + r * (max(wpos.y, 0.0) / max(-r.y, 0.05))) * 1.2;
	vec3 col = f * (seen * 1.8 + env(n, 6.0) * 1.2 + 0.05);
	if (alone < 0.5) {
		for (int i = 0; i < 3; i++) {
			vec3 to = orbs[i].xyz + vec3(0.0, 0.25, 0.0) - wpos;
			float d2 = dot(to, to);
			vec3 l = to / sqrt(d2);
			float fall = orbs[i].w / (0.12 + d2 * 0.6);
			vec3 h = normalize(l - v);
			col += f * orb_col * fall * (max(dot(n, l), 0.0) * 1.2 + pow(max(dot(n, h), 0.0), mix(90.0, 14.0, rough)) * 3.0);
		}
		col += f * shed(wpos.xz) * 1.2 * max(n.y, 0.15);
	}
	col += metal * (hit + flash) * 2.0;
	ALBEDO = OUT(col);
}
