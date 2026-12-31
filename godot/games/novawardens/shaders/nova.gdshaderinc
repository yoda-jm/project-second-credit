// Nova Wardens: the light over the arena, shared by all that is seen: the night and the city as metal mirrors them, and the lamps that
// pass (the shot, the bombs, what blows up).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#define ADD(c) (pow(max(c, vec3(0.0)), vec3(0.68)) * 0.65)
#else
#define OUT(c) (c)
#define ADD(c) (c)
#endif
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 neon_a = vec3(0.05, 0.55, 1.0);
uniform vec3 neon_b = vec3(1.0, 0.08, 0.55);
uniform vec4 lamps[6];                                            // where, how strong
uniform vec3 lamp_cols[6];
uniform float alarm = 0.0;
uniform float close = 0.0;                                         // 1: the camera is beside a machine: more metal, less glare

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 rim_light() { return mix(neon_a * 0.055 + neon_b * 0.060 + vec3(0.014, 0.010, 0.014), vec3(0.20, 0.012, 0.010), alarm * 0.7); }

// What metal sees in a direction: a long cold softbox above and before it, the city's glow along the horizon, a on the left and
// b on the right, the water's dark below.
vec3 env(vec3 r, float soft) {
	float k = 1.0 / soft;
	vec3 c = vec3(0.012, 0.015, 0.028);
	c += vec3(0.80, 0.90, 1.0) * exp(-pow((r.y - 0.62) * 7.0 * k, 2.0)) * smoothstep(-0.7, 0.5, r.z) * 1.1;
	c += neon_a * exp(-pow((r.x + 0.75) * 3.4 * k, 2.0)) * 0.85 * smoothstep(-0.8, 0.4, r.y + 0.4);
	c += neon_b * exp(-pow((r.x - 0.75) * 3.4 * k, 2.0)) * 0.85 * smoothstep(-0.8, 0.4, r.y + 0.4);
	c += rim_light() * exp(-abs(r.y) * 5.0 * k) * 1.5;
	c *= mix(0.25, 1.0, smoothstep(-0.55, 0.05, r.y));
	return c;
}

vec3 lamplight(vec3 at, vec3 n, vec3 v, vec3 f, float rough) {
	vec3 col = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (lamps[i].w <= 0.0) { continue; }
		vec3 to = lamps[i].xyz + vec3(0.0, 0.0, 0.30) - at;
		float d2 = dot(to, to);
		vec3 l = to / sqrt(d2 + 0.0001);
		float fall = lamps[i].w / (0.10 + d2 * 1.4);
		col += f * lamp_cols[i] * fall * (max(dot(n, l), 0.0) + pow(max(dot(n, normalize(l - v)), 0.0), mix(80.0, 12.0, rough)) * 2.5);
	}
	return col;
}
