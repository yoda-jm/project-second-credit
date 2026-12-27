shader_type spatial;
// Tinplate Turbo gravel trap: scanned gravel, thinning out into the board. UV.x 0 at the barrier, 1 at the outer edge;
// UV.y metres along. Ours (CC BY-SA 4.0).
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.85, 0.77, 0.66);
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 q = w.xz * 0.2;
	vec3 c = texture(t_col, q).rgb;
	float big = texture(cloud, w.xz * 0.13).r;
	float stone = dot(c, vec3(0.33));
	ALBEDO = c * tint * (0.55 + 0.7 * big);
	NORMAL_MAP = texture(t_nrm, q).rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	ALPHA = clamp((smoothstep(1.0, 0.55, UV.x) * 1.5 + stone + big - 1.15) * 5.0, 0.0, 1.0) * smoothstep(0.0, 0.05, UV.x);
}
