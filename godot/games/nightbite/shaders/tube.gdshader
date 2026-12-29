shader_type spatial;
// Nightbite: a neon tube: a glass pipe full of glowing gas. The eye looks through more gas in the middle than at the rim; the
// glass shines; both ends are painted black, as sign makers do, down to the electrodes. UV: along, around; UV2.x: how long;
// COLOR.r: a number of its own. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/nightbite/shaders/night.gdshaderinc"
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lit = 1.0;            // from dark to steady: each tube catches in its own time
uniform float wave = -1.0;          // a pulse running along, at the end
uniform float gain = 1.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float ndv = clamp(dot(-v, n), 0.0, 1.0);
	float len = UV2.x;
	float end = min(UV.x, len - UV.x);
	float seed = COLOR.r;
	float t = clamp(lit * 1.6 - seed * 0.6, 0.0, 1.0);
	float flutter = step(0.45, hash2(vec2(floor(TIME * 24.0), seed * 91.0)).x);
	float on = t >= 1.0 ? 1.0 : (t < 0.35 ? 0.0 : mix(flutter * t, 1.0, smoothstep(0.85, 1.0, t)));
	on *= 1.0 + 0.015 * sin(TIME * 37.0 + seed * 40.0);
	if (wave >= 0.0) { on *= 0.55 + 1.1 * exp(-pow(fract(UV.x / 9.0 - wave + seed) - 0.5, 2.0) * 26.0); }
	float gas = smoothstep(0.12, 0.5, ndv);
	float depth = sqrt(ndv);
	vec3 pale = mix(neon, vec3(max(neon.r, max(neon.g, neon.b))), 0.18);
	vec3 glow = (neon * (0.35 + 0.9 * depth) + pale * pow(ndv, 6.0) * 1.1) * gas * on * 1.9 * gain;
	glow *= 0.92 + 0.16 * texture(t_detail, vec2(UV.x * 0.05, seed)).b;
	glow *= smoothstep(0.35, 1.5, end) * 0.35 + 0.65;                      // weaker near the electrodes
	// unlit, the powder inside is a milky white
	vec3 milk = vec3(0.30, 0.30, 0.31) * (light_map(wpos.xz).r * neon * neon_on * 1.5 + 0.03) * gas;
	float black = smoothstep(0.5, 0.47, end + (texture(t_detail, vec2(UV.y * 0.7, UV.x)).b - 0.5) * 0.06);
	vec3 r = reflect(v, n);
	float f = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);
	vec3 shine = env(r, 1.5) * f + lights_in(wpos, r, 1.5) * f * 0.6;
	vec3 col = mix(glow + milk, vec3(0.006) + lights_in(wpos, r, 3.0) * 0.03, black) + shine;
	ALBEDO = OUT(col);
}
