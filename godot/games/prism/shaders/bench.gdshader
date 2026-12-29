shader_type spatial;
// Prism Breaker: the workbench under the tray: old boards, and the coloured light of the bricks that wait on it. CC BY-SA 4.0.
#include "res://games/prism/shaders/bench.gdshaderinc"
uniform sampler2D t_wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_wood_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_wood_rgh : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec3 v_sun;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wpos.xz * 0.05 + vec2(0.17, 0.02);
	vec3 col = LIN(texture(t_wood, uv).rgb);
	vec3 det = texture(t_detail, wpos.xz * 0.06).rgb;
	col *= 0.75 + 0.5 * det.b;
	vec3 n = texture(t_wood_nrm, uv).rgb * 2.0 - 1.0;
	v_sun = through(wpos);
	ALBEDO = OUT(col * 0.9);
	AO = nook(wpos);
	ROUGHNESS = clamp(texture(t_wood_rgh, uv).r * 0.8 + 0.1, 0.0, 1.0);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n.x, n.z, -n.y, 0.0)).xyz);
}
void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	vec3 c = LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? v_sun : vec3(1.0));
	DIFFUSE_LIGHT += l * c;
	vec3 h = normalize(LIGHT + VIEW);
	float g = mix(120.0, 8.0, ROUGHNESS);
	SPECULAR_LIGHT += l * c * pow(max(dot(NORMAL, h), 0.0), g) * 0.016 * (g + 2.0) / 8.0;
}
