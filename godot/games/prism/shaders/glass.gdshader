shader_type spatial;
// Prism Breaker: a brick of cast glass, followed ray by ray: in by the face we look at, from wall to wall inside, and out to the
// stone, the next brick or the room. Bubbles and streaks as the mould left them; the hard ones have wire cast in. CC BY-SA 4.0.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://games/prism/shaders/bench.gdshaderinc"
uniform vec3 tint = vec3(0.8, 0.05, 0.05);    // what is left of white after one unit of it
uniform float wired = 0.0;
instance uniform float crack = 0.0;
instance uniform float seed = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec3 org;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	org = MODEL_MATRIX[3].xyz;
}

// What lies outside, for a ray that leaves the brick at q by the face n.
vec3 outside(vec3 q, vec3 r, vec3 n) {
	vec3 w = q + org;
	if (n.y < -0.5) { return floor_at(vec3(w.x, 0.0, w.z)); }
	if (n.y < 0.5) {
		ivec2 c = ivec2(floor(grid(org.xz))) + ivec2(int(round(n.x)), int(round(n.z)));
		vec4 m = brick_at(c);
		if (m.a > 0.25) { return glass_seen(w, r, abs(n), m, 0.8) * 2.4; }
		if (abs(org.x) < 6.6) { return trace(w + r * 0.002, r, 1.0, 4); }
		if (r.y < 0.0) { return floor_at(w + r * ((w.y + 0.6) / -r.y)); }         // on the bench
	}
	return env(r, 1.0) + sun_col * smoothstep(0.985, 0.995, dot(r, sun_dir)) * 6.0;
}

float bubbles(vec3 o, vec3 d, float px) {
	float s = 0.0;
	for (int i = 0; i < 3; i++) {
		float y = 0.12 + 0.17 * float(i);
		float t = (y - o.y) / d.y;
		if (t < 0.0) { continue; }
		vec2 p = (o + d * t).xz;
		if (abs(p.x) > HALF.x || abs(p.y) > HALF.y) { continue; }
		vec2 g = p * (6.0 + float(i) * 2.5) + seed * 17.3 + float(i) * 5.1;
		vec2 c = floor(g);
		vec2 h = hash2(c);
		if (h.x < 0.62) { continue; }
		float r = 0.05 + 0.13 * h.y * h.y;
		float q = length(fract(g) - 0.5 - (hash2(c + 9.1) - 0.5) * 0.6);
		s += smoothstep(r, r * 0.72, q) * (0.35 + smoothstep(r * 0.75, r * 0.25, q)) * (q < r * 0.55 ? 1.0 : -0.9);
	}
	return s;
}

