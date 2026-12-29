shader_type spatial;
// Nightbite: blown glass with a light inside: the hero, the spirits, the fruit. The ray is bent into the body; how near it passes
// to the light, and through how much coloured glass, give its colour; the skin mirrors the street, the tubes and the bulbs.
// CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/nightbite/shaders/night.gdshaderinc"
uniform vec3 tint = vec3(1.0, 0.45, 0.08);
uniform float glow = 1.0;
uniform vec3 heart = vec3(0.0);     // where the light is, from the model's origin
uniform float heart_r = 0.2;
uniform float size = 0.42;
uniform float skirt = 0.0;          // a spirit's hem, waving
uniform float seed = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec3 org;
void vertex() {
	if (skirt > 0.0) {
		float k = smoothstep(0.0, 0.45, VERTEX.z);
		VERTEX.x += sin(TIME * 7.0 + seed + VERTEX.z * 7.0) * 0.045 * k * skirt;
		VERTEX.z += cos(TIME * 6.0 + seed + VERTEX.x * 9.0) * 0.03 * k * skirt;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	org = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float ndv = clamp(dot(-v, n), 0.0, 1.0);
	vec3 d = refract(v, n, 1.0 / 1.45);
	vec3 to = org + heart - wpos;
	float along = max(dot(to, d), 0.0);
	float off = length(to - d * along);
	float thick = clamp(-dot(n, d), 0.0, 1.0);              // how much glass is behind
	vec3 through = pow(tint, vec3(0.35 + 1.5 * thick));
	float core = exp(-off * off / (heart_r * heart_r * 0.22));
	float halo = exp(-off / (size * 0.7));
	vec3 inner = through * (halo * 1.25 + 0.12) * glow + mix(tint, vec3(1.0, 0.8, 0.6), 0.2) * core * glow * 1.8;
	// what lies behind, bent and tinted: the sheet, lit
	vec2 q = wpos.xz + d.xz * (wpos.y / max(-d.y, 0.25));
	vec3 back = neon * neon_on * light_map(q).r * 0.55 + vec3(0.01);
	inner += back * through * 0.8;
	inner += movers_on(wpos, -n) * through * 0.02;
	vec3 r = reflect(v, n);
	float f = 0.045 + 0.955 * pow(1.0 - ndv, 5.0);
	vec3 shine = env(r, 0.5) * f * 1.6 + lights_in(wpos, r, 1.0) * f * 1.2;
	// the lamp over the sign, a soft white window on the shoulder
	vec3 l = normalize(vec3(-0.35, 0.75, -0.6));
	float win = smoothstep(0.988, 0.993, dot(r, l));
	shine += vec3(1.0, 0.86, 0.68) * win * 0.9;
	float rim = smoothstep(0.35, 0.05, ndv);
	ALBEDO = OUT(mix(inner, inner * 0.35 + tint * 0.1 * glow, rim * 0.7) + shine);
}
