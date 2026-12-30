shader_type spatial;
// Inkstorm: the pool: ink as black as oil and still as glass. It mirrors the city that stands at its edge (looked for step by step
// along the mirrored ray), draws up into quills round the storm, and a net of light sleeps in it. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float quills(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < 2; i++) {
		if (storms[i].z <= 0.0) { continue; }
		vec2 d = p - storms[i].xy;
		float r = length(d);
		if (r > 2.2) { continue; }
		vec2 q = d * 9.0 / (1.0 + r * 0.6);
		float hex = (cos(q.x) + cos(q.x * 0.5 + q.y * 0.866) + cos(q.x * 0.5 - q.y * 0.866) + 1.5) / 4.5;
		h += pow(hex, 3.0) * exp(-r * r * 1.3) * (0.10 + 0.03 * sin(now * 7.0 + r * 9.0)) * min(storms[i].z, 1.0);
		h += sin(r * 14.0 - now * 6.0) * exp(-r * 2.2) * 0.006;
	}
	return h;
}
void fragment() {
	vec2 p = wpos.xz;
	float e = 0.012;
	float h0 = quills(p);
	vec2 slope = vec2(quills(p + vec2(e, 0.0)) - h0, quills(p + vec2(0.0, e)) - h0) / e;
	vec2 slow = texture(t_detail, p * 0.055 + vec2(now * 0.006, -now * 0.004)).rb + texture(t_detail, p * 0.13 - vec2(now * 0.008, now * 0.003)).br - 1.0;
	vec3 n = normalize(vec3(-slope.x + slow.x * 0.030, 1.0, -slope.y + slow.y * 0.030));
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, n);
	r.y = max(r.y, 0.05);
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	float fres = 0.10 + 0.90 * pow(c, 5.0);
	vec3 seen = env(r, 1.4) * 0.16 * (0.4 + 0.6 * smoothstep(3.0, -5.0, p.y)) + env(r, 0.8) * clamp(length(slope) * 1.5, 0.0, 1.0);
	// the city in the mirror
	vec3 at = wpos + r * 0.02;
	float step_ = 0.075;
	for (int i = 0; i < 14; i++) {
		at += r * step_;
		step_ *= 1.09;
		vec2 g = (at.xz + HALF) * 10.0;
		if (g.x < 0.0 || g.y < 0.0 || g.x >= CELLS.x || g.y >= CELLS.y || at.y > 1.1) { break; }
		ivec2 cell = ivec2(g);
		float h = height_at(cell);
		if (h > at.y) {
			vec4 pl = texelFetch(plan, cell, 0);
			vec3 hue = fract(pl.g * 7.7) < 0.5 ? neon_a : neon_b;
			float lit = step(0.5, hash(floor(vec2((at.x + at.z) * 24.0, at.y * 22.0)) + pl.g * 91.0));
			seen = hue * (0.25 + 2.2 * smoothstep(0.05, 0.0, h - at.y)) + mix(vec3(1.0, 0.62, 0.30), vec3(0.6, 0.85, 1.0), step(0.6, pl.g)) * lit * 0.55;
			break;
		}
	}
	vec3 col = vec3(0.0025, 0.003, 0.006) + seen * fres * 1.7;
	col += lamplight(wpos, n, v, vec3(0.085), 70.0);
	// the net
	vec2 g = (p + HALF) * 10.0;
	vec2 q = abs(fract(g / 8.0 + 0.5) - 0.5) * 8.0;
	float w = fwidth(g.x);
	float near = 0.0;
	for (int i = 0; i < 2; i++) { near += storms[i].z / (0.5 + dot(p - storms[i].xy, p - storms[i].xy) * 2.0); }
	vec3 net = mix(neon_a, neon_b, smoothstep(-5.0, 5.0, p.x)) * (0.05 + 0.03 * sin(now * 0.7 + p.x * 0.6 + p.y)) + storm_col * min(near, 2.0) * 0.18;
	for (int i = 0; i < 2; i++) { net += lamp_cols[i] * lamps[i].w * 0.12 / (0.3 + dot(p - lamps[i].xz, p - lamps[i].xz) * 1.5); }
	col += net * (smoothstep(0.07 + w, 0.02, min(q.x, q.y)) + 3.5 * exp(-dot(q, q) * 7.0));
	ALBEDO = OUT(col);
}
