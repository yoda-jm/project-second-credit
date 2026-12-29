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
	float gas = smoothstep(0.42, 0.62, ndv);                              // the glass is a tenth of the width on each side
	float inside = clamp((ndv - 0.5) * 2.0, 0.0, 1.0);
	float top = max(neon.r, max(neon.g, neon.b));
	vec3 pale = mix(neon, vec3(top), 0.42);
	vec3 deep = neon * neon / top;                                        // the thin edge of the gas keeps its own colour
	float along = texture(t_detail, vec2(UV.x * 0.045, seed)).b * 0.7 + texture(t_detail, vec2(UV.x * 0.21, seed + 0.3)).b * 0.3;
	vec3 glow = (deep * 0.9 + mix(neon, pale, smoothstep(0.25, 1.0, inside)) * inside * 1.35) * gas * on * gain * 1.75;
	glow *= 0.72 + 0.56 * along;
	glow *= smoothstep(0.3, 2.2, end) * 0.5 + 0.5;                        // weaker near the electrodes
	glow *= 1.0 - 0.22 * COLOR.g;                                         // and where it was bent
	glow += neon * on * 0.12 * (1.0 - gas);                               // the glass wall carries a little of it
	// unlit, the powder inside is a milky white
	vec3 milk = vec3(0.30, 0.30, 0.31) * (light_map(wpos.xz).r * neon * neon_on * 1.5 + 0.03) * gas;
	float a0 = UV.y * 6.2831853;
	float brush = sin(a0 + seed * 30.0) * 0.022 + sin(a0 * 2.0 + seed * 77.0) * 0.010 + sin(a0 * 5.0 + seed * 51.0) * 0.004;
	float cut = 0.5 + brush;
	float soft = fwidth(end) + 0.003;
	float black = smoothstep(cut + soft, cut - soft, end);
	float thin = smoothstep(cut - 0.05, cut, end) * texture(t_detail, vec2(UV.y * 1.3, UV.x * 1.3)).b;      // the paint is thin at its edge
	vec3 r = reflect(v, n);
	float f = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);
	vec3 shine = env(r, 1.5) * f + lights_in(wpos, r, 1.5) * f * 0.6;
	vec3 satin = vec3(0.007) + (lights_in(wpos, r, 4.0) + env(r, 5.0)) * (0.035 + 0.3 * pow(1.0 - ndv, 4.0)) + deep * on * thin * 0.12;
	vec3 col = mix(glow + milk + shine, satin, black);
	ALBEDO = OUT(col);
}
