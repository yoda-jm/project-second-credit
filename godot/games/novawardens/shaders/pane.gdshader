shader_type spatial;
// Nova Wardens: the arena's floor: a sheet of black glass with a net of light in it. What hovers over it is drawn a second time
// behind it (view3d/nova_view_3d.gd) and shines through; its glow, the lamps that pass and the waves of what blows up are worked
// out here. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_always;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform sampler2D field : filter_linear, repeat_disable;            // 56 x 64: what glows in the plane of play, 4 pixels to one
uniform vec4 waves[6];                                              // x, y, how far it has come, how strong
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 det = texture(t_detail, wpos.xy * 0.11).rgb;
	vec3 fine = texture(t_detail, wpos.yx * 0.43 + 0.2).rgb;
	vec3 n = normalize(vec3((fine.r - 0.5) * 0.004 + (det.b - 0.5) * 0.006, (fine.b - 0.5) * 0.006, 1.0));
	vec2 p = wpos.xy - vec2(5.6, 6.4);
	// what hovers over it lights it
	vec2 f = vec2(wpos.x / 11.2, 1.0 - wpos.y / 12.8);
	vec3 shed = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 o = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * vec2(1.6 / 56.0, 1.6 / 64.0);
		shed += texture(field, clamp(f + o, vec2(0.01), vec2(0.99))).rgb;
	}
	shed /= 9.0;
	vec3 lit = shed * 0.9;
	float near = 0.0;
	for (int i = 0; i < 6; i++) {
		if (lamps[i].w > 0.0) {
			vec3 to = lamps[i].xyz - wpos;
			float d2 = dot(to, to);
			lit += lamp_cols[i] * min(lamps[i].w, 3.0) * 0.9 / (0.25 + d2 * 0.8);
			near += min(lamps[i].w, 2.0) * exp(-d2 * 0.55);
		}
	}
	float wave = 0.0;
	for (int i = 0; i < 6; i++) {
		if (waves[i].w > 0.0) {
			float r = length(wpos.xy - waves[i].xy) - waves[i].z;
			wave += waves[i].w * exp(-r * r * (r > 0.0 ? 30.0 : 2.2));
		}
	}
	// the net
	vec2 g = abs(fract(p / 0.8 + 0.5) - 0.5) * 0.8;
	vec2 h = abs(fract(p / 0.2 + 0.5) - 0.5) * 0.2;
	float soft = fwidth(wpos.x) * 0.6;
	float w = 0.010 + soft;
	float big = max(smoothstep(w, w * 0.35, g.x), smoothstep(w, w * 0.35, g.y)) * (0.010 / w);
	float small = max(smoothstep(0.006 + soft, 0.002, h.x), smoothstep(0.006 + soft, 0.002, h.y)) * (0.006 / (0.006 + soft));
	float knot = smoothstep(0.070, 0.05, abs(g.x) + abs(g.y)) * smoothstep(0.016 + soft, 0.005, min(g.x, g.y));
	vec3 tone = mix(neon_b, neon_a, smoothstep(-5.5, 4.5, p.y + sin(p.x * 0.5)));
	tone = mix(tone, vec3(1.0, 0.05, 0.03), alarm * 0.65);
	float on = (0.15 + near * 0.9 + wave * 1.5) * (1.0 - 0.5 * close);
	vec3 net = tone * (big * on + knot * (0.32 + on) + small * (near * 0.35 + wave * 0.6) + wave * 0.05);
	vec3 body = vec3(0.105, 0.115, 0.135) * (0.85 + 0.3 * det.b);
	vec3 c = body * (lit + 0.03) + shed * 0.06 + net;
	// the line they must not reach
	float line = abs(wpos.y - 3.42);
	c += vec3(1.0, 0.04, 0.08) * (smoothstep(0.026, 0.010, line) * (0.30 + 1.6 * alarm) + exp(-line * 5.0) * (0.015 + 0.30 * alarm));
	float fres = 0.05 + 0.95 * pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 5.0);
	c += env(reflect(v, n), 1.4) * (fres * 0.6 + 0.005) * mix(1.0, 0.3, close);
	ALBEDO = OUT(c);
	ALPHA = clamp(0.955 - fres * 0.5, 0.6, 1.0);
}
