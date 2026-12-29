shader_type spatial;
render_mode cull_back;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// The amoeba: one wet, breathing body wherever the map's B channel says it lives, cells flowing into each other.
uniform sampler2D t_map : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(64.0, 40.0);
uniform vec2 map_from = vec2(-12.0, -9.0);
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;

varying vec3 wp;
varying float v_occ;

float height(vec2 p, out float occ) {
	vec2 q = p + (vec2(textureLod(t_cloud, p * 0.17 + TIME * 0.011, 4.0).r, textureLod(t_cloud, p * 0.17 + 0.4 - TIME * 0.009, 4.0).r) - 0.5) * 0.3;
	occ = textureLod(t_map, (vec2(q.x, -q.y) - map_from + 0.5) / map_size, 0.0).b;
	float s = sqrt(clamp((occ - 0.12) / 0.8, 0.0, 1.0));      // it bulges, with a round rim
	float cells = 0.0;
	for (int i = 0; i < 2; i++) {        // swollen vesicles, each breathing in its own time
		vec2 g = p * (i == 0 ? 2.3 : 4.7) + float(i) * 3.7;
		vec2 c = floor(g);
		float near = 0.0;
		for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) {
			vec2 o = c + vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(o, vec2(12.99, 78.2)), dot(o, vec2(39.3, 11.1)))) * 4375.5);
			float beat = 0.85 + 0.15 * sin(TIME * (1.0 + h.x) * 1.4 + h.y * 6.28);
			vec2 r = (g - o - 0.2 - 0.6 * h) / beat;
			near += exp(-dot(r, r) * 5.0);
		} }
		cells += min(near, 1.6) * (i == 0 ? 0.16 : 0.05);
	}
	return -0.55 + s * (0.72 + cells);
}

void vertex() {
	vec2 p = VERTEX.xy + MODEL_MATRIX[3].xy;
	float occ;
	float h = height(p, occ);
	VERTEX.z = h;
	wp = vec3(p, h);
	v_occ = occ;
}

void fragment() {
	float occ, o2;
	const float e = 0.05;
	float h0 = height(wp.xy, occ);
	if (occ < 0.13) { discard; }
	vec3 n = normalize(vec3(h0 - height(wp.xy + vec2(e, 0.0), o2), h0 - height(wp.xy + vec2(0.0, e), o2), e * 1.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float a = texture(t_cloud, wp.xy * 0.5 + TIME * 0.01).r;
	float b = texture(t_cloud, wp.xy * 1.9).r;
	float thick = smoothstep(-0.3, 0.45, wp.z);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 deep = vec3(0.008, 0.016, 0.004), pale = vec3(0.075, 0.075, 0.02);
	vec3 c = mix(deep, pale, clamp(thick * 0.55 + (a - 0.5) * 0.9 + f * 0.3, 0.0, 1.0));
	c = mix(c, vec3(0.11, 0.075, 0.03), smoothstep(0.62, 0.8, b) * 0.5);
	float bub = texture(t_cloud, wp.xy * 6.0 + vec2(0.0, -TIME * 0.03)).r;       // small bubbles held in it
	c += vec3(0.05, 0.06, 0.02) * smoothstep(0.72, 0.8, bub);
	c = mix(c, vec3(0.05, 0.065, 0.02), 0.6 * smoothstep(0.4, 0.13, occ));          // thin at the rim: the ground shows
	ALBEDO = OUT(c);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(b - 0.5, a - 0.5, 0.0, 0.0)).xyz * 0.12);
	ROUGHNESS = 0.26 + 0.3 * b;
	SPECULAR = 0.3 * smoothstep(0.13, 0.4, occ);
	EMISSION = OUT(vec3(0.03, 0.065, 0.006) * (0.08 + 0.5 * thick * a + 0.25 * f) * (0.8 + 0.2 * sin(TIME * 2.0 + wp.x)));
	BACKLIGHT = OUT(vec3(0.05, 0.1, 0.01));
}
