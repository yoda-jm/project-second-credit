shader_type spatial;
// Murky water seen through its cut face: green where the light still reaches, black below, silt drifting. Ours (CC BY-SA 4.0).
render_mode specular_disabled, unshaded, depth_draw_never;
uniform float surface_y = 0.0;
varying vec3 wpos;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float deep = max(0.0, surface_y - wpos.y);
	float rays = noise(vec2(wpos.x * 5.0 + deep * 1.3 + TIME * 0.15, deep * 0.7 - TIME * 0.05)) * 0.6 + noise(vec2(wpos.x * 11.0 + deep * 2.0 - TIME * 0.2, deep)) * 0.4;
	float cloud = noise(wpos.xy * 2.3 + vec2(TIME * 0.05, 0.0)) * 0.6 + noise(wpos.xy * 6.0 - vec2(TIME * 0.04)) * 0.4;
	vec3 c = mix(vec3(0.075, 0.062, 0.03), vec3(0.008, 0.01, 0.006), 1.0 - exp(-deep * 1.9));
	c *= 0.55 + 0.9 * rays * exp(-deep * 1.2) + 0.5 * cloud;
	float wave = 0.012 * sin(wpos.x * 9.0 + TIME * 1.3) + 0.008 * sin(wpos.x * 21.0 - TIME * 1.9);
	c *= 1.0 - 0.6 * smoothstep(0.12, 0.03, abs(deep - 0.07 - wave));          // the dark line under the skin of the water
	c += vec3(0.3, 0.2, 0.1) * smoothstep(0.022, 0.0, abs(deep - 0.018 - wave * 0.5)) * (0.5 + 0.8 * rays);
	float side = abs(fract(wpos.x) - 0.5) * 2.0;
	c *= 1.0 - 0.45 * smoothstep(0.6, 1.0, side);
	ALBEDO = c;
	ALPHA = mix(0.5, 0.985, 1.0 - exp(-deep * 2.6));      // the stones behind go under
}
