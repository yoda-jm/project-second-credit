shader_type spatial;
render_mode cull_back;
// The amoeba: one wet, breathing body wherever the map's B channel says it lives, cells flowing into each other.
uniform sampler2D t_map : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(64.0, 40.0);
uniform vec2 map_from = vec2(-12.0, -9.0);
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;

varying vec3 wp;
varying float v_occ;

float height(vec2 p, out float occ) {
	vec2 q = p + (vec2(textureLod(t_cloud, p * 0.17 + TIME * 0.011, 0.0).r, textureLod(t_cloud, p * 0.17 + 0.4 - TIME * 0.009, 0.0).r) - 0.5) * 0.3;
	occ = textureLod(t_map, (vec2(q.x, -q.y) - map_from + 0.5) / map_size, 0.0).b;
	float s = smoothstep(0.12, 0.95, occ);
	float cells = 0.0;
	for (int i = 0; i < 2; i++) {        // swollen vesicles, each breathing in its own time
		vec2 g = p * (i == 0 ? 2.3 : 4.7) + float(i) * 3.7;
		vec2 c = floor(g);
		float best = 1.0;
		for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) {
			vec2 o = c + vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(o, vec2(12.99, 78.2)), dot(o, vec2(39.3, 11.1)))) * 4375.5);
			float beat = 0.85 + 0.15 * sin(TIME * (1.0 + h.x) * 1.4 + h.y * 6.28);
			best = min(best, length(g - o - 0.2 - 0.6 * h) / beat);
		} }
		cells += sqrt(max(1.0 - best * best, 0.0)) * (i == 0 ? 0.2 : 0.07);
	}
	return -0.55 + s * (0.72 + cells);
}

void vertex() {
	vec2 p = VERTEX.xy + MODEL_MATRIX[3].xy;
	float occ, o2;
	const float e = 0.09;
	float h = height(p, occ);
	float hx = (height(p + vec2(e, 0.0), o2) - height(p - vec2(e, 0.0), o2)) * 0.5;
	float hy = (height(p + vec2(0.0, e), o2) - height(p - vec2(0.0, e), o2)) * 0.5;
	VERTEX.z = h;
	NORMAL = normalize(vec3(-hx, -hy, e));
	wp = vec3(p, h);
	v_occ = occ;
}

void fragment() {
	if (v_occ < 0.16) { discard; }
	float a = texture(t_cloud, wp.xy * 0.5 + TIME * 0.01).r;
	float b = texture(t_cloud, wp.xy * 1.9).r;
	float thick = smoothstep(-0.3, 0.45, wp.z);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 deep = vec3(0.016, 0.04, 0.008), pale = vec3(0.13, 0.19, 0.035);
	vec3 c = mix(deep, pale, clamp(thick * 0.55 + (a - 0.5) * 0.9 + f * 0.3, 0.0, 1.0));
	c = mix(c, vec3(0.2, 0.15, 0.05), smoothstep(0.62, 0.8, b) * 0.5);
	ALBEDO = c;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(b - 0.5, a - 0.5, 0.0, 0.0)).xyz * 0.35);
	ROUGHNESS = 0.16 + 0.15 * b;
	SPECULAR = 0.6;
	EMISSION = vec3(0.06, 0.2, 0.012) * (0.08 + 0.5 * thick * a + 0.25 * f) * (0.8 + 0.2 * sin(TIME * 2.0 + wp.x));
	BACKLIGHT = vec3(0.05, 0.1, 0.01);
}
