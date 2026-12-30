shader_type spatial;
// Prism Breaker: a piece of broken glass. A ray goes in by the face we see and runs from wall to wall inside a cut stone of its
// own (planes that turn with the piece) until it finds its way out to the stone, the tray or the room. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/prism/shaders/bench.gdshaderinc"
varying vec3 wpos;
varying vec3 lpos;
varying vec3 lnrm;
varying flat vec4 tint;
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;
varying flat float size;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	lnrm = NORMAL;
	tint = INSTANCE_CUSTOM;
	size = length(MODEL_MATRIX[0].xyz);
	ax = MODEL_MATRIX[0].xyz / size;
	ay = MODEL_MATRIX[1].xyz / size;
	az = MODEL_MATRIX[2].xyz / size;
}
vec3 world(vec3 d) { return ax * d.x + ay * d.y + az * d.z; }
vec3 out_there(vec3 p, vec3 r) {
	if (r.y < -0.03) { return floor_at(p + r * (max(p.y, 0.0) / -r.y)); }
	return env(r, 0.5) + sun_col * smoothstep(0.975, 0.995, dot(r, sun_dir)) * 8.0 * window(p);
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 ln = normalize(lnrm);
	vec3 rip = texture(t_detail, lpos.xy * 0.7 + lpos.z * 0.4 + tint.a).rgb - 0.5;
	ln = normalize(ln + vec3(rip.b, rip.r, -rip.b) * 0.10);
	vec3 n = world(ln);
	if (dot(n, v) > -0.02) { n = normalize(n - v * (dot(n, v) + 0.03)); }
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.042 + 0.958 * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 lit = window(wpos) * mix(vec3(1.0), through(wpos), 0.8);
	vec3 col = out_there(wpos, r) * f;
	vec3 lv = vec3(dot(v, ax), dot(v, ay), dot(v, az));
	vec3 lm = vec3(dot(n, ax), dot(n, ay), dot(n, az));
	vec3 d = refract(lv, lm, 1.0 / 1.52);
	vec3 o = lpos;
	vec3 left = vec3(1.0 - f);
	vec3 absorb = -log(max(tint.rgb, vec3(0.004))) * (0.35 + size * 1.5);
	for (int b = 0; b < 3; b++) {
		float t = 1e3;
		vec3 m = d;
		for (int i = 0; i < 9; i++) {
			float a = float(i) * 2.39996 + tint.a * 6.28;
			float h = 1.0 - (float(i) + 0.5) * 0.2222;
			vec3 p = vec3(sqrt(1.0 - h * h) * vec2(cos(a), sin(a)), h).xzy;
			float den = dot(p, d);
			if (den > 1e-3) {
				float k = (0.30 + 0.09 * sin(float(i) * 4.1 + tint.a * 30.0) - dot(p, o)) / den;
				if (k < t) { t = k; m = p; }
			}
		}
		t = clamp(t, 0.03, 1.2);
		o += d * t;
		left *= exp(-absorb * t);
		vec3 w = -normalize(m + (texture(t_detail, o.xz * 0.6 + tint.a).rgb - 0.5) * 0.16);
		vec3 q = refract(d, w, 1.52);
		if (dot(q, q) > 0.0) {
			float c = 1.0 - clamp(-dot(q, w), 0.0, 1.0);
			float back = 0.04 + 0.96 * c * c * c * c * c;
			vec3 at = wpos + world(o - lpos) * size;
			col += left * (1.0 - back) * out_there(vec3(at.x, max(at.y, 0.0), at.z), world(q));
			left *= back;
		}
		d = reflect(d, w);
		if (max(left.r, max(left.g, left.b)) < 0.03) { break; }
	}
	col += left * (sky_col * 0.6 + sun_col * lit * 0.12);
	col += sun_col * lit * (pow(max(dot(r, sun_dir), 0.0), 400.0) * 9.0 + pow(max(dot(r, sun_dir), 0.0), 40.0) * 0.06);
	ALBEDO = OUT(col);
}
