// The lawn's colour at a place, for the ground and for the blades standing on it. Ours (CC BY-SA 4.0).
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : filter_linear_mipmap, repeat_enable;
uniform vec4 box = vec4(0.0, 0.0, 8.0, 4.0);   // the course: x, z, width, depth
uniform vec3 tint : source_color = vec3(0.36, 0.42, 0.25);

vec3 lawn(vec2 p, out float m, out float d) {
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float big = texture(t_rgh, p * 0.021).r * 0.6 + texture(t_rgh, q * 0.057).r * 0.4;
	m = smoothstep(0.35, 0.65, texture(t_rgh, q * 0.013 + 0.3).r);
	vec3 c = mix(texture(t_col, p * 0.55).rgb, texture(t_col, q * 0.37 + 0.4).rgb, m);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 green = l * vec3(0.7, 0.95, 0.44) * 1.05;
	vec2 cl = clamp(p, box.xy, box.xy + box.zw);
	d = distance(p, cl);
	float worn = smoothstep(1.5, 0.35, d + (big - 0.6) * 2.2) * 0.6;
	c = mix(mix(c, green, 0.72), c * vec3(0.9, 0.72, 0.5), worn);
	c *= tint * 2.0 * (0.7 + 0.55 * big);
	c *= mix(0.45, 1.0, smoothstep(0.0, 0.22, d));                   // the foot of the plinth is in its shade
	return c;
}
