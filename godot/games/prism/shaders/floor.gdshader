shader_type spatial;
// Prism Breaker: the arena's floor: a sheet of black glass with a net of light in it, a mirror for all that stands on it. The
// first ball's light is followed through the bricks, so that their colours swing round over the floor with it. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/prism/shaders/arena.gdshaderinc"
uniform vec4 rail = vec4(0.0, 0.0, 1.0, 0.0);      // the paddle: x, z, half its length, 1 if there
uniform vec4 beams[8];               // bolts from the paddle: x, z, strength
uniform float danger = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 det = texture(t_detail, wpos.xz * 0.11).rgb;
	vec3 fine = texture(t_detail, wpos.zx * 0.43 + 0.2).rgb;
	vec3 n = normalize(vec3((fine.r - 0.5) * 0.004 + (det.b - 0.5) * 0.006, 1.0, (fine.b - 0.5) * 0.006));
	vec3 r = reflect(v, n);
	float f = 0.05 + 0.95 * pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 5.0);
	vec3 mirror = trace(wpos + vec3(0.0, 0.001, 0.0), r, 1.2, 10);
	vec3 lit = shed(wpos.xz) * 0.40;
	for (int i = 0; i < 3; i++) {
		if (orbs[i].w > 0.0) { lit += orb_light(wpos + vec3(0.0, 0.004, 0.0), i, i == 0 ? 14 : 6); }
	}
	vec3 body = vec3(0.105, 0.115, 0.135) * (0.85 + 0.3 * det.b);                          // it is not quite black: it takes some light
	vec3 col = body * (lit + 0.03) + net(wpos.xz, fwidth(wpos.x) * 0.6);
	if (rail.w > 0.5) {
		vec2 q = vec2(max(abs(wpos.x - rail.x) - rail.z + 0.2, 0.0), wpos.z - rail.y);
		col += neon_a * (0.30 * exp(-dot(q, q) * 9.0) + 0.05 * exp(-dot(q, q) * 1.2));       // it floats on its own light
	}
	for (int i = 0; i < 8; i++) {
		if (beams[i].z > 0.0) {
			vec2 o = wpos.xz - beams[i].xy;
			col += vec3(1.0, 0.10, 0.06) * exp(-dot(o * vec2(1.0, 0.45), o) * 7.0) * 0.5 * beams[i].z;
		}
	}
	float line = abs(wpos.z - 8.35);
	col += vec3(1.0, 0.04, 0.10) * (smoothstep(0.030, 0.012, line) * (0.5 + 2.0 * danger) + exp(-line * 5.0) * (0.03 + 0.5 * danger));
	col += mirror * (f * 3.2 + 0.05);
	ALBEDO = OUT(col);
}
