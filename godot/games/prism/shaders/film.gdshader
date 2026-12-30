shader_type canvas_item;
// Prism Breaker: the camera: a little dark in the corners, a little grain where it is dark. CC BY-SA 4.0.
uniform float strength = 1.0;
float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void fragment() {
	vec2 c = (UV - 0.5) * vec2(1.0, 0.75);
	float v = smoothstep(0.28, 0.72, length(c)) * 0.4;
	vec2 p = floor(FRAGCOORD.xy / 1.5) + floor(fract(TIME) * 24.0) * 17.0;
	float g = (h(p) + h(p + 71.3) - 1.0) * 0.05;
	float light = max(g, 0.0);
	float a = v + abs(g) * (1.0 - v);
	COLOR = vec4(vec3(light > 0.0 ? 0.6 * light / max(a, 1e-3) : 0.0), a * strength);
}