void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	vec3 o = wpos - org;
	vec3 wob = textureLod(t_detail, (abs(n.y) > 0.7 ? o.xz : o.xy + o.zz) * 0.6 + seed * 0.37, 4.0).rgb;
	vec3 wob2 = textureLod(t_detail, (abs(n.y) > 0.7 ? o.zx : o.yx + o.zz) * 0.6 + seed * 0.61, 4.0).rgb;
	vec2 own = hash2(vec2(seed * 91.0, seed * 37.0)) - 0.5;                             // cast by hand: no face quite true
	n = normalize(n + vec3(own.x, 0.0, own.y) * 0.07 * (abs(n.y) > 0.5 ? 1.0 : 0.3) + vec3(wob.b - 0.5, 0.0, wob2.b - 0.5) * 0.09);                    // the mould's skin
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 col = (n.y > 0.5 || r.y > 0.3 ? env(r, 0.5) : outside(o, r, vec3(0.0, 0.0, 1.0))) * f;
	vec3 lit = through(wpos + n * 0.02) * window(wpos);
	col += sun_col * lit * (smoothstep(0.996, 0.9985, dot(r, sun_dir)) * 5.0 + pow(max(dot(r, sun_dir), 0.0), 90.0) * 0.12);
	vec3 d = refract(v, n, 1.0 / 1.52);
	vec3 left = vec3(1.0 - f);
	vec3 absorb = -log(max(tint, vec3(0.004))) * (1.35 + 0.5 * (fract(seed * 7.31) - 0.5));        // no two melts alike
	o = clamp(o, vec3(-HALF.x, 0.0, -HALF.y) + 0.0005, vec3(HALF.x, HIGH, HALF.y) - 0.0005);
	float bub = bubbles(o, d, 0.0);
	vec3 first = o;
	for (int i = 0; i < 4; i++) {
		vec3 inv = 1.0 / (d + vec3(equal(d, vec3(0.0))) * 1e-5);
		vec3 far = max((vec3(-HALF.x, 0.0, -HALF.y) - o) * inv, (vec3(HALF.x, HIGH, HALF.y) - o) * inv);
		float t = min(far.x, min(far.y, far.z));
		vec3 m = t == far.x ? vec3(sign(d.x), 0.0, 0.0) : t == far.y ? vec3(0.0, sign(d.y), 0.0) : vec3(0.0, 0.0, sign(d.z));
		if (wired > 0.5 && d.y * d.y > 1e-6) {                                         // steel wire, half way up
			float tw = (0.33 - o.y) / d.y;
			if (tw > 0.0 && tw < t) {
				vec2 p = (o + d * tw).xz;
				vec2 g = abs(fract(p / vec2(0.159, 0.152) + 0.5) - 0.5) * vec2(0.159, 0.152);
				float w = smoothstep(0.0125, 0.0085, min(g.x, g.y));
				float sheen = 1.0 - min(g.x, g.y) / 0.0125;
				col += left * exp(-absorb * tw) * w * (sky_col * 0.35 + sun_col * 0.35 * sheen * window(wpos));
				left *= 1.0 - w * 0.95;
			}
		}
		if (crack > 0.0) {                                                           // broken inside: bright flakes from where it was hit
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec3 pn = normalize(vec3(sin(seed * 9.0 + fk * 2.1), 0.35 * cos(seed * 5.0 + fk), cos(seed * 7.0 + fk * 1.7) * 0.8));
				float den = dot(pn, d);
				float tc = (dot(pn, vec3(0.12 * sin(seed * 31.0 + fk * 4.0), 0.3, 0.08)) - dot(pn, o)) / (abs(den) < 0.02 ? 0.02 : den);
				if (tc > 0.0 && tc < t && crack > fk * 0.3) {
					vec3 p = o + d * tc;
					float ro = texture(t_detail, p.xy * 1.6 + p.z + seed).b;
					float rip = texture(t_detail, vec2(length(p - vec3(0.0, 0.3, 0.2)) * 2.2, 0.3 + fk * 0.2)).b;
					float w = smoothstep(0.35, 0.65, ro + crack * 0.35) * 0.8;
					col += left * exp(-absorb * tc) * w * (sky_col * 0.7 + sun_col * window(wpos) * (0.12 + 0.75 * rip * rip));
					left *= 1.0 - w * 0.6;
				}
			}
		}
		left *= exp(-absorb * t);
		o += d * t;
		vec3 nn = normalize(-m + (vec3(textureLod(t_detail, o.xz * 0.7 + seed, 4.0).b, 0.5, textureLod(t_detail, o.zx * 0.7 + seed * 2.0, 4.0).b) - 0.5) * 0.10);
		vec3 lim = vec3(HALF.x, HIGH * 0.5, HALF.y) - abs(o - vec3(0.0, HIGH * 0.5, 0.0)) + abs(m) * 9.0;      // towards an edge the wall rounds off
		nn = normalize(nn - sign(o - vec3(0.0, HIGH * 0.5, 0.0)) * pow(clamp(1.0 - lim / 0.07, vec3(0.0), vec3(1.0)), vec3(2.0)) * 0.9);
		vec3 q = refract(d, nn, 1.52);
		if (dot(q, q) > 0.0) {
			float c = 1.0 - clamp(-dot(q, nn), 0.0, 1.0);
			float back = 0.04 + 0.96 * c * c * c * c * c;
			vec3 e = outside(o, q, m);
			if (i == 0) { e *= 1.0 + clamp(bub, -0.8, 1.6) * 0.8; }
			col += left * (1.0 - back) * e;
			left *= back;
		}
		d = reflect(d, -m);
		o = clamp(o, vec3(-HALF.x, 0.0, -HALF.y) + 0.0002, vec3(HALF.x, HIGH, HALF.y) - 0.0002);
		if (max(left.r, max(left.g, left.b)) < 0.02) { break; }
	}
	col += left * (sky_col * 0.5 + sun_col * 0.08 * lit);
	col += (tint * 0.8 + tint * tint * 0.4) * sun_col * lit * 0.018;                      // cast glass is a little cloudy: it holds some light
	// dust and finger marks on top
	float dust = smoothstep(0.5, 0.9, wob.b * 0.6 + texture(t_detail, first.xz * 2.7 + seed).b * 0.5) * max(n.y, 0.0);
	col += (sky_col + sun_col * lit * 0.4) * dust * 0.03;
	ALBEDO = OUT(col);
}
