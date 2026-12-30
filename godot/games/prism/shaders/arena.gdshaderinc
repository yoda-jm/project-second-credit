// Prism Breaker: what everything in the arena shares. The bricks are written on a small map (view3d/prism_view_3d.gd), so any
// surface can work out what light reaches it through them, and any ray what it meets. World: x to the right, z towards the
// player, y up; the floor's top is y = 0, the field 13 x 17 round the origin. Colours are linear light. CC BY-SA 4.0.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
uniform sampler2D t_map : hint_default_black, filter_nearest, repeat_disable;     // a texel a brick: its glass, and 0 none, 0.5 metal, 1 glass
uniform sampler2D t_glow : hint_default_black, filter_linear, repeat_disable;     // the light the bricks shed round them
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 neon_a = vec3(0.05, 0.55, 1.0);         // the wall's two colours
uniform vec3 neon_b = vec3(1.0, 0.08, 0.55);
uniform vec4 orbs[3];                                // the balls: where, and how bright
uniform vec3 orb_col = vec3(0.75, 0.92, 1.0);
uniform vec4 rings[6];                               // waves over the floor: x, z, how far they have come, how strong
uniform float close = 0.0;                           // 1 when the camera is down among the splinters: all lights are turned low
uniform float pulse = 0.0;                           // the music's beat
const float HIGH = 0.62;
const vec2 ORG = vec2(-6.5, -6.5);                   // world position of the map's first texel (1 x 0.5 a texel)
const vec2 HALF = vec2(0.4775, 0.2275);
const vec2 MAP = vec2(13.0, 32.0);

// The night above: two long lamps over the arena, a pale one at its far end, the city's glow all round.
vec3 env(vec3 d, float blur) {
	float up = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(neon_a * 0.10 + neon_b * 0.07 + 0.012, vec3(0.006, 0.009, 0.020), smoothstep(0.0, 0.55, up));
	if (d.y > 0.02) {
		vec2 p = d.xz / d.y;
		float s = 0.03 + blur * 0.10;
		float far = smoothstep(2.6 + s, 2.4 - s, abs(p.y));
		c += neon_a * 2.6 * smoothstep(0.15 + s, 0.15 - s, abs(p.x + 0.95)) * far;
		c += neon_b * 2.6 * smoothstep(0.15 + s, 0.15 - s, abs(p.x - 0.95)) * far;
		c += vec3(1.5, 1.7, 2.0) * smoothstep(0.10 + s, 0.10 - s, abs(p.y + 1.25)) * smoothstep(0.75 + s, 0.70 - s, abs(p.x));
	} else {
		c += (neon_a * 0.05 + vec3(0.03, 0.02, 0.01)) * -d.y;
	}
	return c;
}

vec4 brick_at(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x > 12 || c.y > 31) { return vec4(0.0); }
	return texelFetch(t_map, c, 0);           // plain numbers, not a picture
}
vec2 grid(vec2 p) { return vec2(p.x - ORG.x, (p.y - ORG.y) * 2.0); }
vec2 centre(ivec2 c) { return ORG + (vec2(c) + 0.5) * vec2(1.0, 0.5); }
vec3 shed(vec2 p) { return texture(t_glow, (p + vec2(8.5, 10.5)) / vec2(17.0, 21.0)).rgb; }

// a ray against the block that stands in a cell: where it enters and leaves, and the way the entered face looks
vec2 block(vec3 o, vec3 inv, ivec2 c, out vec3 face) {
	vec2 m = centre(c);
	vec3 a = (vec3(m.x - HALF.x, 0.0, m.y - HALF.y) - o) * inv;
	vec3 b = (vec3(m.x + HALF.x, HIGH, m.y + HALF.y) - o) * inv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t0 = max(lo.x, max(lo.y, lo.z));
	face = vec3(t0 == lo.x ? 1.0 : 0.0, t0 == lo.y ? 1.0 : 0.0, t0 == lo.z ? 1.0 : 0.0);
	return vec2(t0, min(hi.x, min(hi.y, hi.z)));
}

// A ball as a ray sees it: its core, and the air alight round it.
vec3 orb_seen(vec3 o, vec3 d, float reach) {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		if (orbs[i].w > 0.0) {
			vec3 c = orbs[i].xyz - o;
			float t = dot(c, d);
			if (t > 0.0 && t < reach + 0.2) {
				vec3 q = c - d * t;
				float r = dot(q, q);
				s += orb_col * orbs[i].w * (smoothstep(0.034, 0.024, r) * 5.0 + exp(-r * 22.0) * 0.55);
			}
		}
	}
	return s;
}

