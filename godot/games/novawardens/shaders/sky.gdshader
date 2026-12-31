shader_type sky;
// Nova Wardens: the glow of the city's horizon, all round the arena; darkness over it. The arena stands up before us: its up is
// our way back. CC BY-SA 4.0.
uniform vec3 neon_a = vec3(0.05, 0.55, 1.0);
uniform vec3 neon_b = vec3(1.0, 0.08, 0.55);
uniform float alarm = 0.0;
void sky() {
	vec3 rim = mix(neon_a * 0.10 + neon_b * 0.13 + vec3(0.03, 0.018, 0.02), vec3(0.25, 0.015, 0.012), alarm * 0.7);
	COLOR = mix(vec3(0.004, 0.005, 0.013), rim, exp(-max(EYEDIR.z, 0.0) * 9.0));
}
