shader_type spatial;
// Inkstorm: what stands round the finished city: haze in its two colours, and row behind row of towers with their windows lit.
// On the inside of a drum. CC BY-SA 4.0.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
varying vec3 lpos;
void vertex() { lpos = VERTEX; }
void fragment() {
	vec3 d = normalize(lpos);
	float a = atan(d.x, -d.z) / 6.2831853 + 0.5;
	float y = lpos.y;
	vec3 haze = mix(neon_a, neon_b, 0.5 + 0.5 * sin(a * 6.2831853 + 0.8));
	vec3 col = haze * 0.16 * exp(-max(y, 0.0) * 0.42) + vec3(0.002, 0.003, 0.008);
	vec2 st = vec2(a * 420.0, y * 14.0);
	float star = hash(floor(st));
	col += vec3(0.8, 0.9, 1.0) * step(0.9965, star) * smoothstep(3.0, 7.0, y) * exp(-dot(fract(st) - 0.5, fract(st) - 0.5) * 14.0) * (0.5 + 0.4 * sin(now * 2.0 + star * 900.0));
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float u = a * (90.0 + 34.0 * (2.0 - fk)) + fk * 13.7;
		float id = floor(u);
		float r = hash(vec2(id, fk * 7.0 + 3.0));
		float top = (0.7 + 2.9 * r * r) * (1.15 - 0.22 * fk);
		float f = fract(u);
		if (y < top && f > 0.04 && f < 0.90 - 0.25 * step(top * 0.7, y)) {
			vec3 hue = r * 7.0 - floor(r * 7.0) < 0.5 ? neon_a : neon_b;
			float far = 0.34 + 0.33 * fk;
			vec2 w = vec2(f * 9.0, y * 11.0);
			vec2 q = abs(fract(w) - 0.5);
			float lit = step(0.66, hash(floor(w) + id * 3.1 + fk * 50.0)) * step(max(q.x * 1.3, q.y), 0.36);
			col = haze * 0.10 * (1.0 - far) + vec3(0.003, 0.004, 0.007);
			col += mix(vec3(1.0, 0.62, 0.30), vec3(0.5, 0.8, 1.0), step(0.5, fract(r * 13.0))) * lit * 0.42 * far;
			col += hue * smoothstep(0.07, 0.02, top - y) * 0.9 * far;
		}
	}
	ALBEDO = OUT(col);
}
