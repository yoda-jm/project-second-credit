shader_type sky;
// The winter sky: a photograph (winter_lake_01, Poly Haven, CC0) turned so that its sun stands where the game's does, with
// the sun's own disc, and snow-light from below the horizon.

uniform sampler2D photo : filter_linear, repeat_enable;
uniform float gain = 1.0;
uniform vec3 below : source_color = vec3(0.72, 0.77, 0.86);

void sky() {
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 0.3, 1.0);
	float az = atan(EYEDIR.x, EYEDIR.z) - atan(sun.x, sun.z);
	// the photographed sun stands 12.3 degrees up, the game's 20: the sky is stretched to bring them together
	float el = asin(clamp(EYEDIR.y, -1.0, 1.0));
	el = el < 0.349 ? el * 0.615 : 0.2147 + (el - 0.349) * 1.11;
	vec2 uv = vec2(0.5 - az / TAU, 0.5 - el / PI);
	vec3 c = textureLod(photo, uv, 0.0).rgb * gain;
	c = mix(c, below * 0.62, smoothstep(0.0, -0.06, EYEDIR.y));
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		c += vec3(1.0, 0.92, 0.8) * smoothstep(0.99985, 0.99993, dot(EYEDIR, sun)) * 18.0;
	}
	if (AT_CUBEMAP_PASS) {
		c = min(c, vec3(2.2));      // the sun itself is the lamp's business: no slab of glare on the ice
	}
	COLOR = c;
}
