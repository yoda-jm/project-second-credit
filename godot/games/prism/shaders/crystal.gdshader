shader_type spatial;
// Prism Breaker: a brick: a block of clear coloured crystal with a bar of light set in its middle, followed ray by ray: in by
// the face we look at, from wall to wall inside, and out to the floor, the next brick or the night. CC BY-SA 4.0.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://games/prism/shaders/arena.gdshaderinc"
uniform vec3 tint = vec3(0.8, 0.05, 0.05);
uniform float hard = 0.0;                   // a cage of light inside: it takes more than one blow
instance uniform float crack = 0.0;
instance uniform float seed = 0.0;
instance uniform float flash = 0.0;
instance uniform float alone = 0.0;         // in the menu
varying vec3 wpos;
varying vec3 lpos;
varying vec3 lnrm;
varying flat mat3 turn;
varying flat vec3 org;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	lpos = VERTEX;
	lnrm = NORMAL;
	org = MODEL_MATRIX[3].xyz;
}

vec3 outside(vec3 q, vec3 r, vec3 n) {
	if (alone > 0.5) { return env(r, 0.6) * 1.5; }
	vec3 w = q + org;
	if (n.y < -0.5) { return floor_at(vec3(w.x, 0.0, w.z)); }
	if (n.y < 0.5) {
		ivec2 c = ivec2(floor(grid(org.xz))) + ivec2(int(round(n.x)), int(round(n.z)));
		vec4 m = brick_at(c);
		if (m.a > 0.25) { return glass_seen(w, r, abs(n), m); }
		return trace(w + r * 0.002, r, 1.0, 4);
	}
	return env(r, 0.6) + orb_seen(w, r, 30.0);
}

// The light a ray gathers from the bar, whose middle line runs along x at half height: near it, and on it.
vec3 bar(vec3 o, vec3 d, float t, out float hit) {
	vec2 p = o.yz - vec2(HIGH * 0.5, 0.0);
	vec2 q = d.yz;
	float a = max(dot(q, q), 1e-4);
	float k = clamp(-dot(p, q) / a, 0.0, t);
	vec2 m = p + q * k;
	float r = length(m);
	float x = abs(o.x + d.x * k);
	float ends = smoothstep(0.40, 0.33, x);
	hit = smoothstep(0.040, 0.030, r) * ends;
	float air = exp(-r * 9.0) * smoothstep(0.58, 0.25, x) + exp(-r * 26.0) * ends;
	return vec3(air) * (0.35 + 0.65 * min(t * 2.0, 1.0));
}

