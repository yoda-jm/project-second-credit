shader_type spatial;
// Nightbite: blown glass with a light inside: the hero, the spirits, the fruit. The ray is bent into the body; how near it passes
// to the light, and through how much coloured glass, give its colour; the skin mirrors the street, the tubes and the bulbs.
// CC BY-SA 4.0.
render_mode unshaded, cull_disabled;
#include "res://games/nightbite/shaders/night.gdshaderinc"
uniform vec3 tint = vec3(1.0, 0.45, 0.08);
uniform float glow = 1.0;
uniform vec3 heart = vec3(0.0);     // where the light is, from the model's origin
uniform float heart_r = 0.2;
uniform float size = 0.42;
uniform float skirt = 0.0;          // a spirit's hem, waving
uniform float seed = 0.0;
uniform float clear = 1.0;          // the bulb inside is seen through the skin
uniform float milk = 0.6;          // or the skin itself is opal and glows
uniform float tinted = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec3 org;
varying flat vec3 axis;
uniform float window = 0.0;
void vertex() {
	if (skirt > 0.0) {
		float k = smoothstep(0.0, 0.45, VERTEX.z);
		VERTEX.x += sin(TIME * 7.0 + seed + VERTEX.z * 7.0) * 0.045 * k * skirt;
		VERTEX.z += cos(TIME * 6.0 + seed + VERTEX.x * 9.0) * 0.03 * k * skirt;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	org = MODEL_MATRIX[3].xyz;
	axis = normalize(MODEL_MATRIX[2].xyz);
}

// The small lamp inside, along a ray from p: a hot coil in a frosted bulb. Its light, and how much it covers.
vec4 inside(vec3 p, vec3 d, vec3 tone) {
	vec3 c = org + heart - p;
	float r = heart_r * 0.8;
	float off = length(c - d * max(dot(c, d), 0.0));
	float k = sqrt(max(1.0 - off * off / (r * r), 0.0));
	vec3 across = normalize(cross(d, axis) + 1e-4);
	float side = dot(c, across);
	vec3 up = normalize(cross(across, d));
	float down = dot(c, up);
	float lie = max(length(cross(d, axis)), 0.15);
	float turn = down / lie * 190.0;
	float fit = smoothstep(0.60, 0.57, abs(down) / (r * lie));
	float near_t = exp(-pow((side + 0.024 * sin(turn)) / 0.0075, 2.0));         // the near half of each turn, and the far one
	float far_t = exp(-pow((side - 0.024 * sin(turn + 0.5)) / 0.0075, 2.0)) * 0.4;
	float coil = (near_t + far_t) * fit;
	float post = smoothstep(0.009, 0.005, abs(abs(down) / lie - r * 0.6)) * smoothstep(-0.01, 0.0, side) * step(length(c - d * dot(c, d)), r * 0.97);
	float around = exp(-length(vec2(side, max(abs(down) - r * 0.45 * lie, 0.0))) / (r * 0.32));
	vec3 glass = tone * (0.28 + 1.2 * around) + tone * smoothstep(0.35, 0.0, k) * 0.25;
	return vec4(glass * (1.0 - 0.75 * post) + vec3(1.0, 0.72, 0.4) * coil * 9.0, smoothstep(r, r * 0.95, off));
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float ndv = clamp(dot(-v, n), 0.0, 1.0);
	vec3 d = refract(v, n, 1.0 / 1.45);
	vec3 to = org + heart - wpos;
	float along = max(dot(to, d), 0.0);
	float off = length(to - d * along);
	float path = clamp(-dot(n, d), 0.0, 1.0) * 2.0;           // through how much coloured glass
	vec3 through = pow(tint, vec3(0.25 + 0.35 / max(ndv, 0.22)));
	// a small frosted bulb inside, with its own shape: it moves against the skin as the eye moves
	float in_r = heart_r * 0.72;
	float hit = smoothstep(in_r, in_r * 0.93, off);
	float k = sqrt(max(1.0 - off * off / (in_r * in_r), 0.0));
	vec3 lampc = mix(vec3(1.0, 0.62, 0.3), tint / max(tint.r, max(tint.g, tint.b)), tinted);
	vec4 in_l = inside(wpos, d, lampc);
	vec3 bulb = clear > 0.9 ? in_l.rgb : lampc * (0.55 + 1.5 * k * k) + vec3(1.0, 0.85, 0.6) * pow(k, 9.0) * 1.2;
	float halo = exp(-off / (size * 0.5));
	// what lies behind, bent and tinted: the sheet lit by the tubes, and the tubes themselves
	vec2 q = wpos.xz + d.xz * (wpos.y / max(-d.y, 0.25));
	vec3 back = neon * neon_on * light_map(q).r * mix(0.30, 0.10, clamp(milk * 1.7, 0.0, 1.0)) + lights_in(wpos, d, 1.5) * 0.3 + vec3(0.006);
	vec3 inner = through * mix(back + lampc * halo * 0.85 * glow, bulb * glow, hit * clear);
	inner += tint * glow * milk * (0.35 + 0.65 * halo) * (1.0 - 0.55 * path * 0.5);
	float seeds = smoothstep(0.985, 1.0, hash2(floor((wpos.xz - org.xz) * 90.0) + 7.0).x) * smoothstep(0.3, 0.7, ndv);
	inner *= 1.0 + seeds * 0.5;
	vec3 r = reflect(v, n);
	float f = 0.09 + 0.91 * pow(1.0 - ndv, 4.0);
	vec3 shine = env(r, 0.5) * f * 1.6 + lights_in(wpos, r, 0.5) * f * 2.2;
	// the lamp over the sign, a soft white window on the shoulder
	vec3 l = normalize(vec3(-0.35, 0.75, -0.6));
	float win = smoothstep(0.988, 0.993, dot(r, l));
	shine += vec3(1.0, 0.86, 0.68) * win * window;
	float rim = smoothstep(0.5, 0.18, ndv);                   // the wall of the glass, seen on edge: dark, deep in colour, then a bright line
	float line = smoothstep(0.2, 0.12, ndv) * smoothstep(0.02, 0.1, ndv);
	vec3 wall = tint * tint * (0.10 * glow + dot(back, vec3(0.3)) * 0.5) + tint * line * (0.25 * glow + 0.25 * light_map(wpos.xz).r * neon_on * neon);
	if (!FRONT_FACING) {                                      // the inside of an open half: its far wall, lit by the bulb
		vec3 m = -n;
		vec3 l2 = org + heart - wpos;
		float lit_in = max(dot(m, normalize(l2)), 0.0) / (0.35 + dot(l2, l2) * 5.0);
		vec3 rr = reflect(v, m);
		float fi = 0.06 + 0.9 * pow(1.0 - abs(dot(v, m)), 5.0);
		vec4 b2 = inside(wpos - v * 1.2, v, lampc);
		inner = mix(tint * (0.04 + 0.62 * lit_in * lit_in) * glow + back * tint * 0.4, b2.rgb * glow, b2.a);
		wall = inner;
		shine = (env(rr, 1.5) + lights_in(wpos, rr, 1.5)) * fi * (1.0 - b2.a);
	}
	ALBEDO = OUT(mix(inner, wall, rim * 0.85) + shine);
}
