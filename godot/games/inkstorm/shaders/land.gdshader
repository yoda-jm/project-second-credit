shader_type spatial;
// Inkstorm: the claimed land: one small tile of the map per cell, drawn many times; it rises out of the ink when its cell is
// claimed, low at the rim of the land and in full relief further in. First the engraving comes, then the colours run into it; the
// rim and the sides are gilt. COLOR.r = 1: a side, UV.y = 1: its foot. CC BY-SA 4.0.
render_mode cull_disabled;
#include "res://games/inkstorm/shaders/map.gdshaderinc"
uniform sampler2D state : filter_nearest, repeat_disable;               // a texel a cell: when claimed (-1: not), how high it may
uniform float now = 0.0;                                                  // stand, how high it might before (+10: a slow line), since when
uniform vec3 gilt : source_color = vec3(1.0, 0.76, 0.36);
varying vec3 wpos;
varying float side;
varying flat ivec2 cell;
varying flat float when;
varying flat float slow;
float spring(float s) { return s <= 0.0 ? 0.0 : 1.0 - exp(-6.0 * s) * cos(10.0 * s); }
vec4 at_cell(ivec2 c) { return texelFetch(state, clamp(c, ivec2(0), ivec2(127, 95)), 0); }
float cap_of(vec4 s) {
	float was = s.b > 5.0 ? s.b - 10.0 : s.b;
	return mix(was, s.g, smoothstep(0.0, 1.0, (now - s.a) / 0.9));
}
float cap_at(vec2 w) {
	vec2 p = (w + BOARD * 0.5) * 10.0 - 0.5;
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	return mix(mix(cap_of(at_cell(i)), cap_of(at_cell(i + ivec2(1, 0))), f.x), mix(cap_of(at_cell(i + ivec2(0, 1))), cap_of(at_cell(i + ivec2(1, 1))), f.x), f.y);
}
float top(vec2 w) {
	float h = relief(high(w));
	float c = cap_at(w);
	float d = h - c;                                                        // the lower of the two, without a crease
	return 0.5 * (h + c - sqrt(d * d + 0.0012)) + 0.012;
}
void vertex() {
	cell = ivec2(INSTANCE_ID % 128, INSTANCE_ID / 128);
	vec4 s = at_cell(cell);
	when = s.r;
	slow = s.b > 5.0 ? 1.0 : 0.0;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = when == -1.0 ? 0.0 : spring((now - when) / 0.9);
	side = COLOR.r;
	bool gone = up <= 0.0;
	if (side > 0.5 && !gone) {                                               // a side against land that stands: nobody sees it
		ivec2 o = cell + ivec2(round(NORMAL.xz));
		if (o.x >= 0 && o.y >= 0 && o.x < 128 && o.y < 96) {
			float then = texelFetch(state, o, 0).r;
			gone = then != -1.0 && now - then > 1.6 && now - when > 1.6;
		}
	}
	if (gone) {
		VERTEX = vec3(0.0, -0.4, 0.0);
	} else {
		float y = top(w.xz);
		VERTEX.y = UV.y > 0.5 ? -0.05 : y * up;
		if (side < 0.5) {
			const float e = 0.05;
			NORMAL = normalize(vec3(top(w.xz - vec2(e, 0.0)) - top(w.xz + vec2(e, 0.0)), 2.0 * e, top(w.xz - vec2(0.0, e)) - top(w.xz + vec2(0.0, e))));
		}
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
bool open(ivec2 o) {
	ivec2 c = cell + o;
	if (c.x < 0 || c.y < 0 || c.x > 127 || c.y > 95) { return false; }
	return at_cell(c).r == -1.0;
}
void fragment() {
	vec2 w = wpos.xz;
	vec3 s = slope(w);
	float age = when < -5.0 ? 9.0 : now - when;
	vec2 ink = engraved(w, s);
	float wash = smoothstep(0.35, 1.9, age);
	float rag = texture(t_detail, w * 0.9).b;
	vec3 col = tinted(w, s, 1.0, smoothstep(rag * 0.7, rag * 0.7 + 0.35, wash));
	float line = smoothstep(0.05, 0.7, age);
	vec3 inked = slow > 0.5 && ink.y < 0.5 ? vec3(0.75, 0.50, 0.16) : mix(vec3(0.105, 0.058, 0.032), vec3(0.42, 0.045, 0.02), ink.y);
	col = mix(col, inked, max(ink.x, ink.y) * line * 0.92);
	vec3 n = normalize(NORMAL);
	vec3 t = texture(t_paper_nrm, w * 0.9).rgb * 2.0 - 1.0;
	vec3 up = (VIEW_MATRIX * vec4(t.x * 0.35, 0.0, -t.y * 0.35, 0.0)).xyz;
	float metal = slow > 0.5 ? ink.x * line * 0.9 : 0.0;
	float rough = mix(0.82, 0.35, metal);
	vec3 glow = vec3(0.0);
	// the gilt rim where the land meets the ink
	vec2 f = (w + BOARD * 0.5) * 10.0 - vec2(cell);
	float d = 1.0;
	if (open(ivec2(-1, 0))) { d = min(d, f.x); }
	if (open(ivec2(1, 0))) { d = min(d, 1.0 - f.x); }
	if (open(ivec2(0, -1))) { d = min(d, f.y); }
	if (open(ivec2(0, 1))) { d = min(d, 1.0 - f.y); }
	if (open(ivec2(-1, -1))) { d = min(d, max(f.x, f.y)); }
	if (open(ivec2(1, -1))) { d = min(d, max(1.0 - f.x, f.y)); }
	if (open(ivec2(-1, 1))) { d = min(d, max(f.x, 1.0 - f.y)); }
	if (open(ivec2(1, 1))) { d = min(d, max(1.0 - f.x, 1.0 - f.y)); }
	float px = fwidth(w.x) * 10.0 * 0.7;
	float rim = max(side > 0.5 ? 1.0 : 0.0, smoothstep(0.42 + px, 0.42 - px, d));
	float score = smoothstep(0.42 + 0.10, 0.42, d) * (1.0 - rim);                       // it presses into the paper
	col *= 1.0 - 0.5 * score;
	float worn = texture(t_detail, w * 0.6).b;
	col = mix(col, gilt * (0.75 + 0.35 * worn), rim);
	metal = mix(metal, 1.0, rim);
	rough = mix(rough, 0.24 + 0.22 * worn, rim);
	glow += gilt * rim * 0.16;                                                            // seen in the dark too: it is the way to go
	// the wave that brings it up: wet gold at its front
	float front = smoothstep(0.0, 0.03, age) * exp(-max(age, 0.0) * 7.0);
	glow += gilt * front * 1.3 + vec3(1.0, 0.72, 0.36) * exp(-max(age, 0.0) * 2.2) * 0.06;
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	NORMAL = normalize(n + up * (1.0 - rim));
	EMISSION = glow;
}
