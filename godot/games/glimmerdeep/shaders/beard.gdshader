shader_type spatial;
render_mode cull_disabled;
// Beard and hair: strands drawn along the unwrap, thinning out to single hairs at the edge (UV2.x: 0 at the edge).
uniform vec3 dark : source_color = vec3(0.16, 0.115, 0.08);
uniform vec3 pale : source_color = vec3(0.5, 0.43, 0.36);
uniform float edge = 1.0;
varying vec3 p;
void vertex() { p = VERTEX; }
float h(float x) { return fract(sin(x * 127.1) * 43758.5); }
float strand(float x, float y) {
	float i = floor(x);
	float f = fract(x);
	float a = h(i + floor(y * 3.0 + h(i) * 5.0) * 17.0);
	return a * smoothstep(0.0, 0.3, f) * smoothstep(1.0, 0.7, f);
}
void fragment() {
	float ang = atan(p.x, p.z + 0.02) * 95.0;
	float wob = sin(p.y * 160.0 + ang * 0.13) * 0.9;
	float s = max(strand(ang + wob, p.y * 14.0), strand(ang * 1.7 - wob + 40.0, p.y * 19.0) * 0.9);
	ALBEDO = mix(dark, pale, s * s);
	ALPHA = mix(1.0, smoothstep(0.05, 0.2, UV2.x * 1.3 + s * 0.6 - 0.35), edge);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize(NORMAL + vec3((s - 0.4) * 0.9, 0.0, 0.0));
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	ANISOTROPY = 0.5;
}
