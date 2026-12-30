shader_type spatial;
// Slipfloe: a block sawn from the lake, followed ray by ray: in by the face we look at, from wall to wall inside, and out to the
// lake, the next block or the sky. White snow ice on top, clear black ice below with its columns of bubbles, cracks where it was
// dropped, saw marks and frost on its sides. A lantern has a flame in it, another a crab. CC BY-SA 4.0.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://games/slipfloe/shaders/lake.gdshaderinc"
uniform sampler2D t_crab : source_color, filter_linear_mipmap, repeat_disable;
instance uniform float seed = 0.0;
instance uniform float kind = 0.0;            // 0 ice, 1 a lantern, 2 a creature
instance uniform float power = 1.0;           // of the flame
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec3 org;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	org = MODEL_MATRIX[3].xyz;
}

vec3 outside(vec3 q, vec3 r, vec3 n) {
	vec3 w = q + org;
	if (n.y < -0.5) { return lake_at(vec3(w.x, 0.0, w.z), r) * mix(0.42, 0.85, smoothstep(-0.45, -0.95, r.y)); }
	if (n.y < 0.5) {
		ivec2 c = ivec2(floor(grid(org.xz))) + ivec2(int(round(n.x)), int(round(n.z)));
		if (cell_at(c).a > 0.5) { return (sky_col * 0.55 + sun_col * 0.16) * vec3(0.45, 0.82, 0.92) + FLAME * cell_at(c).g * 0.8; }
		if (r.y < -0.02) { return lake_at(w + r * (w.y / -r.y), r); }
	}
	return env(r, 1.5) + sun_col * smoothstep(0.97, 0.995, dot(r, sun_dir)) * 2.5;
}

