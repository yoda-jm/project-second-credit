shader_type spatial;
// Inkstorm: the city that rises where the ink is fenced off: one block for every cell of the board, those of one house alike.
// Edges of light on every roof, windows, streets with their traffic; the land's rim is a bright rail, which the pen and the
// sparks run on. What was drawn slowly is gilded. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
uniform sampler2D lots : filter_nearest, repeat_disable;         // per cell: its house: x, z, width, depth in cells
uniform float close = 0.0;                                        // 1: seen from low among the houses
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec4 lot;
varying flat vec4 own;                                            // seed, kind, height, slow
varying flat vec4 age;                                            // since claimed, rail
void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	ivec2 c = ivec2((at + HALF) * 10.0);
	float h = height_at(c);
	vec4 s = texelFetch(state, c, 0);
	vec4 pl = texelFetch(plan, c, 0);
	lot = texelFetch(lots, c, 0);
	own = vec4(pl.g, pl.b, h, s.b > 5.0 ? 1.0 : 0.0);
	age = vec4(now - s.r, 1.0 - smoothstep(0.095, 0.115, mix(s.b > 5.0 ? s.b - 10.0 : s.b, s.g, smoothstep(0.0, 1.0, (now - s.a) / 0.9))), 0.0, 0.0);
	VERTEX.y = (VERTEX.y + 0.5) * (h + 0.02) - 0.02;
	if (h <= 0.0005) { VERTEX = vec3(0.0, -0.5, 0.0); }
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 hue = fract(own.x * 7.7) < 0.5 ? neon_a : neon_b;
	hue = mix(hue, vec3(1.0, 0.52, 0.10), own.w * 0.85);
	vec2 g = (wpos.xz + HALF) * 10.0;
	vec2 in_lot = g - lot.xy;
	vec2 to_rim = min(in_lot, lot.zw - in_lot);                     // in cells
	float rim = min(to_rim.x, to_rim.y);
	float px = fwidth(g.x) + fwidth(g.y);
	float plate = texture(t_detail, wpos.xz * 0.9 + own.x).b;
	vec3 n = wnrm;
	vec3 col;
	vec3 metal = vec3(0.10, 0.115, 0.15) * (0.6 + 0.7 * plate);
	if (wnrm.y > 0.5) {
		float brush = texture(t_detail, wpos.xz * vec2(0.5, 4.0)).r - 0.5;
		n = normalize(vec3(brush * 0.07, 1.0, brush * 0.05));
		col = metal * (env(reflect(v, n), 1.6) * 1.7 + 0.03);
		if (own.y < 0.5) {                                            // a roof
			col += hue * (smoothstep(mix(0.20, 0.09, close) + px * 0.5, 0.05, abs(rim - mix(0.22, 0.10, close))) * mix(0.55, 0.9, close) + exp(-rim * 1.6) * 0.10);
			vec2 u = floor(in_lot * 1.0);
			float box = step(0.72, hash(u + own.x * 71.0)) * step(1.0, rim);
			vec2 f = abs(fract(in_lot) - 0.5);
			col = mix(col, metal * 2.4 * (0.4 + env(vec3(0.0, 1.0, -0.4), 2.0)), box * step(max(f.x, f.y), 0.34));
			float lamp = step(0.955, hash(u + own.x * 13.0));
			col += vec3(1.0, 0.10, 0.05) * lamp * exp(-dot(f, f) * 40.0) * (0.6 + 0.6 * sin(now * 3.0 + own.x * 40.0)) * 2.0;
		} else if (own.y < 3.5) {                                     // a street
			float across = own.y < 1.5 ? in_lot.y - lot.w * 0.5 : in_lot.x - lot.z * 0.5;
			float along = own.y < 1.5 ? wpos.x : wpos.z;
			float side = sign(across);
			float lane = exp(-pow((abs(across) - 0.26) / 0.11, 2.0));
			float run = along * side * 6.0 - now * (2.4 + 1.5 * fract(own.x * 9.0));
			float there = step(0.55, hash(vec2(floor(run), own.x * 57.0 + side)));
			float car = exp(-pow((fract(run) - 0.5) * 5.0, 2.0)) * there;
			col = metal * 0.25 + hue * 0.022;
			col += (side > 0.0 ? vec3(1.0, 0.85, 0.65) : vec3(1.0, 0.10, 0.05)) * lane * (0.06 + car * 1.5);
		} else {                                                      // a square: rings of light in its floor
			vec2 d = in_lot - lot.zw * 0.5;
			float r = length(d);
			col += hue * (smoothstep(0.16 + px * 0.4, 0.03, abs(fract(r * 0.5 - now * 0.10) - 0.5)) * 0.35 * exp(-r * 0.25) + exp(-r * r * 0.9) * 0.8);
		}
	} else {
		float u = abs(wnrm.x) > 0.5 ? in_lot.y : in_lot.x;
		float corner = abs(wnrm.x) > 0.5 ? to_rim.y : to_rim.x;
		vec2 w = vec2(u * 3.6, wpos.y * 42.0);
		vec2 id = floor(w);
		vec2 f = fract(w);
		float k = hash(id + own.x * 311.0 + wnrm.xz * 17.0);
		float pane = smoothstep(0.10, 0.24, f.x) * smoothstep(0.92, 0.78, f.x) * smoothstep(0.18, 0.32, f.y) * smoothstep(0.90, 0.76, f.y);
		float far = smoothstep(0.35, 0.9, max(fwidth(w.x), fwidth(w.y)));   // too small to be told apart: their mean
		float shine = mix(step(0.52, k) * pane * (0.25 + 0.75 * fract(k * 37.0)), 0.17, far);
		vec3 lamp = fract(own.x * 5.3) < 0.5 ? vec3(1.0, 0.60, 0.27) : mix(vec3(0.6, 0.85, 1.0), neon_a, 0.3);
		col = metal * (env(reflect(v, n), 1.8) * 1.4 + 0.02) * (1.0 + pane * (1.0 - far) * 1.5);
		col += lamp * shine * mix(0.55, 0.9, close);
		col += hue * smoothstep(mix(0.022, 0.010, close), 0.003, abs(own.z - wpos.y - 0.008)) * 0.9;
		col += hue * smoothstep(0.16, 0.03, corner) * 0.30;
		col *= mix(0.55, 1.0, smoothstep(0.0, 0.10, wpos.y));
	}
	if (age.y > 0.0) {                                               // the rail at the rim of the land
		vec3 rail = metal * 3.0 * (0.25 + env(reflect(v, n), 1.5)) + mix(neon_a, vec3(1.0), 0.25) * (wnrm.y > 0.5 ? 0.34 : 0.7 * smoothstep(0.03, 0.09, wpos.y));
		rail += mix(neon_a, vec3(1.0), 0.5) * pow(0.5 + 0.5 * sin((g.x + g.y) * 0.35 - now * 5.0), 18.0) * 0.7 * step(0.5, wnrm.y);
		col = mix(col, rail, age.y);
	}
	col += lamplight(wpos, n, v, metal * 1.6 + 0.02, 30.0);
	// as it comes up: white hot, then its own colour, then lights only
	float a = max(age.x, 0.0);
	col += (hue * 1.1 * exp(-a * 3.0) + vec3(1.0, 0.9, 0.75) * exp(-a * 11.0) * 0.8) * (wnrm.y > 0.5 ? 0.8 : 0.35 + 0.65 * smoothstep(0.0, 0.3, wpos.y));
	float away = length(wpos - CAMERA_POSITION_WORLD);
	col = mix(col, mix(neon_a, neon_b, 0.5 + 0.5 * sin(atan(v.x, -v.z) + 3.94)) * 0.10, close * (1.0 - exp(-max(away - 2.0, 0.0) * 0.11)));
	ALBEDO = OUT(col);
}
