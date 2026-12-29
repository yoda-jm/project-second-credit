// Nightbite: what everything on the wall shares. The sign lights itself: the light of the tubes is laid out once per maze in a
// picture (view3d/neon.gd), the small bulbs are read from a map of the cells, and the creatures are a short list of lamps.
// Wall plane: x, z; y comes out of it. Colours are linear light. CC BY-SA 4.0.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
uniform sampler2D t_light : hint_default_black, filter_linear_mipmap, repeat_disable;   // R: on the sheet, G: on the wall behind, B: the tubes themselves
uniform vec2 l_org = vec2(0.0);
uniform float l_size = 48.0;
uniform sampler2D t_bulbs : hint_default_black, filter_nearest, repeat_disable;         // a texel a cell: 0 none or eaten, 0.4 small, 1 large
uniform vec3 neon = vec3(0.5, 0.2, 1.0);
uniform float neon_on = 1.0;
uniform vec4 movers[6];                                             // where, and how strong
uniform vec3 mover_col[6];
uniform sampler2D t_env : filter_linear_mipmap, repeat_enable;
uniform float env_energy = 1.0;
uniform float env_turn = 0.0;
const vec3 WARM = vec3(1.0, 0.56, 0.2);

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// The street behind the player: its up is the wall's up (-z), its horizon lies along y.
vec3 env(vec3 d, float lod) {
	vec3 h = vec3(d.x, -d.z, d.y);
	vec2 uv = vec2(atan(h.x, -h.z) / 6.2831853 + env_turn, acos(clamp(h.y, -1.0, 1.0)) / 3.14159265);
	return min(textureLod(t_env, uv, lod).rgb, vec3(12.0)) * env_energy;
}

vec3 light_map(vec2 p) { return texture(t_light, (p - l_org) / l_size).rgb; }

// The tubes' light on a surface with normal n: it comes from where it is brighter.
float tubes_on(vec2 p, vec3 n, float reach, int ch) {
	float e = reach;
	float a = light_map(p)[ch];
	vec2 g = vec2(light_map(p + vec2(e, 0.0))[ch] - light_map(p - vec2(e, 0.0))[ch], light_map(p + vec2(0.0, e))[ch] - light_map(p - vec2(0.0, e))[ch]);
	vec3 l = normalize(vec3(g.x, a * (ch == 0 ? 0.9 : 0.45) + 1e-4, g.y));
	return a * clamp(dot(n, l) * 1.25, 0.0, 1.6);
}

float bulb_at(ivec2 c) {
	ivec2 s = textureSize(t_bulbs, 0);
	if (c.x < 0 || c.y < 0 || c.x >= s.x || c.y >= s.y) { return 0.0; }
	return texelFetch(t_bulbs, c, 0).r;
}

vec3 lamp(vec3 to, vec3 n, float size) {
	float d2 = dot(to, to);
	return vec3(max(dot(n, to) / sqrt(d2), 0.0) / (d2 + size));
}

vec3 bulbs_on(vec3 w, vec3 n) {
	ivec2 c = ivec2(floor(w.xz));
	float e = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 k = c + ivec2(x, y);
			float s = bulb_at(k);
			if (s > 0.0) {
				vec3 to = vec3(float(k.x) + 0.5, s > 0.7 ? 0.42 : 0.2, float(k.y) + 0.5) - w;
				e += s * s * lamp(to, n, 0.05).x * smoothstep(1.0, 0.25, length(to.xz));
			}
		}
	}
	return WARM * e;
}

vec3 movers_on(vec3 w, vec3 n) {
	vec3 e = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (movers[i].w > 0.0) { e += mover_col[i] * movers[i].w * lamp(movers[i].xyz - w, n, 0.08); }
	}
	return e;
}

// What a ray r leaving w towards the sheet, or away from it, meets of the lights. soft: how blurred.
vec3 lights_in(vec3 w, vec3 r, float soft) {
	vec3 c = vec3(0.0);
	if (abs(r.y) > 0.02) {
		float t = (0.3 - w.y) / r.y;
		if (t > 0.0 && t < 12.0) {
			vec2 q = w.xz + r.xz * t;
			c += neon * neon_on * textureLod(t_light, (q - l_org) / l_size, soft).b * 1.6 * smoothstep(0.0, 0.3, t);
			ivec2 k = ivec2(floor(q));
			float s = bulb_at(k);
			if (s > 0.0) {
				vec2 o = q - vec2(k) - 0.5;
				float z = (s > 0.7 ? 0.05 : 0.008) * (1.0 + soft * soft);
				c += WARM * s * 5.0 * exp(-dot(o, o) / z) / (1.0 + soft) * smoothstep(0.5, 0.2, max(abs(o.x), abs(o.y))) * smoothstep(0.0, 0.2, t);
			}
		}
	}
	for (int i = 0; i < 6; i++) {
		vec3 d = movers[i].xyz - w;
		float t = dot(d, r);
		if (movers[i].w > 0.0 && t > 0.5) {
			vec3 o = d - r * t;
			c += mover_col[i] * movers[i].w * exp(-dot(o, o) / (0.05 + 0.10 * soft)) * 1.4 / (1.0 + soft) * smoothstep(0.5, 1.0, t);
		}
	}
	return c;
}
