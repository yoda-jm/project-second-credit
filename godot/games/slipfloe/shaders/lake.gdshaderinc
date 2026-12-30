// Slipfloe: what the lake, its ice blocks and the snow share. The blocks are written on a small map (view3d/floe_view_3d.gd), so any
// surface can work out what the sun brings through the ice, and any ray what it meets. World: a cell is 1 x 1, cell (x, y) stands at
// (x - 6, 0, y - 7); y up, the lake's face at y = 0. Colours are linear light. CC BY-SA 4.0.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define ART(c) (c)
#endif
uniform sampler2D t_map : hint_default_black, filter_nearest, repeat_disable;     // a texel a cell: its seed, lantern, creature, there or not
uniform sampler2D t_trail : hint_default_black, filter_linear, repeat_disable;    // what has been swept off the lake: 1 bare; and prints
uniform sampler2D t_env : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_ice : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float env_energy = 1.0;
uniform float env_turn = 0.0;
uniform vec3 sun_dir = vec3(-0.5, 0.5, -0.7);        // towards it
uniform vec3 sun_col = vec3(4.0, 3.2, 2.2);          // its light on a surface that faces it
uniform vec3 sky_col = vec3(0.30, 0.40, 0.55);       // what comes from all round
uniform vec4 movers[4];                              // blocks on their way: x, z, seed, 1 there (2 a lantern, 3 a creature)
uniform vec4 lamps[8];                               // flames: where, and how strong
uniform float calm = 0.0;                             // 1 in play: a plain dark floor and pale blocks, so that all is read at a glance; 0 in close-ups
uniform vec4 hero = vec4(0.0);                       // the otter: x, z, how strong the light round it
const float HIGH = 0.9;
const float HALF = 0.475;
const vec3 FLAME = vec3(1.0, 0.42, 0.10);
const vec3 DEEP = vec3(0.46, 0.82, 0.87);            // what a metre of ice leaves of white

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec3 env(vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + 0.5 + env_turn, acos(clamp(d.y, -1.0, 1.0)) / 3.14159265);
	vec3 c = min(textureLod(t_env, uv, lod).rgb, vec3(9.0)) * env_energy;
	return mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * sky_col / dot(sky_col, vec3(0.3, 0.5, 0.2)), 0.65);      // the open sky above, more than the far wood
}

vec4 cell_at(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x > 12 || c.y > 14) { return vec4(0.0); }
	return texelFetch(t_map, c, 0);
}
vec2 grid(vec2 p) { return p + vec2(6.5, 7.5); }
vec2 centre(ivec2 c) { return vec2(c) - vec2(6.0, 7.0); }

vec2 block(vec3 o, vec3 inv, vec2 m, out vec3 face) {
	vec3 a = (vec3(m.x - HALF, 0.0, m.y - HALF) - o) * inv;
	vec3 b = (vec3(m.x + HALF, HIGH, m.y + HALF) - o) * inv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t0 = max(lo.x, max(lo.y, lo.z));
	face = vec3(t0 == lo.x ? 1.0 : 0.0, t0 == lo.y ? 1.0 : 0.0, t0 == lo.z ? 1.0 : 0.0);
	return vec2(t0, min(hi.x, min(hi.y, hi.z)));
}

// What one block leaves of the sun on its way to p.
vec3 ice_shade(vec3 p, vec2 h, float seed) {
	float a = max(h.x, 0.0);
	float len = h.y - a;
	if (len <= 0.0) { return vec3(1.0); }
	vec3 q = p + sun_dir * a;
	vec3 e = p + sun_dir * h.y;
	vec2 k = q.xz * vec2(1.3, 0.8) + q.y * vec2(0.5, 0.9) + seed * 7.0;
	float wave = texture(t_detail, k * 0.13).b + texture(t_detail, k * 0.31 + 0.3).b * 0.5 - 0.75;
	float thread = exp(-wave * wave * 420.0) * 0.8;                                      // light gathered by its waves
	float top = e.y > HIGH - 0.01 ? 0.75 : 1.0;
	float rim = smoothstep(0.0, 0.22, len);
	return pow(DEEP, vec3(len * 0.9)) * mix(0.80, (0.56 + thread) * top, rim);
}

vec3 through(vec3 p) {
	vec3 inv = 1.0 / sun_dir;
	vec3 tr = vec3(1.0);
	vec3 f;
	for (int i = 0; i < 4; i++) {
		if (movers[i].w > 0.5) { tr *= ice_shade(p, block(p, inv, movers[i].xy, f), movers[i].z); }
	}
	vec2 g = grid(p.xz);
	if (g.x < -2.5 || g.y < -2.5 || g.x > 15.5 || g.y > 17.5) { return tr; }
	vec2 st = sign(sun_dir.xz);
	vec2 inv2 = 1.0 / max(abs(sun_dir.xz), vec2(1e-5));
	vec2 side = (st * (floor(g) - g + 0.5) + 0.5) * inv2;
	ivec2 c = ivec2(floor(g));
	float t = 0.0;
	for (int i = 0; i < 6; i++) {
		if (p.y + sun_dir.y * t > HIGH) { break; }
		vec4 m = cell_at(c);
		if (m.a > 0.5) { tr *= ice_shade(p, block(p, inv, centre(c), f), m.r); }
		if (side.x < side.y) { t = side.x; side.x += inv2.x; c.x += int(st.x); } else { t = side.y; side.y += inv2.y; c.y += int(st.y); }
	}
	return tr;
}

