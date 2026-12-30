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
	float slush = smoothstep(0.62, 0.72, texture(t_detail, wpos.xz * 0.33 + a * 0.05).b);
	vec3 col = vec3(0.004, 0.016, 0.022) + env(r, 1.0) * f * 1.6 + sun_col * pow(max(dot(r, sun_dir), 0.0), 220.0) * 1.2;
	ALBEDO = ART(mix(col, vec3(0.30, 0.42, 0.48) * (sky_col + sun_col * 0.3), slush * 0.5));
}
