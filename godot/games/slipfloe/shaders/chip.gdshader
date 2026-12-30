shader_type spatial;
// Slipfloe: a piece of broken ice. A ray goes in by the face we see and runs from wall to wall inside it
// (its very shape, view3d/floe_shapes.gd) until it finds its way out to the lake or the sky. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/slipfloe/shaders/lake.gdshaderinc"
varying vec3 wpos;
varying vec3 lpos;
varying flat vec4 tint;
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;
varying flat float size;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	tint = INSTANCE_CUSTOM;
	size = length(MODEL_MATRIX[0].xyz);
	ax = MODEL_MATRIX[0].xyz / size;
	ay = MODEL_MATRIX[1].xyz / size;
	az = MODEL_MATRIX[2].xyz / size;
}
uniform vec4 planes[7];
uniform int plane_n = 7;
uniform vec4 balls[4];
uniform int ball_n = 4;

vec3 world(vec3 d) { return ax * d.x + ay * d.y + az * d.z; }
vec3 out_there(vec3 p, vec3 r) {
	if (r.y < -0.03) { return lake_at(vec3(p.x, 0.0, p.z) + vec3(r.x, 0.0, r.z) * (max(p.y, 0.0) / -r.y), r); }
	return env(r, 0.5) + sun_col * smoothstep(0.9955, 0.998, dot(r, sun_dir)) * 5.0;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	// the face we are on: exact, so that every edge is as sharp as glass
	vec3 ln = vec3(0.0, 1.0, 0.0);
	float near = 1e3;
	float next = 1e3;
	bool cut = false;
	for (int i = 0; i < plane_n + ball_n; i++) {
		float k;
		vec3 q;
		if (i < plane_n) { k = abs(planes[i].w - dot(planes[i].xyz, lpos)); q = planes[i].xyz; }
		else { vec4 s = balls[i - plane_n]; q = s.xyz - lpos; float l = length(q); k = abs(l - s.w); q /= l; }
		if (k < near) { next = near; near = k; ln = q; cut = i >= plane_n; } else { next = min(next, k); }
	}
	float arris = smoothstep(0.022, 0.004, next - near);                        // the very edge is a little worn: it catches light
	float ring = cut ? sin(length(lpos - vec3(0.35, 0.2, 0.3)) * 46.0 + tint.a * 9.0) : 0.0;     // the ripples of a break
	ln = normalize(ln + normalize(lpos) * ring * 0.035 + normalize(lpos) * arris * 0.5);
	vec3 n = world(ln);
	if (dot(n, v) > -0.02) { n = normalize(n - v * (dot(n, v) + 0.03)); }
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 lit = through(wpos);
	vec3 col = out_there(wpos, r) * f;
	vec3 lv = vec3(dot(v, ax), dot(v, ay), dot(v, az));
	vec3 lm = vec3(dot(n, ax), dot(n, ay), dot(n, az));
	vec3 d = refract(lv, lm, 1.0 / 1.31);
	vec3 o = lpos;
	vec3 left = vec3(1.0 - f);
	vec3 absorb = -log(DEEP) * (0.25 + size * 1.2);
	for (int b = 0; b < 5; b++) {
		float t = 1e3;
		vec3 m = d;
		for (int i = 0; i < plane_n; i++) {
			float den = dot(planes[i].xyz, d);
			if (den > 1e-3) {
				float k = (planes[i].w - dot(planes[i].xyz, o)) / den;
				if (k < t) { t = k; m = planes[i].xyz; }
			}
		}
		for (int i = 0; i < ball_n; i++) {
			vec3 c = balls[i].xyz - o;
			float h = dot(c, d);
			float disc = h * h - dot(c, c) + balls[i].w * balls[i].w;
			if (h > 0.0 && disc > 0.0) {
				float k = h - sqrt(disc);
				if (k > 0.01 && k < t) { t = k; m = (c - d * k) / balls[i].w; }
			}
		}
		t = clamp(t, 0.0, 1.6);
		o += d * t;
		left *= exp(-absorb * t);
		vec3 w = -m;
		vec3 q = refract(d, w, 1.31);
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
	col += sun_col * lit * (pow(max(dot(r, sun_dir), 0.0), 1500.0) * 6.0 + pow(max(dot(r, sun_dir), 0.0), 40.0) * 0.03);
	col += (sky_col * 0.5 + sun_col * lit * 0.35) * arris * 0.45 * smoothstep(0.45, 0.8, texture(t_detail, lpos.xz * 1.7 + lpos.y + tint.a).b);
	float rough = clamp(0.12 + 0.55 * smoothstep(0.35, 1.15, texture(t_detail, lpos.xy * 0.45 + lpos.zx * 0.31 + tint.a * 3.0, 1.5).b) + arris * 0.3, 0.0, 0.9);     // broken ice is white where it is crushed
	vec3 white = vec3(0.82, 0.90, 0.95) * (sky_col * (0.65 + 0.35 * n.y) + sun_col * lit * (max(dot(n, sun_dir), 0.0) * 0.8 + 0.12) + warm(wpos, n));
	ALBEDO = ART(mix(col, white, rough));
}