vec3 warm(vec3 p, vec3 n) {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (lamps[i].w > 0.0) {
			vec3 d = lamps[i].xyz - p;
			float q = dot(d, d);
			s += FLAME * lamps[i].w * (0.35 + 0.65 * max(dot(n, d) / sqrt(q), 0.0)) / (0.12 + q) * smoothstep(12.0, 4.0, q);
		}
	}
	return s;
}

// How much sky the blocks round a point hide from the lake.
float nook(vec3 p) {
	ivec2 c = ivec2(floor(grid(p.xz)));
	float a = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 k = c + ivec2(x, y);
			if (cell_at(k).a > 0.5) {
				vec2 q = max(abs(p.xz - centre(k)) - HALF, vec2(0.0));
				a *= 1.0 - 0.30 * exp(-dot(q, q) * 9.0) - 0.25 * exp(-dot(q, q) * 160.0);
			}
		}
	}
	return a;
}

// Inside the banks, where the game is played.
float arena(vec2 p) { return calm * smoothstep(0.1, -0.5, max(abs(p.x) - 6.5, abs(p.y) - 7.5)); }

// Loose snow on the bare lake: 0 none, 1 thick. more: how much there is round here.
float dusting(vec2 p, float more) {
	float big = texture(t_detail, p * vec2(0.052, 0.031) + 0.17).b;
	float mid = texture(t_detail, p * vec2(0.19, 0.085) + 0.4).b;
	float fine = texture(t_detail, p * 0.71).b;
	float s = big * 0.55 + mid * 0.35 + fine * 0.22 - 0.84 + more;
	vec2 uv = (p + vec2(6.5, 7.5)) / vec2(13.0, 15.0);
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) { s -= texture(t_trail, uv).r * (0.45 + 0.3 * fine); }
	s -= 0.30 * arena(p);
	return smoothstep(-0.02, 0.30, s + 0.06 * (texture(t_detail, p * 2.3).g - 0.5));
}

// The lake's own ice: dark water under it, white cracks at more than one depth.
vec3 lake_ice(vec2 p, vec3 v) {
	vec2 slip = v.xz / max(-v.y, 0.25);
	vec3 a = LIN(texture(t_ice, p * 0.115).rgb);
	vec3 b = LIN(texture(t_ice, (p + slip * 0.16).yx * 0.083 + 0.37).rgb);
	vec3 c = LIN(texture(t_ice, (p + slip * 0.42) * 0.051 + 0.71).rgb);
	vec3 s = a * vec3(0.40, 0.54, 0.62) + max(b - 0.05, vec3(0.0)) * vec3(0.42, 0.78, 0.92) + max(c - 0.06, vec3(0.0)) * vec3(0.20, 0.55, 0.70);
	float big = textureLod(t_detail, p * 0.021 + 0.6, 3.0).b;                                   // clear black ice here, cloudy there
	s = mix(vec3(dot(s, vec3(0.3, 0.5, 0.2))) * vec3(0.9, 1.0, 1.08), s, 0.62) * mix(0.40, 1.15, smoothstep(0.15, 0.85, big));
	vec2 q = p + (textureLod(t_detail, p * 0.035, 5.0).br - 0.5) * 3.0;                              // long cracks, from shore to shore, that go down
	for (int i = 0; i < 3; i++) {
		vec2 a1 = vec2(cos(float(i) * 2.2 + 0.5), sin(float(i) * 2.2 + 0.5));
		float k = dot(q, a1) / 7.3 + float(i) * 0.31;
		float l = abs(fract(k) - 0.5) * 7.3;
		float dp = dot(slip, a1) * 0.30;
		float along = dot(q, vec2(-a1.y, a1.x));
		float rough = texture(t_detail, vec2(along * 0.35, k)).b;
		s += vec3(0.42, 0.55, 0.60) * smoothstep(0.030 * rough, 0.004, l) * rough;
		float sheet = clamp((fract(k) - 0.5) * 7.3 / (abs(dp) < 0.01 ? 0.01 : dp), -1.0, 1.0);
		s += vec3(0.10, 0.19, 0.22) * step(0.0, sheet) * (1.0 - sheet) * smoothstep(0.4, 0.75, texture(t_detail, vec2(along * 0.5, sheet * 0.3)).b);
	}
	s = s * 0.62 + vec3(0.003, 0.008, 0.012);
	return mix(s, s * 0.30 + vec3(0.006, 0.026, 0.036), 0.85 * arena(p));
}

vec3 lake_light(vec3 p) { return sun_col * sun_dir.y * through(p) + sky_col * nook(p) + warm(p, vec3(0.0, 1.0, 0.0)); }

vec3 lake_at(vec3 p, vec3 v) {
	float s = dusting(p.xz, 0.0);
	return mix(lake_ice(p.xz, v), vec3(0.86, 0.90, 0.95), s) * lake_light(p);
}
