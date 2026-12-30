shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define ART(c) (c)
#endif
// The rooms' far wall, one surface behind the whole building: old plaster over brick, broken away in places, gloss paint to
// shoulder height long ago, soot over the lamps, and rust and damp running down. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D b_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D b_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 paint : source_color = vec3(0.30, 0.36, 0.31);
uniform vec4 lamps[24];       // where a lamp hangs (x, y), how strong its soot
varying vec3 wp;
float gone(vec2 p) {
	vec3 a = texture(t_clouds, p * 0.031 + 0.17).rgb, b = texture(t_clouds, p * 0.13).rgb, c = texture(t_clouds, p * 0.6).rgb;
	return a.b * 0.62 + b.g * 0.3 + c.g * 0.16;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xy;
	vec3 big = texture(t_clouds, p * 0.045).rgb, mid = texture(t_clouds, p * 0.21 + 0.4).rgb, fine = texture(t_clouds, p * 1.15).rgb;
	// two readings of the photograph, so that it never repeats in sight
	vec2 u = p * 0.19, v = vec2(-p.y, p.x) * 0.23 + 0.37;
	float w = smoothstep(0.4, 0.6, mid.b);
	vec3 c = mix(LIN(texture(t_col, u).rgb), LIN(texture(t_col, v).rgb), w);
	vec3 n = mix(texture(t_nrm, u).rgb * 2.0 - 1.0, (texture(t_nrm, v).rgb * 2.0 - 1.0).yxz * vec3(-1.0, 1.0, 1.0), w);
	float r = texture(t_rgh, u).r;
	float lum = dot(c, vec3(0.3, 0.5, 0.2)) / 0.24;
	c = mix(c, vec3(0.30, 0.265, 0.21) * lum, 0.55);
	// gloss paint, flaking
	float dado = smoothstep(0.44, 0.475, texture(t_clouds, p * 0.085 + 0.6).g * 0.62 + texture(t_clouds, p * 0.45).g * 0.20 + fine.g * 0.07 + big.b * 0.2);
	c = mix(c, LIN(paint) * (0.65 + 0.35 * lum), dado * 0.85);
	float shine = dado;
	// brick where the plaster fell
	float e = gone(p), k = smoothstep(0.655, 0.662, e), lip = smoothstep(0.625, 0.655, e) * (1.0 - k);
	vec2 q = p * 0.42;
	vec3 bc = LIN(texture(b_col, q).rgb) * vec3(0.85, 0.74, 0.66), bn = texture(b_nrm, q).rgb * 2.0 - 1.0;
	float under = smoothstep(0.86, 0.66, e) * 0.8;         // in the shade of the plaster's edge
	c = mix(c, bc * (1.0 - 0.55 * under), k);
	c = mix(c, vec3(0.40, 0.36, 0.30), lip * 0.22);
	n = mix(n, bn, k);
	vec2 g = vec2(gone(p + vec2(0.03, 0.0)) - e, gone(p + vec2(0.0, 0.03)) - e) * 8.0;
	n.xy += g * (lip + k * under * 0.5);
	shine *= 1.0 - k;
	// damp, rust, soot
	float run = texture(t_clouds, vec2(p.x * 0.55, p.y * 0.035)).g * 0.6 + texture(t_clouds, vec2(p.x * 1.7, p.y * 0.07)).g * 0.4;
	c *= mix(1.0, 0.42, smoothstep(0.55, 0.85, run) * smoothstep(0.35, 0.7, mid.g + 0.1) * 0.8);
	c = mix(c, c * vec3(0.75, 0.42, 0.22), smoothstep(0.66, 0.9, run * 0.6 + big.g * 0.4) * 0.5);
	c *= mix(1.0, 0.5, smoothstep(0.5, 0.95, big.b));
	for (int i = 0; i < 24; i++) {
		vec2 d = p - lamps[i].xy; d.y -= 0.5; d.x *= 1.5;
		c *= 1.0 - lamps[i].z * 0.6 * exp(-dot(d, d) * (d.y > 0.0 ? 0.9 : 3.0)) * (0.6 + 0.6 * mid.g);
	}
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, 0.72);
	c = mix(vec3(0.105, 0.098, 0.082), c, 0.72) * 0.50;      // the rooms are deep and dim: what moves in front must stand out
	ALBEDO = ART(c);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(n.xy * 0.62, 0.0, 0.0)).xyz);
	ROUGHNESS = mix(0.78 + r * 0.22, 0.42 + 0.25 * fine.g, shine * 0.8);
	SPECULAR = 0.35;
}
