shader_type sky;
// Nova Wardens: the night over the bay: stars, thin cloud with the city's colours under it. CC BY-SA 4.0.
uniform vec3 neon_a = vec3(0.05, 0.55, 1.0);
uniform vec3 neon_b = vec3(1.0, 0.08, 0.55);
uniform float alarm = 0.0;
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void sky() {
	vec3 d = vec3(EYEDIR.x, abs(EYEDIR.y), EYEDIR.z);                 // the bay shows it a second time
	float y = max(d.y, 0.0);
	vec3 rim = mix(neon_a * 0.055 + neon_b * 0.060 + vec3(0.014, 0.010, 0.014), vec3(0.20, 0.012, 0.010), alarm * 0.7);
	vec3 c = mix(vec3(0.003, 0.004, 0.012), rim, exp(-y * 6.5));
	vec2 q = d.xy / max(-d.z, 0.2);
	vec2 cell = floor(q * 90.0);
	vec2 f = fract(q * 90.0) - 0.5;
	float k = hash(cell);
	c += vec3(0.75, 0.85, 1.0) * step(0.965, k) * exp(-dot(f, f) * 160.0) * (k - 0.96) * 30.0 * smoothstep(0.08, 0.35, y);
	vec2 u = vec2(d.x, d.z) / (y + 0.10);
	float n = texture(t_detail, u * 0.050 + TIME * 0.0006).b * 0.6 + texture(t_detail, u * 0.13 - TIME * 0.0009).b * 0.4;
	float cloud = smoothstep(0.46, 0.72, n) * smoothstep(0.0, 0.12, y);
	vec3 under = mix(neon_a, neon_b, smoothstep(-0.5, 0.5, d.x)) * 0.10 * exp(-y * 2.4) + vec3(0.006, 0.007, 0.014);
	c = mix(c, mix(under, vec3(0.30, 0.02, 0.015) * exp(-y * 2.0), alarm * 0.7), cloud * 0.75);
	COLOR = c;
}
