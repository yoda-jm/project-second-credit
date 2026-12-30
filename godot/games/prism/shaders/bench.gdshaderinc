// Prism Breaker: what everything on the stone shares. The bricks are written on a small map (view3d/prism_view_3d.gd), so any
// surface can work out what the sun brings through the glass, and any ray what it meets. World: x to the right, z towards the
// player, y up; the stone's top is y = 0, the field 13 x 17 round the origin. Colours are linear light. CC BY-SA 4.0.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
uniform sampler2D t_map : hint_default_black, filter_nearest, repeat_disable;     // a texel a brick: its glass, and 0 none, 0.5 metal, 1 glass
uniform sampler2D t_env : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_bench : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float env_energy = 1.0;
uniform float env_turn = 0.0;
uniform vec3 sun_dir = vec3(-0.45, 0.55, -0.7);      // towards it
uniform vec3 sun_col = vec3(3.0, 2.7, 2.2);          // its light on a surface that faces it
uniform vec3 sky_col = vec3(0.32, 0.36, 0.42);       // what comes from all round
uniform vec4 bars = vec4(0.0, 0.0, 9.0, 0.35);       // the window's bars, as shadows: offset, spacing, half width
uniform float stone_scale = 0.075;
const float HIGH = 0.62;
const vec2 ORG = vec2(-30.5, -18.5);                 // world position of the map's first texel (1 x 0.5 a texel)
const vec2 HALF = vec2(0.4775, 0.2275);

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec3 env(vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + 0.5 + env_turn, acos(clamp(d.y, -1.0, 1.0)) / 3.14159265);
	vec3 c = min(textureLod(t_env, uv, lod).rgb, vec3(14.0)) * env_energy;
	float k = dot(d, sun_dir);                       // the window the sun comes in by
	if (k > 0.5) {
		vec3 side = normalize(vec3(-sun_dir.z, 0.0, sun_dir.x));
		vec2 q = vec2(dot(d, side), dot(d, cross(side, sun_dir))) / k;
		float s = 0.012 + lod * 0.02;
		vec2 a = smoothstep(vec2(0.52, 0.40) + s, vec2(0.52, 0.40) - s, abs(q));
		vec2 b = smoothstep(0.018 - s, 0.018 + s, abs(fract(q / vec2(0.35, 0.40) + vec2(0.5, 0.0)) - 0.5) * vec2(0.35, 0.40));
		c = mix(c, vec3(1.9, 2.3, 2.8), a.x * a.y * b.x * b.y);
	}
	return c;
}

vec4 brick_at(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x > 63 || c.y > 63) { return vec4(0.0); }
	vec4 m = texelFetch(t_map, c, 0);           // plain numbers, not a picture
	return m;
}

vec2 grid(vec2 p) { return vec2(p.x - ORG.x, (p.y - ORG.y) * 2.0); }

vec2 centre(ivec2 c) { return ORG + (vec2(c) + 0.5) * vec2(1.0, 0.5); }

// a ray against the block that stands in a cell: where it enters and leaves, and the way the entered face looks
vec2 block(vec3 o, vec3 inv, ivec2 c, float foot, out vec3 face) {
	vec2 m = centre(c);
	vec3 a = (vec3(m.x - HALF.x, foot, m.y - HALF.y) - o) * inv;
	vec3 b = (vec3(m.x + HALF.x, foot + HIGH, m.y + HALF.y) - o) * inv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t0 = max(lo.x, max(lo.y, lo.z));
	float t1 = min(hi.x, min(hi.y, hi.z));
	face = vec3(t0 == lo.x ? 1.0 : 0.0, t0 == lo.y ? 1.0 : 0.0, t0 == lo.z ? 1.0 : 0.0);
	return vec2(t0, t1);
}

float foot_of(ivec2 c) {
	vec2 m = centre(c);
	return abs(m.x) < 6.6 && abs(m.y) < 9.0 ? 0.0 : -0.6;
}

// The window's bars between the sun and a point.
float window(vec3 p) {
	vec2 q = p.xz - sun_dir.xz / sun_dir.y * p.y;
	vec2 d = abs(fract((q - bars.xy) / bars.z + 0.5) - 0.5) * bars.z;
	return smoothstep(bars.w - 0.10, bars.w + 0.14, d.x) * smoothstep(bars.w - 0.10, bars.w + 0.14, d.y);
}

