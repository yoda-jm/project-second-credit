shader_type spatial;
// Slipfloe: a scanned thing left out in the snow: white where it looks up, a little frost everywhere. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float snow = 0.5;              // how much of what looks up is covered
varying vec3 wpos;
varying vec3 wnrm;
float cover(vec3 p, float up) {
	float m = texture(t_detail, p.xz * 0.45 + p.y * 0.2).b * 0.6 + texture(t_detail, p.zx * 1.7).b * 0.4;
	return smoothstep(0.0, 0.16, m - 1.02 + snow * 0.92 * smoothstep(0.55, 0.92, up));
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	VERTEX += NORMAL * cover(wpos, wnrm.y) * 0.022 / length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	vec3 arm = texture(t_arm, UV).rgb;
	float s = cover(wpos, normalize(wnrm).y);
	float g = texture(t_detail, wpos.xz * 2.6 + wpos.y).r - 0.5;
	float rime = 0.14 * smoothstep(0.6, 1.0, texture(t_detail, wpos.xy * 1.9 + wpos.z).b);
	vec3 c = texture(t_col, UV).rgb * tint.rgb;
	c = mix(c, vec3(0.74, 0.80, 0.86), rime);
	ALBEDO = mix(c, vec3(0.86, 0.885, 0.92) * (0.95 + g * 0.2), s);
	NORMAL_MAP = mix(texture(t_nrm, UV).rgb, vec3(0.5 + g * 0.2, 0.5 - g * 0.2, 1.0), s);
	ROUGHNESS = mix(arm.g, 1.0, s);
	METALLIC = arm.b * (1.0 - s);
	SPECULAR = mix(0.4, 0.1, s);
	AO = mix(arm.r, 1.0, s);
	AO_LIGHT_AFFECT = 0.3;
}
