shader_type spatial;
// Inkstorm: the storm: ink drawn up into quills by what burns in it: wet black, its fire seen in the gaps and along every edge.
// CC BY-SA 4.0.
render_mode cull_back;
uniform float now = 0.0;
uniform vec3 storm_col = vec3(0.45, 0.10, 1.0);
varying vec3 wpos;
varying float tip;
float field(vec3 p) {
	vec3 q = p * 5.2 + vec3(now * 0.9, now * 0.6, -now * 0.7);
	float a = sin(q.x) * sin(q.y) * sin(q.z) + 0.5 * sin(q.x * 1.7 + 1.0) * sin(q.y * 1.9) * sin(q.z * 1.6 + 2.0);
	return pow(clamp(abs(a) * 1.25, 0.0, 1.0), 1.6);
}
void vertex() {
	vec3 p = normalize(VERTEX);
	float h = field(p);
	tip = h;
	VERTEX = p * (0.27 + 0.05 * sin(now * 5.0 + p.y * 4.0) + h * 0.36) * vec3(1.0, 0.75, 1.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = cross(dFdx(wpos), dFdy(wpos));
	float big = length(n);
	n = big > 1e-12 ? n / big : -v;                                          // as it shrinks to nothing: no direction to be had
	n = dot(n, v) > 0.0 ? -n : n;
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	float deep = 1.0 - smoothstep(0.0, 0.16, tip);
	ALBEDO = vec3(0.006, 0.005, 0.010);
	ROUGHNESS = 0.28;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = storm_col * (pow(c, 2.5) * 0.9 + deep * 1.1 + 0.03) + mix(storm_col, vec3(1.0), 0.5) * pow(deep, 6.0) * 1.2;
}
