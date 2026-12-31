shader_type spatial;
// Biosurge: what stands beyond the hive when the camera is low: towers of the same metal, row behind row, shafts of light going up
// from them into a roof lost in the dark. On the inside of a drum that goes along. CC BY-SA 4.0.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
varying vec3 lpos;
void vertex() { lpos = VERTEX; }
void fragment() {
	float a = atan(lpos.x, -lpos.z) / 6.2831853 + 0.5;
	float y = lpos.y;
	vec3 haze = mix(neon_a, neon_b, 0.5 + 0.5 * sin(a * 6.2831853 * 2.0 + 1.2));
	vec3 col = haze * 0.075 * exp(-max(y, 0.0) * 0.09) + vec3(0.001, 0.002, 0.004);
	for (int k = 0; k < 4; k++) {
		float fk = float(k);
		float u = a * (120.0 - 22.0 * fk) + fk * 13.7;
		float id = floor(u);
		float f = fract(u);
		float r = hash(vec2(id, fk * 7.0 + 3.0));
		float shaft = step(0.86, r) * exp(-pow((f - 0.5) * 9.0, 2.0)) * smoothstep(50.0, 4.0, y);
		col += haze * shaft * 0.22 * (0.7 + 0.3 * sin(now * 1.3 + r * 60.0));
		float top = (2.0 + 15.0 * r * r) * (1.2 - 0.22 * fk);
		float in_ = 0.5 - abs(f - 0.5);
		float cut = 0.03 + 0.10 * step(top * 0.55, y) + 0.12 * step(top * 0.82, y);
		if (y < top && in_ > cut) {
			vec3 hue = fract(r * 7.0) < 0.5 ? neon_a : neon_b;
			float near = 0.25 + 0.25 * fk;
			col = mix(haze * 0.055, vec3(0.002, 0.003, 0.005), near);
			float bands = step(0.80, hash(vec2(floor(y * 1.6), id + fk * 31.0))) * step(0.25, fract(y * 1.6)) * step(0.3, fract(f * 12.0));
			col += mix(vec3(1.0, 0.62, 0.30), hue, 0.5) * bands * 0.30 * near;
			col += hue * smoothstep(0.02, 0.0, in_ - cut - 0.01) * 0.35 * near;
			col += hue * smoothstep(0.25, 0.05, top - y) * 0.6 * near;
		}
	}
	ALBEDO = OUT(mix(mist() * 1.2, col, smoothstep(-3.0, 1.5, y)));
}
