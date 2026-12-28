shader_type spatial;
// A papered wall: a damask printed in two inks on heavy paper (the figure of a scanned jacquard), drops hung side by side,
// faded where the sun reached and darkened by lamp smoke near the ceiling. Our own shader (CC BY-SA 4.0).

uniform vec3 base : source_color = vec3(0.3, 0.46, 0.5);
uniform vec3 ink : source_color = vec3(0.2, 0.3, 0.35);
uniform sampler2D t_fig : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform bool along_z = false;
uniform float ceiling = 10.2;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = vec2(along_z ? wp.z : wp.x, wp.y);
	float drop = floor(q.x / 1.1);
	float seam = abs(fract(q.x / 1.1) - 0.5) * 2.2;   // 1.1 at the seam between two drops
	vec2 u = vec2(q.y + drop * 0.004, q.x) * 0.42;     // the figure stands upright: the scan lies on its side
	float fig = texture(t_fig, u).r;
	float old = texture(t_cloud, q * 0.07).r;
	float fine = texture(t_cloud, q * 0.6).r;
	vec3 col = mix(base, ink, fig * (0.62 + 0.3 * fine));
	col *= 0.8 + 0.4 * old;
	col = mix(col, vec3(dot(col, vec3(0.33))) * vec3(1.1, 1.0, 0.82), 0.25 * smoothstep(0.4, 0.8, old));
	col *= mix(1.0, 0.66, smoothstep(ceiling - 2.6, ceiling, q.y) * (0.6 + 0.6 * fine));
	col *= 1.0 - 0.35 * smoothstep(1.092, 1.1, seam);
	ALBEDO = col;
	ROUGHNESS = mix(0.82, 0.5, fig) + (texture(t_rgh, q * 0.5).r - 0.5) * 0.2;
	SPECULAR = 0.35;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(t_nrm, q * 0.7).rgb, 0.9);
	NORMAL_MAP_DEPTH = 0.7;
}