// What the sun still is after the glass between it and p. Light that came in by a brick's back and out by its front makes a
// bright window; what came in by the top is mostly turned aside.
vec3 through(vec3 p) {
	vec2 g = grid(p.xz);
	vec2 d = vec2(sun_dir.x, sun_dir.z * 2.0);
	vec2 st = sign(d);
	vec2 inv2 = 1.0 / max(abs(d), vec2(1e-5));
	vec2 side = (st * (floor(g) - g + 0.5) + 0.5) * inv2;
	vec3 inv = 1.0 / sun_dir;
	ivec2 c = ivec2(floor(g));
	float t = 0.0;
	vec3 tr = vec3(1.0);
	float weigh = 1.0;                // the nearest glass gives the colour; what stands behind it only shades it
	for (int i = 0; i < 6; i++) {
		if (p.y + sun_dir.y * t > HIGH) { break; }
		vec4 m = brick_at(c);
		if (m.a > 0.25) {
			vec3 f;
			float foot = foot_of(c);
			vec2 h = block(p, inv, c, foot, f);
			float a = max(h.x, 0.0);
			float len = h.y - a;
			if (len > 0.0) {
				if (m.a < 0.75) { return vec3(0.0); }
				vec3 e = p + sun_dir * h.y;                                      // where the sun goes in
				vec3 q = p + sun_dir * a;                                        // and comes out
				bool top = e.y > foot + HIGH - 0.004;
				float g2 = h.x <= 0.0 ? 1.0 : top ? 0.85 : 1.25;
				vec2 u = (e.xz + e.yy * vec2(0.7, 0.3)) * vec2(1.3, 1.9);
				float wave = texture(t_detail, u * 0.21 + vec2(c) * 0.37).b + texture(t_detail, u * 0.53 + 0.4).b * 0.6;
				float lens = 1.0 + (wave - 0.75) * 2.4;                           // cast glass is never even
				vec2 k = q.xz * vec2(2.1, 0.9) + vec2(wave * 0.5, float(c.x) * 0.37 + float(c.y) * 0.71);
				float thread = abs(texture(t_detail, k * 0.16).b + texture(t_detail, k * 0.37 + 0.2).b * 0.5 - 0.74);
				lens = lens * 0.8 + exp(-thread * thread * 2600.0) * 1.1 * smoothstep(0.02, 0.2, len);     // where its waves gather it: bright threads
				float rim = smoothstep(0.0, 0.30, len);
				tr *= pow(max(m.rgb, vec3(0.004)), vec3((0.55 + len * 0.8) * weigh)) * mix(1.0, (g2 * clamp(lens, 0.4, 2.4)) * mix(0.35, 1.0, rim), weigh);
				weigh *= 0.22;
			}
		}
		if (side.x < side.y) { t = side.x; side.x += inv2.x; c.x += int(st.x); } else { t = side.y; side.y += inv2.y; c.y += int(st.y); }
	}
	return tr;
}

// How much of the room is hidden from the stone by the bricks round a point.
float nook(vec3 p) {
	ivec2 c = ivec2(floor(grid(p.xz)));
	float a = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 k = c + ivec2(x, y);
			if (brick_at(k).a > 0.25) {
				vec2 q = max(abs(p.xz - centre(k)) - HALF, vec2(0.0));
				a *= 1.0 - 0.42 * exp(-dot(q, q) * 26.0);
			}
		}
	}
	return a;
}

vec3 stone(vec2 p) {
	vec3 c = LIN(texture(t_stone, p * stone_scale + 0.31).rgb);
	float g = texture(t_detail, p * 1.9).g * 0.6 + texture(t_detail, p.yx * 5.3).r * 0.4;                // crystals
	c *= 0.93 + 0.14 * g;
	return c * pow(clamp(dot(c, vec3(0.4)), 0.05, 1.0), 0.3);             // its veins a little deeper
}

vec3 floor_light(vec3 p) { return sun_col * sun_dir.y * through(p) * window(p) + sky_col * nook(p); }

