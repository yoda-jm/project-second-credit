shader_type spatial;
// A hand-knotted rug: the drawing (one quarter, art/textures/rug.png) in five wools, on a scanned pile. (CC BY-SA 4.0)

uniform vec3 field : source_color = vec3(0.5, 0.13, 0.12);
uniform vec3 border : source_color = vec3(0.12, 0.16, 0.3);
uniform vec3 cream : source_color = vec3(0.72, 0.62, 0.45);
uniform vec3 gold : source_color = vec3(0.55, 0.36, 0.14);
uniform sampler2D t_rug : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 h = 1.0 - abs(UV * 2.0 - 1.0);
	vec3 t = texture(t_rug, h).rgb;
	float worn = texture(t_cloud, UV * vec2(2.0, 0.5)).r;
	vec3 col = mix(field, border, t.r);
	col = mix(col, gold, t.b * 0.8);
	col = mix(col, cream, t.g * 0.85);
	col = mix(col, vec3(dot(col, vec3(0.33))) * vec3(1.15, 1.0, 0.8), 0.3 * smoothstep(0.45, 0.75, worn));
	ALBEDO = col * (0.62 + 0.5 * worn);
	NORMAL_MAP = texture(t_nrm, UV * vec2(12.0, 3.0) * 1.6).rgb;
	NORMAL_MAP_DEPTH = 1.6;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	RIM = 0.25;
	RIM_TINT = 0.8;
}