// What the first ball's light still is when it gets to p: coloured by the glass in its way, stopped by metal.
vec3 orb_light(vec3 p, int i, int steps) {
	vec3 to = orbs[i].xyz + vec3(0.0, 0.12, 0.0) - p;
	float len = length(to);
	vec3 dir = to / max(len, 1e-4);
	float fall = orbs[i].w / (mix(0.10, 0.45, close) + len * len * 0.42) * (1.0 - 0.55 * close);
	if (fall < 0.012) { return vec3(0.0); }
	vec2 g = grid(p.xz);
	vec2 d = vec2(dir.x, dir.z * 2.0);
	vec2 st = sign(d);
	vec2 inv2 = 1.0 / max(abs(d), vec2(1e-5));
	vec2 side = (st * (floor(g) - g + 0.5) + 0.5) * inv2;
	vec3 inv = 1.0 / (dir + vec3(equal(dir, vec3(0.0))) * 1e-5);
	ivec2 c = ivec2(floor(g));
	float t = 0.0;
	vec3 tr = vec3(1.0);
	float weigh = 1.0;
	for (int k = 0; k < steps; k++) {
		if (t > len) { break; }
		vec4 m = brick_at(c);
		if (m.a > 0.25) {
			vec3 f;
			vec2 h = block(p, inv, c, f);
			float in_glass = min(h.y, len) - max(h.x, 0.0);
			if (in_glass > 0.0) {
				if (m.a < 0.75) { return vec3(0.0); }
				vec3 q = p + dir * max(h.x, 0.0);
				float wave = texture(t_detail, q.xz * vec2(0.33, 0.16) + q.y * 0.2 + float(c.x) * 0.37).b;
				float lens = 0.75 + 1.3 * exp(-pow((wave - 0.5) / 0.07, 2.0));              // threads, where its waves gather light
				tr *= mix(vec3(1.0), max(m.rgb, vec3(0.01)) * 2.4 * lens, smoothstep(0.0, 0.14, in_glass) * weigh);
				weigh *= 0.40;
			}
		}
		if (side.x < side.y) { t = side.x; side.x += inv2.x; c.x += int(st.x); } else { t = side.y; side.y += inv2.y; c.y += int(st.y); }
	}
	return orb_col * tr * fall;
}

// The light drawn into the floor: a fine net, brighter where a ball passes and where a wave runs.
vec3 net(vec2 p, float soft) {
	vec2 g = abs(fract(p + 0.5) - 0.5);
	vec2 h = abs(fract(p * 4.0 + 0.5) - 0.5) / 4.0;
	float w = 0.012 + soft;
	float big = max(smoothstep(w, w * 0.35, g.x), smoothstep(w, w * 0.35, g.y)) * (0.012 / w);
	float small = max(smoothstep(0.007 + soft, 0.002, h.x), smoothstep(0.007 + soft, 0.002, h.y)) * (0.007 / (0.007 + soft));
	float knot = smoothstep(0.085, 0.06, abs(g.x) + abs(g.y)) * smoothstep(0.018 + soft, 0.006, min(g.x, g.y));
	vec3 col = mix(neon_a, neon_b, smoothstep(-8.0, 9.0, p.y + sin(p.x * 0.5) * 1.5));
	float near = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 q = p - orbs[i].xz;
		near += orbs[i].w * exp(-dot(q, q) * 0.55);
	}
	float wave = 0.0;
	for (int i = 0; i < 6; i++) {
		if (rings[i].w > 0.0) {
			float r = length(p - rings[i].xy) - rings[i].z;
			wave += rings[i].w * exp(-r * r * (r > 0.0 ? 30.0 : 2.2));
		}
	}
	float on = 0.16 + 0.07 * pulse + near * 1.1 + wave * 1.6;
	on *= 1.0 - 0.5 * close;
	return col * (big * on + knot * (0.35 + on) + small * (near * 0.35 + wave * 0.6)) + col * wave * 0.05;
}

// The floor as something else sees it.
vec3 floor_at(vec3 p) {
	if (abs(p.x) > 6.5 || p.z < -8.5) { return neon_a * 0.10 + 0.01; }
	if (p.z > 8.8) { return vec3(0.004, 0.005, 0.009); }
	vec3 c = net(p.xz, 0.012) + shed(p.xz) * 0.22;
	for (int i = 0; i < 3; i++) {
		vec2 q = p.xz - orbs[i].xz;
		c += orb_col * orbs[i].w * 0.05 / (0.10 + dot(q, q) * 0.42);
	}
	return c;
}

// A brick as something else sees it: its core alight.
vec3 glass_seen(vec3 q, vec3 d, vec3 face, vec4 m) {
	vec3 n = -sign(d) * face;
	if (m.a < 0.75) { return m.rgb * 0.10 + env(reflect(d, n), 2.0) * 0.5 * m.rgb; }
	float up = clamp(q.y / HIGH, 0.0, 1.0);
	return m.rgb * (0.30 + 0.75 * exp(-pow((up - 0.5) / 0.22, 2.0))) + env(reflect(d, n), 1.0) * 0.06;
}

// What a ray meets on and round the floor.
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
			vec2 h = block(o, inv, c, f);
			if (h.y > max(h.x, 0.0) && h.x > 1e-3 && h.x < far) { return glass_seen(o + d * h.x, d, f, m) + orb_seen(o, d, h.x); }
		}
		if (side.x < side.y) { t = side.x; side.x += inv2.x; c.x += int(st.x); } else { t = side.y; side.y += inv2.y; c.y += int(st.y); }
	}
	vec3 s = orb_seen(o, d, far);
	if (far == t_floor) { return floor_at(o + d * t_floor) + s; }
	if (far == t_wall && o.y + d.y * t_wall < 0.55) {                       // the rails, with the line of light in them
		float y = o.y + d.y * t_wall;
		return vec3(0.012, 0.014, 0.022) + neon_a * (2.4 * smoothstep(0.05 + blur * 0.03, 0.025, abs(y - 0.35)) + 0.10 * exp(-abs(y - 0.35) * 6.0)) + s;
	}
	return env(d, blur) + s;
}
