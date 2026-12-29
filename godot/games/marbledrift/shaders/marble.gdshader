shader_type spatial;
// Marble Drift: the player's marble, a cat's eye. The ray that enters the glass is followed through it: it bends, crosses the
// twisted vanes of coloured glass and a few bubbles, and leaves bent again towards the course or the room behind. The steel
// marble that hunts it mirrors both. Everything is worked out here, so nothing else lights it. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/marbledrift/shaders/drift.gdshaderinc"
uniform bool steel = false;
uniform float floor_y = 0.0;                // the course under the marble
uniform vec3 vane_a : source_color = vec3(0.02, 0.25, 0.75);
uniform vec3 vane_b : source_color = vec3(0.95, 0.75, 0.1);
uniform vec3 vane_c : source_color = vec3(0.9, 0.9, 0.86);
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
// where it stands and how it is turned: worked out per marble, for the launcher draws many at once
varying flat vec3 v_c;
varying flat vec3 v_x;
varying flat vec3 v_y;
varying flat vec3 v_z;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_c = MODEL_MATRIX[3].xyz;
	v_x = normalize(MODEL_MATRIX[0].xyz);
	v_y = normalize(MODEL_MATRIX[1].xyz);
	v_z = normalize(MODEL_MATRIX[2].xyz);
}

// what a ray leaving the marble at p (from its centre, world axes) meets
vec3 meets(vec3 c, vec3 p, vec3 d, float lod) {
	vec3 o = c + p;
	if (d.y < -0.005) {
		float t = (floor_y - o.y) / d.y;
		if (t > -0.05) {
			vec2 q = o.xz + d.xz * max(t, 0.0);
			vec4 s = seen_course(q);
			if (s.a > 0.0) {
				float r = length(q - c.xz);
				float near = 1.0 - exp(-r * 4.0) * 0.75;       // its own shade
				return mix(s.rgb * near, env(vec3(d.x, abs(d.y), d.z), lod + 1.5), smoothstep(1.5, 12.0, r));
			}
		}
		return mix(env(d, lod), env(d, max(lod, 4.0)) * 0.7, smoothstep(0.0, 0.3, -d.y));
	}
	return env(d, lod);
}

