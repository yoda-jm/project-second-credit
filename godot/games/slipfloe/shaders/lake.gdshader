shader_type spatial;
// Slipfloe: the frozen lake and the snow the wind has left on it, one sheet: bare ice where the snow is thin, drifts beyond.
// COLOR.r: how much snow lies there. What is drawn on the lake by the sun comes through the blocks. CC BY-SA 4.0.
#include "res://games/slipfloe/shaders/lake.gdshaderinc"
uniform sampler2D t_snow_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_worn_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 hole = vec4(0.0);          // the open water: x0, z0, x1, z1
varying vec3 wpos;
varying float more;
varying vec3 v_sun;
varying float v_snow;
uniform vec4 feet[8];                   // who stands on it: x, z, how wide, there or not
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	more = COLOR.r;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float s = dusting(wpos.xz, more);
	v_snow = s;
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 a = texture(t_snow_nrm, wpos.xz * 0.17).rgb * 2.0 - 1.0;
	vec3 b = texture(t_worn_nrm, wpos.zx * 0.31 + 0.3).rgb * 2.0 - vec3(1.15, 1.15, 1.0);
	float deep = smoothstep(0.15, 0.6, more);
	vec2 tilt = a.xy * mix(0.5, 1.5, deep) + b.yx * mix(0.9, 0.55, deep);
	float lip = dusting(wpos.xz + sun_dir.xz * 0.05, more) - s;                       // the edge of a patch stands up a little
	float grain = texture(t_detail, wpos.xz * 3.1).r - 0.5;
	vec3 ns = normalize(up + vec3(tilt.x, 0.0, -tilt.y) * 0.55 - vec3(sun_dir.x, 0.0, sun_dir.z) * lip * 1.6 + vec3(grain, 0.0, grain) * 0.10);
	vec3 det = texture(t_detail, wpos.xz * 0.23).rgb;
	vec3 ni = normalize(vec3((det.b - 0.5) * 0.05, 1.0, (det.r - 0.5) * 0.03));
	vec3 n = normalize(mix(ni, ns, s));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_sun = through(wpos);
	vec3 ice = lake_ice(wpos.xz, v);
	vec3 snow = vec3(0.86, 0.885, 0.92) * (0.93 + 0.14 * grain) * mix(0.90, 1.0, texture(t_detail, wpos.xz * 0.09).b);
	ALBEDO = ART(mix(ice, snow, s));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float f = 0.02 + 0.98 * pow(1.0 - clamp(-dot(v, ni), 0.0, 1.0), 5.0);
	vec3 r = reflect(v, ni);
	float gl = max(dot(r, sun_dir), 0.0);
	vec3 shine = env(r, 2.5) * (f + 0.03) * mix(1.6, 0.5, det.b) + sun_col * v_sun * (pow(gl, 300.0) * 1.5 + pow(gl, 14.0) * 0.045 * det.b);
	float spark = step(0.990, texture(t_detail, wpos.xz * 7.3).r) * step(0.6, texture(t_detail, wpos.zx * 1.3 + v.xz).b);
	EMISSION = ART(mix(shine, sun_col * v_sun * spark * 0.35, s) + mix(ice, snow, s) * warm(wpos, n));
	vec2 to = wpos.xz - hero.xy;                       // a pool of light goes with the otter
	float pool = exp(-dot(to, to) * 1.5) * hero.z * calm;
	EMISSION += ART(vec3(0.42, 0.62, 0.70) * pool * (0.75 + 0.5 * det.b));
	float under = 1.0;
	for (int i = 0; i < 8; i++) {
		vec2 q = wpos.xz - feet[i].xy;
		under *= 1.0 - feet[i].w * 0.80 * exp(-dot(q, q) / (feet[i].z * feet[i].z));
	}
	ALBEDO *= mix(1.0, under, 0.75);
	EMISSION *= under;
	AO = nook(wpos) * under;
	AO_LIGHT_AFFECT = 0.0;
}
void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);                     // light goes on a little inside snow
	vec3 w = mix(vec3(l), mix(vec3(l), vec3(wrap), vec3(0.30, 0.45, 0.65)), v_snow);
	DIFFUSE_LIGHT += w * LIGHT_COLOR / PI * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? v_sun : vec3(1.0));
}
