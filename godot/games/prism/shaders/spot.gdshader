shader_type spatial;
// Prism Breaker: what a piece of glass does to the sunlight on the stone: a tinted shade with a hard edge, bright lines where
// its faces gather the light, and a dark line where it touches. CC BY-SA 4.0.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "res://games/prism/shaders/bench.gdshaderinc"
varying vec3 wpos;
varying flat vec4 tint;
varying flat float high;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = INSTANCE_CUSTOM;
	high = MODEL_MATRIX[1].y - 1.0;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = 0.0;                                    // a cornered outline
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.047 + sin(tint.a * 50.0 + float(i) * 3.3) * 0.45;
		float k = dot(p, vec2(cos(a), sin(a))) / (0.58 + 0.22 * sin(tint.a * 90.0 + float(i) * 5.7));
		r = max(r, k);
	}
	float soft = 0.08 + 0.5 * clamp(high, 0.0, 1.0);
	float in_it = 1.0 - smoothstep(1.0 - soft, 1.0 + soft * 0.5, r);
	// one place where its faces gather the light, drawn out along the sun, off the middle
	vec2 q = p - vec2(sin(tint.a * 31.0), cos(tint.a * 17.0)) * 0.3;
	float turn = tint.a * 6.0;
	q = vec2(q.x * cos(turn) + q.y * sin(turn), q.y * cos(turn) - q.x * sin(turn));
	float hot = exp(-q.x * q.x * 9.0 - pow(q.y + q.x * q.x * 0.5, 2.0) * 160.0) * 2.4 + exp(-dot(q, q) * 5.0) * 0.35;
	float rim = smoothstep(0.35, 1.0, r);
	vec3 lit = sun_col * sun_dir.y * window(wpos) * through(wpos);
	vec3 c = stone(wpos.xz) * (sky_col * 0.75 + lit * pow(max(tint.rgb, vec3(0.01)), vec3(0.35 + 0.4 * rim)) * (mix(0.55, 0.22, rim) + hot * (1.0 - rim)));
	ALBEDO = OUT(c);
	ALPHA = in_it * 0.95;
}