void fragment() {
	vec3 c = v_c;
	vec3 n = normalize(wpos - c);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	mat3 turn = mat3(v_x, v_y, v_z);
	vec3 ln = n * turn;                       // on the marble itself
	vec3 col;
	if (steel) {
		vec3 b = abs(ln);
		vec3 w = pow(b, vec3(5.0));
		w /= w.x + w.y + w.z;
		vec3 det = texture(t_detail, ln.zy * 0.8).rgb * w.x + texture(t_detail, ln.xz * 0.8).rgb * w.y + texture(t_detail, ln.xy * 0.8).rgb * w.z;
		float groove = smoothstep(0.075, 0.06, abs(ln.y));                    // a band of brass let into it
		float lip = smoothstep(0.012, 0.0, abs(abs(ln.y) - 0.068));
		vec3 m = normalize(n + turn * vec3(0.0, sign(ln.y) * lip * 0.35, 0.0));
		vec3 r = reflect(v, m);
		float f = pow(1.0 - clamp(dot(-v, m), 0.0, 1.0), 5.0);
		vec3 tint = mix(vec3(0.30, 0.31, 0.33), vec3(0.72, 0.47, 0.18), groove);
		tint = mix(tint, vec3(1.0), f);
		col = meets(c, n * R, r, 0.6 + det.g * 1.5 + det.r * 1.2 + groove * 1.5) * tint * (1.0 - lip * 0.6);
		float glint = pow(max(dot(r, sun_dir), 0.0), 900.0) * 30.0 + pow(max(dot(r, sun_dir), 0.0), 60.0) * 0.35 * (1.0 + det.r * 2.0);
		col += sun_col * glint * tint;
		col *= 1.0 + det.r * 0.12;
	} else {
		const float IOR = 1.5;
		vec3 r = reflect(v, n);
		float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
		vec3 d = refract(v, n, 1.0 / IOR);
		float len = 2.0 * -dot(n, d);           // through the unit sphere
		vec3 lo = ln, ld = d * turn;
		vec3 through = vec3(1.0), gather = vec3(0.0);
		vec3 lsun = sun_dir * turn;
		// the vanes are two sheets, one across the other: the ray is followed until it passes from one side to the other
		const int N = 26;
		float st = len / float(N);
		vec2 was = vec2(0.0);
		for (int i = 0; i <= N; i++) {
			vec3 q = lo + ld * st * float(i);
			float a = q.z * 1.9;                                    // the twist given while the glass was hot
			vec2 s = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q.xy;
			vec2 now = vec2(s.y + 0.07 * sin(s.x * 5.0 + q.z * 3.0), s.x - 0.06 * sin(s.y * 6.0 - q.z * 3.5));
			if (i > 0) {
				bool first = now.x / (now.x - was.x + 1e-6) > now.y / (now.y - was.y + 1e-6);   // the nearer of the two is met first
				for (int j = 0; j < 2; j++) {
					int k = (j == 0) == first ? 0 : 1;
					float f0 = k == 0 ? was.x : was.y, f1 = k == 0 ? now.x : now.y;
					if (f0 * f1 > 0.0) { continue; }
					vec3 h = q - ld * st * (f1 / (f1 - f0 + 1e-5 * sign(f1 - f0 + 1e-9)));
					float b = h.z * 1.9;
					vec2 u = mat2(vec2(cos(b), sin(b)), vec2(-sin(b), cos(b))) * h.xy;
					float x = k == 0 ? u.x : u.y;
					float w = (k == 0 ? 0.50 : 0.36) * sqrt(max(1.0 - h.z * h.z * 1.2, 0.0)) * (1.0 + 0.06 * sin(h.z * 11.0 + float(k)));
					float soft = 0.03;
					float o = smoothstep(w, w - soft * 2.0, abs(x));
					if (o < 0.01) { continue; }
					// streaks drawn out along the glass, denser in the middle
					float streak = 0.5 + 0.5 * sin(x * 60.0 + sin(h.z * 4.0) * 3.0) * sin(x * 23.0 + 1.0);
					vec3 cc;
					if (k == 0) { cc = mix(LIN(vane_a), LIN(vane_c), smoothstep(0.27, 0.31, abs(x))); o *= mix(1.0, 0.8, streak); }
					else { cc = LIN(vane_b); o *= mix(1.0, 0.75, streak); }
					vec3 g = k == 0 ? vec3(-sin(b), cos(b), 0.0) : vec3(cos(b), sin(b), 0.0);       // the sheet's face
					g = normalize(g + vec3(0.0, 0.0, 0.5 * sin(x * 5.0 + h.z * 3.0)));
					// a sheet of coloured glass: thick in the middle, thin at its edge, and denser the more it is seen edge on
					float dens = mix(2.4, 0.35, smoothstep(0.0, 1.0, abs(x) / w)) * mix(1.25, 0.7, streak);
					o *= 1.0 - exp(-dens / max(abs(dot(g, ld)), 0.18));
					cc = mix(cc * 1.15 + 0.03, cc * 0.7, o);
					float lit = abs(dot(g, lsun));
					float wrap = dot(g, -ld) * dot(g, lsun) > 0.0 ? 1.0 : 0.45;                              // or shone through from behind
					float sheen = pow(abs(dot(g, normalize(lsun - ld))), 40.0) * 0.5;
					float deep = exp(-max(1.0 - length(h), 0.0) * 0.5);
					gather += through * (cc * (sun_col * lit * wrap * 0.9 + amb_col * 0.75) + sheen * sun_col * 0.3) * o * deep;
					through *= 1.0 - o;
				}
			}
			was = now;
		}
		// a few seeds of air: each a tiny lens, dark at its rim, with the light in it
		for (int i = 0; i < 6; i++) {
			vec2 h1 = hash2(vec2(float(i), 1.7)), h2 = hash2(vec2(float(i), 8.1));
			vec3 b = (vec3(h1, h2.x) - 0.5) * 1.15;
			float br = 0.01 + 0.022 * h2.y * h2.y;
			vec3 e = b - lo;
			float m = length(e - ld * dot(e, ld)) / br;
			if (m < 1.0) {
				vec3 bn = normalize(ld * dot(e, ld) - e);
				float rimd = smoothstep(0.45, 1.0, m);
				gather += through * (pow(max(dot(bn, lsun), 0.0), 12.0) * sun_col * 1.2 + (1.0 - m) * 0.25 * amb_col);
				through *= 1.0 - 0.7 * rimd;
			}
		}
		vec3 p2 = n + d * len;                    // where it leaves
		vec3 out_d = refract(d, -p2, IOR);
		vec3 back = dot(out_d, out_d) < 0.5 ? env(reflect(d, -p2), 2.0) * 0.6 : meets(c, p2 * R, out_d, 0.8);
		vec3 clear = exp(-len * (vec3(1.0) - LIN(glass_col)) * 0.35);
		col = (gather + back * through) * clear * (1.0 - f);
		// the sun shines through and lights the far side from inside
		float focus = pow(max(dot(normalize(n + v * 0.2), -sun_dir), 0.0), 3.0);
		col += LIN(glass_col) * sun_col * focus * 0.35 * through;
		col += meets(c, n * R, r, 0.3) * f;
		col += sun_col * pow(max(dot(r, sun_dir), 0.0), 1400.0) * 45.0;
	}
	ALBEDO = OUT(min(col, vec3(24.0)));
}
