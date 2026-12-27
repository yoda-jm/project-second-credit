shader_type spatial;
// Tinplate Turbo board: the ground scan laid twice at odds so it never repeats, lighter and darker by broad clouds, an
// optional second colour, trodden along the board's rim. Ours (CC BY-SA 4.0).
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 other : source_color = vec3(0.5);
uniform float other_amount = 0.0;
uniform float tile = 0.1;
uniform float twice = 1.0;          // 0 for planks and setts, which must stay in line
uniform float bump = 1.0;
uniform float wet = 0.0;
uniform float sheen = 0.2;
uniform float snow = 0.0;
uniform vec2 board_min = vec2(-9.0, -6.5);
uniform vec2 board_max = vec2(57.0, 34.5);
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = w.xz * tile;
	vec2 q = vec2(-p.y, p.x) * 0.83 + 0.37;
	float big = texture(cloud, w.xz * 0.019).r;
	float mid = texture(cloud, w.xz * 0.11 + 0.2).r;
	float m = smoothstep(0.42, 0.58, big * 0.6 + mid * 0.4) * twice;
	vec3 col = mix(texture(t_col, p).rgb, texture(t_col, q).rgb, m);
	vec3 n1 = texture(t_nrm, p).rgb;
	vec3 n2 = texture(t_nrm, q).rgb;
	n2.xy = vec2(n2.y, 1.0 - n2.x);
	col = min(col, vec3(0.62, 0.5, 0.4) + snow);      // no shell or straw brighter than the light allows
	float l = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, other * l * 2.6, other_amount * smoothstep(0.35, 0.65, mid * 0.5 + texture(cloud, w.zx * 0.047).r * 0.5));
	col *= tint * (0.62 + 0.76 * big) * (0.8 + 0.4 * mid);
	vec2 e = min(w.xz - board_min, board_max - w.xz);
	col *= mix(0.55, 1.0, smoothstep(0.0, 2.5, min(e.x, e.y) + mid));
	float pool = wet * smoothstep(0.5, 0.66, big * 0.5 + mid * 0.5);
	ALBEDO = col * mix(1.0, 0.55, pool);
	NORMAL_MAP = mix(n1, n2, m);
	NORMAL_MAP_DEPTH = bump * (1.0 - 0.8 * pool);
	ROUGHNESS = mix(0.72 + 0.28 * texture(t_rgh, p).r, 0.13, pool);
	SPECULAR = mix(sheen, 0.5, pool);
}
