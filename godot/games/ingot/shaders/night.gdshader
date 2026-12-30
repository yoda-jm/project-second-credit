shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The evening sky over the town (a photograph). CC BY-SA 4.0.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#else
#define ART(c) (c)
#define LIN(c) (c)
#endif
uniform sampler2D t_sky : source_color, filter_linear_mipmap;
uniform float power = 0.5;
float rnd(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
// a row of houses x wide-ish steps along: returns how far p is above their roofs (negative inside), and the house's number
vec2 row(vec2 p, float wide, float low, float high, float seed) {
	float i = floor(p.x / wide), f = fract(p.x / wide) - 0.5;
	float h = low + (high - low) * rnd(i + seed);
	float roof = rnd(i * 3.1 + seed) > 0.45 ? (0.5 - abs(f)) * wide * 0.8 : 0.0;
	float stack = step(abs(f - 0.3 * sign(rnd(i + 4.0) - 0.5)), 0.05) * (wide * 0.55);
	return vec2(p.y - h - max(roof, stack), i + seed);
}
void fragment() {      // the photograph above, a town of dark roofs and lit windows along its foot
	vec2 u = vec2(abs(fract(UV.x * 0.8 + 0.12) * 2.0 - 1.0), UV.y * 2.0);
	vec3 c = LIN(textureLod(t_sky, vec2(clamp(u.x, 0.002, 0.998), min(u.y, 0.93)), 0.0).rgb);
	vec2 p = vec2(UV.x * 76.0, (0.5 - UV.y) * 80.0);          // metres-ish from the horizon
	c = mix(c, c * 1.25 + vec3(0.05, 0.028, 0.012), exp(-max(p.y, 0.0) * 0.28));
	vec3 dark[3] = {vec3(0.036, 0.036, 0.055), vec3(0.020, 0.021, 0.032), vec3(0.010, 0.011, 0.017)};
	float wide[3] = {1.1, 1.9, 3.1}, top[3] = {2.3, 1.7, 0.6}, base[3] = {1.0, 0.4, -1.4}, pane[3] = {0.16, 0.24, 0.36};
	for (int i = 0; i < 3; i++) {
		vec2 r = row(p + vec2(float(i) * 3.7, 0.0), wide[i], base[i], top[i], float(i) * 17.0);
		float aa = fwidth(p.y) * 0.8;
		float in_ = smoothstep(aa, -aa, r.x);
		vec2 g = (p + vec2(float(i) * 3.7, 0.0)) / vec2(pane[i], pane[i] * 1.5), q = fract(g), id = floor(g);
		float lit = step(0.90, rnd(id.x * 1.7 + id.y * 23.1 + r.y)) * step(0.25, q.x) * step(q.x, 0.75) * step(0.2, q.y) * step(q.y, 0.75) * step(r.x, -pane[i] * 1.2);
		vec3 glow = mix(vec3(1.0, 0.60, 0.25), vec3(1.0, 0.80, 0.52), rnd(id.x + id.y * 7.0)) * (0.5 + rnd(id.y + id.x * 3.0)) * 1.6;
		c = mix(c, dark[i] * (1.0 + 0.4 * rnd(r.y)) + glow * lit, in_);
	}
	ALBEDO = ART(c * power);
}
