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
// The body of the walls behind the laid bricks: crumbly lime mortar in front, coursed brickwork wherever a cut shows its
// sides, mapped by the world so that neighbours carry on. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic;       // the same photographed bricks as in front (4 x 8)
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Bricks laid as in front: five to a cell, ten courses. The bump comes back in t.
vec3 laid(vec2 u, float along, vec3 lime, out vec3 t) {
	vec2 g = vec2(u.x / along, u.y * 10.0);
	g.x += mod(floor(g.y), 2.0) * 0.5;
	vec2 c = floor(g), f = g - c;
	float h = hash(c + 3.7), k = hash(c.yx + 11.3);
	float i = floor(h * 31.99);
	vec2 size = vec2(0.9) / vec2(4.0, 8.0);
	vec2 at = (vec2(mod(i, 4.0), floor(i / 4.0)) + 0.05) / vec2(4.0, 8.0) + f * size;
	vec2 gx = dFdx(u) * vec2(1.0 / along, 10.0) * size, gy = dFdy(u) * vec2(1.0 / along, 10.0) * size;
	vec3 b = mix(LIN(textureGrad(t_col, at, gx, gy).rgb), LIN(textureLod(t_col, vec2(0.5), 9.0).rgb), 0.42);
	b *= 1.5 * mix(0.84, 1.10, k) * (k < 0.06 ? 0.66 : 1.0);
	b = mix(vec3(dot(b, vec3(0.35, 0.45, 0.2))), b, 0.80) * vec3(1.0, 0.93, 0.82);
	vec2 rim = min(f, 1.0 - f) * vec2(along, 0.1);                                  // how far from the brick's edge
	float px = max(length(dFdx(u)), length(dFdy(u)));
	float joint = 1.0 - smoothstep(0.004 - px * 0.5, 0.009 + px * 0.7, min(rim.x, rim.y));
	t = (textureGrad(t_nrm, at, gx, gy).rgb * 2.0 - 1.0) * (1.0 - joint);
	return mix(b, lime * 0.62, joint * 0.85);
}

void fragment() {
	vec3 a = abs(wn);
	vec2 u = a.z > 0.5 ? wp.xy : a.x > 0.5 ? wp.zy : wp.xz;
	vec3 g = texture(t_clouds, u * 1.7).rgb;
	vec3 gg = texture(t_clouds, u * 5.1 + 0.3).rgb;
	vec3 big = texture(t_clouds, u * 0.11).rgb;
	vec3 lime = vec3(0.235, 0.205, 0.165) * (0.45 + 0.5 * g.g + 0.35 * gg.r) * (0.7 + 0.5 * big.g);
	vec3 t;
	vec3 br = laid(u, a.x > 0.5 ? 0.15 : 0.2, lime, t) * (0.50 + 0.55 * big.g);
	float run = texture(t_clouds, vec2(u.x * 0.42, u.y * 0.03)).g;
	br *= mix(1.0, 0.72, smoothstep(0.5, 0.8, run) * (1.0 - a.y));                   // rain ran here
	bool front = a.z > 0.5 && wp.z > 0.0;
	if (a.y > 0.5) { br *= wn.y > 0.0 ? vec3(0.85, 0.9, 0.95) : vec3(0.42, 0.46, 0.5); }
	if (wn.y > 0.5 && wp.z > -1.55) { br = lime * vec3(0.52, 0.47, 0.42); }          // between the paving: sand and dirt
	ALBEDO = ART(front ? lime : br);
	vec3 h = front ? vec3(gg.r - 0.5, texture(t_clouds, u * 5.1 + 0.8).r - 0.5, 0.0) * 0.9 : vec3(t.xy, 0.0) * 0.9;
	vec3 wx = a.x > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), wy = a.y > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wx * h.x + wy * h.y, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
