shader_type spatial;
// Prism Breaker: what a piece of glass does to the sunlight on the stone: a tinted shade with a hard edge, bright lines where
// its faces gather the light, and a dark line where it touches. CC BY-SA 4.0.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "res://games/prism/shaders/bench.gdshaderinc"
varying vec3 wpos;
varying flat vec4 tint;
varying flat float size;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = INSTANCE_CUSTOM;
	size = length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = 0.0;                                    // a cornered outline
	float hot = 0.0;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.047 + sin(tint.a * 50.0 + float(i) * 3.3) * 0.45;
		float k = dot(p, vec2(cos(a), sin(a))) / (0.58 + 0.22 * sin(tint.a * 90.0 + float(i) * 5.7));
		r = max(r, k);
		float b = a + 1.3 + tint.a * 4.0;
		vec2 q = p - 0.25 * vec2(cos(b * 2.0), sin(b * 3.0));
		float l = dot(q, vec2(-sin(b), cos(b))) + 0.25 * dot(q, q);
		hot += exp(-l * l * 900.0) * smoothstep(0.75, 0.2, length(q)) * (i < 3 ? 1.0 : 0.4);
	}
	float soft = mix(0.10, 0.22, UV.y);
	float in_it = 1.0 - smoothstep(1.0 - soft, 1.0 + soft * 0.4, r);
	float edge = exp(-pow((r - 0.9) / 0.05, 2.0)) * 0.7;
	vec3 lit = sun_col * sun_dir.y * window(wpos) * through(wpos);
	vec3 c = stone(wpos.xz) * (sky_col * 0.7 + lit * pow(max(tint.rgb, vec3(0.01)), vec3(0.5)) * (0.30 + hot * 1.6 + edge));
	ALBEDO = OUT(c);
	ALPHA = in_it * 0.95;
}
