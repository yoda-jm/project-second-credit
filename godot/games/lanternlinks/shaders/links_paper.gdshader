shader_type spatial;
// A lit paper lantern: brightest where the bulb is behind it, the ribs darker, the paper's fibres and stains. Ours (CC BY-SA 4.0).
render_mode cull_back;
uniform float power = 1.0;
uniform vec3 warm : source_color = vec3(1.0, 0.62, 0.3);
varying vec3 p;

float hash(vec2 q) { q = fract(q * vec2(123.34, 456.21)); q += dot(q, q + 45.32); return fract(q.x * q.y); }
float noise(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { p = VERTEX; }

void fragment() {
	float up = p.y + 0.21;                            // from the lantern's middle
	float rib = smoothstep(0.0025, 0.0, abs(mod(up + 0.0118, 0.0235) - 0.01175));
	float a = atan(p.x, p.z);
	float fib = noise(vec2(a * 40.0, up * 160.0)) * 0.6 + noise(vec2(a * 9.0, up * 40.0)) * 0.4;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heart = exp(-dot(vec2(up + 0.02, 0.0), vec2(up + 0.02, 0.0)) * 90.0);
	float lit = (0.25 + 0.95 * heart * pow(face, 1.4)) * (0.82 + 0.3 * fib) * (1.0 - 0.45 * rib);
	vec3 c = mix(warm * vec3(0.85, 0.55, 0.33), vec3(1.0, 0.74, 0.44), clamp(lit - 0.25, 0.0, 1.0));
	ALBEDO = vec3(0.5, 0.42, 0.3) * (0.8 + 0.25 * fib) * (1.0 - 0.3 * rib);
	EMISSION = c * lit * power;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
