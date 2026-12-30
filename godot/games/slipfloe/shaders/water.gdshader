shader_type spatial;
// Slipfloe: the open water the blocks were sawn from: black, hardly moving, the sky in it. CC BY-SA 4.0.
render_mode unshaded;
#include "res://games/slipfloe/shaders/lake.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec2 a = texture(t_detail, wpos.xz * 0.11 + TIME * 0.006).br - 0.5;
	vec2 b = texture(t_detail, wpos.zx * 0.19 - TIME * 0.008).br - 0.5;
	vec3 n = normalize(vec3((a.x + b.x) * 0.10, 1.0, (a.x - b.x) * 0.10));
	float f = 0.02 + 0.98 * pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 5.0);
	vec3 r = reflect(v, n);
	vec2 rim = abs(wpos.xz - vec2(-12.0, -3.5)) / vec2(2.5, 2.0);
	float thick = texture(t_detail, wpos.xz * 0.13 + a * 0.01).b * 0.7 + texture(t_detail, wpos.xz * 0.9).b * 0.3;
	float edge = pow(max(rim.x, rim.y), 4.0) * 0.30;
	float slush = smoothstep(0.55, 1.25, thick + edge * 1.6) * (0.55 + 0.9 * dot(texture(t_ice, wpos.xz * 0.21).rgb, vec3(0.6)));                                      // new ice, thin as paper, grows in from the sides
	vec3 col = vec3(0.004, 0.016, 0.022) + env(r, 1.0) * f * 2.6 + sun_col * pow(max(dot(r, sun_dir), 0.0), 220.0) * 1.2;
	ALBEDO = ART(mix(col, vec3(0.16, 0.25, 0.29) * (sky_col + sun_col * 0.25) * (0.7 + 0.6 * texture(t_detail, wpos.zx * 0.5).b), clamp(slush, 0.0, 0.85)));
}
