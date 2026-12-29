shader_type spatial;
// Prism Breaker: the ball, a polished bearing: it mirrors the bricks, the stone, the tray and the room. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/prism/shaders/bench.gdshaderinc"
uniform vec3 metal = vec3(0.30, 0.30, 0.31);
uniform float alone = 0.0;           // in the menu there is no stone under it
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 opos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	opos = VERTEX;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 s = texture(t_detail, opos.xy * 3.0 + opos.z).rgb;
	vec3 n = normalize(normalize(wnrm) + (s - 0.5) * 0.012);
	vec3 r = reflect(v, n);
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	vec3 f = metal + (1.0 - metal) * c * c * c * c * c;
	vec3 col = alone > 0.5 ? env(r, 0.0) * 1.4 : trace(wpos, r, 0.0, 14);
	vec3 lit = alone > 0.5 ? vec3(1.0) : through(wpos) * window(wpos);
	float smear = smoothstep(0.45, 0.8, s.b) * 0.10;
	col = mix(col, sky_col, smear);
	col += sun_col * lit * (smoothstep(0.9975, 0.999, dot(r, sun_dir)) * 14.0 + pow(max(dot(r, sun_dir), 0.0), 60.0) * 0.15);
	float under = alone > 0.5 ? 1.0 : mix(0.25, 1.0, smoothstep(-1.0, -0.1, n.y));
	ALBEDO = OUT(col * f * under);
}
