// Lantern Links: the pin's pennant waves in the evening breeze (more towards its free end) and glows a little.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 cloth : source_color = vec3(0.75, 0.36, 0.04);
uniform float glow = 0.0;

uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_n : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
	float along = clamp(VERTEX.x / 0.32, 0.0, 1.0);
	float w = sin(TIME * 5.0 - VERTEX.x * 18.0) * 0.035 + sin(TIME * 8.3 - VERTEX.x * 31.0) * 0.012;
	VERTEX.z += w * along;
	VERTEX.y -= along * along * 0.02;
}

void fragment() {
	// sun-bleached canvas with a stitched hem
	float w = dot(texture(weave, pos.xy * 7.0).rgb, vec3(0.33));
	float fade = texture(weave, pos.xy * 0.7).g;
	vec3 c = mix(cloth, vec3(0.6, 0.5, 0.33), 0.25 + 0.3 * fade) * (0.45 + 1.1 * w);
	c *= 0.86 + 0.14 * smoothstep(0.0, 0.008, abs(pos.x - 0.035));
	ALBEDO = c;
	NORMAL_MAP = texture(weave_n, pos.xy * 7.0).rgb;
	ROUGHNESS = 0.95;
	EMISSION = cloth * glow;
	BACKLIGHT = c * 0.45;
}
