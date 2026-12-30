shader_type sky;
// Prism Breaker: the night over the city's horizon. CC BY-SA 4.0.
uniform vec3 neon_a = vec3(0.05, 0.55, 1.0);
uniform vec3 neon_b = vec3(1.0, 0.08, 0.55);
float hash(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
void sky() {
	float y = EYEDIR.y;
	vec3 rim = neon_a * 0.10 + neon_b * 0.13 + vec3(0.03, 0.018, 0.02);
	vec3 c = mix(vec3(0.004, 0.005, 0.013), rim, exp(-max(y, 0.0) * 9.0));
	float az = atan(EYEDIR.x, EYEDIR.z) * 60.0;                       // far towers against the glow
	float h = 0.012 + 0.06 * pow(hash(floor(az)), 3.0);
	float in_it = step(y, h);
	float lit = step(0.6, hash(floor(az * 5.0) + floor(y * 700.0) * 57.0));
	c = mix(c, rim * 0.35 + vec3(1.0, 0.7, 0.4) * lit * 0.12, in_it);
	COLOR = c;
}
