shader_type spatial;
// Biosurge: what lies under the way: bridges, a lattice of lamps, and the hive's furnace at the bottom, each at its own depth (the
// line of sight is followed down to it), dim so that nothing there is taken for a danger. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 down(vec3 eye, vec3 v, float y) { return (eye + v * ((y - eye.y) / min(v.y, -0.02))).xz; }
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 v = normalize(wpos - eye);
	// the furnace
	vec2 p = down(eye, v, -24.0) * 0.16;
	vec2 q = p + 0.5 * vec2(sin(p.y * 1.3 + now * 0.2), cos(p.x * 1.1 - now * 0.16));
	float flow = texture(t_detail, q * 0.11 + vec2(0.0, now * 0.006)).b * 0.6 + texture(t_detail, q * 0.31 - vec2(now * 0.01, 0.0)).r * 0.4;
	float vein = pow(1.0 - abs(flow * 2.0 - 1.0), 7.0);
	vec3 col = mix(neon_a, neon_b, 0.5 + 0.5 * sin(p.x * 0.8 + p.y * 0.5)) * (0.014 + 0.15 * vein + 0.05 * smoothstep(0.5, 0.8, flow));
	// the lattice
	vec2 g = down(eye, v, -14.0);
	vec2 c = vec2(g.x / 1.9, g.y / 1.65);
	c.x += 0.5 * mod(floor(c.y), 2.0);
	vec2 id = floor(c);
	vec2 f = fract(c) - 0.5;
	float k = hash(id);
	float w = fwidth(c.x) + 0.02;
	float beam = max(smoothstep(0.04 + w, 0.03, abs(f.y)), smoothstep(0.04 + w, 0.03, abs(f.x)) * step(0.35, k));
	col = mix(col, vec3(0.012, 0.014, 0.022) + neon_a * 0.015, beam * 0.8);
	col += mix(neon_a, neon_b, step(0.5, fract(k * 5.0))) * exp(-dot(f, f) * 90.0) * step(0.55, k) * (0.20 + 0.16 * sin(now * 1.7 + k * 40.0));
	float run = fract(c.x * 0.09 + now * (0.10 + 0.08 * hash(vec2(id.y, 2.0))) * (mod(id.y, 2.0) < 1.0 ? 1.0 : -1.0) + hash(vec2(id.y, 5.0)));
	col += neon_b * smoothstep(0.05 + w, 0.02, abs(f.y)) * exp(-pow((run - 0.5) * 22.0, 2.0)) * 0.22;
	// the bridges
	vec2 b = down(eye, v, -6.0);
	float s = b.y / 9.0;
	float bk = hash(vec2(floor(s), 11.0));
	float mid = (fract(s) - 0.5 - (bk - 0.5) * 0.4) * 9.0 + (b.x - 8.0) * (fract(bk * 7.0) - 0.5) * 0.5;
	float wide = 0.35 + 0.35 * fract(bk * 3.0);
	float on = step(0.45, bk) * step(abs(mid), wide);
	vec3 deck = vec3(0.030, 0.034, 0.046) * (0.5 + texture(t_detail, b * 0.4).b) * (0.7 + 0.6 * step(0.5, fract(b.x * 0.8)));
	deck += neon_a * smoothstep(0.10, 0.03, abs(abs(mid) - wide + 0.08)) * 0.14;
	deck += neon_a * 0.45 * exp(-pow(length(vec2(fract(b.x * 0.4 + now * 0.25) - 0.5, mid * 0.4)) * 9.0, 2.0)) * 0.5;
	col = mix(col, deck, on);
	for (int i = 0; i < 8; i++) { col += lamp_cols[i] * lamps[i].w * 0.010 / (1.0 + dot(b - lamps[i].xz, b - lamps[i].xz) * 0.25); }
	ALBEDO = OUT(mix(col, mist() * 1.2, low * (1.0 - exp(-max(distance(wpos, eye) - 6.0, 0.0) * 0.05))));
}