vec3 boards(vec2 p) {
	float b = p.y / 4.6 + 0.37;                                          // boards, side by side
	float k = floor(b);
	vec3 c = LIN(texture(t_bench, p * 0.085 + vec2(0.17 + k * 0.383, 0.02 + k * 0.61)).rgb) * (0.86 + 0.28 * fract(k * 0.618));
	float gap = abs(b - k - 0.5) * 4.6;
	c *= mix(0.12, 1.0, smoothstep(2.292, 2.262, gap)) * mix(0.7, 1.0, smoothstep(2.27, 2.1, gap));
	return mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.62) * 0.95;
}

vec3 floor_at(vec3 p) {
	if (abs(p.x) > 7.4) {
		p.y = -0.6;
		return boards(p.xz) * floor_light(p);
	}
	if (abs(p.x) > 6.5 || p.z < -8.5) { return vec3(0.075, 0.042, 0.022) * (sun_col * sun_dir.y * 0.7 + sky_col); }
	return stone(p.xz) * floor_light(p);
}

// A brick as something else sees it: its glass lit by what stands behind.
vec3 glass_seen(vec3 q, vec3 d, vec3 face, vec4 m, float clear) {
	vec3 t = m.a < 0.75 ? m.rgb : pow(max(m.rgb, vec3(0.004)), vec3(0.7));
	vec3 n = -sign(d) * face;
	if (m.a < 0.75) { return t * (sky_col * 0.8 + sun_col * max(dot(n, sun_dir), 0.0) * 0.5 + env(reflect(d, n), 3.0) * 0.8); }
	float up = clamp((q.y) / HIGH, 0.0, 1.0);
	t = mix(t, vec3(1.0), clear);
	return t * (sky_col * 0.6 + sun_col * window(q) * (face.y > 0.5 ? 0.30 : 0.14 + 0.30 * up)) + env(reflect(d, n), 1.0) * 0.05;
}

// What a ray meets on and round the stone.
vec3 trace(vec3 o, vec3 d, float blur, int reach) {
	vec2 g = grid(o.xz);
	vec2 e = vec2(d.x, d.z * 2.0);
	vec2 st = sign(e);
	vec2 inv2 = 1.0 / max(abs(e), vec2(1e-5));
	vec2 side = (st * (floor(g) - g + 0.5) + 0.5) * inv2;
	vec3 inv = 1.0 / (d + vec3(equal(d, vec3(0.0))) * 1e-5);
	ivec2 c = ivec2(floor(g));
	float t = 0.0;
	float t_floor = d.y < -1e-4 ? -o.y / d.y : 1e6;
	float t_top = d.y > 1e-4 ? (HIGH - o.y) * inv.y : 1e6;
	float t_wall = min((sign(d.x) * 6.5 - o.x) * inv.x, d.z < 0.0 ? (-8.5 - o.z) * inv.z : 1e6);
	float far = min(min(t_floor, max(t_top, 0.0)), t_wall);
	for (int i = 0; i < reach; i++) {
		if (t > far) { break; }
		vec4 m = brick_at(c);
		if (m.a > 0.25) {
			vec3 f;
			vec2 h = block(o, inv, c, 0.0, f);
			if (h.y > max(h.x, 0.0) && h.x > 1e-3 && h.x < far) { return glass_seen(o + d * h.x, d, f, m, 0.0); }
		}
		if (side.x < side.y) { t = side.x; side.x += inv2.x; c.x += int(st.x); } else { t = side.y; side.y += inv2.y; c.y += int(st.y); }
	}
	if (far == t_floor) { return floor_at(o + d * t_floor); }
	if (far == t_wall && o.y + d.y * t_wall < 0.62) {                       // the tray's brass lining
		vec3 q = o + d * t_wall;
		vec3 n = abs(q.x) > 6.49 ? vec3(-sign(q.x), 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
		vec3 metal = q.y < 0.37 ? vec3(0.62, 0.42, 0.17) : vec3(0.075, 0.042, 0.022);
		return metal * (sky_col * 0.7 + sun_col * max(dot(n, sun_dir), 0.0) * 0.5 * window(q));
	}
	return env(d, blur);
}