void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 gn = normalize(wnrm);
	vec3 o = wpos - org;
	bool top = gn.y > 0.6;
	vec2 face = top ? o.xz : vec2(abs(gn.x) > abs(gn.z) ? o.z : o.x, o.y);
	vec2 fs = face + seed * vec2(3.7, 5.1) + (top ? 0.0 : dot(sign(gn.xz), vec2(0.31, 0.57)));
	vec3 d1 = texture(t_detail, fs * 0.7, 1.0).rgb;
	vec3 d2 = texture(t_detail, fs * vec2(2.9, top ? 2.9 : 0.35)).rgb;              // on the sides: the strokes of the saw
	vec3 bump = vec3(d1.b - 0.5, d2.g - 0.5, d2.b - 0.5);
	vec3 n = normalize(gn + (top ? vec3(bump.x, 0.0, bump.y) * 0.10 : vec3(bump.y, bump.z * 0.3, bump.y) * 0.22));
	vec3 lit = through(wpos + gn * 0.03);
	vec3 hi = abs(o - vec3(0.0, HIGH * 0.5, 0.0)) - vec3(HALF, HIGH * 0.5, HALF);
	float e1 = max(hi.x, max(hi.y, hi.z));
	float mid = hi.x + hi.y + hi.z - e1 - min(hi.x, min(hi.y, hi.z));
	float wear = texture(t_detail, vec2(o.x + o.y * 0.7, o.z - o.y) * 0.9 + seed * 5.0).b;
	float arris = smoothstep(-0.020 - 0.09 * wear * wear * wear, -0.006, mid + (d2.b - 0.5) * 0.02) * mix(0.35, 1.0, smoothstep(0.35, 0.7, wear));              // near an edge it is bruised white
	// frost: what of the face is not clear
	float frost = clamp((top ? 0.13 : 0.07) + (top ? 0.24 : 0.20) * smoothstep(0.50, 1.10, d1.b * 0.80 + d2.b * 0.26) + arris * 0.55, 0.0, 0.92) * (top && kind > 0.5 ? 0.5 : 1.0);
	float line = smoothstep(-0.075, -0.035, mid);                                        // in play every block has its pale edge
	frost = max(frost, calm * (top ? (kind > 0.5 ? 0.0 : 0.34) + 0.5 * line : 0.35 * line));
	vec3 white = (top ? vec3(0.66, 0.90, 1.0) : vec3(0.72, 0.90, 0.98)) * (sky_col * (0.62 + 0.38 * n.y) + sun_col * lit * (max(dot(n, sun_dir), 0.0) * 0.85 + 0.10) + warm(wpos, gn) * 0.6);
	white += vec3(0.30, 0.72, 0.85) * sun_col * lit * 0.05;                              // light that comes out from within
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 col = env(vec3(r.x, abs(r.y), r.z), 2.0) * f;
	float gl = max(dot(r, sun_dir), 0.0);
	col += sun_col * lit * (pow(gl, 500.0) * 3.0 + pow(gl, 40.0) * 0.16 + pow(gl, 9.0) * 0.03);
	vec3 melt = textureLod(t_detail, fs * 0.40 + 0.7, 5.5).rgb - 0.5;                    // it bends what is behind it, never evenly
	vec3 d = refract(v, normalize(mix(gn, n, 0.12) + (top ? vec3(melt.b, 0.0, melt.g) : vec3(melt.b * abs(gn.z), melt.g * 0.8, melt.b * abs(gn.x))) * 0.40), 1.0 / 1.31);
	vec3 left = vec3(1.0 - f);
	float clean = fract(seed * 23.7);                                                    // some blocks have hardly a bubble
	vec3 absorb = -log(DEEP) * (1.0 + 0.5 * (fract(seed * 7.31) - 0.5));
	o = clamp(o, vec3(-HALF, 0.0, -HALF) + 0.0005, vec3(HALF, HIGH, HALF) - 0.0005);
	vec3 glow = kind > 0.5 && kind < 1.5 ? FLAME * power * 0.16 : vec3(0.0);
	for (int i = 0; i < 3; i++) {
		vec3 inv = 1.0 / (d + vec3(equal(d, vec3(0.0))) * 1e-5);
		vec3 far = max((vec3(-HALF, 0.0, -HALF) - o) * inv, (vec3(HALF, HIGH, HALF) - o) * inv);
		float t = min(far.x, min(far.y, far.z));
		vec3 m = t == far.x ? vec3(sign(d.x), 0.0, 0.0) : t == far.y ? vec3(0.0, sign(d.y), 0.0) : vec3(0.0, 0.0, sign(d.z));
		if (i == 0) {
			if (kind > 1.5 && abs(d.y) > 0.02) {                                         // the creature, half way down
				float tc = (0.44 - o.y) / d.y;
				if (tc > 0.0 && tc < t) {
					vec2 p = (o + d * tc).xz;
					float turn = floor(seed * 4.0) * 1.5708 + 0.4;
					p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
					p += (textureLod(t_detail, (o + d * tc).xz * 0.8 + seed, 4.0).br - 0.5) * 0.10;       // bent a little by the ice over it
					vec4 c = texture(t_crab, p / 0.80 + 0.5, 0.7);
					vec3 light = sky_col * 1.0 + sun_col * 0.42;
					col += left * exp(-absorb * tc * 1.8) * c.a * LIN(c.rgb) * mix(vec3(1.0), vec3(1.7, 0.42, 0.26), calm) * light * 1.25;
					left *= 1.0 - c.a;
				}
			}
			for (int k = 0; k < (kind > 1.5 ? 1 : 3); k++) {                              // cracks: bent sheets that catch the light
				float fk = float(k);
				vec3 pn = normalize(vec3(sin(seed * 39.0 + fk * 2.1), 0.5 * cos(seed * 25.0 + fk * 3.0), cos(seed * 47.0 + fk * 1.7)));
				float den = dot(pn, d);
				vec3 at = vec3(0.22 * sin(seed * 31.0 + fk * 4.0), 0.4 + 0.25 * sin(seed * 13.0 + fk), 0.22 * cos(seed * 21.0 + fk * 5.0));
				float tc = dot(pn, at - o) / (abs(den) < 0.03 ? 0.03 : den);
				if (tc > 0.0 && tc < t) {
					vec3 p = o + d * tc;
					vec3 u = texture(t_detail, vec2(dot(p, vec3(pn.z, 0.3, -pn.x)), p.y) * 0.9 + seed + fk * 0.3, 2.5).rgb;
					float edge = 0.42 - length(p - at) + (u.b - 0.5) * 0.5;
					float w = smoothstep(0.0, 0.16, edge) * (0.08 + 0.40 * smoothstep(0.35, 1.0, u.g) + 0.35 * exp(-edge * 12.0));
					w = clamp(w, 0.0, 0.8) * step(fract(seed * 17.0 + fk * 0.37), 0.72);
					col += left * exp(-absorb * tc) * w * vec3(0.78, 0.92, 0.97) * (sky_col * 0.9 + sun_col * lit * (0.12 + 0.4 * u.r) + glow * 8.0);
					left *= 1.0 - w * 0.75;
				}
			}
			for (int k = 0; k < 3; k++) {                                                // bubbles, sheet under sheet, white discs seen from above
				float y = 0.72 - 0.21 * float(k);
				float tb = (y - o.y) / d.y;
				if (tb < 0.0 || tb > t) { continue; }
				vec2 bp = (o + d * tb).xz;
				float crowd = smoothstep(0.40 + 0.5 * clean, 0.60 + 0.5 * clean, textureLod(t_detail, bp * 0.45 + seed * 11.0 + float(k) * 0.05, 5.0).b);
				vec2 g = bp * (6.0 + float(k) * 5.0 + floor(clean * 3.0) * 3.0) + seed * 57.3 + float(k) * 5.1;
				vec2 c = floor(g);
				vec2 h = hash2(c);
				float rr = 0.05 + 0.42 * h.y * h.y * h.y;
				float q = length(fract(g) - 0.5 - (hash2(c + 9.1) - 0.5) * 0.4);
				float w = crowd * step(0.35, h.x) * smoothstep(rr, rr * 0.8, q) * (0.22 + 0.6 * smoothstep(rr * 0.45, rr, q));
				col += left * exp(-absorb * tb) * w * (sky_col + sun_col * lit * 0.22 + glow * 6.0);
				left *= 1.0 - w * 0.7;
			}
		}
		// the ice itself holds a little light, most in the white crust on top
		vec3 p0 = o + d * t * 0.25;
		vec3 p1 = o + d * t * 0.7;
		float murk = 0.0;
		murk += 0.08 + 0.75 * smoothstep(0.74, 0.90, p0.y + (d1.b - 0.5) * 0.22) + 0.5 * smoothstep(0.3, 1.0, texture(t_detail, p0.xz * 0.9 + p0.y * 0.2 + seed, 2.0).b);
		murk += 0.08 + 0.75 * smoothstep(0.74, 0.90, p1.y + (d1.b - 0.5) * 0.22) + 0.5 * smoothstep(0.3, 1.0, texture(t_detail, p1.xz * 0.9 + p1.y * 0.2 + seed, 2.0).b);
		float held = 1.0 - exp(-murk * (kind > 1.5 && i == 0 ? 0.12 : 0.27) * t);
		if (glow.r > 0.0) {                                                              // the flame in it: all the light it throws our way along the ray
			vec3 c = vec3(0.0, 0.40, 0.0) - o;
			float b = dot(c, d);
			float hh = sqrt(max(dot(c, c) - b * b, 0.0006));
			float sum = (atan((t - b) / hh) + atan(b / hh)) / hh;
			col += left * exp(-absorb * max(b, 0.0) * 0.6) * glow * sum;
			vec3 q = (o + d * clamp(b, 0.0, t) - vec3(0.0, 0.43, 0.0)) * vec3(1.0, 0.42, 1.0);
			col += left * vec3(1.0, 0.74, 0.36) * smoothstep(0.050, 0.022, length(q)) * 14.0 * power;
			// its candle
			float A = dot(d.xz, d.xz);
			float B = dot(o.xz, d.xz);
			float D = B * B - A * (dot(o.xz, o.xz) - 0.0090);
			if (D > 0.0) {
				float tc = (-B - sqrt(D)) / A;
				float th = (0.33 - o.y) / d.y;
				vec3 pt = o + d * tc;
				if (pt.y > 0.33 && th > 0.0) { tc = th; pt = o + d * th; }
				if (tc > 0.0 && tc < t && pt.y <= 0.3301 && pt.y > 0.05 && dot(pt.xz, pt.xz) < 0.0095) {
					float w = 0.9;
					col += left * exp(-absorb * tc) * w * vec3(0.9, 0.80, 0.62) * (sky_col * 0.7 + sun_col * 0.1 + FLAME * power * (0.5 + 5.0 * smoothstep(0.12, 0.33, pt.y)));
					left *= 1.0 - w;
				}
			}
		}
		col += left * held * vec3(0.62, 0.86, 0.93) * (sky_col * 0.75 + sun_col * (0.05 + 0.26 * lit * smoothstep(-0.1, 0.9, (o + d * t * 0.5).y)) + glow * 2.0);
		left *= (1.0 - held) * exp(-absorb * t);
		o += d * t;
		if (m.y < -0.5) {                                                                // it lies on the lake, ice on ice: nothing is thrown back there
			vec3 w = o + org;
			col += left * lake_at(vec3(w.x, 0.0, w.z), d) * vec3(0.55, 0.62, 0.65);
			left = vec3(0.0);
			break;
		}
		// the way it bends
		vec3 nn = normalize(-m + (vec3(textureLod(t_detail, o.xz * 0.5 + seed, 5.0).b, 0.5, textureLod(t_detail, o.zx * 0.5 + o.y * 0.4, 5.0).b) - 0.5) * 0.35);
		vec3 q = refract(d, nn, 1.31);
		if (dot(q, q) > 0.0) {
			float c = 1.0 - clamp(-dot(q, nn), 0.0, 1.0);
			float back = 0.02 + 0.98 * c * c * c * c * c;
			float far_frost = m.y < -0.5 ? 0.06 : 0.16;
			vec3 e = outside(o, q, m) * (1.0 - far_frost) + far_frost * vec3(0.8, 0.9, 0.95) * (sky_col * 0.6 + sun_col * (dot(m, sun_dir) > 0.0 && m.y < 0.5 ? 0.36 : 0.08) * mix(vec3(1.0), lit, 0.5));
			vec3 rag = texture(t_detail, (abs(m.y) > 0.5 ? o.xz : vec2(o.x + o.z, o.y)) * vec2(1.1, 0.8) + seed * 3.0, 1.5).rgb;
			e *= 0.72 + 0.56 * mix(rag.b, rag.g, 0.4);                                  // no wall is even
			col += left * (1.0 - back) * e;
			left *= back;
		}
		d = reflect(d, -m);
		o = clamp(o, vec3(-HALF, 0.0, -HALF) + 0.0002, vec3(HALF, HIGH, HALF) - 0.0002);
		if (max(left.r, max(left.g, left.b)) < 0.08) { break; }
	}
	col += left * (sky_col * 0.4 + sun_col * 0.05);
	vec3 fl = wpos - org - vec3(0.0, 0.43, 0.0);
	col = mix(col, white + glow * 0.55 / (0.10 + dot(fl, fl) * 1.6), frost);
	col += sun_col * lit * step(0.988, texture(t_detail, fs * 9.0).r) * pow(gl, 6.0) * 1.2;       // a glint here and there
	ALBEDO = ART(col);
}
