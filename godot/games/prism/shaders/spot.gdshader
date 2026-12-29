shader_type spatial;
// Prism Breaker: the patch of coloured sunlight a splinter throws on the stone. CC BY-SA 4.0.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "res://games/prism/shaders/bench.gdshaderinc"
varying vec3 wpos;
varying flat vec4 tint;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.22 * sin(a * 3.0 + tint.a * 40.0) + 0.12 * sin(a * 5.0 + tint.a * 90.0));
	float in_it = smoothstep(0.9, 0.62, r);
	float hot = smoothstep(0.45, 0.0, length(p - vec2(0.12, 0.2))) * 1.3 + smoothstep(0.12, 0.0, abs(r - 0.6)) * 0.4;
	vec3 lit = sun_col * sun_dir.y * window(wpos) * through(wpos);
	vec3 c = stone(wpos.xz) * (sky_col * 0.85 + lit * pow(tint.rgb, vec3(0.45)) * (0.45 + hot));
	ALBEDO = OUT(c);
	ALPHA = in_it * 0.85;
}
