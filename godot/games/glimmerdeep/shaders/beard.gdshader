shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Beard and hair in layers (UV2.y: 0 at the skin, 1 at the tips): each keeps fewer and thinner hairs than the one below,
// and they thin out toward the cheek (UV2.x: 0 at the edge).
uniform vec3 dark : source_color = vec3(0.13, 0.1, 0.08);
uniform vec3 pale : source_color = vec3(0.55, 0.48, 0.42);
varying vec3 p;
void vertex() { p = VERTEX; }
float h(vec2 x) { return fract(sin(dot(x, vec2(127.1, 311.7))) * 43758.5); }
vec2 strand(vec2 u) {       // how near a hair's middle, and which hair
	vec2 i = vec2(floor(u.x), 0.0);
	i.y = floor(u.y + h(i) * 7.0);
	float a = h(i);
	float f = abs(fract(u.x) - 0.3 - 0.4 * h(i + 3.7)) * 2.0;
	return vec2(max(1.0 - f * 1.6, 0.0) * step(0.25, a), a);
}
void fragment() {
	float ang = atan(p.x, p.z + 0.02);
	float wob = sin(p.y * 90.0 + ang * 9.0) * 0.012 + sin(p.y * 210.0 - ang * 23.0) * 0.005;
	vec2 a = strand(vec2((ang + wob) * 260.0, p.y * 38.0));
	vec2 b = strand(vec2((ang - wob * 1.4) * 330.0 + 40.0, p.y * 47.0));
	vec2 s = a.x > b.x ? a : b;
	float layer = UV2.y;
	float edge = UV2.x;
	float keep = smoothstep(0.0, 0.5, s.x - layer * 0.55 - (1.0 - edge) * 0.75 + (layer < 0.1 ? 0.75 * edge : 0.0));
	float shade = mix(0.45, 1.25, layer);
	ALBEDO = mix(dark, pale, s.y * s.y * 0.8) * shade;
	ALPHA = keep;
	NORMAL = normalize(NORMAL + vec3((s.y - 0.5) * 0.7, 0.0, 0.0));
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	AO = shade;
}