void fragment() {
	vec3 v = transpose(turn) * normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(lnrm);
	vec3 o = lpos;
	vec3 edge = vec3(HALF.x, HIGH * 0.5, HALF.y) - abs(o - vec3(0.0, HIGH * 0.5, 0.0));
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.05 + 0.95 * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 col = (alone > 0.5 || r.y > 0.0 ? env(turn * r, 0.4) + (alone > 0.5 ? vec3(0.0) : orb_seen(wpos, turn * r, 30.0)) : outside(o, turn * r, n)) * f * 1.4;
	vec3 d = refract(v, n, 1.0 / 1.6);
	vec3 left = vec3(1.0 - f);
	vec3 glow = tint * (1.0 + 0.18 * pulse + flash * 5.0);
	vec3 hot = mix(tint, vec3(1.0), 0.55) * (2.3 + 0.5 * pulse + flash * 7.0);
	glow *= 1.0 - 0.80 * hard;                                                       // dark within: what shines is the cage
	hot *= 1.0 - 0.45 * hard;
	vec3 absorb = vec3(1.6, 1.0, 0.8) * hard - log(max(tint, vec3(0.02))) * 1.3;
	o = clamp(o, vec3(-HALF.x, 0.0, -HALF.y) + 0.0005, vec3(HALF.x, HIGH, HALF.y) - 0.0005);
	for (int i = 0; i < 4; i++) {
		vec3 inv = 1.0 / (d + vec3(equal(d, vec3(0.0))) * 1e-5);
		vec3 far = max((vec3(-HALF.x, 0.0, -HALF.y) - o) * inv, (vec3(HALF.x, HIGH, HALF.y) - o) * inv);
		float t = min(far.x, min(far.y, far.z));
		vec3 m = t == far.x ? vec3(sign(d.x), 0.0, 0.0) : t == far.y ? vec3(0.0, sign(d.y), 0.0) : vec3(0.0, 0.0, sign(d.z));
		float hit;
		vec3 air = bar(o, d, t, hit);
		col += left * glow * air * 1.05;
		col += left * hot * hit;
		left *= 1.0 - hit * 0.9;
		if (hard > 0.5 && abs(d.y) > 1e-3) {                                         // the cage: a net of white light under the top
			float tw = (0.50 - o.y) / d.y;
			if (tw > 0.0 && tw < t) {
				vec2 p = (o + d * tw).xz;
				vec2 g = abs(fract(p / vec2(0.159, 0.152) + 0.5) - 0.5) * vec2(0.159, 0.152);
				float w = smoothstep(0.013, 0.004, min(g.x, g.y));
				col += left * w * vec3(0.30, 0.75, 1.0) * (0.75 + 0.3 * pulse + flash * 3.0);
			}
		}
		if (crack > 0.0) {                                                           // broken inside: sheets that catch the light
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec3 pn = normalize(vec3(sin(seed * 9.0 + fk * 2.1), 0.35 * cos(seed * 5.0 + fk), cos(seed * 7.0 + fk * 1.7) * 0.8));
				float den = dot(pn, d);
				float tc = (dot(pn, vec3(0.12 * sin(seed * 31.0 + fk * 4.0), 0.3, 0.08)) - dot(pn, o)) / (abs(den) < 0.02 ? 0.02 : den);
				if (tc > 0.0 && tc < t && crack > fk * 0.3) {
					vec3 p = o + d * tc;
					float ro = texture(t_detail, p.xy * 1.6 + p.z + seed).b;
					float w = smoothstep(0.35, 0.65, ro + crack * 0.35) * 0.7;
					col += left * w * (glow * 0.7 + vec3(0.12, 0.18, 0.24));
					left *= 1.0 - w * 0.5;
				}
			}
		}
		left *= exp(-absorb * t);
		o += d * t;
		vec3 nn = -m;
		vec3 lim = vec3(HALF.x, HIGH * 0.5, HALF.y) - abs(o - vec3(0.0, HIGH * 0.5, 0.0)) + abs(m) * 9.0;      // towards an edge the wall is cut off at an angle
		nn = normalize(nn - sign(o - vec3(0.0, HIGH * 0.5, 0.0)) * step(lim, vec3(0.045)) * 0.8);
		vec3 q = refract(d, nn, 1.6);
		if (dot(q, q) > 0.0) {
			float c = 1.0 - clamp(-dot(q, nn), 0.0, 1.0);
			float back = 0.05 + 0.95 * c * c * c * c * c;
			col += left * (1.0 - back) * outside(turn * o, turn * q, turn * m);
			left *= back;
		}
		d = reflect(d, -m);
		o = clamp(o, vec3(-HALF.x, 0.0, -HALF.y) + 0.0002, vec3(HALF.x, HIGH, HALF.y) - 0.0002);
		if (max(left.r, max(left.g, left.b)) < 0.03) { break; }
	}
	if (alone < 0.5) {                                                               // the ball's light goes into it
		vec3 b = vec3(0.0);
		for (int i = 0; i < 3; i++) {
			vec3 to = orbs[i].xyz - wpos;
			b += orb_col * orbs[i].w / (0.2 + dot(to, to));
		}
		col += tint * b * 0.35;
	}
	float a = min(edge.x + edge.y, min(edge.y + edge.z, edge.x + edge.z));             // the cut edges shine
	col += (glow * 0.9 + 0.10 + vec3(0.15, 0.45, 0.65) * hard) * smoothstep(0.050, 0.022, a);
	ALBEDO = OUT(col);
}
