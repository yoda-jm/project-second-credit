// What Marble Drift's shaders share: the course as a map, its veneers, the marbles rolling on it (their shadows, the light
// they gather, their reflections) and the photographed surroundings. Our own code, CC BY-SA 4.0.

// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif

uniform sampler2D t_map : filter_nearest, repeat_disable;       // a pixel a cell: its kind, index in ".#_~G=^" * 36
uniform sampler2D t_pale : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_dark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_env : filter_linear_mipmap, repeat_enable;
uniform vec3 pale : source_color = vec3(1.0);
uniform vec3 dark : source_color = vec3(1.0);
uniform float env_turn = 0.0;
uniform float env_energy = 1.0;
uniform vec3 sun_dir = vec3(-0.5, 0.7, 0.1);      // towards the light
uniform vec3 sun_col = vec3(1.0);
uniform vec3 amb_col = vec3(0.5);
uniform vec4 balls[4];                             // centre, and what it is: 0 none, 1 glass, 2 steel
uniform vec3 glass_col : source_color = vec3(0.6, 0.85, 1.0);

const float R = 0.3;
const int VOID = 2;

int kind_at(ivec2 c) {
	ivec2 s = textureSize(t_map, 0);
	if (c.x < 0 || c.y < 0 || c.x >= s.x || c.y >= s.y) { return VOID; }
	return int(round(texelFetch(t_map, c, 0).r * 255.0 / 36.0));
}

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec3 env(vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + env_turn, acos(clamp(d.y, -1.0, 1.0)) / 3.14159265);
	return min(textureLod(t_env, uv, lod).rgb, vec3(30.0)) * env_energy;
}

// A tile's veneer: each is its own cut from the sheet, the pale ones with the grain down the course, the dark ones across.
vec3 veneer(vec2 p, vec2 cell, float par) {
	vec2 h = hash2(cell + 3.7);
	vec2 q = (par < 0.5 ? p.yx : p) * 0.23 + h * 7.0;
	vec3 c = par < 0.5 ? LIN(texture(t_pale, q).rgb) * LIN(pale) : LIN(texture(t_dark, q).rgb) * LIN(dark);
	return c * mix(0.82, 1.14, h.y) * mix(vec3(1.0), vec3(1.05, 1.0, 0.92), h.x);
}

// The course seen in a reflection: its colour under the light, without the fine detail.
vec4 seen_course(vec2 p) {
	ivec2 c = ivec2(floor(p));
	int k = kind_at(c);
	if (k == VOID || k == 5) { return vec4(0.0); }
	float par = mod(float(c.x + c.y), 2.0);
	vec3 a = veneer(p, floor(p), par);
	if (k == 6) { a = vec3(0.3, 0.13, 0.04); }
	if (k == 3) { a = vec3(0.05, 0.3, 0.03); }
	return vec4(a * (sun_col * max(sun_dir.y, 0.0) + amb_col), 1.0);
}

// The marbles' shadows on a point of the floor (x), and the light a glass one gathers in the middle of its own (y).
vec2 ball_light(vec3 w) {
	float sh = 1.0, ca = 0.0;
	for (int i = 0; i < 4; i++) {
		if (balls[i].w < 0.5) { continue; }
		vec3 d = balls[i].xyz - w;
		float under = exp(-dot(d.xz, d.xz) * 20.0) * smoothstep(1.2, 0.2, d.y);  // where it touches
		sh *= 1.0 - min(under * 1.5, 0.88);
		float t = dot(d, sun_dir);
		if (t <= 0.0) { continue; }
		vec3 off = d - sun_dir * t;
		float r = length(off);
		float soft = 0.05 + t * 0.09;
		float s = 1.0 - smoothstep(R - soft, R + soft, r);
		bool glass = balls[i].w < 1.5;
		sh *= 1.0 - s * (glass ? 0.7 : 0.88);
		if (glass) {
			float f = clamp(t - 0.35, 0.0, 6.0);
			float w1 = 0.05 + f * 0.12;
			float ring = exp(-pow((r - 0.13) / 0.05, 2.0)) * 0.28;
			ca += (exp(-r * r / (w1 * w1)) * 2.6 + ring) / (1.0 + f * f * 3.0);
		}
	}
	return vec2(sh, ca);
}

// A marble mirrored in polish: how much of it the reflected ray meets, and how it looks there.
vec4 ball_mirror(vec3 w, vec3 r) {
	for (int i = 0; i < 4; i++) {
		if (balls[i].w < 0.5) { continue; }
		vec3 d = balls[i].xyz - w;
		float t = dot(d, r);
		if (t <= 0.0) { continue; }
		float m = length(d - r * t);
		float a = 1.0 - smoothstep(R - 0.03 - t * 0.04, R + 0.02 + t * 0.04, m);
		if (a > 0.0) {
			vec3 n = normalize(r * t - d);
			vec3 c = env(reflect(r, n), 4.0);
			c = balls[i].w < 1.5 ? mix(LIN(glass_col) * amb_col * 0.8, c, 0.25) : c * 0.45;
			return vec4(c, a);
		}
	}
	return vec4(0.0);
}
