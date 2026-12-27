shader_type spatial;
// The skin of black standing water seen almost edge on: dark, with broken glints of the torches. Ours (CC BY-SA 4.0).
render_mode unshaded;
varying vec3 wpos;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float w = noise(p * vec2(7.0, 16.0) + vec2(TIME * 0.3, TIME * 0.2)) * 0.6 + noise(p * vec2(15.0, 34.0) - vec2(TIME * 0.4, 0.0)) * 0.4;
	float back = smoothstep(0.5, -0.8, p.y);          // the far side mirrors the lit wall
	vec3 c = mix(vec3(0.012, 0.014, 0.008), vec3(0.1, 0.06, 0.03), back * (0.35 + 0.65 * w));
	c += vec3(0.55, 0.27, 0.09) * smoothstep(0.66, 0.82, w) * (0.25 + 0.75 * back);
	ALBEDO = c;
}
