shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "wet.gdshaderinc"
// A window on a wet night: what is behind it blurred by breath on the pane, drops standing and running on it. CC BY-SA 4.0.
uniform sampler2D t_screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform float fog = 0.9;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 drop(vec2 p, float cell, float run) {
	vec2 q = p / vec2(cell, cell * 2.2); float col = hash(vec2(floor(q.x), 3.0));
	q.y += TIME * run * (0.4 + col) + col * 7.0;
	vec2 g = floor(q), f = fract(q) - 0.5; float h = hash(g);
	vec2 d = (f - (vec2(h, hash(g + 5.1)) - 0.5) * 0.6) * vec2(1.0, 2.0); float r = 0.05 + 0.15 * h * h, l = length(d);
	float k = smoothstep(r, r * 0.6, l) * step(0.45, hash(g + 1.3));
	return vec3(d / max(r, 0.01) * k, k);
}
void fragment() {
	vec2 p = w.xy; float cl = texture(t_clouds, p * 0.35).r, fine = texture(t_clouds, p * 1.9).g;
	vec3 a = drop(p, 0.05, 0.0), b = drop(p + 1.7, 0.085, 0.35);
	float wet = max(a.z, b.z);
	float mist = clamp((0.35 + 0.9 * cl + 0.35 * fine) * fog, 0.0, 1.0) * (1.0 - wet * 0.75);
	vec2 uv = SCREEN_UV - (a.xy + b.xy) * vec2(0.010, -0.016);
	vec3 c = LIN(textureLod(t_screen, uv, mist * 4.6).rgb) * 0.6 + LIN(textureLod(t_screen, uv + vec2(0.006, 0.004) * mist, mist * 5.4).rgb) * 0.4;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * vec3(0.9, 0.98, 1.05), 0.18 * mist);
	ALBEDO = vec3(0.01);
	ROUGHNESS = mix(0.06, 0.4, mist); SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + vec3(a.xy + b.xy, 0.0) * vec3(0.5, -0.5, 0.0));
	EMISSION = OUT(c * (0.80 + 0.35 * wet));
}
