shader_type sky;
// What the launcher's floating objects mirror: a dark studio with a few soft lamps. It is never seen itself.

float lamp(vec3 d, vec3 at, vec2 size) {
	vec3 n = normalize(at);
	vec3 u = normalize(cross(vec3(0.0, 1.0, 0.01), n));
	vec3 v = cross(n, u);
	float f = dot(d, n);
	vec2 p = vec2(dot(d, u), dot(d, v)) / max(f, 0.001);
	vec2 e = smoothstep(size, size * 0.7, abs(p));
	return f > 0.0 ? e.x * e.y : 0.0;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.05, 0.04, 0.045), vec3(0.16, 0.18, 0.24), smoothstep(-0.6, 0.9, d.y));
	c += vec3(4.5, 4.0, 3.3) * lamp(d, vec3(-0.5, 0.8, 0.6), vec2(0.5, 0.28));
	c += vec3(1.1, 1.9, 2.8) * lamp(d, vec3(-1.0, 0.1, 0.2), vec2(0.18, 0.7));
	c += vec3(2.6, 1.7, 0.9) * lamp(d, vec3(1.0, 0.25, 0.1), vec2(0.25, 0.6));
	COLOR = c;
}
