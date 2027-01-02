shader_type spatial;
#include "wet.gdshaderinc"
// Neon Knuckles' ground in the rain: asphalt, paving, planks or a tarred roof (a scan), water standing in its hollows, rings
// where drops fall, and the street itself mirrored in it: t_mirror is the scene seen by a camera under the ground
// (view3d/knuckles_view_3d.gd), sharp in the puddles and drawn out into streaks where the ground is only wet. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_mirror : filter_linear, repeat_disable;
uniform vec3 mean : source_color = vec3(0.35);
uniform vec3 tint : source_color = vec3(0.25);
uniform float scale = 0.3;
uniform float bump = 1.0;
uniform float pools = 0.5;          // how much of it lies under water
uniform float shine = 1.0;
uniform float rain = 1.0;
uniform float turned = 0.0;
uniform vec4 body[14];              // who stands on it: x, z, size, how dark
uniform vec4 splash[6];             // what fell into it: x, z, age, strength
varying vec3 w;
varying vec3 wn;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
vec2 ring(vec2 p, float cell, float speed) {
	vec2 g = floor(p / cell), f = fract(p / cell) - 0.5;
	float t = TIME * speed + hash(g) * 9.0, k = floor(t); t -= k;
	vec2 d = f - (vec2(hash(g + k), hash(g + k + 7.7)) - 0.5) * 0.5; float l = length(d) + 1e-4;
	float r = t * 0.36, a = smoothstep(0.07, 0.0, abs(l - r)) * (1.0 - t) * (1.0 - t);
	return d / l * sin((l - r) * 60.0) * a;
}
void fragment() {
	float top = smoothstep(0.5, 0.9, wn.y);
	vec2 p = top > 0.5 ? w.xz : vec2(w.x, w.y);
	if (turned > 0.5) p = p.yx;
	vec3 a = LIN(texture(t_col, p * scale).rgb), b = LIN(texture(t_col, p * scale * 0.37 + 0.41).rgb);
	vec3 c = mix(a, b, 0.35) / mean * tint;
	float big = textureLod(t_clouds, w.xz * vec2(0.012, 0.020), 3.0).r, mid = texture(t_clouds, w.xz * 0.19 + 0.3).g, soft = textureLod(t_clouds, w.xz * 0.045 + 0.7, 3.5).g;
	c *= 0.72 + 0.56 * mid;
	float low = big * 0.80 + soft * 0.20 + (1.0 - dot(a, vec3(0.33)) / dot(mean, vec3(0.33))) * 0.010 + (mid - 0.5) * 0.008;
	float pool = smoothstep(-0.05, 0.09, low - (0.66 - 0.30 * pools)) * top;
	float damp = smoothstep(-0.22, 0.06, low - (0.66 - 0.30 * pools));
	vec2 n = (texture(t_nrm, p * scale).xy * 2.0 - 1.0) * bump;
	vec2 drops = (ring(w.xz, 0.42, 1.1) + ring(w.xz + 3.7, 0.31, 1.4)) * rain;
	vec2 wave = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		vec2 d = w.xz - splash[i].xy; float l = length(d) + 1e-3, r = splash[i].z * 2.6;
		wave += d / l * sin((l - r) * 16.0) * exp(-abs(l - r) * 3.0) * splash[i].w * max(1.0 - splash[i].z, 0.0);
	}
	vec2 tilt = mix(n * 0.55 + drops * 0.25, drops * 0.55, pool) + wave * 0.8;
	// what it mirrors
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	vec3 m = vec3(0.0); float sum = 0.0, spread = mix(0.020, 0.0012, pool), j = hash(floor(FRAGCOORD.xy)) - 0.5;
	for (int i = -3; i <= 3; i++) {
		float k = float(i) + j, g = exp(-k * k * 0.16);
		vec2 q = uv + vec2(tilt.x * 0.030 + k * spread * 0.10, tilt.y * 0.085 + k * spread);
		m += min(LIN(textureLod(t_mirror, clamp(q, vec2(0.002), vec2(0.998)), 0.0).rgb), vec3(6.0)) * g; sum += g;
	}
	m /= sum;
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float f = 0.03 + 0.97 * pow(1.0 - nv, 4.0);
	float dark = 1.0;
	for (int i = 0; i < 14; i++) { vec2 d = (w.xz - body[i].xy) / (body[i].z * vec2(1.0, 0.62) + 1e-3); dark *= 1.0 - body[i].w * exp(-dot(d, d) * 2.2); }
	c *= mix(0.80, 0.48, damp);
	ALBEDO = OUT(c * mix(1.0, 0.62, pool) * dark);
	ROUGHNESS = mix(mix(0.62, 0.34, damp), 0.06, pool);
	SPECULAR = mix(0.35, 0.5, pool);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, -tilt.y, 0.0)).xyz * 0.7 * top);
	EMISSION = OUT(m * f * top * shine * mix(0.45 + 0.45 * damp, 1.1, pool) * mix(1.0, dark, 0.5));
}
