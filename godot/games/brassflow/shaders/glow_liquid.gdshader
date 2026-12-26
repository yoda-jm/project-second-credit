shader_type spatial;
// The glow standing in a glass tank: a luminous liquid, deepest and brightest through the middle, darker towards the sides
// and the bottom, with slow billows, rising bubbles and a bright meniscus. Our own shader (CC BY-SA 4.0).
uniform vec4 colour : source_color = vec4(0.10, 0.85, 0.52, 1.0);
uniform float energy = 0.95;
uniform float height = 0.61;
varying vec3 p;
varying vec3 wn;

float hash(vec3 q) {
	q = fract(q * 0.1031);
	q += dot(q, q.zyx + 31.32);
	return fract((q.x + q.y) * q.z);
}
float noise(vec3 q) {
	vec3 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	p = VERTEX;
	wn = NORMAL;
}

void fragment() {
	float c = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float h = clamp(p.y / height, 0.0, 1.0);
	float n = noise(p * vec3(7.0, 5.0, 7.0) + vec3(0.0, -TIME * 0.35, TIME * 0.1)) * 0.6
		+ noise(p * vec3(17.0, 11.0, 17.0) + vec3(TIME * 0.2, -TIME * 0.7, 0.0)) * 0.4;
	float side = 1.0 - smoothstep(0.7, 0.95, abs(wn.y));
	float depth = mix(0.85, pow(c, 1.3), side);
	float k = (0.06 + 1.0 * depth) * (0.25 + 1.15 * n * n * 1.4) * (0.45 + 0.65 * h);
	vec3 q = vec3(atan(p.x, p.z) * 5.0, p.y * 16.0 - TIME * 1.6, 0.0);
	vec2 cell = fract(q.xy) - 0.5;
	float b = hash(vec3(floor(q.xy), 3.0));
	float bubble = step(0.8, b) * smoothstep(0.16, 0.08, length(cell - (b - 0.9) * 2.0)) * side;
	float lip = smoothstep(0.955, 0.985, h) * side;
	// the surface from above: darker in the middle, climbing the glass in a bright ring
	float rim = smoothstep(0.235, 0.275, length(p.xz)) * (1.0 - side);
	k = mix(k * (0.45 + 0.5 * smoothstep(0.0, 0.27, length(p.xz))), k, side);
	lip = max(lip, rim * 0.8);
	ALBEDO = colour.rgb * 0.05;
	ROUGHNESS = 0.15;
	EMISSION = (colour.rgb * k + vec3(0.55, 1.0, 0.75) * (pow(k, 3.0) * 0.12 + bubble * 0.4 + lip * 0.55)) * energy;
}
