shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// Fire, or a ghost's mist, in any closed shape: thick where one looks through its middle, gone at its edge, torn by clouds
// that rise through it. Our own shader (CC BY-SA 4.0).
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.3);
uniform vec3 cool : source_color = vec3(1.0, 0.22, 0.03);
uniform float strength = 1.6;
uniform float rise = 1.1;
uniform float torn = 0.9;
uniform float rim = 0.0;          // a ghost shows its edge, a flame its heart
uniform float sway = 0.03;
varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = vec3(sin(w.y * 17.0 - TIME * 9.0 + w.x * 3.0), 0.0, sin(w.y * 13.0 - TIME * 7.3 + w.z * 3.0)) * sway;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
	wpos = w;
}

void fragment() {
	float through = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec2 u = vec2(wpos.x + wpos.z * 0.7, -wpos.y);
	float n = texture(t_cloud, u * 1.3 + vec2(0.0, TIME * rise * 0.9)).r * 0.6 + texture(t_cloud, u * 3.1 + vec2(0.3, TIME * rise * 1.7)).r * 0.4;
	float body = mix(through * through, pow(1.0 - through, 1.5) + 0.22, rim);
	float d = clamp(body * mix(1.0, smoothstep(0.2, 0.65, n) * 1.5, torn), 0.0, 1.0);
	ALBEDO = mix(cool, hot, smoothstep(0.15, 0.75, d)) * d * strength;
}
