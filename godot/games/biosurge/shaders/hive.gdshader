shader_type spatial;
// Biosurge: the hive: columns of dark metal, six-sided, that stand where the way is not (they look it up in the walls' map), higher
// the further from it, and breathe. The same few thousand of them travel along with the camera. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
uniform vec4 shape = vec4(1.0, 0.35, 0.0, 1.0);                    // height, how wide the swells are, steps (0: none), how quick the pulse
varying vec3 wpos;
varying vec3 wnrm;
varying vec2 lpos;
varying flat vec4 own;                                            // seed, height, how far from the way, z
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 e = edges(at.z);
	vec2 e1 = edges(at.z - 0.6);
	vec2 e2 = edges(at.z + 0.6);
	float out_ = max(min(e.x, min(e1.x, e2.x)) - at.x, at.x - max(e.y, max(e1.y, e2.y)));
	vec2 id = floor(at.xz * 4.0 + 0.5);
	float seed = hash(id);
	float swell = 0.5 + 0.5 * sin(at.x * shape.y + sin(at.z * shape.y * 0.7) * 1.7) * cos(at.z * shape.y * 0.9 + at.x * 0.13);
	float h = 0.12 + shape.x * (smoothstep(0.4, 7.0, out_) * (0.6 + 2.1 * swell) + 0.55 * seed * smoothstep(0.6, 2.5, out_));
	if (shape.z > 0.0) { h = mix(h, floor(h * shape.z) / shape.z + 0.1, 0.9); }
	h += (0.10 + 0.10 * swell) * sin(now * 0.9 * shape.w + at.z * 0.42 + at.x * 0.25 + seed) * smoothstep(0.8, 3.0, out_);
	own = vec4(seed, h, out_, at.z);
	VERTEX.y = VERTEX.y > -0.5 ? VERTEX.y + h : -1.2;
	if (out_ < 0.95) { VERTEX = vec3(0.0, -30.0, 0.0); }
	lpos = VERTEX.xz;
	wpos = at + VERTEX;
	wnrm = NORMAL;
}
float hexa(vec2 p) {                                               // 0 in the middle, 1 at the edge
	p = abs(p);
	return max(p.x * 0.866 + p.y * 0.5, p.y) / 0.40;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	float seed = own.x;
	vec3 hue = hash(floor(vec2(wpos.x * 0.12, own.w * 0.07)) + 3.0) < 0.5 ? neon_a : neon_b;
	float wear = texture(t_detail, wpos.xz * 0.35).b;
	float brush = texture(t_detail, (lpos * mat2(vec2(cos(seed * 6.3), sin(seed * 6.3)), vec2(-sin(seed * 6.3), cos(seed * 6.3)))) * vec2(0.4, 5.0) + seed).r - 0.5;
	vec3 metal = mix(vec3(0.050, 0.058, 0.080), vec3(0.15, 0.165, 0.20), step(0.84, seed)) * (0.65 + 0.6 * wear);
	n = normalize(n + vec3((seed - 0.5) * 0.34 + brush * 0.12, 0.0, (fract(seed * 7.7) - 0.5) * 0.34 + brush * 0.10));
	vec3 col = metal * (env(reflect(v, n), 1.15) * 1.25 + env(n, 2.2) * 0.18 + 0.02);
	float pulse = pow(0.5 + 0.5 * sin(own.w * 0.35 + wpos.x * 0.10 * sin(own.w * 0.05) + now * 1.5 * shape.w), 10.0);
	if (wnrm.y > 0.9) {
		float x = hexa(lpos);
		float px = fwidth(x);
		float line = smoothstep(0.09 + px, 0.03, abs(x - 0.80));
		float kind = fract(seed * 13.7);
		col += hue * line * (0.035 + 0.16 * step(0.80, kind) + 0.75 * pulse * step(0.45, kind));
		if (kind > 0.93) {                                         // a lamp in it
			col += mix(hue, vec3(1.0), 0.15) * smoothstep(0.46 + px, 0.40, x) * (0.35 + 0.35 * sin(now * 2.0 + seed * 60.0) + pulse);
		} else if (kind > 0.80) {                                  // a grating
			col *= 0.45 + 0.75 * smoothstep(0.25, 0.4, abs(fract(lpos.x * 9.0) - 0.5));
			col += hue * 0.10 * smoothstep(0.7, 0.2, x);
		}
		col *= mix(1.0, 0.55, smoothstep(0.90, 1.0, x));
	} else {
		float down = own.y - wpos.y;
		col *= mix(1.0, 0.25, smoothstep(0.0, 0.9, down));
		col += hue * smoothstep(0.035, 0.01, abs(down - 0.16)) * (0.10 + 0.6 * pulse) * step(0.45, fract(seed * 13.7));
		col += mix(vec3(1.0, 0.62, 0.3), hue, 0.6) * step(0.80, hash(floor(vec2((wpos.x + wpos.z) * 5.0, wpos.y * 6.0)) + seed)) * low * 0.35;
	}
	col *= mix(1.0, 0.45, smoothstep(5.0, 13.0, own.z) * (1.0 - low));
	col += lamplight(wpos, n, v, metal * 1.5 + 0.02, 24.0);
	ALBEDO = OUT(air(col, wpos, CAMERA_POSITION_WORLD));
}
