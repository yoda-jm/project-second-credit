shader_type spatial;
// The jungle at the top of the stairs, out of focus: bright haze between dark leaves. Ours (CC BY-SA 4.0).
render_mode unshaded, shadows_disabled;
varying vec3 at;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void vertex() { at = VERTEX; }

void fragment() {
	vec3 c = mix(vec3(0.2, 0.32, 0.1), vec3(1.25, 1.35, 1.1), smoothstep(0.7, 1.9, at.y));
	for (int k = 0; k < 3; k++) {                 // round blurred spots of light and leaf
		float s = 5.0 + float(k) * 3.0;
		vec2 p = at.xy * s + float(k) * 7.3;
		vec2 i = floor(p), f = fract(p) - 0.5;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float h = hash(i + o + float(k) * 11.0);
			vec2 q = f - o - (vec2(h, fract(h * 17.3)) - 0.5) * 0.8;
			float disc = smoothstep(0.75, 0.45, length(q));
			vec3 t = h > 0.55 ? vec3(1.5, 1.6, 1.2) : vec3(0.1, 0.2, 0.05);
			c = mix(c, t, disc * 0.28);
		}
	}
	ALBEDO = c;
}
