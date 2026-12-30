// Inkstorm: what the ink, the city and the metal know of each other: where the city stands and how high, the storms, the lamps.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#define ADD(c) (pow(max(c, vec3(0.0)), vec3(0.68)) * 0.65)
#else
#define OUT(c) (c)
#define ADD(c) (c)
#endif
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D state : filter_nearest, repeat_disable;       // per cell: when claimed (-1: not), how high it may stand, how high it could before (+ 10: drawn slowly), since when
uniform sampler2D plan : filter_nearest, repeat_disable;        // per cell: how high its house is, seed, kind (0 house, 1 street along x, 2 along z, 3 crossing, 4 square)
uniform float now = 0.0;
uniform vec3 neon_a = vec3(0.03, 0.42, 1.0);
uniform vec3 neon_b = vec3(1.0, 0.06, 0.50);
uniform vec3 storm_col = vec3(0.50, 0.10, 1.0);
uniform vec4 storms[2];                                          // x, z, strength
uniform vec4 lamps[6];
uniform vec3 lamp_cols[6];
const vec2 CELLS = vec2(128.0, 96.0);
const vec2 HALF = vec2(6.4, 4.8);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float spring(float s) { return s <= 0.0 ? 0.0 : 1.0 - exp(-6.0 * s) * cos(10.0 * s); }

float height_at(ivec2 c) {
	vec4 s = texelFetch(state, c, 0);
	if (s.r < -0.5 && s.r > -1.5) { return 0.0; }
	float was = s.b > 5.0 ? s.b - 10.0 : s.b;
	float cap = mix(was, s.g, smoothstep(0.0, 1.0, (now - s.a) / 0.9));
	return spring((now - s.r) / 0.9) * min(texelFetch(plan, c, 0).r, cap);
}

vec3 env(vec3 r, float soft) {
	float k = 1.0 / soft;
	vec3 c = vec3(0.010, 0.012, 0.022);
	c += vec3(0.80, 0.90, 1.0) * exp(-pow((r.z + 0.35) * 6.0 * k, 2.0)) * smoothstep(0.0, 0.7, r.y) * 0.9;
	c += neon_a * exp(-pow((r.x + 0.65) * 3.6 * k, 2.0)) * 0.7;
	c += neon_b * exp(-pow((r.x - 0.65) * 3.6 * k, 2.0)) * 0.7;
	return c * smoothstep(-0.5, 0.2, r.y);
}

vec3 lamplight(vec3 at, vec3 n, vec3 v, vec3 f, float gloss) {
	vec3 col = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (lamps[i].w <= 0.0) { continue; }
		vec3 to = lamps[i].xyz - at;
		float d2 = dot(to, to);
		vec3 l = to / sqrt(d2 + 0.0001);
		col += f * lamp_cols[i] * lamps[i].w / (0.12 + d2 * 1.6) * (max(dot(n, l), 0.0) + pow(max(dot(n, normalize(l - v)), 0.0), gloss) * 3.0);
	}
	for (int i = 0; i < 2; i++) {
		if (storms[i].z <= 0.0) { continue; }
		vec3 to = vec3(storms[i].x, 0.45, storms[i].y) - at;
		float d2 = dot(to, to);
		vec3 l = to / sqrt(d2 + 0.0001);
		col += f * storm_col * storms[i].z / (0.25 + d2 * 1.2) * (max(dot(n, l), 0.0) + pow(max(dot(n, normalize(l - v)), 0.0), gloss) * 3.0);
	}
	return col;
}
