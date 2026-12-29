shader_type spatial;
// Prism Breaker: a splinter of glass: the stone seen through it, bent and coloured, and hard glints. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/prism/shaders/bench.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec3 tint;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tint = INSTANCE_CUSTOM.rgb;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.05 + 0.95 * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 lit = window(wpos) * mix(vec3(1.0), through(wpos), 0.8);
	vec3 col = (r.y > 0.0 ? env(r, 0.0) : floor_at(wpos + r * (wpos.y / max(-r.y, 0.05)))) * f;
	vec3 d = refract(v, n, 1.0 / 1.52);
	// inside, two more walls: facets of its own, some of which throw the light back
	vec3 cut = floor(n * 2.7 + 0.5);
	vec3 m = normalize(vec3(sin(cut.x * 5.1 + cut.z * 2.3 + tint.r * 9.0), 0.7, cos(cut.y * 3.7 + cut.x + tint.b * 7.0)));
	vec3 e = reflect(d, m);
	vec3 g = refract(d, vec3(0.0, 1.0, 0.0) * sign(-d.y) , 1.35);
	if (dot(g, g) < 0.1) { g = e; }
	float thick = clamp(1.3 * ndv + 0.25 * sin(dot(cut, vec3(3.1, 1.7, 2.3))), 0.15, 1.4);
	vec3 q = wpos + g * (wpos.y / max(-g.y, 0.25));
	vec3 under = floor_at(vec3(q.x, 0.0, q.z)) * pow(tint, vec3(0.25 + 0.55 * thick));
	vec3 thrown = pow(tint, vec3(0.5 + 0.8 * thick)) * (e.y > 0.0 ? env(e, 0.0) * 1.5 + sun_col * lit * pow(max(dot(e, sun_dir), 0.0), 12.0) : floor_at(wpos + e * (wpos.y / max(-e.y, 0.2))) * 0.35);
	float inner = smoothstep(0.35, 0.75, fract(sin(dot(cut, vec3(12.9, 78.2, 37.7))) * 43.7));
	col += (1.0 - f) * mix(under, thrown, inner * 0.85);
	col += sun_col * lit * pow(max(dot(r, sun_dir), 0.0), 260.0) * 5.0;
	ALBEDO = OUT(col);
}
