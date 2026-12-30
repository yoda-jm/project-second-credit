shader_type spatial;
// Slipfloe: snow that stands up: the cut bank round the arena, the caps on the blocks, what lies on the things about. CC BY-SA 4.0.
#include "res://games/slipfloe/shaders/lake.gdshaderinc"
uniform sampler2D t_snow_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bank = 0.0;               // cut with a spade: strokes down its sides, colder and darker at its foot
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 v_sun;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 a = (texture(t_snow_nrm, wpos.zy * 0.5).rgb * w.x + texture(t_snow_nrm, wpos.xz * 0.5).rgb * w.y + texture(t_snow_nrm, wpos.xy * 0.5).rgb * w.z) * 2.0 - 1.0;
	float g = texture(t_detail, wpos.zy * 2.6).r * w.x + texture(t_detail, wpos.xz * 2.6).r * w.y + texture(t_detail, wpos.xy * 2.6).r * w.z - 0.5;
	float cut = (texture(t_detail, vec2((wpos.x + wpos.z) * 1.1, wpos.y * 0.12)).b - 0.5) * (1.0 - w.y) * bank;
	n = normalize(n + a.xyx * 0.6 + g * 0.50 + cut * 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_sun = through(wpos + wnrm * 0.04);
	float low = bank * smoothstep(0.45, 0.0, wpos.y);
	vec3 snow = mix(vec3(0.87, 0.895, 0.93), vec3(0.66, 0.78, 0.88), low * 0.7) * (0.93 + g * 0.30 + cut * 0.25);
	ALBEDO = ART(snow);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = mix(1.0, 0.6, low);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float spark = step(0.988, texture(t_detail, wpos.xz * 6.1 + wpos.y).r) * step(0.55, texture(t_detail, wpos.zx * 1.3 + v.xz).b);
	EMISSION = ART(snow * warm(wpos, n) + sun_col * v_sun * spark * 0.4);
}
void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 w = mix(vec3(clamp(d, 0.0, 1.0)), vec3(clamp((d + 0.35) / 1.35, 0.0, 1.0)), vec3(0.30, 0.45, 0.65));
	DIFFUSE_LIGHT += w * LIGHT_COLOR / PI * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? v_sun : vec3(1.0));
}
