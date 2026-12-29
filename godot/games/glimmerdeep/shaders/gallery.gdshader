shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// The walls and floor of the gallery in the last scene: rock above, trodden earth and grit below.
uniform sampler2D t_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rock_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_soil_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grit_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 soil_tint : source_color = vec3(0.42, 0.3, 0.2);
varying vec3 p;
varying vec3 wn;
void vertex() { p = VERTEX; wn = NORMAL; }
void fragment() {
	vec3 w = pow(abs(normalize(wn)), vec3(4.0)); w /= w.x + w.y + w.z;
	vec2 a = p.xy * 0.52, b = p.zy * 0.52 + 0.3, c = p.xz * 0.52 + 0.6;
	vec3 r = LIN(texture(t_rock, a).rgb) * w.z + LIN(texture(t_rock, b).rgb) * w.x + LIN(texture(t_rock, c).rgb) * w.y;
	vec3 rn = texture(t_rock_n, a).rgb * w.z + texture(t_rock_n, b).rgb * w.x + texture(t_rock_n, c).rgb * w.y;
	vec3 g = LIN(texture(t_grit, p.xz * 0.6).rgb), gn = texture(t_grit_n, p.xz * 0.6).rgb;
	vec3 s = LIN(texture(t_soil, p.xz * 0.5).rgb), sn = texture(t_soil_n, p.xz * 0.5).rgb;
	float cl = texture(t_cloud, p.xz * 0.23 + p.y * 0.2).r;
	r = mix(vec3(dot(r, vec3(0.35, 0.45, 0.2))), r, 0.4);        // the scan's rust in veins, not in clouds
	r *= mix(vec3(1.0), vec3(1.25, 0.86, 0.55), smoothstep(0.6, 0.35, COLOR.r) * 0.7);
	r *= mix(0.35, 1.0, smoothstep(0.0, 0.6, COLOR.r));
	float low = smoothstep(0.3, 0.2, p.y + (cl - 0.5) * 0.3 + (dot(r, vec3(0.33)) - 0.2) * 0.5);
	vec3 ground = mix(s / vec3(0.2, 0.09, 0.05) * LIN(soil_tint), g / vec3(0.13, 0.11, 0.08) * LIN(soil_tint) * 0.9, smoothstep(0.35, 0.6, cl));
	vec3 col = mix(r / vec3(0.24, 0.16, 0.1) * mix(LIN(soil_tint), vec3(0.2, 0.185, 0.175), 0.6), ground * 0.8, low);
	vec3 n = mix(rn, mix(sn, gn, smoothstep(0.35, 0.6, cl)), low) * 2.0 - 1.0;
	float wet = smoothstep(0.55, 0.75, cl) * 0.6;
	ALBEDO = OUT(col * mix(1.0, 0.6, wet) * (0.7 + 0.5 * cl));
	ROUGHNESS = mix(0.95, 0.4, wet);
	SPECULAR = 0.4;
	vec3 base = normalize(wn);
	vec3 t1 = normalize(cross(base, vec3(0.0, 0.3, 1.0)));
	vec3 nn = normalize(base + (t1 * n.x + cross(base, t1) * n.y) * 1.3);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nn, 0.0)).xyz);
}
