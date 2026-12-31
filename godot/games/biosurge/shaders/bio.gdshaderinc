// Biosurge: the light in the hive, shared by all that is seen, and where its walls stand.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#define ADD(c) (pow(max(c, vec3(0.0)), vec3(0.68)) * 0.65)
#else
#define OUT(c) (c)
#define ADD(c) (c)
#endif
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D walls : filter_linear, repeat_disable;        // per metre of the way: where the left wall ends, where the right begins
uniform float metres = 1.0;                                      // how many of them
uniform float now = 0.0;
uniform float low = 0.0;                                          // 1: the camera flies behind the craft: the air shows
uniform vec3 neon_a = vec3(0.03, 0.42, 1.0);
uniform vec3 neon_b = vec3(0.10, 1.0, 0.35);
uniform vec3 foe = vec3(1.0, 0.06, 0.50);
uniform vec3 orb = vec3(1.0, 0.36, 0.04);
uniform vec4 lamps[8];                                             // where, how strong
uniform vec3 lamp_cols[8];

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 edges(float z) { return texture(walls, vec2(-z / metres, 0.5)).rg; }

vec3 mist() { return neon_a * 0.020 + neon_b * 0.011 + vec3(0.001, 0.0015, 0.003); }

// the air: thicker further down, and with the way when we look along it
vec3 air(vec3 col, vec3 at, vec3 eye) {
	float deep = 1.0 - exp(min(at.y + 0.6, 0.0) * 0.115);
	float far = low * (1.0 - exp(-max(distance(at, eye) - 5.0, 0.0) * 0.042));
	return mix(col, mist() * mix(1.0, 1.5, low), max(deep, far));
}

vec3 env(vec3 r, float soft) {
	float k = 1.0 / soft;
	vec3 c = vec3(0.010, 0.012, 0.022);
	c += vec3(0.80, 0.90, 1.0) * exp(-pow((r.z + 0.45) * 5.0 * k, 2.0)) * smoothstep(-0.2, 0.6, r.y) * 0.9;
	c += neon_a * exp(-pow((r.x + 0.62) * 3.4 * k, 2.0)) * 0.9;
	c += neon_b * exp(-pow((r.x - 0.62) * 3.4 * k, 2.0)) * 0.75;
	return c * smoothstep(-0.6, 0.2, r.y);
}

vec3 lamplight(vec3 at, vec3 n, vec3 v, vec3 f, float gloss) {
	vec3 col = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (lamps[i].w <= 0.0) { continue; }
		vec3 to = lamps[i].xyz - at;
		float d2 = dot(to, to);
		float edge = 1.0 - d2 / 90.0;
		if (edge <= 0.0) { continue; }
		vec3 l = to / sqrt(d2 + 0.0001);
		col += f * lamp_cols[i] * lamps[i].w * edge * edge / (0.5 + d2 * 0.55) * (max(dot(n, l), 0.0) + pow(max(dot(n, normalize(l - v)), 0.0), gloss) * 2.5);
	}
	return col;
}
