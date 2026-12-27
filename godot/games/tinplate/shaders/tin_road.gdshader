shader_type spatial;
// Tinplate Turbo road: scanned asphalt laid along the ribbon, hand-painted lines and kerbs worn by the wheels, the rubber
// of a thousand laps on the racing line, dust along the edges. UV.x runs 0..1 across, UV.y is metres along. Ours (CC BY-SA 4.0).
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D chip : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 line_col : source_color = vec3(0.8, 0.77, 0.68);
uniform vec3 kerb_a : source_color = vec3(0.6, 0.07, 0.045);
uniform vec3 dust : source_color = vec3(0.5, 0.45, 0.37);
uniform float dusty = 0.35;
uniform float start_y = 0.0;
uniform float width = 5.0;
uniform float wet = 0.0;
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float px = fwidth(x) * 0.8;
	float py = fwidth(y) * 0.8;
	vec2 q = w.xz * 0.115;
	// the scan twice at odds, so no crack comes back at every length of it
	vec2 q2 = vec2(-q.y, q.x) * 0.87 + 0.31;
	float odd = smoothstep(0.46, 0.54, texture(cloud, w.xz * 0.031 + 0.6).r * 0.7 + texture(cloud, w.xz * 0.17).r * 0.3);
	vec3 col = mix(texture(t_col, q).rgb, texture(t_col, q2).rgb, odd) * 0.62;
	float rgh = texture(t_rgh, q).r;
	float big = texture(cloud, w.xz * 0.037).r;
	float mid = texture(cloud, w.xz * 0.21 + 0.4).r;
	col *= 0.7 + 0.6 * big;
	// rubber where the cars run: two darker, smoother bands wandering a little
	float line = 0.5 + 0.12 * (texture(cloud, vec2(y * 0.011, 0.2)).r - 0.5);
	float run = exp(-pow((x - line - 0.09) * 13.0, 2.0)) + exp(-pow((x - line + 0.09) * 13.0, 2.0));
	run *= 0.55 + 0.8 * (mid - 0.3);
	col *= 1.0 - 0.45 * clamp(run, 0.0, 1.0);
	// paint, chipped and worn away where it is driven on
	float worn = texture(chip, vec2(x * width, y) * 0.22).r;
	float keep = smoothstep(0.62, 0.45, worn * 0.55 + mid * 0.45 + run * 0.1);
	float kerb = smoothstep(0.07 + px, 0.07 - px, x) + smoothstep(0.93 - px, 0.93 + px, x);
	float kf = fract(y * 0.8);
	float stripe = smoothstep(0.5 - py, 0.5 + py, kf) - smoothstep(1.0 - py, 1.0, kf) + smoothstep(py, 0.0, kf) * 0.5;
	float edge = smoothstep(0.078 - px, 0.078 + px, x) * smoothstep(0.106 + px, 0.106 - px, x) + smoothstep(0.894 - px, 0.894 + px, x) * smoothstep(0.922 + px, 0.922 - px, x);
	float df = fract(y * 0.35);
	float dash = smoothstep(0.488 - px, 0.488 + px, x) * smoothstep(0.512 + px, 0.512 - px, x) * smoothstep(0.55 - py, 0.55 + py, df);
	float ink = clamp(edge + dash, 0.0, 1.0) * (1.0 - kerb) * (0.35 + 0.65 * keep);
	col = mix(col, line_col * (0.65 + 0.35 * big), ink * 0.9);
	col = mix(col, mix(kerb_a, line_col * 0.95, stripe) * (0.6 + 0.6 * mid), kerb * (0.3 + 0.7 * keep));
	float d = abs(y - start_y);
	if (d < 0.6) {
		float chk = mod(floor(x * 12.0) + floor((y - start_y) * 3.4), 2.0);
		col = mix(col, mix(vec3(0.025), line_col * 0.9, chk), (1.0 - kerb) * (0.4 + 0.6 * keep));
	}
	// what blows in from the board gathers against the kerbs
	float side = smoothstep(0.2, 0.0, min(x, 1.0 - x));
	col = mix(col, dust, clamp(side * (mid * 1.9 - 0.55) + smoothstep(0.62, 0.9, big) * 0.35, 0.0, 1.0) * dusty);
	ALBEDO = col;
	vec3 n2 = texture(t_nrm, q2).rgb;
	NORMAL_MAP = mix(texture(t_nrm, q).rgb, vec3(n2.y, 1.0 - n2.x, n2.z), odd);
	NORMAL_MAP_DEPTH = 1.0 - 0.6 * clamp(kerb + ink, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.6 + 0.35 * rgh, 0.45, clamp(ink + kerb * keep, 0.0, 1.0)), 0.13 + 0.25 * mid, wet * smoothstep(0.35, 0.62, big));
	SPECULAR = 0.35;
}
